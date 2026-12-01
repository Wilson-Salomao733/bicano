defmodule Bico.Payments do
  @moduledoc """
  Camada técnica de cobrança e liberação via adapters (`:psp_adapter`).

  Confirmação de pagamento vem do PSP (ex.: webhook Asaas), não há simulador na API.
  """

  import Ecto.Query, warn: false

  alias Bico.Repo
  alias Bico.Payments.Intent
  alias Bico.ServiceAgreements.ServiceAgreement

  defp adapter, do: Application.get_env(:bico, :psp_adapter, Bico.Payments.Adapters.Noop)

  @doc """
  Nome configurado do PSP (espelho de `runtime.exs` / adapters).
  """
  def configured_psp_slug do
    case adapter() do
      Bico.Payments.Adapters.Noop ->
        :noop

      Bico.Payments.Adapters.Asaas ->
        :asaas

      mod when is_atom(mod) ->
        mod
        |> Module.split()
        |> List.last()
        |> Macro.underscore()
        |> String.to_atom()
    end
  end

  @doc """
  Garante `payment_intents` inicial com breakdown de taxas (estimativa sobre o valor bruto do acordo).

  No momento da liberação ao prestador, cada adapter pode recalcular o repasse a partir do líquido
  efetivamente recebido (descontando taxas do PSP) e aplicar `fee_percent` sobre esse líquido; o
  excedente fica na conta da plataforma.
  """
  def ensure_payment_intent!(%ServiceAgreement{} = agreement) do
    case Repo.one(from(pi in Intent, where: pi.service_agreement_id == ^agreement.id)) do
      %Intent{} = intent ->
        intent

      nil ->
        {gross, fee_amount, recipient_net} = totals(agreement)

        Repo.insert!(
          Intent.insert_changeset(%Intent{}, %{
            service_agreement_id: agreement.id,
            psp_provider: Atom.to_string(configured_psp_slug()),
            amount_gross: gross,
            platform_fee_amount: fee_amount,
            recipient_net_amount: recipient_net,
            status: "draft"
          })
        )
    end
  end

  @doc """
  Chama PSP para popular campos externos (PIX, ids de cobrança, etc.).
  """
  def sync_intent!(%ServiceAgreement{} = agreement, %Intent{} = intent) do
    case adapter().sync_intent_fields(agreement, intent) do
      {:ok, fields} when is_map(fields) ->
        intent
        |> Intent.update_changeset(fields)
        |> Repo.update()

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Libera valores ao prestador usando endpoint PSP configurado (`release_fields/2`).
  """
  def release_intent!(%ServiceAgreement{} = agreement, %Intent{} = intent) do
    case adapter().release_fields(agreement, intent) do
      {:ok, fields} when is_map(fields) ->
        intent
        |> Intent.update_changeset(fields)
        |> Repo.update()

      {:error, _} = error ->
        error
    end
  end

  def totals(%ServiceAgreement{} = agreement) do
    amount = Decimal.new(to_string(agreement.amount))

    pct =
      case agreement.fee_percent do
        nil -> Decimal.new("0")
        %Decimal{} = d -> d
        val -> Decimal.new(to_string(val))
      end

    fee_amount = amount |> Decimal.mult(Decimal.div(pct, Decimal.new("100"))) |> Decimal.round(2)

    recipient_net = Decimal.sub(amount, fee_amount) |> Decimal.round(2)
    {amount, fee_amount, recipient_net}
  end

  def webhook_verified?(%Plug.Conn{} = conn), do: adapter().verify_webhook_secret?(conn)
end
