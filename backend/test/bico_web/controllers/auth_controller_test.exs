defmodule BicoWeb.AuthControllerTest do
  use BicoWeb.ConnCase, async: true

  alias Bico.Accounts
  alias Bico.Accounts.User
  alias Bico.Repo

  @password "password12345"

  test "POST register and login", %{conn: conn} do
    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/register", %{
        "name" => "Tester",
        "email" => "t@example.com",
        "password" => @password,
        "cpf" => "52998224725",
        "date_of_birth" => "1990-03-15",
        "pix_receive_key" => "tester.pix+t@example.com"
      })

    assert %{"data" => %{"token" => token, "user" => %{"email" => "t@example.com"}}} =
             json_response(conn, 201)

    assert is_binary(token)

    conn =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/login", %{
        "email" => "t@example.com",
        "password" => @password
      })

    assert %{"data" => %{"token" => tok2}} = json_response(conn, 200)
    assert is_binary(tok2)
  end

  test "GET /api/me with Bearer", %{conn: conn} do
    {:ok, u} =
      Accounts.register_user(%{
        "name" => "Me User",
        "email" => "me@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1991-07-22",
        "pix_receive_key" => "me.pix+me@example.com"
      })

    {:ok, jwt, _} = Bico.Guardian.encode_and_sign(u)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/me")

    assert %{"data" => %{"user" => %{"email" => "me@example.com"}}} = json_response(conn, 200)
  end

  test "forgot-password sempre responde neutro e permite redefinir a senha", %{conn: conn} do
    {:ok, _u} =
      Accounts.register_user(%{
        "name" => "Reset User",
        "email" => "reset@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1991-07-22",
        "pix_receive_key" => "reset.pix+reset@example.com"
      })

    # E-mail inexistente: resposta neutra (nao revela enumeracao).
    conn1 =
      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/forgot-password", %{"email" => "naoexiste@example.com"})

    assert %{"data" => %{"message" => "password_reset_requested"}} = json_response(conn1, 200)

    # E-mail existente: gera token e responde igual.
    conn2 =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/forgot-password", %{"email" => "reset@example.com"})

    assert %{"data" => %{"message" => "password_reset_requested"}} = json_response(conn2, 200)

    user = Repo.get_by(User, email: "reset@example.com")
    assert is_binary(user.password_reset_token)

    new_password = "novaSenha98765"

    conn3 =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/reset-password", %{
        "token" => user.password_reset_token,
        "password" => new_password
      })

    assert %{"data" => %{"message" => "password_reset"}} = json_response(conn3, 200)

    # Token é consumido após o uso.
    refreshed = Repo.get_by(User, email: "reset@example.com")
    assert is_nil(refreshed.password_reset_token)

    # Login com a nova senha funciona.
    conn4 =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/login", %{"email" => "reset@example.com", "password" => new_password})

    assert %{"data" => %{"token" => tok}} = json_response(conn4, 200)
    assert is_binary(tok)
  end

  test "reset-password com token inválido retorna 422", %{conn: conn} do
    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/auth/reset-password", %{
        "token" => "token-que-nao-existe",
        "password" => "qualquerSenha123"
      })

    assert %{"error" => %{"message" => "invalid_or_expired_token"}} = json_response(conn, 422)
  end
end
