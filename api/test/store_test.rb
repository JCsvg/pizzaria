ENV['RAILS_ENV'] = 'test'
require_relative '../config/environment'
require 'rails/test_help'

class StoreTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  self.use_transactional_tests = false
  ROOT = '/api/v1'.freeze

  def setup
    raise unless ActiveRecord::Base.connection.current_database.end_with?('_test')

    [Favorite, OrderItem, Order, AuthToken, User, Pizza, PickupSlot].each(&:delete_all)
    Rails.cache.clear
    clear_enqueued_jobs
    @password = SecureRandom.hex
    @pizza = Pizza.create!(name: 'Roma', description: 'Tomate', price: 4200)
    @slot = PickupSlot.create!(starts_at: 1.hour.from_now, capacity: 1)
    @users = %w[client client admin].each_with_index.map do |role, i|
      User.create!(name: 'Ana', email: "a#{i}@example.test", phone: '43', password: @password, role:, confirmed_at: Time.current)
    end
    @payload = { pickup_slot_id: @slot.id, items: [{ pizza_id: @pizza.id, price: 1, quantity: 2 }] }
  end

  def login(user)
    post "#{ROOT}/auth/login", params: { email: user.email, password: @password }, as: :json
    assert_response :ok
    { 'Authorization' => "Bearer #{response.parsed_body.fetch('token')}" }
  end

  def test_extras_are_per_pizza_and_priced_on_the_server
    @payload[:items].first[:extra_ids] = %w[bacon cheddar]
    @payload[:items] << { pizza_id: @pizza.id, quantity: 1 }
    perform_enqueued_jobs do
      post "#{ROOT}/orders", params: @payload, headers: login(@users.first), as: :json
    end
    assert_response :created
    assert_equal 15_700, response.parsed_body['total']
    assert_equal [4200, 5750], OrderItem.order(:price).pluck(:price)
    assert_includes ActionMailer::Base.deliveries.last.text_part.decoded, 'Bacon crocante'
    assert_equal %w[cheddar bacon], OrderItem.order(:price).last.extras.pluck('id')
  end

  def test_invalid_extras_roll_back
    auth = login(@users.first)
    [%w[bacon bacon], %w[cheddar requeijao], ['inexistente'], 'bacon'].each do |invalid|
      @payload[:items].first[:extra_ids] = invalid
      post "#{ROOT}/orders", params: @payload, headers: auth, as: :json
      assert_response 422
    end
    assert_empty Order.all
    assert_no_enqueued_jobs
  end

  def test_last_slot
    headers = @users.first(2).map { |u| login(u) }
    gate = Queue.new
    ready = Queue.new
    workers = headers.map do |auth|
      Thread.new do
        session = ActionDispatch::Integration::Session.new(Rails.application)
        ready << true
        gate.pop
        session.post "#{ROOT}/orders", params: @payload, headers: auth, as: :json
        session.response.status
      end
    end
    2.times { ready.pop }
    2.times { gate << true }
    assert_equal [201, 409], workers.map(&:value).sort
    assert_equal [8400], Order.pluck(:total)
    assert_enqueued_jobs 1
  end

  def test_order_access_and_cancellation
    auth = login(@users.first)
    post "#{ROOT}/orders", params: @payload, headers: auth, as: :json
    assert_response :created
    order = Order.first
    get "#{ROOT}/orders/#{order.code}", headers: login(@users.second)
    assert_response :not_found
    2.times do |i|
      post "#{ROOT}/me/favorites", params: { order_id: order.id }, headers: auth, as: :json
      assert_response(i.zero? ? 201 : 422)
    end
    assert_raises(Conflict) { order.advance!('ready') }
    order.advance!('cancelled')
    assert_equal 1, @slot.remaining
    assert_raises(Conflict) { order.advance!('preparing') }
  end

  def test_admin_and_logout
    admin = @users.last
    auth = login(admin)
    patch "#{ROOT}/admin/users/#{admin.id}", params: { active: false }, headers: auth, as: :json
    assert_response :conflict
    assert admin.reload.active
    delete "#{ROOT}/auth/logout", headers: auth
    get "#{ROOT}/me", headers: auth
    assert_response :unauthorized
  end

  def test_registration_email
    perform_enqueued_jobs do
      post "#{ROOT}/auth/signup", params: { name: 'Lia', phone: '43', email: 'lia@example.test', password: @password }, as: :json
    end
    assert_response :created
    mail = ActionMailer::Base.deliveries.last
    code = mail.text_part.decoded[/\d{6}/]
    refute_nil code
    assert_includes mail.html_part.decoded, code
    post "#{ROOT}/auth/confirmation", params: { email: 'lia@example.test', code: code }, as: :json
    assert_response :ok
    assert User.last.confirmed_at
  end

  def test_signup
    post "#{ROOT}/auth/signup", params: { name: 'Eva', phone: '43', email: 'Eva@example.test', role: 'admin', password: @password }, as: :json
    assert_response :created
    assert_equal 'client', response.parsed_body['role']
    refute_includes response.body, 'digest'
    post "#{ROOT}/orders", headers: login(User.last), params: @payload, as: :json
    assert_response :forbidden
  end
end
