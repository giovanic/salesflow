Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "health/ready" => "health#show"

  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      scope :auth, module: :auth do
        post "sign_up", to: "registrations#create"
        post "sign_in", to: "sessions#create"
        delete "sign_out", to: "sessions#destroy"
        post "passwords", to: "passwords#create"
        put "passwords/:token", to: "passwords#update", as: :password_reset
      end

      resource :me, only: :show, controller: :me
      resource :session, only: :update
      resources :organizations, only: %i[index create]
      resource :organization, only: %i[show update], controller: :current_organizations
      resources :memberships, only: %i[index update destroy]
      resources :invitations, only: %i[index create destroy] do
        post :resend, on: :member
      end
      resources :invitation_tokens, only: :show, param: :token do
        post :accept, on: :member
      end
      resources :roles, only: %i[index create update destroy]
      resources :permissions, only: :index
      resources :audit_logs, only: :index
    end
  end
end
