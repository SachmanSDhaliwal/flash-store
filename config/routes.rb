Rails.application.routes.draw do
  root "store#show"

  resources :orders, only: [ :create, :show ], param: :token do
    member do
      post :pay
      post :release
      post :refund
    end
  end

  get "dashboard", to: "dashboard#show"
  resource :race, only: [ :show, :create ]

  # Returns 200 if the app starts correctly, so uptime monitors can check it.
  get "up" => "rails/health#show", as: :rails_health_check
end
