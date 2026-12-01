defmodule Bico.Jobs do
  @moduledoc """
  CRUD para "bicos" (trabalhos informais / freelas de bairro) com busca por raio geográfico.
  """

  import Ecto.Query, warn: false
  alias Bico.Repo
  alias Bico.ServiceAgreements
  alias Bico.Subscriptions
  alias Bico.Jobs.{BicoJob, WorkerPinReservation}
  alias Bico.Accounts.User

  @doc """
  Lista bicos **abertos** num raio aproximado (Haversine, pós-filtro após bbox).
  """
  def list_nearby(lat, lng, radius_km \\ 10.0, opts \\ []) do
    radius_km = max(0.5, min(radius_km, 150.0))
    limit = opts[:limit] || 80
    lat = normalize_lat(lat)
    lng = normalize_lng(lng)

    nearby_jobs(lat, lng, radius_km, title_query: opts[:title_query])
    |> Enum.take(limit)
    |> Enum.map(fn j ->
      d = haversine_km(lat, lng, j.latitude, j.longitude)

      %{bico: j, distance_km: Float.round(d * 100) / 100}
    end)
  end

  @doc """
  Busca bicos abertos por título (ILIKE) num raio, com paginação.
  """
  def search_by_title_nearby(lat, lng, radius_km, title_query, opts \\ [])
      when is_binary(title_query) do
    radius_km = max(0.5, min(radius_km, 150.0))
    per_page = max(opts[:per_page] || 10, 1)
    page = max(opts[:page] || 1, 1)
    max_pages = max(opts[:max_pages] || 3, 1)
    max_results = per_page * max_pages
    lat = normalize_lat(lat)
    lng = normalize_lng(lng)
    title_query = String.trim(title_query)

    if title_query == "" do
      empty_page(page, per_page)
    else
      all =
        nearby_jobs(lat, lng, radius_km, title_query: title_query)
        |> Enum.take(max_results)

      paginate_title_results(all, page, per_page, max_pages, fn j ->
        d = haversine_km(lat, lng, j.latitude, j.longitude)
        %{bico: j, distance_km: Float.round(d * 100) / 100}
      end)
    end
  end

  @doc """
  Busca bicos abertos por título em todo o catálogo, ordenados por proximidade, com paginação.
  """
  def search_by_title_by_proximity(lat, lng, title_query, opts \\ [])
      when is_binary(title_query) do
    per_page = max(opts[:per_page] || 10, 1)
    page = max(opts[:page] || 1, 1)
    max_pages = max(opts[:max_pages] || 3, 1)
    max_results = per_page * max_pages
    lat = normalize_lat(lat)
    lng = normalize_lng(lng)
    title_query = String.trim(title_query)

    if title_query == "" do
      empty_page(page, per_page)
    else
      ilike_term = ilike_pattern(title_query)

      all =
        from(b in BicoJob,
          where: b.status == "open" and ilike(b.title, ^ilike_term),
          preload: [:user]
        )
        |> Repo.all()
        |> Enum.sort_by(fn j -> haversine_km(lat, lng, j.latitude, j.longitude) end)
        |> Enum.take(max_results)

      paginate_title_results(all, page, per_page, max_pages, fn j ->
        d = haversine_km(lat, lng, j.latitude, j.longitude)
        %{bico: j, distance_km: Float.round(d * 100) / 100}
      end)
    end
  end

  defp paginate_title_results(all, page, per_page, max_pages, map_fn) do
    total = length(all)
    total_pages = if total == 0, do: 0, else: min(ceil_div(total, per_page), max_pages)
    page = min(page, max(total_pages, 1))
    offset = (page - 1) * per_page

    page_items =
      all
      |> Enum.drop(offset)
      |> Enum.take(per_page)
      |> Enum.map(map_fn)

    %{
      results: page_items,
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

  defp nearby_jobs(lat, lng, radius_km, opts) do
    dlat_deg = radius_km / 111.0

    denom =
      111.0 * max(0.01, min(1.0, abs(:math.cos(lat * :math.pi() / 180))))

    dlng_deg = radius_km / denom
    title_query = Keyword.get(opts, :title_query)
    ilike_term = title_query && ilike_pattern(title_query)

    query =
      from(b in BicoJob,
        where:
          b.status == "open" and
            b.latitude >= ^(lat - dlat_deg) and
            b.latitude <= ^(lat + dlat_deg) and
            b.longitude >= ^(lng - dlng_deg) and
            b.longitude <= ^(lng + dlng_deg),
        preload: [:user]
      )

    query =
      if ilike_term do
        from(b in query, where: ilike(b.title, ^ilike_term))
      else
        query
      end

    query
    |> Repo.all()
    |> Enum.filter(fn j -> haversine_km(lat, lng, j.latitude, j.longitude) <= radius_km end)
    |> Enum.sort_by(fn j ->
      d = haversine_km(lat, lng, j.latitude, j.longitude)

      {
        if(featured_active?(j), do: 0, else: 1),
        owner_tier_rank(j.user),
        d
      }
    end)
  end

  defp owner_tier_rank(%User{} = user) do
    case Subscriptions.effective_tier(user) do
      "bicao" -> 0
      "bicudo" -> 1
      "biquinho" -> 2
      _ -> 3
    end
  end

  defp owner_tier_rank(_), do: 4

  def featured_active?(%BicoJob{featured_until: %DateTime{} = until}) do
    DateTime.compare(until, DateTime.utc_now()) == :gt
  end

  def featured_active?(_), do: false

  def accepting_applications?(%BicoJob{applications_closed_at: nil}), do: true
  def accepting_applications?(_), do: false

  def feature_job(%BicoJob{} = job, %User{} = owner) do
    if job.user_id != owner.id do
      {:error, :forbidden}
    else
      with :ok <- Subscriptions.assert_can_feature_bico(owner) do
        until = end_of_month_utc()

        job
        |> Ecto.Changeset.change(%{featured_until: until})
        |> Repo.update()
        |> case do
          {:ok, updated} -> {:ok, Repo.preload(updated, [:user])}
          error -> error
        end
      end
    end
  end

  def reserve_pin(%BicoJob{} = job, %User{} = worker) do
    cond do
      job.user_id == worker.id ->
        {:error, :forbidden}

      not accepting_applications?(job) ->
        {:error, :bico_applications_closed}

      true ->
        with :ok <- Subscriptions.assert_can_reserve_pin(worker) do
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          Ecto.Multi.new()
          |> Ecto.Multi.update(
            :job,
            Ecto.Changeset.change(job, %{
              applications_closed_at: now,
              applications_closed_by_id: worker.id
            })
          )
          |> Ecto.Multi.insert(
            :reservation,
            WorkerPinReservation.changeset(%WorkerPinReservation{}, %{
              worker_id: worker.id,
              bico_id: job.id
            })
          )
          |> Repo.transaction()
          |> case do
            {:ok, %{job: updated}} ->
              owner = Repo.get!(User, job.user_id)
              _ = deliver_pin_reserved_email(owner, job, worker)
              {:ok, Repo.preload(updated, [:user, :applications_closed_by])}

            {:error, :reservation, %Ecto.Changeset{}, _} ->
              {:error, :bico_applications_closed}

            {:error, _, reason, _} ->
              {:error, reason}
          end
        end
    end
  end

  defp end_of_month_utc do
    today = Date.utc_today()
    last = Date.end_of_month(today)
    DateTime.new!(last, ~T[23:59:59], "Etc/UTC")
  end

  defp deliver_pin_reserved_email(%User{} = owner, %BicoJob{} = job, %User{} = worker) do
    alias Bico.Mailer

    worker_name = worker.name || "Alguém"
    mail_from = Application.get_env(:bico, :mail_from, "noreply@bicano.com.br")

    email =
      Swoosh.Email.new()
      |> Swoosh.Email.to({owner.name || owner.email, owner.email})
      |> Swoosh.Email.from({"Bicano", mail_from})
      |> Swoosh.Email.subject("Seu bico \"#{job.title}\" foi reservado")
      |> Swoosh.Email.text_body("""
      Olá #{owner.name || ""},

      #{worker_name} reservou candidaturas no seu bico "#{job.title}".
      Quem já tinha conversa aberta continua no chat; novos candidatos não poderão se inscrever.

      Acesse o Bicano para ver as mensagens.
      """)

    case Mailer.deliver(email) do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        require Logger
        Logger.warning("pin reserved email error: #{inspect(reason)}")
        :ok
    end
  end

  defp ilike_pattern(q) do
    escaped =
      q
      |> String.replace("\\", "\\\\")
      |> String.replace("%", "\\%")
      |> String.replace("_", "\\_")

    "%#{escaped}%"
  end

  defp empty_page(page, per_page) do
    %{
      results: [],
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

  def get_job(id) do
    case Repo.get(BicoJob, id) do
      nil -> nil
      job -> Repo.preload(job, [:user])
    end
  end

  def list_for_user(user_id) do
    from(b in BicoJob,
      where: b.user_id == ^user_id,
      order_by: [desc: b.inserted_at],
      preload: [:user]
    )
    |> Repo.all()
  end

  def create_job(%Bico.Accounts.User{} = user, attrs) do
    attrs = stringify_keys(attrs)
    feature? = truthy?(Map.get(attrs, "feature") || Map.get(attrs, :feature))

    attrs = Map.put(attrs, "status", Map.get(attrs, "status") || Map.get(attrs, :status, "open"))

    with {:ok, job} <- insert_job(user, attrs),
         {:ok, job} <- maybe_feature_on_create(job, user, feature?) do
      {:ok, job}
    end
  end

  defp insert_job(user, attrs) do
    %BicoJob{}
    |> BicoJob.create_changeset(attrs)
    |> Ecto.Changeset.put_change(:user_id, user.id)
    |> Repo.insert()
    |> case do
      {:ok, job} -> {:ok, Repo.preload(job, [:user])}
      error -> error
    end
  end

  defp maybe_feature_on_create(job, user, true) do
    case feature_job(job, user) do
      {:ok, featured} -> {:ok, featured}
      {:error, _} -> {:ok, job}
    end
  end

  defp maybe_feature_on_create(job, _user, _), do: {:ok, job}

  defp truthy?(v) when v in [true, "true", "1", 1], do: true
  defp truthy?(_), do: false

  def update_job(%BicoJob{user_id: nil}, _, _), do: {:error, :forbidden}

  def update_job(%BicoJob{} = job, %Bico.Accounts.User{} = user, attrs) do
    if job.user_id == user.id do
      attrs = stringify_keys(attrs)

      cancelling? =
        Map.get(attrs, "status") == "cancelled" and job.status != "cancelled"

      if cancelling? && ServiceAgreements.bico_owner_cancellation_blocked?(job.id) do
        {:error, :bico_closure_blocked_active_agreement}
      else
        job
        |> BicoJob.update_changeset(attrs)
        |> Repo.update()
        |> case do
          {:ok, updated} -> {:ok, Repo.preload(updated, [:user])}
          error -> error
        end
      end
    else
      {:error, :forbidden}
    end
  end

  def delete_job(%BicoJob{user_id: nil}, _), do: {:error, :forbidden}

  def delete_job(%BicoJob{} = job, %Bico.Accounts.User{} = user) do
    if job.user_id == user.id do
      if ServiceAgreements.bico_owner_cancellation_blocked?(job.id) do
        {:error, :bico_closure_blocked_active_agreement}
      else
        Repo.delete(job)
      end
    else
      {:error, :forbidden}
    end
  end

  defp stringify_keys(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {normalize_key(k), v} end)
    |> Enum.into(%{})
  end

  defp normalize_key(k) when is_atom(k), do: Atom.to_string(k)
  defp normalize_key(k) when is_binary(k), do: k

  defp normalize_lat(l) when is_binary(l),
    do: l |> Float.parse() |> elem(0) |> normalize_lat()

  defp normalize_lat(l) when is_integer(l), do: l * 1.0
  defp normalize_lat(l) when is_float(l), do: l * 1.0

  defp normalize_lng(l) when is_binary(l),
    do: l |> Float.parse() |> elem(0) |> normalize_lng()

  defp normalize_lng(l) when is_integer(l), do: l * 1.0
  defp normalize_lng(l) when is_float(l), do: l * 1.0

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
end
