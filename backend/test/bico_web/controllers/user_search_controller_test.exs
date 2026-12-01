defmodule BicoWeb.UserSearchControllerTest do
  use BicoWeb.ConnCase, async: false

  alias Bico.{Accounts, Subscriptions}

  @password "password12345678"
  @origin_lat -23.5505
  @origin_lng -46.6333

  defp token_for(user) do
    {:ok, jwt, _} = Bico.Guardian.encode_and_sign(user)
    jwt
  end

  test "GET /api/users/search exige GPS", %{conn: conn} do
    {:ok, _target} =
      Accounts.register_user(%{
        "name" => "Maria Jardineira",
        "email" => "maria-pro@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1990-04-12",
        "pix_receive_key" => "maria.pix@example.com"
      })

    {:ok, _viewer} =
      Accounts.register_user(%{
        "name" => "Contratante Ouro",
        "email" => "ouro-search@example.com",
        "password" => @password,
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "ouro.pix@example.com"
      })

    {:ok, viewer} = Subscriptions.grant_by_email("ouro-search@example.com", "bicao", 30)
    jwt = token_for(viewer)

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/users/search", %{q: "jardineiro", page: "1"})

    assert %{"error" => %{"message" => "location_required"}} = json_response(resp, 400)
  end

  test "GET /api/users/search busca por palavra-chave com GPS", %{conn: conn} do
    {:ok, target} =
      Accounts.register_user(%{
        "name" => "Maria Jardineira",
        "email" => "maria-pro-gps@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1990-04-12",
        "pix_receive_key" => "maria.gps@example.com"
      })

    {:ok, _} =
      Accounts.update_profile(target, %{
        "search_keywords" => ["jardineiro"],
        "home_latitude" => @origin_lat,
        "home_longitude" => @origin_lng,
        "home_address_text" => "Casa Maria"
      })

    {:ok, _viewer} =
      Accounts.register_user(%{
        "name" => "Contratante Ouro GPS",
        "email" => "ouro-search-gps@example.com",
        "password" => @password,
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "ouro.gps@example.com"
      })

    {:ok, viewer} = Subscriptions.grant_by_email("ouro-search-gps@example.com", "bicao", 30)
    jwt = token_for(viewer)

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/users/search", %{
        q: "jardineiro",
        page: "1",
        lat: to_string(@origin_lat),
        lng: to_string(@origin_lng)
      })

    assert %{"data" => %{"users" => users, "pagination" => pagination}} = json_response(resp, 200)
    assert Enum.any?(users, &String.contains?(&1["name"] || "", "Maria"))
    assert pagination["per_page"] == 5
    assert is_number(hd(users)["distance_km"])
  end

  test "GET /api/users/search bloqueia plano sem Bicão", %{conn: conn} do
    {:ok, _user} =
      Accounts.register_user(%{
        "name" => "Prata",
        "email" => "prata-search@example.com",
        "password" => @password,
        "cpf" => "11144477735",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "prata.pix@example.com"
      })

    {:ok, user} = Subscriptions.grant_by_email("prata-search@example.com", "bicudo", 30)
    jwt = token_for(user)

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/users/search", %{
        q: "jardineiro",
        lat: to_string(@origin_lat),
        lng: to_string(@origin_lng)
      })

    assert %{"error" => %{"code" => "subscription_people_search_forbidden"}} =
             json_response(resp, 403)
  end
end
