defmodule Bico.Payments.Adapters.Noop do
  @moduledoc false
  @behaviour Bico.Payments.Adapter

  @impl true
  def sync_intent_fields(_agreement, _intent) do
    {:ok,
     %{
       status: "awaiting_payment",
       last_psp_payload: %{psp: :noop},
       pix_copy_and_paste: nil
     }}
  end

  @impl true
  def release_fields(_agreement, _intent), do: {:ok, %{status: "released"}}

  @impl true
  def verify_webhook_secret?(conn) do
    case Application.get_env(:bico, :psp_webhook_secret) do
      nil ->
        true

      configured ->
        # Quando há segredo obrigatório, exige header `authorization: Bearer <secret>`.
        # Implementações PSP reais devem usar HMAC próprio conforme docs do parceiro.
        Plug.Conn.get_req_header(conn, "authorization") == ["Bearer " <> configured]
    end
  end
end
