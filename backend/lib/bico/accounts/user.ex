defmodule Bico.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field :email, :string
    field :name, :string
    field :avatar_url, :string
    field :bio, :string
    field :search_keywords, {:array, :string}, default: []
    field :home_address_text, :string
    field :home_latitude, :float
    field :home_longitude, :float
    field :email_verified_at, :utc_datetime
    field :email_verification_token, :string
    field :password_reset_token, :string
    field :password_reset_sent_at, :utc_datetime
    field :password, :string, virtual: true, redact: true
    field :password_hash, :string, redact: true
    field :google_sub, :string

    field :cpf, :string
    field :date_of_birth, :date
    field :identity_verification_level, :string, default: "tier_1_syntax"
    field :kyc_notes, :string
    field :psp_recipient_ref, :string
    field :pix_receive_key, :string

    field :terms_accepted_at, :utc_datetime
    field :deleted_at, :utc_datetime

    field :is_admin, :boolean, default: false
    field :subscription_tier, :string, default: "free"
    field :subscription_active_until, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def registration_changeset(user, attrs) do
    user
    |> cast(attrs, [
      :email,
      :name,
      :password,
      :avatar_url,
      :bio,
      :cpf,
      :date_of_birth,
      :email_verification_token,
      :pix_receive_key
    ])
    |> update_change(:avatar_url, fn
      "" -> nil
      v when is_binary(v) -> if String.trim(v) == "", do: nil, else: v
      v -> v
    end)
    |> update_change(:email, fn e -> e |> String.trim() |> String.downcase() end)
    |> update_change(:name, &String.trim/1)
    |> normalize_cpf_change()
    |> validate_required([:email, :name, :password, :cpf, :date_of_birth])
    |> validate_length(:name, min: 2, max: 120)
    |> validate_format(:email, ~r/@/)
    |> validate_length(:password, min: 8, max: 72)
    |> validate_length(:bio, max: 500)
    |> update_change(:pix_receive_key, &normalize_pix_receive_key_value/1)
    |> validate_length(:pix_receive_key, max: 200)
    |> validate_pix_receive_key(:optional)
    |> validate_format(:avatar_url, ~r/^https?:\/\//,
      message: "must_start_with_http",
      allow_nil: true
    )
    |> validate_cpf()
    |> validate_date_of_birth()
    |> unsafe_validate_unique(:email, Bico.Repo)
    |> unique_constraint(:email)
    |> unique_constraint(:email_verification_token)
    |> unique_constraint(:cpf)
    |> put_password_hash()
  end

  def google_registration_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :name, :google_sub, :avatar_url, :bio])
    |> update_change(:avatar_url, fn
      "" -> nil
      v when is_binary(v) -> if String.trim(v) == "", do: nil, else: v
      v -> v
    end)
    |> validate_required([:email, :name, :google_sub])
    |> update_change(:email, fn e -> e |> String.trim() |> String.downcase() end)
    |> update_change(:name, &String.trim/1)
    |> validate_length(:name, min: 2, max: 120)
    |> validate_format(:email, ~r/@/)
    |> validate_length(:bio, max: 500)
    |> validate_format(:avatar_url, ~r/^https?:\/\//,
      message: "must_start_with_http",
      allow_nil: true
    )
    |> unique_constraint(:email)
    |> unique_constraint(:google_sub)
    |> put_change(:email_verified_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> put_change(:email_verification_token, nil)
    |> put_change(:password_hash, nil)
  end

  @max_keyword_length 40
  # Teto absoluto de segurança; o limite real vem do plano (backoffice).
  @hard_max_search_keywords 50

  def profile_changeset(user, attrs, opts \\ []) do
    max_kw =
      opts
      |> Keyword.get(:max_search_keywords, @hard_max_search_keywords)
      |> max(0)
      |> min(@hard_max_search_keywords)

    user
    |> cast(attrs, [
      :name,
      :avatar_url,
      :bio,
      :search_keywords,
      :home_address_text,
      :home_latitude,
      :home_longitude,
      :cpf,
      :date_of_birth,
      :identity_verification_level,
      :kyc_notes,
      :psp_recipient_ref,
      :pix_receive_key
    ])
    |> update_change(:avatar_url, fn
      "" -> nil
      v when is_binary(v) -> if String.trim(v) == "", do: nil, else: v
      v -> v
    end)
    |> normalize_search_keywords(max_kw)
    |> normalize_home_address()
    |> validate_required([:name])
    |> validate_length(:name, min: 2, max: 120)
    |> validate_length(:bio, max: 500)
    |> validate_length(:home_address_text, max: 300)
    |> validate_number(:home_latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:home_longitude,
      greater_than_or_equal_to: -180,
      less_than_or_equal_to: 180
    )
    |> validate_home_coords_pair()
    |> validate_search_keywords(max_kw)
    |> validate_format(:avatar_url, ~r/^(https?:\/\/|data:image\/)/,
      message: "must_be_image_upload_or_http_url",
      allow_nil: true
    )
    |> normalize_cpf_change()
    |> validate_cpf()
    |> validate_date_of_birth()
    |> validate_length(:identity_verification_level, max: 64)
    |> validate_length(:psp_recipient_ref, max: 128)
    |> validate_length(:kyc_notes, max: 2000)
    |> update_change(:pix_receive_key, &normalize_pix_receive_key_value/1)
    |> validate_length(:pix_receive_key, max: 200)
    |> validate_pix_receive_key(:optional)
    |> unique_constraint(:cpf)
  end

  defp normalize_search_keywords(%Ecto.Changeset{} = cs, max_kw) do
    case Ecto.Changeset.get_change(cs, :search_keywords) do
      nil ->
        cs

      list when is_list(list) ->
        normalized =
          list
          |> Enum.map(fn
            v when is_binary(v) ->
              v
              |> String.trim()
              |> String.downcase()
              |> String.replace(~r/\s+/, " ")

            _ ->
              ""
          end)
          |> Enum.reject(&(&1 == ""))
          |> Enum.uniq()
          |> Enum.take(max_kw)

        Ecto.Changeset.put_change(cs, :search_keywords, normalized)

      _ ->
        Ecto.Changeset.add_error(cs, :search_keywords, "invalid_format")
    end
  end

  defp validate_search_keywords(%Ecto.Changeset{} = cs, max_kw) do
    keywords = Ecto.Changeset.get_field(cs, :search_keywords) || []

    cond do
      length(keywords) > max_kw ->
        Ecto.Changeset.add_error(cs, :search_keywords, "too_many")

      Enum.any?(keywords, &(String.length(&1) > @max_keyword_length)) ->
        Ecto.Changeset.add_error(cs, :search_keywords, "keyword_too_long")

      true ->
        cs
    end
  end

  defp normalize_home_address(%Ecto.Changeset{} = cs) do
    cs =
      case Ecto.Changeset.get_change(cs, :home_address_text) do
        nil ->
          cs

        "" ->
          Ecto.Changeset.put_change(cs, :home_address_text, nil)

        text when is_binary(text) ->
          trimmed = String.trim(text)

          if trimmed == "" do
            Ecto.Changeset.put_change(cs, :home_address_text, nil)
          else
            Ecto.Changeset.put_change(cs, :home_address_text, trimmed)
          end

        _ ->
          cs
      end

    cs
    |> maybe_float_change(:home_latitude)
    |> maybe_float_change(:home_longitude)
  end

  defp maybe_float_change(%Ecto.Changeset{} = cs, field) do
    case Ecto.Changeset.get_change(cs, field) do
      nil ->
        cs

      v when is_float(v) ->
        cs

      v when is_integer(v) ->
        Ecto.Changeset.put_change(cs, field, v * 1.0)

      v when is_binary(v) ->
        case Float.parse(String.trim(v)) do
          {f, _} -> Ecto.Changeset.put_change(cs, field, f)
          :error -> Ecto.Changeset.add_error(cs, field, "invalid_number")
        end

      _ ->
        Ecto.Changeset.add_error(cs, field, "invalid_number")
    end
  end

  defp validate_home_coords_pair(%Ecto.Changeset{} = cs) do
    lat = Ecto.Changeset.get_field(cs, :home_latitude)
    lng = Ecto.Changeset.get_field(cs, :home_longitude)

    cond do
      is_nil(lat) and is_nil(lng) ->
        cs

      is_nil(lat) or is_nil(lng) ->
        Ecto.Changeset.add_error(cs, :home_latitude, "coords_required_together")

      true ->
        cs
    end
  end

  def google_link_changeset(user, google_sub) when is_binary(google_sub) do
    user
    |> change()
    |> put_change(:google_sub, google_sub)
  end

  @doc """
  Define um novo token de redefinicao de senha (e o momento de envio).
  """
  def password_reset_request_changeset(user, token) when is_binary(token) do
    user
    |> change()
    |> put_change(:password_reset_token, token)
    |> put_change(
      :password_reset_sent_at,
      DateTime.utc_now() |> DateTime.truncate(:second)
    )
  end

  @doc """
  Aplica a nova senha e limpa o token de redefinicao.
  """
  def password_reset_changeset(user, attrs) do
    user
    |> cast(attrs, [:password])
    |> validate_required([:password])
    |> validate_length(:password, min: 8, max: 72)
    |> put_password_hash()
    |> put_change(:password_reset_token, nil)
    |> put_change(:password_reset_sent_at, nil)
  end

  defp put_password_hash(%Ecto.Changeset{valid?: true, changes: %{password: pw}} = cs)
       when is_binary(pw) do
    put_change(cs, :password_hash, Argon2.hash_pwd_salt(pw))
  end

  defp put_password_hash(cs), do: cs

  defp normalize_cpf_change(%Ecto.Changeset{} = cs) do
    case Ecto.Changeset.get_change(cs, :cpf) do
      nil ->
        cs

      "" ->
        Ecto.Changeset.delete_change(cs, :cpf)

      raw when is_binary(raw) ->
        digits = raw |> String.replace(~r/\D/, "")

        if digits == "" do
          Ecto.Changeset.delete_change(cs, :cpf)
        else
          Ecto.Changeset.put_change(cs, :cpf, digits)
        end

      _ ->
        cs
    end
  end

  defp validate_cpf(%Ecto.Changeset{} = cs) do
    case Ecto.Changeset.get_field(cs, :cpf) do
      nil ->
        cs

      "" ->
        Ecto.Changeset.delete_change(cs, :cpf)

      digits when byte_size(digits) == 11 ->
        if Bico.CPF.valid_digits?(digits) do
          Ecto.Changeset.put_change(
            cs,
            :identity_verification_level,
            "tier_1_syntax"
          )
        else
          Ecto.Changeset.add_error(cs, :cpf, "invalid_digits")
        end

      _ ->
        Ecto.Changeset.add_error(cs, :cpf, "invalid_format")
    end
  end

  defp normalize_pix_receive_key_value(nil), do: nil

  defp normalize_pix_receive_key_value(v) when is_binary(v) do
    t = v |> String.trim() |> String.replace(~r/\s+/, "")
    if t == "", do: nil, else: t
  end

  defp normalize_pix_receive_key_value(_), do: nil

  defp validate_pix_receive_key(%Ecto.Changeset{} = cs, :optional) do
    v = Ecto.Changeset.get_field(cs, :pix_receive_key)

    cond do
      v in [nil, ""] ->
        cs

      String.length(v) < 5 ->
        Ecto.Changeset.add_error(cs, :pix_receive_key, "too_short")

      true ->
        cs
    end
  end

  defp validate_date_of_birth(%Ecto.Changeset{} = cs) do
    dob = Ecto.Changeset.get_field(cs, :date_of_birth)

    cond do
      dob == nil ->
        cs

      Date.compare(Date.utc_today(), dob) == :lt ->
        Ecto.Changeset.add_error(cs, :date_of_birth, "cannot_be_future")

      true ->
        cs
    end
  end
end
