defmodule BicoWeb.UploadController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Storage

  action_fallback BicoWeb.FallbackController

  @doc """
  Retorna uma URL pré-assinada para o cliente subir a foto de perfil direto no
  bucket. Body: `{"content_type": "image/jpeg"}`.
  """
  def avatar(conn, params) do
    case current_resource(conn) do
      nil ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: %{message: "unauthenticated"}})

      user ->
        content_type = params["content_type"] || params["contentType"] || "image/jpeg"

        case Storage.presign_avatar_upload(user.id, content_type) do
          {:ok, presigned} ->
            json(conn, %{data: presigned})

          {:error, :storage_not_configured} ->
            conn
            |> put_status(:service_unavailable)
            |> json(%{error: %{message: "storage_not_configured"}})

          {:error, :unsupported_content_type} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{error: %{message: "unsupported_content_type"}})
        end
    end
  end
end
