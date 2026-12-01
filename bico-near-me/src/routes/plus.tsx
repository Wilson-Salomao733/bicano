import { createFileRoute, Link } from "@tanstack/react-router";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useState } from "react";
import QRCode from "react-qr-code";
import { AppHeader } from "@/components/AppHeader";
import { Button } from "@/components/ui/button";
import {
  checkoutSubscription,
  fetchSubscriptionPayment,
  fetchSubscriptionPlans,
  fetchSubscriptionStatus,
  type SubscriptionPlanFromApi,
} from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { isPaidTier, TIER_VISUAL, type PaidTier } from "@/lib/subscription-tier-visual";
import { SubscriptionPlanSummaryCard } from "@/components/SubscriptionPlanSummaryCard";
import { Check, Copy, Sparkles } from "lucide-react";
import { toast } from "sonner";

export const Route = createFileRoute("/plus")({
  beforeLoad: () => requireAuth("/plus"),
  head: () => ({
    meta: [
      { title: "Planos Bicano — Biquinho, Bicudo e Bicão" },
      { name: "description", content: "Escolha seu plano: Biquinho, Bicudo ou Bicão." },
    ],
  }),
  component: PlanosScreen,
});

function planFeatures(p: SubscriptionPlanFromApi) {
  const access =
    p.daily_bico_access_limit == null
      ? "Bicos novos ilimitados por dia"
      : `Até ${p.daily_bico_access_limit} bicos novos por dia`;
  const radius =
    p.search_radius_km == null ? "Raio de busca ilimitado" : `Ver bicos até ${p.search_radius_km} km`;
  const bicoSearch = p.can_search_bicos_by_title
    ? `Busca por nome (${p.bico_search_per_page * p.bico_search_max_pages} resultados)`
    : "Sem busca por nome";
  const peopleSearch = p.can_search_people ? "Buscar profissionais e chamar no chat" : "Sem busca de profissionais";
  const keywords =
    p.max_search_keywords > 0
      ? `Até ${p.max_search_keywords} palavras-chave no perfil`
      : "Sem palavras-chave no perfil";
  return [access, radius, bicoSearch, peopleSearch, keywords];
}

