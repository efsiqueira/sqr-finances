# frozen_string_literal: true

require "sidekiq/web"
require "sidekiq/cron/web"

class AdminConstraint
  def matches?(request)
    user_id = request.session[:user_id]
    return false unless user_id

    User.find_by(id: user_id)&.admin?
  end
end

Rails.application.routes.draw do
  match "locale/:locale", to: "locales#update", via: %i[get post patch], as: :change_locale

  get    "login",  to: "sessions#new",     as: :login
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy", as: :logout

  get  "signup", to: "registrations#new",    as: :signup
  post "signup", to: "registrations#create"

  resources :recurrences, only: %i[index new create edit update destroy] do
    patch :toggle_active, on: :member
  end

  resources :transactions, only: %i[new create edit update destroy] do
    collection do
      delete :bulk_destroy
      patch :bulk_update
    end
  end

  resource :profile, only: %i[edit update]

  resources :plans, only: %i[index], param: :key do
    get :review, on: :member
  end

  resource :subscription, only: %i[update]

  constraints AdminConstraint.new do
    namespace :admin do
      root to: "dashboard#index"
      resources :users, only: %i[index show update] do
        patch :toggle_admin, on: :member
      end
      resources :feature_flags, only: %i[index create destroy], id: %r{[^/]+} do
        member do
          patch :toggle_global
          patch :update_percentage
          post :add_actor
          delete :remove_actor
        end
      end
      get "features", to: redirect("/admin/feature_flags")
    end

    mount Sidekiq::Web => "/admin/sidekiq"
  end

  get "up" => "rails/health#show", as: :rails_health_check
  get "dashboard", to: "dashboard#index", as: :dashboard
  root "dashboard#index"
end
