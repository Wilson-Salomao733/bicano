defmodule Bico.Subscriptions.Apple.ProductsTest do
  use ExUnit.Case, async: true

  alias Bico.Subscriptions.Apple.Products

  test "parse_product_id/1 maps biquinho monthly" do
    assert {:ok, %{tier: "biquinho", billing_period: "monthly"}} =
             Products.parse_product_id("br.net.bicano.biquinho.monthly")
  end

  test "parse_product_id/1 rejects unknown product" do
    assert {:error, :unknown_product_id} = Products.parse_product_id("unknown.product")
  end
end
