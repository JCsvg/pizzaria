Rails.application.routes.draw do
  scope '/api/v1' do
    get 'pizzas' => 'store#pizzas'
    get 'pickup_slots' => 'store#slots'
    post 'auth/signup' => 'sessions#signup'
    post 'auth/confirmation' => 'sessions#confirm'
    post 'auth/confirmation/resend' => 'sessions#resend'
    post 'auth/login' => 'sessions#login'
    delete 'auth/logout' => 'sessions#logout'
    get 'me' => 'sessions#me'
    post 'orders' => 'store#create'
    get 'orders/:code' => 'store#show'
    get 'me/orders' => 'store#history'
    get 'me/favorites' => 'store#favorites'
    post 'me/favorites' => 'store#save'
    delete 'me/favorites/:id' => 'store#remove'
    get 'staff/orders' => 'store#queue'
    patch 'staff/orders/:code/status' => 'store#advance'
    %w[pizzas pickup_slots users].each do |resource|
      resources resource, path: "admin/#{resource}", controller: 'admin',
        only: resource == 'users' ? %i[index create update] : %i[index create update destroy],
        defaults: { resource: resource }
    end
  end
end
