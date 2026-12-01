defmodule BicoWeb.BicoJobController do
  use BicoWeb, :controller

  import Guardian.Plug, only: [current_resource: 1]

  alias Bico.Jobs
  alias Bico.ServiceAgreements
  alias Bico.Subscriptions

  action_fallback BicoWeb.FallbackController

  def index(conn, params) do
    lat = parse_float(params["latitude"] || params["lat"])
    lng = parse_float(params["longitude"] || params["lng"])
    radius = parse_float(params["radius_km"]) || 10.0

    limit =
      case parse_int(params["limit"]) do
        nil -> 80
        n -> min(max(n, 1), 200)
      end

    cond do
      lat == nil or lng == nil ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "lat_lng_required"}})

      abs(lat) > 90 or abs(lng) > 180 ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: %{message: "invalid_coordinates"}})

      true ->
        results = Jobs.list_nearby(lat, lng, radius, limit: limit)

        json(conn, %{
          data: %{
            bicos:
              Enum.map(results, fn %{bico: j, distance_km: d} ->
                Map.merge(job_public_json(j), %{distance_km: d})
              end)
          }
        })
    end
  end

  def show(conn, %{"id" => id}) do
    case Jobs.get_job(id) do
      nil ->
        {:error, :not_found}

      job ->
        json(conn, %{data: %{bico: job_public_json(job)}})
    end
  end

  def create(conn, params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Jobs.create_job(user, params) do
        {:ok, job} ->
          conn
          |> put_status(:created)
          |> json(%{data: %{bico: job_public_json(job)}})

        {:error, %Ecto.Changeset{} = cs} ->
          {:error, cs}
      end
    end
  end

  def update(conn, %{"id" => id} = params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      body = Map.drop(params, ["id"])

      case Jobs.get_job(id) do
        nil ->
          {:error, :not_found}

        job ->
          case Jobs.update_job(job, user, body) do
            {:ok, updated} ->
              json(conn, %{data: %{bico: job_public_json(updated)}})

            {:error, :forbidden} ->
              {:error, :forbidden}

            {:error, %Ecto.Changeset{} = cs} ->
              {:error, cs}
          end
      end
    end
  end

  def mine(conn, _params) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      jobs = Jobs.list_for_user(user.id)

      json(conn, %{
        data: %{
          bicos: Enum.map(jobs, &job_owner_list_json/1)
        }
      })
    end
  end

  def feature(conn, %{"id" => id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Jobs.get_job(id) do
        nil ->
          {:error, :not_found}

        job ->
          case Jobs.feature_job(job, user) do
            {:ok, updated} ->
              json(conn, %{data: %{bico: job_public_json(updated)}})

            {:error, :forbidden} ->
              {:error, :forbidden}

            {:error, :subscription_feature_forbidden} ->
              {:error, :subscription_feature_forbidden}

            {:error, :featured_bico_limit_reached} ->
              {:error, :featured_bico_limit_reached}

            {:error, cs} ->
              {:error, cs}
          end
      end
    end
  end

  def delete(conn, %{"id" => id}) do
    user = current_resource(conn)

    if user == nil do
      conn |> put_status(:unauthorized) |> json(%{error: %{message: "unauthenticated"}})
    else
      case Jobs.get_job(id) do
        nil ->
          {:error, :not_found}

        job ->
          case Jobs.delete_job(job, user) do
            {:ok, _} -> send_resp(conn, 204, "")
            {:error, :forbidden} -> {:error, :forbidden}
            {:error, cs} -> {:error, cs}
          end
      end
    end
  end

  defp job_owner_list_json(job) do
    blocked? = ServiceAgreements.bico_owner_cancellation_blocked?(job.id)

    hint =
      if blocked? do
        "Este anúncio está ligado a um contrato já aceito por ambos: aguardando pagamento ou em execução. Termine pelo chat antes de encerrar."
      end

    job
    |> job_public_json()
    |> Map.put(:cancellation_blocked_hint, hint)
  end

  defp job_public_json(job) do
    owner = job_owner_json(job)
    owner_user = Map.get(job, :user)
    owner_tier = if(owner_user, do: Subscriptions.effective_tier(owner_user), else: "free")

    %{
      id: job.id,
      title: job.title,
      description: job.description,
      latitude: job.latitude,
      longitude: job.longitude,
      address_text: job.address_text,
      pay_estimate: decimal_to_optional_float(job.pay_estimate),
      status: job.status,
      user_id: job.user_id,
      owner: owner,
      owner_name: owner && owner.name,
      owner_avatar_url: owner && owner.avatar_url,
      owner_tier: owner_tier,
      owner_is_bicao: owner_tier == "bicao",
      featured: Jobs.featured_active?(job),
      featured_until: optional_datetime_iso(job.featured_until),
      accepting_applications: Jobs.accepting_applications?(job),
      applications_closed_at: optional_datetime_iso(job.applications_closed_at),
      inserted_at: job.inserted_at,
      updated_at: job.updated_at
    }
  end

  defp optional_datetime_iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp optional_datetime_iso(_), do: nil

  defp job_owner_json(%{user: %{id: id, name: name, avatar_url: avatar_url}})
       when not is_nil(id) do
    %{id: id, name: name, avatar_url: avatar_url}
  end

  defp job_owner_json(_), do: nil

  defp decimal_to_optional_float(nil), do: nil

  defp decimal_to_optional_float(%Decimal{} = d),
    do: d |> Decimal.to_float() |> then(&Float.round(&1, 2))

  defp parse_float(nil), do: nil

  defp parse_float(v) when is_binary(v) do
    case Float.parse(String.trim(v)) do
      {f, _} -> f
      :error -> nil
    end
  end

  defp parse_float(v) when is_integer(v), do: v * 1.0
  defp parse_float(v) when is_float(v), do: v
  defp parse_float(_), do: nil

  defp parse_int(nil), do: nil

  defp parse_int(v) when is_binary(v) do
    case Integer.parse(String.trim(v)) do
      {i, _} -> i
      :error -> nil
    end
  end

  defp parse_int(v) when is_integer(v), do: v
  defp parse_int(_), do: nil
end
