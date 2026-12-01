defmodule Bico.Subscriptions.Apple.JWSTest do
  use ExUnit.Case, async: true

  alias Bico.Subscriptions.Apple.JWS

  test "decode_payload/1 decodes middle segment" do
    payload =
      Base.url_encode64(
        ~s({"productId":"br.net.bicano.bicudo.monthly","bundleId":"br.net.bicano"}),
        padding: false
      )

    jws = "header.#{payload}.signature"

    assert {:ok, %{"productId" => "br.net.bicano.bicudo.monthly"}} = JWS.decode_payload(jws)
  end
end
