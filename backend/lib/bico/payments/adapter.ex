defmodule Bico.Payments.Adapter do
  @moduledoc """
  Ponte configurável (`config :bico, :psp_adapter`) para PSP licenciado (marketplace/split + PIX).

  Implementações devem apenas **computar/atribuir campos**, sem acessar o `Repo` diretamente.
  """

  alias Bico.Payments.Intent
  alias Bico.ServiceAgreements.ServiceAgreement

  @doc """
  Resposta é aplicada pelo contexto `Bico.Payments` via `Intent.update_changeset/2`.

  Sugestões de campos: `:status`, `:psp_order_id`, `:psp_charge_id`, `:pix_copy_and_paste`, `:last_psp_payload`.
  """
  @callback sync_intent_fields(ServiceAgreement.t(), Intent.t()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Campos adicionais após liberação (quando PSP confirmar TED/PIX outbound). No `Noop`, apenas marca `released`.
  """
  @callback release_fields(ServiceAgreement.t(), Intent.t()) :: {:ok, map()} | {:error, term()}

  @doc """
  Valida webhook HTTP recebido (HMAC Bearer, cliente mTLS futuro etc.).
  """
  @callback verify_webhook_secret?(Plug.Conn.t()) :: boolean()
end
