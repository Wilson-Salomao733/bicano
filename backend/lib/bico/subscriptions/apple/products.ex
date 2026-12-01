defmodule Bico.Subscriptions.Apple.Products do
  @moduledoc """
  Mapeamento Product ID (App Store Connect) → tier + período de cobrança.
  Mantém paridade com `Bico-mobile/src/lib/apple-subscription-products.ts`.
  """

  @product_map %{
    "br.net.bicano.biquinho.monthly" => %{tier: "biquinho", billing_period: "monthly"},
    "br.net.bicano.biquinho.annual" => %{tier: "biquinho", billing_period: "annual"},
    "br.net.bicano.bicudo.monthly" => %{tier: "bicudo", billing_period: "monthly"},
    "br.net.bicano.bicudo.annual" => %{tier: "bicudo", billing_period: "annual"},
    "br.net.bicano.bicao.monthly" => %{tier: "bicao", billing_period: "monthly"},
    "br.net.bicano.bicao.annual" => %{tier: "bicao", billing_period: "annual"}
  }

  def all_product_ids, do: Map.keys(@product_map)

  def parse_product_id(product_id) when is_binary(product_id) do
    case Map.get(@product_map, product_id) do
      nil -> {:error, :unknown_product_id}
      meta -> {:ok, Map.put(meta, :product_id, product_id)}
    end
  end

  def parse_product_id(_), do: {:error, :unknown_product_id}
end
