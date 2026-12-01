defmodule Bico.Subscriptions do
  @moduledoc """
  Planos de assinatura Bicano: Grátis, Biquinho (Bronze), Bicudo (Prata) e Bicão (Ouro).

  ## Modelo de dados

  - **`subscription_plans`**: catálogo com limites, preços e flags por plano (configurável no backoffice).
  - **`users.subscription_tier`**: qual plano pago o utilizador comprou (`biquinho` | `bicudo` | `bicao`).
  - **`users.subscription_active_until`**: validade da assinatura paga.
  - **Tier efetivo** (runtime): admin → `bicao`; assinatura válida → `subscription_tier`; senão → `free`.

  Não usamos flags booleanas por funcionalidade no utilizador — o catálogo define o que cada tier pode fazer.
  """

  import Ecto.Query, warn: false

  alias Bico.Accounts.User
  alias Bico.Chats.Conversation
  alias Bico.Payments.Asaas.Charge
  alias Bico.Payments.Asaas.Customer
  alias Bico.Repo
  alias Bico.Subscriptions.Apple
  alias Bico.Subscriptions.Payment
  alias Bico.Subscriptions.Plan

  @paid_tiers Plan.paid_tiers()

  # --- Catálogo ---

  def list_plans do
    Repo.all(from p in Plan, order_by: [asc: p.sort_order])
  end

  def get_plan!(key) when is_binary(key), do: Repo.get!(Plan, key)

  def get_plan(key) when is_binary(key), do: Repo.get(Plan, key)

  def update_plan(key, attrs) when is_binary(key) do
    key
    |> get_plan!()
    |> Plan.changeset(attrs)
    |> Repo.update()
  end

  def plan_public_json(%Plan{} = p) do
    %{
      key: p.key,
      name: p.name,
      metal_label: p.metal_label,
      sort_order: p.sort_order,
      monthly_price_cents: p.monthly_price_cents,
      annual_price_cents: p.annual_price_cents,
      monthly_price_brl: format_cents_brl(p.monthly_price_cents),
      annual_price_brl: format_cents_brl(p.annual_price_cents),
      daily_bico_access_limit: p.daily_bico_access_limit,
      search_radius_km: p.search_radius_km,
      can_search_people: p.can_search_people == true,
      can_search_bicos_by_title: p.can_search_bicos_by_title == true,
      bico_search_per_page: p.bico_search_per_page,
      bico_search_max_pages: p.bico_search_max_pages,
      max_search_keywords: p.max_search_keywords,
      is_free: p.key == "free"
    }
  end

  def plans_public_json(plans) when is_list(plans), do: Enum.map(plans, &plan_public_json/1)

  # --- Tier efetivo ---

  def effective_tier(%User{is_admin: true}), do: "bicao"

  def effective_tier(%User{} = user) do
    if subscription_active?(user) and user.subscription_tier in @paid_tiers do
      user.subscription_tier
    else
      "free"
    end
  end

  def subscription_active?(%User{is_admin: true}), do: true

  def subscription_active?(%User{subscription_active_until: %DateTime{} = until}) do
    DateTime.compare(until, DateTime.utc_now()) == :gt
  end

  def subscription_active?(_), do: false

  def plan_for_user(%User{} = user) do
    user
    |> effective_tier()
    |> get_plan!()
  end

  def status_json(%User{} = user) do
    tier = effective_tier(user)
    plan = get_plan!(tier)
    used = daily_new_bico_access_count(user.id)
    limit = plan.daily_bico_access_limit
    pin_used = monthly_pin_reservations_count(user.id)

    %{
      tier: tier,
      tier_name: plan.name,
      metal_label: plan.metal_label,
      subscription_active: subscription_active?(user) and tier != "free",
      subscription_active_until: user_subscription_until_iso(user),
      purchased_tier: user.subscription_tier,
      is_admin: user.is_admin == true,
      daily_bico_access_limit: limit,
      daily_bico_access_used: used,
      daily_bico_access_remaining: access_remaining(limit, used),
      monthly_pin_reservations_limit: 1,
      monthly_pin_reservations_used: pin_used,
      monthly_pin_reservations_remaining: max(1 - pin_used, 0),
      can_feature_bico: tier == "bicao",
      featured_bicos_used_this_month: featured_bicos_count_this_month(user.id),
      featured_bicos_remaining_this_month: max(1 - featured_bicos_count_this_month(user.id), 0),
      search_radius_km: plan.search_radius_km,
      can_search_people: plan.can_search_people == true,
      can_search_bicos_by_title: plan.can_search_bicos_by_title == true,
      bico_search_per_page: plan.bico_search_per_page,
      bico_search_max_pages: plan.bico_search_max_pages,
      max_search_keywords: plan.max_search_keywords,
      unlimited_daily_access: is_nil(limit),
      unlimited_radius: is_nil(plan.search_radius_km),
      unlimited_chats: is_nil(limit)
    }
  end

  def assert_can_search_people(%User{} = user) do
    plan = plan_for_user(user)

    if plan.can_search_people == true do
      :ok
    else
      {:error, :subscription_people_search_forbidden}
    end
  end

  def assert_can_search_bicos_by_title(%User{} = user) do
    plan = plan_for_user(user)

    if plan.can_search_bicos_by_title == true do
      :ok
    else
      {:error, :subscription_bico_search_forbidden}
    end
  end

  def bico_title_search_radius(%User{} = user, params) when is_map(params) do
    effective_search_radius_km(user, params["radius_km"] || params[:radius_km])
  end

  def effective_search_radius_km(%User{} = user, requested \\ nil) do
    plan = plan_for_user(user)

    case plan.search_radius_km do
      nil ->
        case parse_optional_float(requested) do
          nil -> 150.0
          r -> min(max(r, 0.5), 150.0)
        end

      limit ->
        case parse_optional_float(requested) do
          nil -> limit * 1.0
          r -> min(max(r, 0.5), limit * 1.0)
        end
    end
  end

  def bico_search_limits(%User{} = user) do
    plan = plan_for_user(user)
    per_page = max(plan.bico_search_per_page || 10, 1)
    max_pages = max(plan.bico_search_max_pages || 3, 1)

    %{
      per_page: per_page,
      max_pages: max_pages,
      max_results: per_page * max_pages
    }
  end

  # Compatibilidade com clientes antigos (Plus)
  def plus_status_json(user), do: status_json(user)

  # --- Limites (acesso diário a bicos) ---

  def assert_can_open_new_chat(%User{} = worker, job_id) when is_binary(job_id) do
    plan = plan_for_user(worker)

    if is_nil(plan.daily_bico_access_limit) do
      :ok
    else
      existing? =
        Repo.exists?(
          from c in Conversation,
            where: c.bico_id == ^job_id and c.worker_id == ^worker.id
        )

      if existing? do
        :ok
      else
        used = daily_new_bico_access_count(worker.id)

        if used >= plan.daily_bico_access_limit do
          {:error, :subscription_chat_limit_reached}
        else
          :ok
        end
      end
    end
  end

  def assert_can_reserve_pin(%User{} = worker) do
    if monthly_pin_reservations_count(worker.id) >= 1 do
      {:error, :pin_reservation_limit_reached}
    else
      :ok
    end
  end

  def assert_can_feature_bico(%User{} = user) do
    if effective_tier(user) != "bicao" do
      {:error, :subscription_feature_forbidden}
    else
      if featured_bicos_count_this_month(user.id) >= 1 do
        {:error, :featured_bico_limit_reached}
      else
        :ok
      end
    end
  end

  def daily_new_bico_access_count(user_id) when is_binary(user_id) do
    {start_dt, end_dt} = current_day_utc_range()

    from(c in Conversation,
      where: c.worker_id == ^user_id,
      where: c.inserted_at >= ^start_dt and c.inserted_at < ^end_dt,
      distinct: c.bico_id,
      select: c.bico_id
    )
    |> Repo.all()
    |> length()
  end

  def monthly_pin_reservations_count(user_id) when is_binary(user_id) do
    {start_dt, end_dt} = current_month_utc_range()

    alias Bico.Jobs.WorkerPinReservation

    Repo.aggregate(
      from(r in WorkerPinReservation,
        where: r.worker_id == ^user_id,
        where: r.inserted_at >= ^start_dt and r.inserted_at < ^end_dt
      ),
      :count
    )
  end

  def featured_bicos_count_this_month(user_id) when is_binary(user_id) do
    {start_dt, end_dt} = current_month_utc_range()
    alias Bico.Jobs.BicoJob

    Repo.aggregate(
      from(b in BicoJob,
        where: b.user_id == ^user_id,
        where: not is_nil(b.featured_until),
        where: b.inserted_at >= ^start_dt and b.inserted_at < ^end_dt
      ),
      :count
    )
  end

  def monthly_new_chat_opens_count(user_id), do: daily_new_bico_access_count(user_id)

  # --- Checkout / pagamentos ---

  def create_checkout(%User{} = user, tier, billing_period)
      when tier in @paid_tiers and billing_period in ["monthly", "annual"] do
    plan = get_plan!(tier)
    amount_cents = price_cents_for(plan, billing_period)

    Repo.transaction(fn ->
      with {:ok, payment} <- insert_pending_payment(user, tier, billing_period, amount_cents),
           {:ok, fields} <- sync_payment_pix(user, payment, plan) do
        payment
        |> Payment.psp_changeset(fields)
        |> Repo.update!()
      else
        {:error, reason} -> Repo.rollback(reason)
      end
    end)
  end

  def create_checkout(_, _, _), do: {:error, :validation_failed}

  def get_payment_for_user(payment_id, %User{id: user_id}) when is_binary(payment_id) do
    case Repo.get_by(Payment, id: payment_id, user_id: user_id) do
      nil -> {:error, :not_found}
      payment -> {:ok, payment}
    end
  end

  def payment_public_json(%Payment{} = p) do
    %{
      id: p.id,
      tier: p.tier,
      tier_name: tier_name(p.tier),
      plan: p.plan,
      billing_period: p.plan,
      status: p.status,
      amount_cents: p.amount_cents,
      amount_brl: format_cents_brl(p.amount_cents),
      psp_provider: p.psp_provider,
      pix_copy_and_paste: p.pix_copy_and_paste,
      paid_at: datetime_iso(p.paid_at),
      period_start: datetime_iso(p.period_start),
      period_end: datetime_iso(p.period_end),
      inserted_at: datetime_iso(p.inserted_at)
    }
  end

  def apply_psp_charge_captured(payment_id, asaas_payment_id)
      when is_binary(payment_id) and is_binary(asaas_payment_id) do
    with %Payment{status: "pending"} = payment <- Repo.get(Payment, payment_id),
         true <- payment.psp_charge_id == asaas_payment_id,
         {:ok, user} <- fetch_user(payment.user_id) do
      mark_paid_and_extend!(payment, user)
    else
      %Payment{status: "paid"} -> {:ok, :already_paid}
      nil -> {:error, :not_found}
      false -> {:error, :psp_charge_mismatch}
      {:error, _} = err -> err
    end
  end

  def apply_psp_charge_captured(_, _), do: {:error, :not_found}

  # --- Apple In-App Purchase ---

  def verify_apple_purchase(%User{} = user, params) when is_map(params) do
    with {:ok, tx} <- resolve_apple_transaction(params),
         :ok <- assert_apple_transaction_fresh(tx.transaction_id),
         {:ok, payment} <- insert_apple_payment(user, tx),
         {:ok, user} <- apply_apple_paid_and_extend!(payment, user, tx) do
      {:ok, user}
    else
      {:ok, :already_paid} ->
        {:ok, user}

      error ->
        error
    end
  end

  def verify_apple_purchase(_, _), do: {:error, :validation_failed}

  defp resolve_apple_transaction(params) do
    signed = params["signed_transaction_info"] || params["signedTransactionInfo"]
    transaction_id = params["transaction_id"] || params["transactionId"]

    cond do
      is_binary(signed) and String.trim(signed) != "" ->
        Apple.decode_signed_transaction_info(String.trim(signed))

      is_binary(transaction_id) and String.trim(transaction_id) != "" ->
        Apple.fetch_transaction(String.trim(transaction_id))

      true ->
        {:error, :validation_failed}
    end
  end

  defp assert_apple_transaction_fresh(transaction_id) when is_binary(transaction_id) do
    case Repo.get_by(Payment, apple_transaction_id: transaction_id, status: "paid") do
      %Payment{} -> {:ok, :already_paid}
      nil -> :ok
    end
  end

  defp insert_apple_payment(%User{} = user, tx) do
    plan = get_plan!(tx.tier)
    amount_cents = price_cents_for(plan, tx.billing_period)

    %Payment{}
    |> Payment.create_changeset(%{
      user_id: user.id,
      tier: tx.tier,
      plan: tx.billing_period,
      amount_cents: amount_cents,
      status: "pending"
    })
    |> Payment.apple_changeset(%{
      psp_provider: "apple",
      psp_charge_id: tx.transaction_id,
      apple_product_id: tx.product_id,
      apple_transaction_id: tx.transaction_id,
      apple_original_transaction_id: tx.original_transaction_id,
      status: "pending"
    })
    |> Repo.insert()
  end

  defp apply_apple_paid_and_extend!(%Payment{} = payment, %User{} = user, tx) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    base = effective_subscription_base(user, now)
    period_end = apple_period_end(base, tx)

    Repo.transaction(fn ->
      payment
      |> Payment.paid_changeset(%{
        status: "paid",
        paid_at: tx.purchase_date || now,
        period_start: base,
        period_end: period_end
      })
      |> Repo.update!()

      user
      |> Ecto.Changeset.change(
        subscription_tier: payment.tier,
        subscription_active_until: period_end
      )
      |> Repo.update!()
    end)
  end

  defp apple_period_end(base, %{expires_date: %DateTime{} = expires}) do
    if DateTime.compare(expires, base) == :gt, do: expires, else: extend_period(base, "monthly")
  end

  defp apple_period_end(base, %{billing_period: billing_period}) do
    extend_period(base, billing_period)
  end

  # --- Admin: conceder / revogar ---

  def grant_by_email(email, tier, days)
      when is_binary(email) and tier in @paid_tiers and is_integer(days) and days > 0 do
    email = email |> String.trim() |> String.downcase()

    case Bico.Accounts.get_user_by_email(email) do
      nil -> {:error, :not_found}
      %User{deleted_at: %DateTime{}} -> {:error, :not_found}
      %User{} = user -> grant_to_user(user, tier, days)
    end
  end

  def grant_by_email(_, _, _), do: {:error, :validation_failed}

  def revoke_by_email(email) when is_binary(email) do
    email = email |> String.trim() |> String.downcase()

    case Bico.Accounts.get_user_by_email(email) do
      nil ->
        {:error, :not_found}

      %User{} = user ->
        user
        |> Ecto.Changeset.change(subscription_tier: "free", subscription_active_until: nil)
        |> Repo.update()
    end
  end

  def revoke_by_email(_), do: {:error, :validation_failed}

  # Aliases legados
  def grant_plus_by_email(email, days), do: grant_by_email(email, "bicao", days)
  def revoke_plus_by_email(email), do: revoke_by_email(email)

  defp grant_to_user(%User{} = user, tier, days) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    base = effective_subscription_base(user, now)
    period_end = DateTime.add(base, days, :day)

    Repo.transaction(fn ->
      %Payment{}
      |> Payment.create_changeset(%{
        user_id: user.id,
        tier: tier,
        plan: "manual",
        amount_cents: 0,
        status: "paid"
      })
      |> Ecto.Changeset.put_change(:paid_at, now)
      |> Ecto.Changeset.put_change(:period_start, base)
      |> Ecto.Changeset.put_change(:period_end, period_end)
      |> Repo.insert!()

      user
      |> Ecto.Changeset.change(subscription_tier: tier, subscription_active_until: period_end)
      |> Repo.update!()
    end)
  end

  defp insert_pending_payment(user, tier, billing_period, amount_cents) do
    %Payment{}
    |> Payment.create_changeset(%{
      user_id: user.id,
      tier: tier,
      plan: billing_period,
      amount_cents: amount_cents,
      status: "pending"
    })
    |> Repo.insert()
  end

  defp sync_payment_pix(%User{} = user, %Payment{} = payment, %Plan{} = plan) do
    with {:ok, _} <- assert_asaas_api_key(),
         {:ok, customer_id} <- Customer.ensure_for_hirer(user),
         {:ok, asaas_payment} <-
           Charge.create_pix(
             customer: customer_id,
             value: payment.amount_cents / 100,
             external_reference: payment.id,
             due_date: Date.utc_today() |> Date.add(1),
             description: "Bicano #{plan.name} — #{billing_label(payment.plan)}",
             idempotency_key: payment.id
           ),
         {:ok, qrcode} <- maybe_pix_qrcode(asaas_payment) do
      {:ok,
       %{
         psp_provider: "asaas",
         psp_charge_id: asaas_payment["id"],
         pix_copy_and_paste: Map.get(qrcode, "payload"),
         status: "pending"
       }}
    end
  end

  defp mark_paid_and_extend!(%Payment{} = payment, %User{} = user) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    base = effective_subscription_base(user, now)
    period_end = extend_period(base, payment.plan)

    Repo.transaction(fn ->
      payment
      |> Payment.paid_changeset(%{
        status: "paid",
        paid_at: now,
        period_start: base,
        period_end: period_end
      })
      |> Repo.update!()

      user
      |> Ecto.Changeset.change(
        subscription_tier: payment.tier,
        subscription_active_until: period_end
      )
      |> Repo.update!()
    end)
  end

  defp effective_subscription_base(%User{subscription_active_until: %DateTime{} = until}, now) do
    if DateTime.compare(until, now) == :gt, do: until, else: now
  end

  defp effective_subscription_base(_, now), do: now

  defp extend_period(%DateTime{} = from, "monthly"), do: DateTime.add(from, 30, :day)
  defp extend_period(%DateTime{} = from, "annual"), do: DateTime.add(from, 365, :day)
  defp extend_period(%DateTime{} = from, "manual"), do: from

  defp price_cents_for(%Plan{} = plan, "monthly"), do: plan.monthly_price_cents
  defp price_cents_for(%Plan{} = plan, "annual"), do: plan.annual_price_cents

  defp access_remaining(nil, _used), do: nil
  defp access_remaining(limit, used), do: max(limit - used, 0)

  defp current_day_utc_range do
    today = Date.utc_today()
    tomorrow = Date.add(today, 1)

    {
      DateTime.new!(today, ~T[00:00:00], "Etc/UTC"),
      DateTime.new!(tomorrow, ~T[00:00:00], "Etc/UTC")
    }
  end

  defp current_month_utc_range do
    today = Date.utc_today()
    start_date = Date.beginning_of_month(today)
    end_date = Date.end_of_month(today) |> Date.add(1)

    {
      DateTime.new!(start_date, ~T[00:00:00], "Etc/UTC"),
      DateTime.new!(end_date, ~T[00:00:00], "Etc/UTC")
    }
  end

  defp fetch_user(id) do
    case Repo.get(User, id) do
      nil -> {:error, :not_found}
      user -> {:ok, user}
    end
  end

  defp assert_asaas_api_key do
    case Application.get_env(:bico, :asaas_api_key) do
      v when is_binary(v) and v != "" -> {:ok, :present}
      _ -> {:error, :asaas_api_key_missing}
    end
  end

  defp maybe_pix_qrcode(%{"id" => id, "billingType" => "PIX"}) when is_binary(id) do
    case Charge.get_pix_qrcode(id) do
      {:ok, qr} -> {:ok, qr}
      {:error, _} -> {:ok, %{}}
    end
  end

  defp maybe_pix_qrcode(_), do: {:ok, %{}}

  defp tier_name(tier) when is_binary(tier) do
    case get_plan(tier) do
      %Plan{name: name} -> name
      _ -> tier
    end
  end

  defp billing_label("monthly"), do: "mensal"
  defp billing_label("annual"), do: "anual"
  defp billing_label(_), do: "manual"

  defp format_cents_brl(cents) when is_integer(cents) do
    reais = div(cents, 100)
    centavos = rem(cents, 100)
    "#{reais},#{String.pad_leading(Integer.to_string(centavos), 2, "0")}"
  end

  defp user_subscription_until_iso(%User{subscription_active_until: %DateTime{} = dt}),
    do: DateTime.to_iso8601(dt)

  defp user_subscription_until_iso(_), do: nil

  defp datetime_iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp datetime_iso(_), do: nil

  defp parse_optional_float(nil), do: nil

  defp parse_optional_float(v) when is_binary(v) do
    case Float.parse(String.trim(v)) do
      {f, _} -> f
      :error -> nil
    end
  end

  defp parse_optional_float(v) when is_integer(v), do: v * 1.0
  defp parse_optional_float(v) when is_float(v), do: v
  defp parse_optional_float(_), do: nil
end
