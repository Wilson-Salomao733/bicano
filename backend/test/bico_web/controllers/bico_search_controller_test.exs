defmodule BicoWeb.BicoSearchControllerTest do
  use BicoWeb.ConnCase, async: false

  alias Bico.{Accounts, Jobs, Subscriptions}

  @password "password12345678"

  defp token_for(user) do
    {:ok, jwt, _} = Bico.Guardian.encode_and_sign(user)
    jwt
  end

  defp bicudo_user(email) do
    {:ok, user} =
      Accounts.register_user(%{
        "name" => "Buscador",
        "email" => email,
        "password" => @password,
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "busca.pix@example.com"
      })

    {:ok, user} = Subscriptions.grant_by_email(email, "bicudo", 30)
    user
  end

  test "GET /api/bicos/search unlimited ordena por proximidade e pagina", %{conn: conn} do
    viewer = bicudo_user("viewer-bico-search@example.com")
    jwt = token_for(viewer)

    {:ok, owner} =
      Accounts.register_user(%{
        "name" => "Anunciante",
        "email" => "owner-bico-search@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "owner.pix@example.com"
      })

    {:ok, _near} =
      Jobs.create_job(owner, %{
        title: "Eletricista perto",
        description: "Perto do viewer.",
        latitude: -23.5615,
        longitude: -46.6562
      })

    {:ok, _far} =
      Jobs.create_job(owner, %{
        title: "Eletricista longe",
        description: "Longe do viewer.",
        latitude: -22.9068,
        longitude: -43.1729
      })

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/bicos/search", %{
        q: "eletricista",
        unlimited_radius: "true",
        latitude: "-23.561414",
        longitude: "-46.655881",
        page: "1"
      })

    assert %{"data" => %{"bicos" => bicos, "pagination" => pagination}} = json_response(resp, 200)
    assert length(bicos) >= 2
    assert pagination["per_page"] == 5
    assert hd(bicos)["title"] == "Eletricista perto"
    assert hd(bicos)["distance_km"] != nil
  end

  test "GET /api/bicos/search exige plano Bicudo+", %{conn: conn} do
    {:ok, free} =
      Accounts.register_user(%{
        "name" => "Grátis",
        "email" => "free-bico-search@example.com",
        "password" => @password,
        "cpf" => "11144477735",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "free.pix@example.com"
      })

    jwt = token_for(free)

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/bicos/search", %{
        q: "eletricista",
        unlimited_radius: "true",
        latitude: "-23.561414",
        longitude: "-46.655881"
      })

    assert %{"error" => %{"code" => "subscription_bico_search_forbidden"}} =
             json_response(resp, 403)
  end
end
