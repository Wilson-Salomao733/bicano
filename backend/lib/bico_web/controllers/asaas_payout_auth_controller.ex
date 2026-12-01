defmodule BicoWeb.AsaasPayoutAuthController do
  @moduledoc """
  Endpoint usado pelo Asaas (tela **Segurança → Validação de saque via
  Webhook**) para perguntar ao BICO se um saque pode ser autorizado.

  Comportamento da Asaas (resumido):

    * Cinco segundos após `POST /transfers`, Asaas faz `POST` para esta URL
      com o mesmo payload que devolveu na criação da transferência.
    * Espera resposta JSON `{"status":"APPROVED"}` ou
      `{"status":"REFUSED","refuseReason":"..."}`.
    * Se o endpoint falhar (4xx/5xx) ou não devolver status nas três
      tentativas, Asaas cancela a transferência.

  Segurança:

    * Header `asaas-access-token` precisa bater com o token cadastrado no
      painel (config `:asaas_payout_webhook_token`, com fallback para
      `:asaas_webhook_token` quando só houver um configurado).

  Docs: https://docs.asaas.com/docs/mecanismo-para-validacao-de-saque-via-webhooks
  """

  use BicoWeb, :controller

  require Logger

  alias Bico.Payments.Asaas.PayoutAuth
  alias Bico.Payments.Asaas.Webhook

  @doc """
  Ping — usado pelo painel da Asaas para validar a URL com `GET/HEAD`.
  """
  def ping(conn, _params) do
    json(conn, %{ok: true, service: "bico", endpoint: "asaas_payout_authorize"})
  end

  @doc """
  Recebe a requisição de autorização do Asaas.
  """
  def authorize(conn, params) do
    if Webhook.verify_payout_token?(conn) do
      decide(conn, params)
    else
      Logger.warning("asaas payout-authorize rejected: invalid asaas-access-token")

      conn
      |> put_status(:unauthorized)
      |> json(%{status: "REFUSED", refuseReason: "Invalid asaas-access-token."})
    end
  end

  defp decide(conn, params) do
    payload = transfer_payload(params)

    case PayoutAuth.authorize(payload) do
      %{status: :approved} ->
        json(conn, %{status: "APPROVED"})

      %{status: :refused, refuse_reason: reason} ->
        json(conn, %{status: "REFUSED", refuseReason: reason})
    end
  end

  # O Asaas envia o payload da transferência ora "achatado" no corpo, ora
  # encapsulado em `%{"transfer" => %{...}}` (mesmo padrão do webhook de
  # eventos). Aqui aceitamos os dois formatos para não depender de uma
  # mudança do lado deles.
  defp transfer_payload(%{"transfer" => transfer}) when is_map(transfer), do: transfer
  defp transfer_payload(params) when is_map(params), do: params
  defp transfer_payload(_), do: %{}
end
