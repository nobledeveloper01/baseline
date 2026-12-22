Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      post "sessions", to: "sessions#create"

      resources :risks, only: %i[index show create update]
      resources :control_adoptions, only: %i[index update]
      resources :evidences, only: %i[index create destroy]
      patch "password", to: "passwords#update"
      resources :users, only: %i[index create update]
      resources :frameworks, only: :index
      resources :connectors, only: :index do
        post :collect, on: :member
      end
      get "dashboard", to: "dashboard#show"
      get "coverage/period", to: "coverage#period"
      get "controls/leverage", to: "controls#leverage"
      get "licence", to: "licence#show"
      patch "licence", to: "licence#update"
      get "audit", to: "audit#index"
      get "audit/verify", to: "audit#verify"

      # ISO 27001 as a whole: the control catalogue plus the management
      # system clauses you are actually certified against.
      get "iso/readiness", to: "iso#readiness"
      get "iso/soa", to: "iso#soa"
      get "iso/clauses", to: "iso#clauses"
      patch "iso/clauses/:code", to: "iso#update_clause", constraints: { code: /[0-9.]+/ }
    end
  end

  get "up", to: "rails/health#show", as: :rails_health_check
end
