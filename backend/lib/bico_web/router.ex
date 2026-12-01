defmodule BicoWeb.Router do
  use BicoWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :protect_from_forgery
  end

  pipeline :auth do
    plug BicoWeb.AuthPipeline
  end

  pipeline :admin do
    plug BicoWeb.Plugs.EnsureAdmin
  end

  if Application.compile_env(:bico, :dev_routes) do
    scope "/dev" do
      pipe_through [:browser]

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  scope "/api", BicoWeb do
    pipe_through [:api, :auth]

    get "/bicos/search", BicoSearchController, :index
  end

  scope "/api", BicoWeb do
    pipe_through :api

    get "/health", HealthController, :index

    get "/webhooks/asaas", AsaasWebhookController, :ping
    post "/webhooks/asaas", AsaasWebhookController, :receive

    get "/webhooks/asaas/payout-authorize", AsaasPayoutAuthController, :ping
    post "/webhooks/asaas/payout-authorize", AsaasPayoutAuthController, :authorize

    post "/auth/register", AuthController, :register
    post "/auth/login", AuthController, :login
    post "/auth/google", AuthController, :google
    get "/auth/verify-email", AuthController, :verify_email
    post "/auth/forgot-password", AuthController, :forgot_password
    post "/auth/reset-password", AuthController, :reset_password

    get "/maps/geocode", MapsController, :geocode_forward
    get "/maps/reverse-geocode", MapsController, :geocode_reverse
    get "/maps/autocomplete", MapsController, :autocomplete

    get "/bicos", BicoJobController, :index
    get "/bicos/:id", BicoJobController, :show

    get "/subscriptions/plans", SubscriptionsController, :plans
    get "/plus/plans", SubscriptionsController, :plans

    post "/webhooks/psp", PspWebhookController, :receive
  end

  scope "/api", BicoWeb do
    pipe_through [:api, :auth]

    get "/me", UserController, :show
    patch "/me", UserController, :update
    delete "/me", UserController, :delete
    get "/subscriptions/status", SubscriptionsController, :status
    get "/plus/status", SubscriptionsController, :status
    post "/subscriptions/checkout", SubscriptionsController, :checkout
    post "/subscriptions/apple/verify", SubscriptionsController, :apple_verify
    post "/plus/checkout", SubscriptionsController, :checkout
    post "/plus/apple/verify", SubscriptionsController, :apple_verify
    get "/subscriptions/payments/:id", SubscriptionsController, :show_payment
    get "/plus/payments/:id", SubscriptionsController, :show_payment
    post "/uploads/avatar", UploadController, :avatar
    get "/me/bicos", BicoJobController, :mine
    get "/users/search", UserSearchController, :search
    get "/users/:id/profile", UserSearchController, :show

    post "/users/:id/block", ModerationController, :block
    delete "/users/:id/block", ModerationController, :unblock
    post "/reports", ModerationController, :report
    get "/chats/:id/agreements", ServiceAgreementController, :index
    post "/chats/:id/agreements", ServiceAgreementController, :create
    get "/agreements/:id", ServiceAgreementController, :show
    post "/agreements/:id/accept", ServiceAgreementController, :accept
    post "/agreements/:id/cancel", ServiceAgreementController, :cancel
    post "/agreements/:id/confirm-complete", ServiceAgreementController, :confirm_complete
    post "/agreements/:id/dispute", ServiceAgreementController, :dispute
    post "/agreements/:id/reviews", ReviewController, :create
    post "/chats/:id/reviews", ReviewController, :create_for_conversation
    get "/chats", ChatController, :index
    get "/chats/notifications", ChatController, :notifications
    post "/chats/:id/read", ChatController, :mark_read
    post "/chats", ChatController, :create
    delete "/chats/:id", ChatController, :delete
    get "/chats/:id/messages", ChatController, :messages
    post "/chats/:id/messages", ChatController, :send_message
    post "/bicos", BicoJobController, :create
    post "/bicos/:id/feature", BicoJobController, :feature
    patch "/bicos/:id", BicoJobController, :update
    put "/bicos/:id", BicoJobController, :update
    delete "/bicos/:id", BicoJobController, :delete
  end

  scope "/api/admin", BicoWeb.Admin do
    pipe_through [:api, :auth, :admin]

    get "/reports", ReportController, :index
    patch "/reports/:id", ReportController, :update
    post "/reports/:id/remove-user", ReportController, :remove_reported_user

    get "/admins", AdminUserController, :index
    post "/admins", AdminUserController, :create
    delete "/admins/:id", AdminUserController, :delete

    get "/subscription-plans", SubscriptionPlansController, :index
    patch "/subscription-plans/:key", SubscriptionPlansController, :update
    get "/plus-settings", SubscriptionPlansController, :index
    patch "/plus-settings", SubscriptionPlansController, :update
    post "/subscriptions/grant", SubscriptionGrantController, :grant
    post "/subscriptions/revoke", SubscriptionGrantController, :revoke
    post "/plus/grant", SubscriptionGrantController, :grant
    post "/plus/revoke", SubscriptionGrantController, :revoke
  end
end
