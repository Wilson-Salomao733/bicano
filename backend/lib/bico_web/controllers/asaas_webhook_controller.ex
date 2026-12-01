defmodule BicoWeb.AsaasWebhookController do
  use BicoWeb, :controller

  require Logger

  alias Bico.Payments.Asaas.Charge
  alias Bico.Payments.Asaas.Webhook
  alias Bico.Payments.Intent
  alias Bico.Repo
  alias Bico.ServiceAgreements

  @doc """
  Ping — usado pelo painel da Asaas ao validar a URL (GET/HEAD).
  """
  def ping(conn, _params) do
    json(conn, %{ok: true, service: "bico", provider: "asaas"})
  end

  @doc """
  Recebe webhook Asaas:

    * Valida header `asaas-access-token` em tempo constante.
    * Faz `parse_event/1` (payment ou transfer).
    * Se for pagamento capturado (`PAYMENT_RECEIVED/CONFIRMED`), confirma com
      `Charge.get/1` antes de aplicar — evita ataque de replay.
    * Atualiza o `ServiceAgreement` via `apply_psp_charge_captured/2`.

  Sempre responde 200 (mesmo quando ignorando), como recomendado pela Asaas
  para evitar retries excessivos. Erros internos vão para o log.
  """
  def receive(conn, params) do
    if Webhook.verify_token?(conn) do
      handle_event(conn, params)
    else
      Logger.warning("asaas webhook rejected: invalid asaas-access-token header")

      conn
      |> put_status(:unauthorized)
      |> json(%{error: %{message: "asaas_webhook_invalid_token"}})
    end
  end

  defp handle_event(conn, params) do
    event = Webhook.parse_event(params)

    cond do
      Webhook.payment_captured?(event) ->
        apply_payment_captured(conn, event)

      event.kind == :transfer ->
        Logger.info(
          "asaas webhook transfer #{event.transfer_id} status=#{event.status} event=#{event.event}"
        )

        json(conn, %{ok: true})

      true ->
        Logger.info("asaas webhook ignored: event=#{inspect(event.event)} kind=#{event.kind}")
        json(conn, %{ok: true})
    end
  end

  defp apply_payment_captured(conn, %{payment_id: payment_id, external_reference: ext_ref}) do
    with {:ok, payment} <- Charge.get(payment_id),
         true <- payment_reference_matches?(ext_ref, payment_id) do
      result =
        cond do
          intent_matches?(ext_ref, payment_id) ->
            ServiceAgreements.apply_psp_charge_captured(payment_id, %{
              "payment_event" => %{
                "source" => "asaas",
                "status" => payment["status"],
                "external_reference" => ext_ref
              }
            })

          plus_payment_matches?(ext_ref, payment_id) ->
            Bico.Subscriptions.apply_psp_charge_captured(ext_ref, payment_id)

          true ->
            {:error, :unknown_external_reference}
        end

      case result do
        {:ok, _} ->
          json(conn, %{ok: true})

        {:error, reason} ->
          Logger.warning("asaas webhook apply ignored: #{inspect(reason)}")
          json(conn, %{ok: true})
      end
    else
      false ->
        Logger.warning(
          "asaas webhook external_reference mismatch for payment #{payment_id} (ext=#{ext_ref})"
        )

        json(conn, %{ok: true})

      {:error, reason} ->
        Logger.warning("asaas webhook fetch payment failed: #{inspect(reason)}")

        conn
        |> put_status(:bad_gateway)
        |> json(%{error: %{message: "asaas_fetch_failed"}})
    end
  end

  defp payment_reference_matches?(ext_ref, payment_id)
       when is_binary(ext_ref) and ext_ref != "" and is_binary(payment_id) do
    intent_matches?(ext_ref, payment_id) or plus_payment_matches?(ext_ref, payment_id)
  end

  defp payment_reference_matches?(_, _), do: false

  defp plus_payment_matches?(plus_payment_id, asaas_id)
       when is_binary(plus_payment_id) and plus_payment_id != "" and is_binary(asaas_id) do
    case Bico.Repo.get(Bico.Subscriptions.Payment, plus_payment_id) do
      %Bico.Subscriptions.Payment{psp_charge_id: ^asaas_id} -> true
      _ -> false
    end
  end

  defp plus_payment_matches?(_, _), do: false

  defp intent_matches?(intent_id, asaas_id)
       when is_binary(intent_id) and intent_id != "" and is_binary(asaas_id) do
    case Repo.get(Intent, intent_id) do
      %Intent{psp_charge_id: ^asaas_id} -> true
      _ -> false
    end
  end

  defp intent_matches?(_, _), do: false
end
