Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "age_gates#show"
  resource :age_gate, only: %i[show create]
  resource :profile, only: :show
  resource :dating_preference, only: :update
  resource :point_account, only: :show
  resource :account_review, only: %i[show create destroy] do
    post :appeal
  end
  resources :account_sanctions, only: :index do
    post :appeal, on: :member
  end

  resources :reports, only: %i[index show] do
    post :appeal, on: :member
  end
  namespace :moderation do
    resources :reports, only: %i[index update]
    post "reports/:report_id/account_sanctions", to: "account_sanctions#create", as: :report_account_sanctions
    resources :account_sanctions, only: %i[index update]
    resources :audit_logs, only: :index
  end

  resources :crews, only: %i[index show new create edit update] do
    resource :weekly_draw, only: :show do
      post :enroll
      patch :respond
    end
    resources :sos_events, only: %i[index show new create edit update] do
      patch :archive, on: :member
      resource :bet, only: :create do
        post :finalize
      end
      resource :honor_court, only: :create do
        post :vote
      end
    end
    resources :messages, only: %i[index create], controller: "crew_messages" do
      get :feed, on: :collection
    end
    get "report/:kind/:target_id", to: "crew_reports#new", as: :new_report
    post "report/:kind/:target_id", to: "crew_reports#create", as: :report
    resources :invites, only: %i[index create destroy], controller: "crew_invites"
    resources :memberships, only: :update, controller: "crew_memberships"
  end
  resource :join, only: %i[show create], controller: "crew_joins" do
    post :accept
  end

  devise_for :users, skip: :registrations, controllers: { sessions: "users/sessions" }

  devise_scope :user do
    get "users/sign_up", to: "users/registrations#new", as: :new_user_registration
    post "users", to: "users/registrations#create", as: :user_registration
  end
end
