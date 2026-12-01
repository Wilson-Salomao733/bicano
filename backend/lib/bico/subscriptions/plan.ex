defmodule Bico.Subscriptions.Plan do
  @moduledoc """
  Catálogo de planos (free + pagos). Limites e preços configuráveis no backoffice.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:key, :string, autogenerate: false}
  @tiers ~w(free biquinho bicudo bicao)

  schema "subscription_plans" do
    field :name, :string
    field :metal_label, :string
    field :sort_order, :integer, default: 0
    field :monthly_price_cents, :integer, default: 0
    field :annual_price_cents, :integer, default: 0
    field :daily_bico_access_limit, :integer
    field :search_radius_km, :integer
    field :can_search_people, :boolean, default: false
    field :can_search_bicos_by_title, :boolean, default: false
    field :bico_search_per_page, :integer, default: 10
    field :bico_search_max_pages, :integer, default: 3
    field :max_search_keywords, :integer, default: 2

    timestamps(type: :utc_datetime)
  end

  @tiers ~w(free biquinho bicudo bicao)
  @paid_tiers ~w(biquinho bicudo bicao)

  def tiers, do: @tiers
  def paid_tiers, do: @paid_tiers

  def changeset(plan, attrs) do
    plan
    |> cast(attrs, [
      :name,
      :metal_label,
      :sort_order,
      :monthly_price_cents,
      :annual_price_cents,
      :daily_bico_access_limit,
      :search_radius_km,
      :can_search_people,
      :can_search_bicos_by_title,
      :bico_search_per_page,
      :bico_search_max_pages,
      :max_search_keywords
    ])
    |> validate_required([
      :name,
      :sort_order,
      :monthly_price_cents,
      :annual_price_cents,
      :max_search_keywords
    ])
    |> validate_number(:sort_order, greater_than_or_equal_to: 0)
    |> validate_number(:monthly_price_cents, greater_than_or_equal_to: 0)
    |> validate_number(:annual_price_cents, greater_than_or_equal_to: 0)
    |> validate_optional_positive(:daily_bico_access_limit)
    |> validate_optional_positive(:search_radius_km)
    |> validate_number(:bico_search_per_page, greater_than: 0)
    |> validate_number(:bico_search_max_pages, greater_than: 0)
    |> validate_number(:max_search_keywords,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 50
    )
  end

  defp validate_optional_positive(changeset, field) do
    case get_field(changeset, field) do
      nil -> changeset
      _ -> validate_number(changeset, field, greater_than: 0)
    end
  end
end
