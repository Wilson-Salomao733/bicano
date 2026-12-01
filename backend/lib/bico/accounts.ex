defmodule Bico.Accounts do
  @moduledoc false

  import Ecto.Query, warn: false
  alias Bico.Repo
  alias Bico.Accounts.User
  alias Bico.Jobs.BicoJob
  alias Bico.Mailer

  def get_user(id) do
    case Repo.get(User, id) do
      %User{deleted_at: nil} = user -> user
      _ -> nil
    end
  end

  def get_user_by_email(email) when is_binary(email) do
    normalized = String.downcase(String.trim(email))
    Repo.one(from u in User, where: u.email == ^normalized and is_nil(u.deleted_at))
  end

  def register_user(attrs) do
    skip? = skip_email_verification?()
    token = if skip?, do: nil, else: generate_verification_token()

    changeset =
      %User{}
      |> User.registration_changeset(Map.put(attrs, "email_verification_token", token))
      |> Ecto.Changeset.put_change(
        :terms_accepted_at,
        DateTime.utc_now() |> DateTime.truncate(:second)
      )

    changeset =
      if skip? do
        changeset
        |> Ecto.Changeset.put_change(
          :email_verified_at,
          DateTime.utc_now() |> DateTime.truncate(:second)
        )
        |> Ecto.Changeset.put_change(:email_verification_token, nil)
      else
        changeset
      end

    changeset
    |> Repo.insert()
    |> case do
      {:ok, user} ->
        if skip? do
          {:ok, user}
        else
          case deliver_verification_email(user, token) do
            :ok ->
              {:ok, :verification_sent}

            {:error, _} ->
              _ = Repo.delete(user)
              {:error, :verification_email_failed}
          end
        end

      error ->
        error
    end
  end

  def authenticate_user(email, password) when is_binary(email) and is_binary(password) do
    user = get_user_by_email(email)

    cond do
      user == nil ->
        Argon2.no_user_verify()
        {:error, :invalid_credentials}

      user.password_hash in [nil, ""] ->
        Argon2.no_user_verify()
        {:error, :oauth_only_account}

      is_nil(user.email_verified_at) and not skip_email_verification?() ->
        Argon2.no_user_verify()
        {:error, :email_not_verified}

      Argon2.verify_pass(password, user.password_hash) ->
        {:ok, user}

      true ->
        Argon2.no_user_verify()
        {:error, :invalid_credentials}
    end
  end

  def sign_in_with_google(id_token, expected_client_id) do
    with {:ok, claims} <- Bico.Auth.GoogleToken.verify(id_token, expected_client_id) do
      upsert_google_user(claims)
    end
  end

  def update_profile(%User{} = user, attrs) do
    max_kw = Bico.Subscriptions.plan_for_user(user).max_search_keywords || 0

    user
    |> User.profile_changeset(coerce_profile_attrs(attrs), max_search_keywords: max_kw)
    |> Repo.update()
  end

  defp coerce_profile_attrs(%{} = attrs) do
    attrs = stringify_keys(attrs)

    case Map.fetch(attrs, "search_keywords") do
      {:ok, value} -> Map.put(attrs, "search_keywords", coerce_keywords(value))
      :error -> attrs
    end
  end

  defp stringify_keys(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} when is_binary(k) -> {k, v}
    end)
  end

  defp coerce_keywords(nil), do: nil
  defp coerce_keywords(list) when is_list(list), do: list

  defp coerce_keywords(text) when is_binary(text) do
    text
    |> String.split([",", ";", "\n"], trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp coerce_keywords(_), do: []

  def verify_email(token) when is_binary(token) do
    trimmed = String.trim(token)

    case Repo.get_by(User, email_verification_token: trimmed) do
      nil ->
        {:error, :invalid_verification_token}

      user ->
        user
        |> Ecto.Changeset.change(
          email_verified_at: DateTime.utc_now() |> DateTime.truncate(:second),
          email_verification_token: nil
        )
        |> Repo.update()
    end
  end

  @password_reset_ttl_seconds 60 * 60

  @doc """
  Inicia o fluxo de "esqueci minha senha".

  Para evitar enumeracao de e-mails, sempre retorna `:ok`, independentemente de
  existir conta com esse e-mail. So envia o e-mail de redefinicao quando a conta
  existe e tem senha (contas apenas-Google nao tem senha para redefinir).
  """
  def request_password_reset(email) when is_binary(email) do
    case get_user_by_email(email) do
      %User{password_hash: hash} = user when is_binary(hash) and hash != "" ->
        token = generate_verification_token()

        case user
             |> User.password_reset_request_changeset(token)
             |> Repo.update() do
          {:ok, updated} ->
            _ = deliver_password_reset_email(updated, token)
            :ok

          {:error, _} ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @doc """
  Conclui a redefinicao de senha a partir do token enviado por e-mail.
  """
  def reset_password(token, new_password)
      when is_binary(token) and is_binary(new_password) do
    trimmed = String.trim(token)

    with %User{} = user <- Repo.get_by(User, password_reset_token: trimmed),
         true <- password_reset_token_valid?(user) do
      user
      |> User.password_reset_changeset(%{"password" => new_password})
      |> Repo.update()
    else
      _ -> {:error, :invalid_or_expired_token}
    end
  end

  defp password_reset_token_valid?(%User{password_reset_sent_at: nil}), do: false

  defp password_reset_token_valid?(%User{password_reset_sent_at: %DateTime{} = sent_at}) do
    DateTime.diff(DateTime.utc_now(), sent_at) <= @password_reset_ttl_seconds
  end

  defp upsert_google_user(claims) do
    google_sub = Map.get(claims, "sub")
    email = claims["email"] |> String.trim() |> String.downcase()
    name = presence(Map.get(claims, "name")) || email_local(email)

    cond do
      blank?(google_sub) ->
        {:error, :invalid_google_token}

      user = Repo.get_by(User, google_sub: google_sub) ->
        {:ok, user}

      user = get_user_by_email(email) ->
        link_or_conflict_google(user, google_sub)

      true ->
        %User{}
        |> User.google_registration_changeset(%{email: email, name: name, google_sub: google_sub})
        |> Repo.insert()
    end
  end

  defp link_or_conflict_google(%User{} = user, google_sub) do
    cond do
      user.google_sub && user.google_sub != google_sub ->
        {:error, :google_account_conflict}

      true ->
        user
        |> User.google_link_changeset(google_sub)
        |> Repo.update()
    end
  end

  defp blank?(v), do: v in [nil, ""]

  defp presence(nil), do: nil
  defp presence(s) when is_binary(s), do: s |> String.trim() |> wrap_empty()

  defp wrap_empty(""), do: nil
  defp wrap_empty(other), do: other

  defp email_local(email) do
    case String.split(email, "@", parts: 2) do
      [local, _] -> local
      _ -> "usuario"
    end
  end

  defp generate_verification_token do
    :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
  end

  defp deliver_verification_email(%User{} = user, token) do
    url = verification_url(token)
    from_name = System.get_env("MAIL_FROM_NAME", "Bicano")
    from_address = System.get_env("MAIL_FROM_ADDRESS", from_email())

    Swoosh.Email.new()
    |> Swoosh.Email.to({user.name || "Usuário", user.email})
    |> Swoosh.Email.from({from_name, from_address})
    |> Swoosh.Email.subject("Confirme sua conta no Bicano")
    |> Swoosh.Email.html_body("""
    <p>Olá #{user.name || "usuário"},</p>
    <p>Para ativar sua conta no Bicano, clique no link abaixo:</p>
    <p><a href="#{url}">Confirmar minha conta</a></p>
    <p>Se não encontrar este e-mail na caixa de entrada, dê uma olhada na pasta de <strong>spam</strong> ou lixo eletrônico.</p>
    <p>Se você não criou esta conta, ignore este e-mail.</p>
    """)
    |> Swoosh.Email.text_body("""
    Ola #{user.name || "usuario"},

    Para ativar sua conta no Bicano, abra este link:
    #{url}

    Se nao encontrar este e-mail na caixa de entrada, verifique tambem a pasta de spam ou lixo eletronico.

    Se voce nao criou esta conta, ignore este e-mail.
    """)
    |> Mailer.deliver()
    |> case do
      {:ok, _} ->
        :ok

      {:error, reason} = err ->
        require Logger
        Logger.warning("verification email SMTP/deliver error: #{inspect(reason)}")
        err
    end
  rescue
    exception ->
      require Logger
      Logger.warning("verification email raised: #{inspect(exception)}")
      {:error, {:exception, exception}}
  end

  defp verification_url(token) do
    frontend = System.get_env("FRONTEND_URL", "http://localhost:5173")
    "#{String.trim_trailing(frontend, "/")}/verificar-email?token=#{token}"
  end

  defp deliver_password_reset_email(%User{} = user, token) do
    url = password_reset_url(token)
    from_name = System.get_env("MAIL_FROM_NAME", "Bicano")
    from_address = System.get_env("MAIL_FROM_ADDRESS", from_email())

    Swoosh.Email.new()
    |> Swoosh.Email.to({user.name || "Usuário", user.email})
    |> Swoosh.Email.from({from_name, from_address})
    |> Swoosh.Email.subject("Redefinição de senha no Bicano")
    |> Swoosh.Email.html_body("""
    <p>Olá #{user.name || "usuário"},</p>
    <p>Recebemos um pedido para redefinir a senha da sua conta no Bicano.</p>
    <p><a href="#{url}">Redefinir minha senha</a></p>
    <p>Este link expira em 1 hora. Se você não pediu isso, ignore este e-mail — sua senha continua a mesma.</p>
    <p>Se não encontrar este e-mail na caixa de entrada, dê uma olhada na pasta de <strong>spam</strong> ou lixo eletrônico.</p>
    """)
    |> Swoosh.Email.text_body("""
    Ola #{user.name || "usuario"},

    Recebemos um pedido para redefinir a senha da sua conta no Bicano.
    Abra este link para criar uma nova senha:
    #{url}

    Este link expira em 1 hora. Se voce nao pediu isso, ignore este e-mail.

    Se nao encontrar este e-mail na caixa de entrada, verifique tambem a pasta de spam ou lixo eletronico.
    """)
    |> Mailer.deliver()
    |> case do
      {:ok, _} ->
        :ok

      {:error, reason} = err ->
        require Logger
        Logger.warning("password reset email SMTP/deliver error: #{inspect(reason)}")
        err
    end
  rescue
    exception ->
      require Logger
      Logger.warning("password reset email raised: #{inspect(exception)}")
      {:error, {:exception, exception}}
  end

  defp password_reset_url(token) do
    frontend = System.get_env("FRONTEND_URL", "http://localhost:5173")
    "#{String.trim_trailing(frontend, "/")}/redefinir-senha?token=#{token}"
  end

  defp from_email do
    System.get_env("MAIL_FROM", "no-reply@bico.local")
    |> case do
      nil -> "no-reply@bico.local"
      "" -> "no-reply@bico.local"
      value -> value
    end
  end

  defp skip_email_verification? do
    Application.get_env(:bico, :skip_email_verification, false) == true
  end

  @doc """
  Exclusão de conta exigida pela App Store (Guideline 5.1.1(v)).

  Como há registros financeiros/contratos com restrição de FK (service_agreements),
  não é seguro apagar o usuário fisicamente. Fazemos anonimização + soft delete:
  marca `deleted_at`, remove PII (e-mail, nome, avatar, bio, CPF, PIX, Google) e
  cancela os bicos abertos para que sumam do mapa. Após isso o token deixa de
  resolver (get_user ignora usuários com `deleted_at`).
  """
  def delete_account(%User{} = user) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    anonymized_email = "deleted+#{user.id}@deleted.local"

    Repo.transaction(fn ->
      from(b in BicoJob, where: b.user_id == ^user.id and b.status == "open")
      |> Repo.update_all(set: [status: "cancelled", updated_at: now])

      user
      |> Ecto.Changeset.change(
        deleted_at: now,
        email: anonymized_email,
        name: "Conta excluída",
        avatar_url: nil,
        bio: nil,
        search_keywords: [],
        home_address_text: nil,
        home_latitude: nil,
        home_longitude: nil,
        cpf: nil,
        google_sub: nil,
        pix_receive_key: nil,
        psp_recipient_ref: nil,
        kyc_notes: nil,
        password_hash: nil,
        email_verification_token: nil,
        password_reset_token: nil,
        password_reset_sent_at: nil
      )
      |> Repo.update()
      |> case do
        {:ok, updated} -> updated
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  @doc """
  Concede/remove o acesso de administrador (backoffice de moderação) por e-mail.

  Não há tela para isso de propósito: o privilégio é concedido manualmente pela
  equipe (via console/remote do Fly) só para quem trabalha na empresa.

  Ex.: `Bico.Accounts.set_admin_by_email("equipe@bico.net.br", true)`
  """
  def set_admin_by_email(email, is_admin \\ true) when is_binary(email) do
    normalized = String.downcase(String.trim(email))

    case Repo.one(from u in User, where: u.email == ^normalized and is_nil(u.deleted_at)) do
      nil ->
        {:error, :not_found}

      %User{} = user ->
        user
        |> Ecto.Changeset.change(is_admin: is_admin)
        |> Repo.update()
    end
  end

  @doc """
  Lista os usuários com acesso de administrador (para o backoffice).
  """
  def list_admins do
    Repo.all(
      from u in User,
        where: u.is_admin == true and is_nil(u.deleted_at),
        order_by: [asc: u.email]
    )
  end

  @doc """
  Remove o acesso de administrador de um usuário pelo id.
  """
  def revoke_admin(id) when is_binary(id) do
    case get_user(id) do
      nil ->
        {:error, :not_found}

      %User{} = user ->
        user
        |> Ecto.Changeset.change(is_admin: false)
        |> Repo.update()
    end
  end

  @people_search_radius_km 50.0

  @doc false
  def user_browse_json(%User{} = u, opts \\ []) do
    summary = Bico.Reviews.public_summary_for_user(u.id)
    plan = Bico.Subscriptions.plan_for_user(u)

    base = %{
      id: u.id,
      name: u.name,
      avatar_url: u.avatar_url,
      bio: u.bio,
      search_keywords: u.search_keywords || [],
      rating_average: summary.average,
      rating_count: summary.count,
      tier: Bico.Subscriptions.effective_tier(u),
      tier_name: plan.name,
      metal_label: plan.metal_label
    }

    case Keyword.get(opts, :distance_km) do
      nil -> base
      d when is_number(d) -> Map.put(base, :distance_km, Float.round(d * 1.0, 1))
    end
  end

  @doc """
  Busca profissionais por palavra-chave (profissão), no raio de 50 km
  a partir da localização do buscador. Ordena por plano (ouro → prata → bronze →
  demais) e depois pela proximidade do endereço casa do profissional.
  """
  def search_professionals(viewer_id, query, opts \\ [])
      when is_binary(viewer_id) and is_binary(query) do
    alias Bico.Moderation

    per_page = max(opts[:per_page] || 10, 1)
    page = max(opts[:page] || 1, 1)
    max_pages = max(opts[:max_pages] || 3, 1)
    max_results = per_page * max_pages
    query = String.trim(query)
    lat = opts[:lat]
    lng = opts[:lng]
    radius_km = opts[:radius_km] || @people_search_radius_km

    cond do
      query == "" ->
        empty_people_page(page, per_page)

      not (is_number(lat) and is_number(lng)) ->
        {:error, :location_required}

      true ->
        ilike_term = ilike_pattern(query)
        blocked = Moderation.related_block_user_ids(viewer_id)
        {min_lat, max_lat, min_lng, max_lng} = bbox(lat, lng, radius_km)

        base_query =
          from(u in User,
            where: is_nil(u.deleted_at),
            where: u.id != ^viewer_id,
            where: not is_nil(u.home_latitude) and not is_nil(u.home_longitude),
            where:
              u.home_latitude >= ^min_lat and u.home_latitude <= ^max_lat and
                u.home_longitude >= ^min_lng and u.home_longitude <= ^max_lng,
            where:
              fragment(
                "EXISTS (SELECT 1 FROM unnest(?) AS kw WHERE kw ILIKE ?)",
                u.search_keywords,
                ^ilike_term
              )
          )

        base_query =
          if blocked == [] do
            base_query
          else
            from(u in base_query, where: u.id not in ^blocked)
          end

        ranked =
          base_query
          |> Repo.all()
          |> Enum.map(fn u ->
            d = haversine_km(lat, lng, u.home_latitude, u.home_longitude)
            {u, d}
          end)
          |> Enum.filter(fn {_u, d} -> d <= radius_km end)
          |> Enum.sort_by(fn {u, d} -> {people_tier_rank(u), d, u.name || ""} end)

        total_raw = length(ranked)
        total = min(total_raw, max_results)
        total_pages = if total == 0, do: 0, else: min(ceil_div(total, per_page), max_pages)
        page = min(page, max(total_pages, 1))
        offset = (page - 1) * per_page

        users =
          ranked
          |> Enum.take(max_results)
          |> Enum.slice(offset, per_page)
          |> Enum.map(fn {u, d} -> user_browse_json(u, distance_km: d) end)

        %{
          users: users,
          pagination: %{
            page: page,
            per_page: per_page,
            total: total,
            total_pages: total_pages,
            has_next: page < total_pages,
            has_prev: page > 1 and total_pages > 0
          }
        }
    end
  end

  defp people_tier_rank(%User{} = user) do
    case Bico.Subscriptions.effective_tier(user) do
      "bicao" -> 0
      "bicudo" -> 1
      "biquinho" -> 2
      _ -> 3
    end
  end

  defp bbox(lat, lng, radius_km) do
    dlat_deg = radius_km / 111.0

    denom =
      111.0 * max(0.01, min(1.0, abs(:math.cos(lat * :math.pi() / 180))))

    dlng_deg = radius_km / denom
    {lat - dlat_deg, lat + dlat_deg, lng - dlng_deg, lng + dlng_deg}
  end

  defp haversine_km(lat1, lon1, lat2, lon2) do
    rlat1 = lat1 * :math.pi() / 180
    rlat2 = lat2 * :math.pi() / 180
    dlat = (lat2 - lat1) * :math.pi() / 180
    dlon = (lon2 - lon1) * :math.pi() / 180

    a =
      :math.sin(dlat / 2) * :math.sin(dlat / 2) +
        :math.cos(rlat1) * :math.cos(rlat2) *
          :math.sin(dlon / 2) * :math.sin(dlon / 2)

    c = 2 * :math.atan2(:math.sqrt(a), :math.sqrt(1 - a))
    6371.0 * c
  end

  defp ilike_pattern(q) do
    escaped =
      q
      |> String.replace("\\", "\\\\")
      |> String.replace("%", "\\%")
      |> String.replace("_", "\\_")

    "%#{escaped}%"
  end

  defp empty_people_page(page, per_page) do
    %{
      users: [],
      pagination: %{
        page: page,
        per_page: per_page,
        total: 0,
        total_pages: 0,
        has_next: false,
        has_prev: false
      }
    }
  end

  defp ceil_div(total, per_page), do: div(total + per_page - 1, per_page)

  @doc false
  def user_public_json(%User{} = u) do
    %{
      id: u.id,
      email: u.email,
      name: u.name,
      avatar_url: u.avatar_url,
      bio: u.bio,
      search_keywords: u.search_keywords || [],
      home_address_text: u.home_address_text,
      home_latitude: u.home_latitude,
      home_longitude: u.home_longitude,
      cpf_masked: user_cpf_masked(u),
      date_of_birth: user_dob_iso(u.date_of_birth),
      identity_verification_level: u.identity_verification_level,
      identity_gate_complete: user_identity_gate_complete?(u),
      pix_receive_key: u.pix_receive_key,
      is_admin: u.is_admin == true,
      subscription: Bico.Subscriptions.status_json(u)
    }
  end

  defp user_cpf_masked(%{cpf: cpf}) when is_binary(cpf) and byte_size(cpf) == 11 do
    Bico.CPF.masked_display_digits(cpf)
  end

  defp user_cpf_masked(_), do: nil

  defp user_dob_iso(nil), do: nil
  defp user_dob_iso(%Date{} = d), do: Date.to_iso8601(d)

  defp user_identity_gate_complete?(%{cpf: cpf, date_of_birth: %Date{} = dob}) do
    digits = cpf |> to_string() |> String.replace(~r/\D/, "")

    byte_size(digits) == 11 && Bico.CPF.valid_digits?(digits) &&
      Date.compare(Date.utc_today(), dob) != :lt
  end

  defp user_identity_gate_complete?(_), do: false
end
