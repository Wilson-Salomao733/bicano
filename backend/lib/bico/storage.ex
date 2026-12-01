defmodule Bico.Storage do
  @moduledoc """
  Uploads via URL pré-assinada para object storage S3-compatível (ex.: Tigris, R2, S3).

  O fluxo evita que a imagem passe pelo backend/banco: o cliente pede uma URL
  pré-assinada (`presign_avatar_upload/2`), envia o arquivo direto pro bucket com
  um `PUT`, e guarda apenas a `public_url` no perfil.

  Config (definida em `config/runtime.exs` lendo os secrets que
  `fly storage create --public` injeta no app):

      config :bico, Bico.Storage,
        access_key_id: System.get_env("AWS_ACCESS_KEY_ID"),
        secret_access_key: System.get_env("AWS_SECRET_ACCESS_KEY"),
        bucket: System.get_env("BUCKET_NAME"),
        region: "auto",
        endpoint: "https://fly.storage.tigris.dev",
        public_base_url: "https://<bucket>.t3.tigrisfiles.io"

  A assinatura é SigV4 (query-string, `UNSIGNED-PAYLOAD`, assinando apenas o
  header `host`), feita localmente — sem chamadas de rede nem dependências extra.
  """

  @default_expires 600

  @allowed_image_types %{
    "image/jpeg" => "jpg",
    "image/jpg" => "jpg",
    "image/png" => "png",
    "image/webp" => "webp",
    "image/heic" => "heic",
    "image/heif" => "heif"
  }

  @type presigned :: %{
          upload_url: String.t(),
          public_url: String.t(),
          key: String.t(),
          method: String.t(),
          headers: map(),
          expires_in: pos_integer()
        }

  @doc "True quando as credenciais do bucket estão presentes."
  @spec configured?() :: boolean()
  def configured? do
    cfg = config()

    present?(cfg[:access_key_id]) and present?(cfg[:secret_access_key]) and
      present?(cfg[:bucket])
  end

  @doc """
  Gera uma URL pré-assinada para subir a foto de perfil de `user_id`.

  Retorna `{:ok, presigned}` ou `{:error, :storage_not_configured | :unsupported_content_type}`.
  """
  @spec presign_avatar_upload(String.t(), String.t(), keyword()) ::
          {:ok, presigned()} | {:error, atom()}
  def presign_avatar_upload(user_id, content_type, opts \\ []) do
    with :ok <- ensure_configured(),
         {:ok, ext} <- image_ext(content_type) do
      key = avatar_key(user_id, ext)
      expires = Keyword.get(opts, :expires_in, @default_expires)

      {:ok,
       %{
         upload_url: presign_put(key, expires),
         public_url: public_url(key),
         key: key,
         method: "PUT",
         headers: %{},
         expires_in: expires
       }}
    end
  end

  # --- internals ---

  defp ensure_configured do
    if configured?(), do: :ok, else: {:error, :storage_not_configured}
  end

  defp image_ext(content_type) do
    ct = content_type |> to_string() |> String.downcase() |> String.trim()

    case Map.fetch(@allowed_image_types, ct) do
      {:ok, ext} -> {:ok, ext}
      :error -> {:error, :unsupported_content_type}
    end
  end

  defp avatar_key(user_id, ext) do
    rand = :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
    "avatars/#{user_id}/#{System.system_time(:second)}-#{rand}.#{ext}"
  end

  defp public_url(key) do
    base = config()[:public_base_url] || default_public_base()
    "#{String.trim_trailing(base, "/")}/#{key}"
  end

  defp default_public_base do
    "https://#{config()[:bucket]}.t3.tigrisfiles.io"
  end

  # SigV4 presign (query-string) para PUT, path-style, payload não assinado.
  defp presign_put(key, expires) do
    cfg = config()
    endpoint = String.trim_trailing(cfg[:endpoint] || "https://fly.storage.tigris.dev", "/")
    uri = URI.parse(endpoint)
    region = cfg[:region] || "auto"
    service = "s3"
    access_key = cfg[:access_key_id]
    secret = cfg[:secret_access_key]
    bucket = cfg[:bucket]

    now = DateTime.utc_now()
    amz_date = Calendar.strftime(now, "%Y%m%dT%H%M%SZ")
    date = Calendar.strftime(now, "%Y%m%d")
    scope = "#{date}/#{region}/#{service}/aws4_request"

    host_header = host_with_port(uri.host, uri.scheme, uri.port)
    canonical_uri = "/" <> encode_segment(bucket) <> "/" <> encode_key(key)

    canonical_query =
      [
        {"X-Amz-Algorithm", "AWS4-HMAC-SHA256"},
        {"X-Amz-Credential", "#{access_key}/#{scope}"},
        {"X-Amz-Date", amz_date},
        {"X-Amz-Expires", Integer.to_string(expires)},
        {"X-Amz-SignedHeaders", "host"}
      ]
      |> Enum.map(fn {k, v} -> {aws_uri_encode(k, true), aws_uri_encode(v, true)} end)
      |> Enum.sort()
      |> Enum.map_join("&", fn {k, v} -> "#{k}=#{v}" end)

    canonical_request =
      Enum.join(
        [
          "PUT",
          canonical_uri,
          canonical_query,
          "host:#{host_header}\n",
          "host",
          "UNSIGNED-PAYLOAD"
        ],
        "\n"
      )

    string_to_sign =
      Enum.join(
        [
          "AWS4-HMAC-SHA256",
          amz_date,
          scope,
          hex(:crypto.hash(:sha256, canonical_request))
        ],
        "\n"
      )

    signature =
      secret
      |> signing_key(date, region, service)
      |> hmac(string_to_sign)
      |> hex()

    "#{endpoint}#{canonical_uri}?#{canonical_query}&X-Amz-Signature=#{signature}"
  end

  defp host_with_port(host, scheme, port) do
    default_port = if scheme == "https", do: 443, else: 80
    if is_nil(port) or port == default_port, do: host, else: "#{host}:#{port}"
  end

  defp signing_key(secret, date, region, service) do
    ("AWS4" <> secret)
    |> hmac(date)
    |> hmac(region)
    |> hmac(service)
    |> hmac("aws4_request")
  end

  defp hmac(key, data), do: :crypto.mac(:hmac, :sha256, key, data)

  defp hex(bin), do: Base.encode16(bin, case: :lower)

  # Codifica a key mantendo as "/" entre os segmentos.
  defp encode_key(key) do
    key
    |> String.split("/")
    |> Enum.map_join("/", &encode_segment/1)
  end

  defp encode_segment(seg), do: aws_uri_encode(seg, false)

  # URI encoding no padrão AWS (RFC 3986). `encode_slash?` true também escapa "/".
  defp aws_uri_encode(string, encode_slash?) do
    string
    |> to_string()
    |> :binary.bin_to_list()
    |> Enum.map_join("", &encode_char(&1, encode_slash?))
  end

  defp encode_char(c, encode_slash?) do
    cond do
      (c >= ?A and c <= ?Z) or (c >= ?a and c <= ?z) or (c >= ?0 and c <= ?9) or
          c in [?-, ?_, ?., ?~] ->
        <<c>>

      c == ?/ and not encode_slash? ->
        "/"

      true ->
        "%" <> Base.encode16(<<c>>, case: :upper)
    end
  end

  defp config, do: Application.get_env(:bico, __MODULE__, [])

  defp present?(v), do: is_binary(v) and String.trim(v) != ""
end
