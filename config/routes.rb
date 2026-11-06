# frozen_string_literal: true

Rails.application.routes.draw do
  get    "login",  to: "sessions#new",     as: :login
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy", as: :logout

  get  "signup", to: "registrations#new",    as: :signup
  post "signup", to: "registrations#create"

  get "up" => "rails/health#show", as: :rails_health_check
  get "dashboard", to: "dashboard#index", as: :dashboard
  root "dashboard#index"
end
