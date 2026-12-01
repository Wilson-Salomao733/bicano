defmodule BicoWeb.AuthController do
  use BicoWeb, :controller

  alias Bico.Accounts
  alias Bico.Guardian
  alias Bico.Repo

  action_fallback BicoWeb.FallbackController

  def register(conn, params) do
    case Accounts.register_user(params) do
      {:ok, :verification_sent} ->
        conn
        |> put_status(:created)
        |> json(%{data: %{message: "verification_email_sent"}})

      {:ok, user} ->
        case Guardian.encode_and_sign(user) do
          {:ok, token, _claims} ->
            conn
            |> put_status(:created)
            |> json(%{data: %{token: token, user: Accounts.user_public_json(user)}})

          {:error, reason} ->
            _ = Repo.delete(user)
            {:error, {:guardian_sign_failed, reason}}
        end

      {:error, :verification_email_failed} ->
        {:error, :verification_email_failed}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, changeset}
    end
  end

  def login(conn, %{"email" => email, "password" => password}) do
    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        {:ok, token, _claims} = Guardian.encode_and_sign(user)
        json(conn, %{data: %{token: token, user: Accounts.user_public_json(user)}})

      {:error, :invalid_credentials} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: %{message: "invalid_credentials"}})

      {:error, :oauth_only_account} ->
        conn
        |> put_status(:forbidden)
        |> json(%{error: %{message: "oauth_only_account"}})

      {:error, :email_not_verified} ->
        conn
        |> put_status(:forbidden)
        |> json(%{error: %{message: "email_not_verified"}})
    end
  end

  def login(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "email_and_password_required"}})
  end

  def google(conn, %{"id_token" => token}) when is_binary(token) do
    case google_oauth_client_id() do
      id when id in [nil, ""] ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{error: %{message: "google_oauth_not_configured"}})

      client_id ->
        case Accounts.sign_in_with_google(token, client_id) do
          {:ok, user} ->
            {:ok, jwt, _claims} = Guardian.encode_and_sign(user)

            json(conn, %{data: %{token: jwt, user: Accounts.user_public_json(user)}})

          {:error, %Ecto.Changeset{} = cs} ->
            {:error, cs}

          {:error, :google_account_conflict} ->
            conn
            |> put_status(:conflict)
            |> json(%{error: %{message: "google_account_conflict"}})

          {:error, _reason} ->
            conn
            |> put_status(:unauthorized)
            |> json(%{error: %{message: "invalid_google_token"}})
        end
    end
  end

  def google(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "id_token_required"}})
  end

  def verify_email(conn, %{"token" => token}) do
    case Accounts.verify_email(token) do
      {:ok, user} ->
        json(conn, %{data: %{message: "email_verified", user: Accounts.user_public_json(user)}})

      {:error, :invalid_verification_token} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "invalid_verification_token"}})

      {:error, _} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{message: "verification_failed"}})
    end
  end

  def verify_email(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "verification_token_required"}})
  end

  def forgot_password(conn, %{"email" => email}) when is_binary(email) do
    _ = Accounts.request_password_reset(email)

    # Resposta neutra de proposito: nao revela se o e-mail existe.
    json(conn, %{data: %{message: "password_reset_requested"}})
  end

  def forgot_password(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "email_required"}})
  end

  def reset_password(conn, %{"token" => token, "password" => password})
      when is_binary(token) and is_binary(password) do
    case Accounts.reset_password(token, password) do
      {:ok, _user} ->
        json(conn, %{data: %{message: "password_reset"}})

      {:error, :invalid_or_expired_token} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: %{message: "invalid_or_expired_token"}})

      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, changeset}
    end
  end

  def reset_password(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: %{message: "token_and_password_required"}})
  end

  defp google_oauth_client_id do
    (Application.get_env(:bico, :google_client_id) || System.get_env("GOOGLE_CLIENT_ID") || "")
    |> to_string()
    |> String.trim()
  end
end
