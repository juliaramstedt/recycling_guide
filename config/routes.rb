Rails.application.routes.draw do
  root "scans#new"
  resource :scan, only: :create

  # Returns 200 if the app boots with no exceptions, otherwise 500. Used by load balancers and uptime monitors.
  get "up" => "rails/health#show", as: :rails_health_check
end
