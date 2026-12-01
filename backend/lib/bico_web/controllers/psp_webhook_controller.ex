defmodule BicoWeb.PspWebhookController do
  use BicoWeb, :controller

  @moduledoc """
  Endpoint reservado para webhooks PSD2/PSP (`charge.paid`, `transfer.done`, etc.).
  Implementação real depende da assinatura exigida por cada PSP.
  """

  def receive(conn, _params) do
    if Bico.Payments.webhook_verified?(conn) do
      json(conn, %{ok: true})
    else
      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{message: "invalid_webhook_signature"}})
    end
  end
end
