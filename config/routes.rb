class AdminConstraint
  def self.matches?(request)
    session_id = request.cookie_jar.signed[:session_id]
    return false if session_id.blank?
    Session.includes(:user).find_by(id: session_id)&.user&.staff?
  end
end

Rails.application.routes.draw do
  # Robots.txt
  get "robots.txt", to: "robots#show", as: :robots

  # Admin engines (behind auth constraint)
  constraints AdminConstraint do
    mount MissionControl::Jobs::Engine => "/jobs"
    mount Railspress::Engine => "/railspress"
    mount PromptEngine::Engine => "/prompt_engine"
  end

  # Authentication
  resource :session do
    collection do
      post :send_magic_link
      get :magic_login
    end
  end
  resource :registration, only: [:new, :create] do
    post :start
  end
  resources :passwords, param: :token
  # Beta early-access capture (public sign-up is closed during the beta)
  resources :beta_signups, only: :create, param: :token do
    member do
      get :survey
      post :survey, action: :submit_survey
      post :conversation
    end
  end
  get "auth/:provider/callback", to: "omniauth_sessions#create"
  get "auth/failure", to: "omniauth_sessions#failure"

  # Payments
  resources :payments, only: [:new, :create] do
    collection do
      get :success
      get :cancel
    end
  end

  namespace :webhooks do
    post "stripe", to: "stripe#create"
    post "postmark", to: "postmark#create"
  end

  # Admin
  namespace :admin do
    root to: "dashboard#index"
    resources :beta_signups, only: :index
    resources :journey_reports, only: [:index, :show]
    resources :journey_profiles, only: [] do
      resources :events, only: [:index, :show], controller: "journey_events"
    end
    resources :users do
      collection { get :search }
      post :impersonate, to: "impersonations#create", on: :member
    end
    delete :stop_impersonating, to: "impersonations#destroy"
    post :test_as_new_user, to: "impersonations#create_anonymous"
    resources :accounts
    resources :pilot_profiles, only: [:index, :show, :edit, :update] do
      resources :evidence_items, except: :show
      resources :weekly_reviews, only: [:new, :create]
    end
    resources :weekly_reviews, only: [:index, :show] do
      get :pilot_report, on: :collection
      post :analyze, on: :member
      post :qualify, on: :member
      post :deliver, on: :member
      get :experiment_brief, on: :member
      post :record_outcome, on: :member
      resource :revision, only: :create, controller: "weekly_review_revisions"
      resources :recommendation_decisions, only: :create
    end
    resources :invite_codes
    resources :payments, only: [:index, :show] do
      member do
        post :refund
      end
    end
    namespace :menu do
      resource :default, only: [:show], controller: "default"
    end
  end

  # AppDemo (development + test, or when APP_DEMO_ENABLED is set)
  if Rails.application.config.app_demo_enabled
    namespace :app_demo do
      root to: "dashboard#index"
      resources :streams, only: [:index, :create, :destroy]
      resources :jobs, only: [:index, :create] do
        collection do
          post :redirect_demo
        end
      end
      resources :modals, only: [:index, :create, :update, :destroy]
      resources :tables, only: [:index] do
        collection do
          post :bulk_action
        end
      end
      resources :notifications, only: [:index, :create]
      resource :forms, only: [:show]
      resource :ui, only: [:show], controller: "ui" do
        get :user_modal
      end
      resources :reveals, only: [:index] do
        collection do
          get :user_card
        end
      end
      resources :panels, only: [:index] do
        collection do
          get :user_panel
        end
      end
      resources :blog, only: [:index], controller: "blog"
      resource :variants, only: [:show], controller: "variants"

      # AI_SYSTEM_ROUTES
      resources :ai, only: [:index], controller: "ai" do
        collection do
          post :ask
          post :prompt_object
          post :prompt_engine
          post :chat
          post :new_chat
          delete :clear_chat
          delete :clear_responses
          post :embed
          post :search
        end
      end
      # /AI_SYSTEM_ROUTES
    end
  end

  # Static pages
  get "site/privacy"
  get "site/terms"

  # Sitemap
  get "sitemap.xml", to: "sitemaps#show", as: :sitemap, defaults: { format: :xml }

  # PWA manifest
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  # User settings
  # Agent discovery surface (all unauthenticated)
  get "/.well-known/agent.json", to: "api/v1/discovery#show"
  get "llms.txt", to: "llms#show", format: false, as: :llms

  namespace :api do
    namespace :v1 do
      get "/", to: "discovery#show", as: :root
      get "openapi", to: "openapi#show"
      resources :journeys, only: [:index, :show, :create, :update] do
        member do
          post :profile
          post :event
          post :transition
          get "image/:event_id", action: :image, as: :image
        end
      end
      resource :me, only: [:show], controller: "me"
    end
  end

  resource :support, only: [:show], controller: "support"
  get "getting_started", to: "getting_started#show"

  namespace :settings do
    root to: "general#show"
    resource :general, only: [:show, :update], controller: "general"
    resource :account, only: [:show, :update], controller: "account"
    resource :password, only: [:show, :update], controller: "password"
    resource :preferences, only: [:show, :update], controller: "preferences"
    resource :billing, only: [:show], controller: "billing"
    resource :api_key, only: [:show, :create, :destroy], controller: "api_key"
  end

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # App identity probe for dev tooling (bin/ui-verify-serverup / bin/ui-verify-capture).
  # Dev + test only: it leaks the app module name, so it must never exist in production.
  if Rails.env.local?
    get "up/identity" => "app_identity#show"
  end

  resources :reports, param: :slug, only: [:index, :show] do
    get "messages/:event_id/:size", on: :member, action: :image, as: :image, constraints: { size: /full|thumb/ }
  end
  root "reports#index"
end
