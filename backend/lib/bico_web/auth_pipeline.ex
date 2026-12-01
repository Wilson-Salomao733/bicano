defmodule BicoWeb.AuthPipeline do
  @moduledoc false

  use Guardian.Plug.Pipeline,
    otp_app: :bico,
    module: Bico.Guardian,
    error_handler: BicoWeb.AuthErrorHandler

  plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
  plug Guardian.Plug.EnsureAuthenticated
  plug Guardian.Plug.LoadResource
end
