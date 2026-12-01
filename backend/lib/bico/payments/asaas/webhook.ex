defmodule Bico.Payments.Asaas.Webhook do
  @moduledoc """
  Validação e parse de webhooks Asaas.

  A Asaas autentica webhooks via **token estático** definido no painel ao
  cadastrar a URL — enviado no header `asaas-access-token` em toda chamada.
  Comparamos com o valor de `:asaas_webhook_token` (constant-time).

  Eventos PIX relevantes:
    * `PAYMENT_CONFIRMED` — cliente pagou (intermediário em alguns métodos)
    * `PAYMENT_RECEIVED` — valor caiu no saldo Asaas da plataforma
    * `TRANSFER_DONE` — transferência PIX out foi concluída
    * `TRANSFER_FAILED` — transferência rejeitada

  Docs: https://docs.asaas.com/docs/webhooks
  """

  @doc """
  Verifica se o header `asaas-access-token` da requisição bate com o token
  configurado. Sempre retorna boolean, nunca lança.

  Quando o token não está configurado, retorna `false` (preferimos rejeitar
  webhooks em vez de aceitar tudo cego).
  """
  @spec verify_token?(Plug.Conn.t()) :: boolean()
  def verify_token?(%Plug.Conn{} = conn) do
    verify_against(conn, Application.get_env(:bico, :asaas_webhook_token))
  end

  @doc """
  Variante para a tela **Segurança → Validação de saque via Webhook**: usa um
  token separado (`:asaas_payout_webhook_token`) porque o painel Asaas mantém
  configurações distintas entre o webhook de eventos e o de autorização de
  saques. Se o token de payout não estiver configurado, cai no token de
  eventos (`:asaas_webhook_token`) — assim a integração funciona quando você
  reaproveita o mesmo segredo nas duas telas.
  """
  @spec verify_payout_token?(Plug.Conn.t()) :: boolean()
  def verify_payout_token?(%Plug.Conn{} = conn) do
    case Application.get_env(:bico, :asaas_payout_webhook_token) do
      nil -> verify_token?(conn)
      "" -> verify_token?(conn)
      payout_token -> verify_against(conn, payout_token)
    end
  end

  defp verify_against(%Plug.Conn{} = conn, expected) do
    case {expected, get_header(conn, "asaas-access-token")} do
      {token, received} when is_binary(token) and token != "" and is_binary(received) ->
        Plug.Crypto.secure_compare(token, received)

      _ ->
        false
    end
  end

  @doc """
  Normaliza o payload do webhook em algo mais simples:

      %{
        event: "PAYMENT_RECEIVED",
        payment_id: "pay_xxx",
        external_reference: "uuid",
        status: "RECEIVED",
        raw: <payload original>
      }

  Para eventos de transferência (`TRANSFER_*`), `:payment_id` é o id da transfer
  e `:status` reflete `transfer.status`.
  """
  @spec parse_event(map()) :: map()
  def parse_event(%{"event" => event} = payload) do
    case payload do
      %{"payment" => %{"id" => id} = payment} ->
        %{
          kind: :payment,
          event: event,
          payment_id: to_string(id),
          external_reference: payment["externalReference"] |> to_string(),
          status: payment["status"] |> to_string(),
          raw: payload
        }

      %{"transfer" => %{"id" => id} = transfer} ->
        %{
          kind: :transfer,
          event: event,
          transfer_id: to_string(id),
          external_reference: transfer["externalReference"] |> to_string(),
          status: transfer["status"] |> to_string(),
          raw: payload
        }

      _ ->
        %{kind: :unknown, event: event, raw: payload}
    end
  end

  def parse_event(payload), do: %{kind: :unknown, event: nil, raw: payload}

  @doc """
  Indica se o evento de pagamento representa pagamento confirmado/recebido
  para fins de captura interna (transição `awaiting_payment → paid_held`).

  Aceitamos `PAYMENT_CONFIRMED` e `PAYMENT_RECEIVED` (com status `CONFIRMED`
  ou `RECEIVED`) — Asaas pode mandar ambos.
  """
  @spec payment_captured?(map()) :: boolean()
  def payment_captured?(%{kind: :payment, event: event, status: status}) do
    event in ~w(PAYMENT_CONFIRMED PAYMENT_RECEIVED PAYMENT_RECEIVED_IN_CASH) and
      status in ~w(CONFIRMED RECEIVED RECEIVED_IN_CASH)
  end

  def payment_captured?(_), do: false

  defp get_header(%Plug.Conn{} = conn, name) do
    case Plug.Conn.get_req_header(conn, name) do
      [value | _] -> value
      _ -> nil
    end
  end
end