function PlanosScreen() {
  useRedirectIfUnauthenticated();
  const qc = useQueryClient();
  const [selectedTier, setSelectedTier] = useState<PaidTier>("bicudo");
  const [billingPeriod, setBillingPeriod] = useState<"monthly" | "annual">("monthly");
  const [paymentId, setPaymentId] = useState<string | null>(null);

  const plansQuery = useQuery({
    queryKey: ["subscription-plans"],
    queryFn: async () => (await fetchSubscriptionPlans()).data.plans,
  });
  const statusQuery = useQuery({
    queryKey: ["subscription-status"],
    queryFn: async () => (await fetchSubscriptionStatus()).data,
  });

  const payment = useQuery({
    queryKey: ["subscription-payment", paymentId],
    queryFn: async () => (await fetchSubscriptionPayment(paymentId!)).data.payment,
    enabled: Boolean(paymentId),
    refetchInterval: (q) => (q.state.data?.status === "paid" ? false : 4000),
  });

  useEffect(() => {
    if (payment.data?.status === "paid") {
      void qc.invalidateQueries({ queryKey: ["me"] });
      void qc.invalidateQueries({ queryKey: ["subscription-status"] });
      toast.success(`Plano ${payment.data.tier_name} ativado!`);
    }
  }, [payment.data?.status, payment.data?.tier_name, qc]);

  const checkout = useMutation({
    mutationFn: () => checkoutSubscription(selectedTier, billingPeriod),
    onSuccess: (res) => {
      setPaymentId(res.data.payment.id);
      toast.message("PIX gerado — pague para ativar o plano.");
    },
    onError: (e) => {
      const msg = e instanceof Error ? e.message : "";
      toast.error(
        msg === "cpf_required_for_plus"
          ? "Complete seu CPF no perfil antes de assinar."
          : msg || "Não foi possível iniciar o pagamento."
      );
    },
  });

  const plans = plansQuery.data ?? statusQuery.data?.plans ?? [];
  const paidPlans = plans.filter((p) => !p.is_free);
  const subscription = statusQuery.data?.subscription;
  const selectedPlan = paidPlans.find((p) => p.key === selectedTier);
  const priceBrl =
    billingPeriod === "monthly" ? selectedPlan?.monthly_price_brl : selectedPlan?.annual_price_brl;
  const pix = payment.data?.pix_copy_and_paste;

  const copyPix = async () => {
    if (!pix) return;
    try {
      await navigator.clipboard.writeText(pix);
      toast.success("PIX copiado.");
    } catch {
      toast.error("Não foi possível copiar.");
    }
  };

  return (
    <div className="min-h-screen bg-background">
      <AppHeader />
      <main className="mx-auto max-w-4xl px-4 py-10">
        <div className="text-center">
          <h1 className="font-display text-3xl font-bold tracking-tight">Planos Bicano</h1>
          <p className="mt-2 text-muted-foreground">
            Biquinho, Bicudo e Bicão — escolha o plano ideal para ver mais bicos, abrir mais chats e
            desbloquear funcionalidades.
          </p>
        </div>

        {subscription && subscription.tier !== "free" && isPaidTier(subscription.tier) ? (
          <SubscriptionPlanSummaryCard
            className="mt-8 border-primary/30"
            tier={subscription.tier}
            tierName={`${subscription.tier_name} ativo`}
            metalLabel={subscription.metal_label}
            subtitle={[
              subscription.subscription_active_until
                ? `Válido até ${new Date(subscription.subscription_active_until).toLocaleDateString("pt-BR")}`
                : null,
              subscription.unlimited_chats
                ? "Chats ilimitados."
                : `${subscription.daily_bico_access_remaining ?? "—"} bicos novos restantes hoje.`,
            ]
              .filter(Boolean)
              .join(" · ")}
          />
        ) : null}

        <div className="mt-8 flex justify-center gap-2">
          <button
            type="button"
            onClick={() => setBillingPeriod("monthly")}
            className={`rounded-full border px-4 py-2 text-sm font-medium ${
              billingPeriod === "monthly"
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border text-muted-foreground"
            }`}
          >
            Mensal
          </button>
          <button
            type="button"
            onClick={() => setBillingPeriod("annual")}
            className={`rounded-full border px-4 py-2 text-sm font-medium ${
              billingPeriod === "annual"
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border text-muted-foreground"
            }`}
          >
            Anual
          </button>
        </div>

        <div className="mt-6 grid gap-5 md:grid-cols-3">
          {paidPlans.map((plan) => {
            const tier = plan.key as PaidTier;
            const visual = TIER_VISUAL[tier];
            const price = billingPeriod === "monthly" ? plan.monthly_price_brl : plan.annual_price_brl;
            const selected = selectedTier === plan.key;
            return (
              <button
                key={plan.key}
                type="button"
                onClick={() => setSelectedTier(tier)}
                className={`group relative overflow-hidden rounded-2xl border text-left transition-all duration-300 ${
                  selected
                    ? `scale-[1.02] ${visual.selectedRing} ring-2 ${visual.glow}`
                    : "border-border hover:border-muted-foreground/30 hover:shadow-md"
                }`}
              >
                {plan.key === "bicao" ? (
                  <span className="absolute right-3 top-3 z-10 inline-flex items-center gap-1 rounded-full bg-primary px-2.5 py-0.5 text-xs font-semibold text-primary-foreground shadow-sm">
                    <Sparkles className="h-3 w-3" /> Top
                  </span>
                ) : null}

                <div
                  className="relative h-52 w-full bg-black bg-no-repeat"
                  style={{
                    backgroundImage: `url(${visual.image})`,
                    backgroundSize: "auto 100%",
                    backgroundPosition: "center",
                  }}
                >
                  <div className="absolute inset-x-0 bottom-0 h-14 bg-gradient-to-b from-transparent to-card" />
                  {plan.metal_label ? (
                    <span
                      className={`absolute bottom-3 left-1/2 z-[1] -translate-x-1/2 rounded-full border px-3 py-1 text-xs font-semibold tracking-wide ${visual.badgeClass}`}
                    >
                      {plan.metal_label}
                    </span>
                  ) : null}
                </div>

                <div className="space-y-3 bg-card p-5 pt-4">
                  <div>
                    <p className="font-display text-2xl font-bold tracking-tight">{plan.name}</p>
                    <p className="mt-1 font-display text-3xl font-bold text-primary">
                      R$ {price}
                      <span className="ml-1 text-sm font-normal text-muted-foreground">
                        /{billingPeriod === "monthly" ? "mês" : "ano"}
                      </span>
                    </p>
                  </div>
                  <ul className="space-y-2.5 border-t border-border pt-4">
                    {planFeatures(plan).map((f) => (
                      <li key={f} className="flex items-start gap-2.5 text-sm text-muted-foreground">
                        <Check className="mt-0.5 h-4 w-4 shrink-0 text-primary" />
                        {f}
                      </li>
                    ))}
                  </ul>
                  {selected ? (
                    <p className="pt-1 text-center text-xs font-medium text-primary">Plano selecionado</p>
                  ) : null}
                </div>
              </button>
            );
          })}
        </div>

        {plans.find((p) => p.key === "free") ? (
          <p className="mt-6 text-center text-sm text-muted-foreground">
            Plano grátis: até {plans.find((p) => p.key === "free")?.daily_bico_access_limit ?? "—"} bicos
            novos/dia · raio {plans.find((p) => p.key === "free")?.search_radius_km ?? "—"} km
          </p>
        ) : null}

        <div className="mt-8 flex flex-col items-center gap-4">
          <Button
            size="lg"
            className="w-full max-w-sm rounded-full shadow-glow sm:w-auto"
            disabled={checkout.isPending || !selectedPlan}
            onClick={() => checkout.mutate()}
          >
            {checkout.isPending
              ? "Gerando PIX…"
              : `Assinar ${selectedPlan?.name ?? ""} — R$ ${priceBrl ?? "—"} (PIX)`}
          </Button>
          <p className="text-center text-xs text-muted-foreground">
            Pagamento via PIX (Asaas). Ativação automática após confirmação.
          </p>
        </div>

        {pix && payment.data?.status === "pending" ? (
          <div className="mt-10 overflow-hidden rounded-2xl border border-border bg-card">
            <div
              className="relative min-h-[120px] bg-cover bg-center px-6 pb-5 pt-14"
              style={
                isPaidTier(payment.data.tier)
                  ? { backgroundImage: `url(${TIER_VISUAL[payment.data.tier].image})` }
                  : undefined
              }
            >
              <div className="absolute inset-x-0 bottom-0 h-16 bg-gradient-to-b from-transparent to-card" />
              <div className="relative z-[1]">
                <h2 className="font-semibold text-foreground drop-shadow-sm">Pague o PIX para ativar</h2>
                <p className="mt-0.5 text-sm text-foreground/90 drop-shadow-sm">
                  {payment.data.tier_name} · R$ {payment.data.amount_brl} (
                  {payment.data.billing_period === "annual" ? "anual" : "mensal"})
                </p>
              </div>
            </div>
            <div className="p-6">
              <div className="mx-auto flex max-w-[220px] justify-center rounded-xl bg-white p-4">
                <QRCode value={pix} size={180} />
              </div>
              <Button variant="outline" className="mt-4 w-full gap-2" onClick={() => void copyPix()}>
                <Copy className="h-4 w-4" /> Copiar código PIX
              </Button>
            </div>
          </div>
        ) : null}

        <p className="mt-10 text-center text-sm text-muted-foreground">
          <Link to="/perfil" className="text-primary underline-offset-4 hover:underline">
            Voltar ao perfil
          </Link>
        </p>
      </main>
    </div>
  );
}
