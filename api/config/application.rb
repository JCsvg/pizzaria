require 'bundler/setup'
require 'rails'
require 'active_record/railtie'
require 'action_controller/railtie'
require 'active_job/railtie'
require 'action_mailer/railtie'
Bundler.require

module Forno
  class Application < Rails::Application
    config.load_defaults 8.1
    config.api_only = true
    config.eager_load = false
    config.time_zone = 'America/Sao_Paulo'
    config.secret_key_base = ENV.fetch('SECRET_KEY_BASE') { SecureRandom.hex(64) }
    config.log_level = :warn
    config.active_job.log_arguments = false
    config.filter_parameters += %i[password code token authorization]
    config.cache_store = :memory_store
    config.active_job.queue_adapter = Rails.env.test? ? :test : :async
    config.action_mailer.delivery_method = Rails.env.test? ? :test : :smtp
    config.action_mailer.smtp_settings = { address: ENV.fetch('SMTP_HOST', 'localhost'), port: ENV.fetch('SMTP_PORT', '1025').to_i }
    config.middleware.insert_before 0, Rack::Cors do
      allow do
        origins ENV.fetch('WEB_ORIGIN', 'http://localhost:5174')
        resource '/api/*', headers: :any, methods: %i[get post put patch delete options]
      end
    end
  end
end
