Rails.application.routes.draw do
  get "up", to: "health#show", as: :health

  namespace :api do
    namespace :v1 do
      post "telegram/updates", to: "telegram#update"

      get "dispatch/due", to: "dispatch#due"
      post "dispatch/:id/sent", to: "dispatch#sent", as: :dispatch_sent
      post "dispatch/:id/failed", to: "dispatch#failed", as: :dispatch_failed
    end
  end

  namespace :admin do
    resource :session, only: %i[new create destroy]
    resources :bot_users, only: %i[index show edit update destroy]
    resources :reminders, only: %i[index new create edit update destroy]
    resources :deliveries, only: %i[index]
    root "dashboard#show"
  end

  root to: redirect("/admin")
end
