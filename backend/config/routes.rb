Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "health/ready" => "health#show"
  get "health/metrics" => "health#metrics"

  # Webhooks de provedores (sem sessão; a conta vem do token da URL).
  get "webhooks/whatsapp/:token", to: "webhooks/whatsapp#verify", as: :whatsapp_webhook
  post "webhooks/whatsapp/:token", to: "webhooks/whatsapp#receive"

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
      resource :organization_logo, only: %i[show create destroy], path: "organization/logo"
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

      get "openapi.yaml", to: "openapi#show", as: :openapi, defaults: { format: :yaml }

      # CRM (Sprint 2)
      concern :with_history do
        get :history, on: :member
      end
      resources :companies, concerns: :with_history
      resources :contacts, concerns: :with_history
      post "leads/assignments", to: "leads#assign", as: :lead_assignments
      resources :leads, concerns: :with_history
      resources :activities, only: %i[index create update destroy]
      resources :pipeline_stages, only: %i[index create update destroy] do
        put :reorder, on: :collection
      end
      resources :tags, only: %i[index create update destroy]
      resources :data_imports, only: %i[index show create update] do
        post :start, on: :member
      end
      resources :data_exports, only: %i[index show create] do
        get :download, on: :member
      end

      # Operação SDR (Sprint 3)
      resources :teams, only: %i[index show create update destroy]
      resources :meetings, only: %i[index show create update] do
        post :status, on: :member
      end
      resources :goals, only: %i[index create update destroy] do
        post :copy_previous, on: :collection
      end
      get "analytics/metrics", to: "analytics#metrics"
      get "analytics/summary", to: "analytics#summary"
      get "analytics/productivity", to: "analytics#productivity"

      # Comunicações (Sprint 4)
      resources :channel_accounts, only: %i[index show create update destroy] do
        post :test, on: :member
        post :sync_templates, on: :member
      end
      resources :whatsapp_templates, only: :index
      resources :cadences, only: %i[index show create update destroy] do
        post :duplicate, on: :member
        post :preview, on: :member
      end
      resources :campaigns, only: %i[index show create update] do
        member do
          post :status
          post :preview_leads
          post :add_leads
          get :stats
        end
      end
      resources :cadence_enrollments, only: :index do
        post :status, on: :member
      end
      resources :conversations, only: %i[index show] do
        member do
          post :reply
          post :status
          post :simulate
        end
      end
      post "leads/:lead_id/calls", to: "activities#log_call", as: :lead_calls
      put "contacts/:contact_id/consents/:channel", to: "contact_consents#update", as: :contact_consent
      resources :suppressions, only: %i[index create destroy]
      get "unsubscribe/:token", to: "unsubscribes#show", as: :unsubscribe
      post "unsubscribe/:token", to: "unsubscribes#create"

      # AI Copilot (Sprint 5)
      resource :plan, only: :show
      resource :ai_settings, only: %i[show update]
      get "ai_usage", to: "ai_usages#show"
      resources :ai_requests, only: %i[index show create] do
        member do
          post :feedback
          post :applied
        end
      end

      # Privacidade (Sprint 7)
      resources :privacy_incidents, only: %i[index show create update]
      resource :retention_settings, only: %i[show update]
      resources :privacy_requests, only: %i[index show create update] do
        member do
          post :verify_identity
          get :matches
          put :contacts
          post :anonymize
          post :report
          get :report_download
          post :suppress
          post :complete
          post :reject
        end
      end
    end
  end
end
