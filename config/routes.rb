Rails.application.routes.draw do
  devise_for :users, controllers: { sessions: "users/sessions" }
  # Logged-in players land on the dashboard, visitors see the welcome page
  authenticated :user do
    root to: "pages#dashboard", as: :authenticated_root
  end
  root to: "pages#home"

  # Dashboard extras: list of all AI recaps, the shop, renaming the pet
  get "recaps", to: "pages#recaps", as: :recaps
  get "shop", to: "pages#shop", as: :shop
  # Terms of use: public, readable before signing up
  get "terms", to: "pages#terms", as: :terms
  # Buying an item of the shop: POST /purchases (item_key)
  # Wearing it: PATCH /purchases/:id/equip and /purchases/:id/unequip
  # Secret Snake hat (Snake easter egg): POST /purchases/snake_reward
  resources :purchases, only: :create do
    collection do
      post :snake_reward
    end
    member do
      patch :equip
      patch :unequip
    end
  end

  get "tamagotchi/status", to: "tamagotchis#status", as: :tamagotchi_status
  resource :tamagotchi, only: %i[update]

  # Asynchronous duels between two players
  resources :duels, only: %i[index new create] do
    post :play, on: :member
  end

  # QCM flow (Quiz Flow): one challenge = 5 questions, answered one at a time
  resources :challenges, only: [:create, :show] do
    # GET /challenges/resume goes back to the unfinished challenge
    collection do
      get :resume
    end
    # Explanation page, and the AI text loaded inside it
    member do
      get :recap
      get :explanation
      post :replay
    end

    # POST /challenges/:challenge_id/user_answers validates one answer
    resources :user_answers, only: [:create]

    # AI chat (Developer 4): the conversation is displayed on the results
    # screen (challenges#show), so only the message route is needed.
    # POST /challenges/:challenge_id/chat/messages
    resource :chat, only: :show do
      resources :messages, only: :create
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
