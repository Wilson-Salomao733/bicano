import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { Button } from "@/components/ui/button";
import {
  adminRemoveReportedUser,
  adminGrantSubscription,
  adminRevokeSubscription,
  fetchAdminReports,
  fetchAdmins,
  fetchAdminSubscriptionPlans,
  fetchMe,
  grantAdmin,
  revokeAdmin,
  updateAdminReportStatus,
  updateAdminSubscriptionPlan,
  type AdminReportFromApi,
  type SubscriptionPlanFromApi,
} from "@/lib/api";
import { Input } from "@/components/ui/input";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { toast } from "sonner";

export const Route = createFileRoute("/backoffice")({
  beforeLoad: () => requireAuth("/backoffice"),
  head: () => ({
    meta: [
      { title: "Backoffice — Moderação — Bicano" },
      { name: "robots", content: "noindex,nofollow" },
    ],
  }),
  component: BackofficeScreen,
});

const STATUS_LABELS: Record<AdminReportFromApi["status"], string> = {
  open: "Aberta",
  reviewing: "Em análise",
  actioned: "Resolvida (ação)",
  dismissed: "Descartada",
};

const STATUS_FILTERS: { value: string; label: string }[] = [
  { value: "open", label: "Abertas" },
  { value: "reviewing", label: "Em análise" },
  { value: "actioned", label: "Resolvidas" },
  { value: "dismissed", label: "Descartadas" },
  { value: "", label: "Todas" },
];

function BackofficeScreen() {
  useRedirectIfUnauthenticated();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const [status, setStatus] = useState<string>("open");
  const [tab, setTab] = useState<"moderacao" | "precos">("moderacao");

  const me = useQuery({ queryKey: ["me"], queryFn: async () => (await fetchMe()).data.user });

  useEffect(() => {
    if (me.data && me.data.is_admin !== true) {
      toast.error("Área restrita à equipe.");
      void navigate({ to: "/explorar", replace: true });
    }
  }, [me.data, navigate]);

  const reportsQuery = useQuery({
    queryKey: ["admin-reports", status],
    queryFn: async () => (await fetchAdminReports(status || undefined)).data,
    enabled: me.data?.is_admin === true,
  });

  const counts = reportsQuery.data?.counts ?? {};
  const reports = useMemo(() => reportsQuery.data?.reports ?? [], [reportsQuery.data]);

  const statusMut = useMutation({
    mutationFn: ({ id, next }: { id: string; next: AdminReportFromApi["status"] }) =>
      updateAdminReportStatus(id, next),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ["admin-reports"] });
      toast.success("Status atualizado.");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao atualizar."),
  });

  const removeMut = useMutation({
    mutationFn: (id: string) => adminRemoveReportedUser(id),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ["admin-reports"] });
      toast.success("Usuário removido e denúncia resolvida.");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha na ação."),
  });

  const adminsQuery = useQuery({
    queryKey: ["admins"],
    queryFn: async () => (await fetchAdmins()).data.admins,
    enabled: me.data?.is_admin === true,
  });
  const admins = useMemo(() => adminsQuery.data ?? [], [adminsQuery.data]);
  const [newAdminEmail, setNewAdminEmail] = useState("");

  const grantMut = useMutation({
    mutationFn: (email: string) => grantAdmin(email),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ["admins"] });
      setNewAdminEmail("");
      toast.success("Permissão de admin concedida.");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao conceder admin."),
  });

  const revokeMut = useMutation({
    mutationFn: (id: string) => revokeAdmin(id),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ["admins"] });
      toast.success("Permissão de admin removida.");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao remover admin."),
  });

  const plansQuery = useQuery({
    queryKey: ["admin-subscription-plans"],
    queryFn: async () => (await fetchAdminSubscriptionPlans()).data.plans,
    enabled: me.data?.is_admin === true && tab === "precos",
  });

  const [planDrafts, setPlanDrafts] = useState<Record<string, Partial<SubscriptionPlanFromApi>>>({});
  const [grantEmail, setGrantEmail] = useState("");
  const [grantTier, setGrantTier] = useState<"biquinho" | "bicudo" | "bicao">("bicudo");
  const [grantDays, setGrantDays] = useState("30");

  useEffect(() => {
    const plans = plansQuery.data;
    if (!plans?.length) return;
    const next: Record<string, Partial<SubscriptionPlanFromApi>> = {};
    for (const p of plans) {
      next[p.key] = { ...p };
    }
    setPlanDrafts(next);
  }, [plansQuery.data]);

  const savePlanMut = useMutation({
    mutationFn: (key: SubscriptionPlanFromApi["key"]) => {
      const d = planDrafts[key];
      if (!d) throw new Error("Plano não encontrado.");
      return updateAdminSubscriptionPlan(key, {
        name: d.name,
        metal_label: d.metal_label ?? undefined,
        monthly_price_cents: d.monthly_price_cents,
        annual_price_cents: d.annual_price_cents,
        daily_bico_access_limit: d.daily_bico_access_limit,
        search_radius_km: d.search_radius_km,
        can_search_people: d.can_search_people,
        can_search_bicos_by_title: d.can_search_bicos_by_title,
        bico_search_per_page: d.bico_search_per_page,
        bico_search_max_pages: d.bico_search_max_pages,
        max_search_keywords: d.max_search_keywords,
      });
    },
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ["admin-subscription-plans"] });
      void qc.invalidateQueries({ queryKey: ["subscription-plans"] });
      toast.success("Plano atualizado.");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao salvar."),
  });

  const grantSubMut = useMutation({
    mutationFn: () => adminGrantSubscription(grantEmail.trim(), grantTier, Number(grantDays)),
    onSuccess: (res) => {
      toast.success(`${res.data.user.subscription.tier_name} concedido a ${res.data.user.email}.`);
      setGrantEmail("");
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao conceder plano."),
  });

  const revokeSubMut = useMutation({
    mutationFn: () => adminRevokeSubscription(grantEmail.trim()),
    onSuccess: (res) => {
      toast.success(`Plano removido de ${res.data.user.email}.`);
    },
    onError: (e) => toast.error(e instanceof Error ? e.message : "Falha ao remover plano."),
  });

  const updateDraft = (key: string, field: string, value: string | boolean) => {
    setPlanDrafts((prev) => {
      const cur = prev[key] ?? {};
      if (field === "can_search_people" || field === "can_search_bicos_by_title") {
        return { ...prev, [key]: { ...cur, [field]: value === true || value === "true" } };
      }
      if (field === "daily_bico_access_limit" || field === "search_radius_km") {
        const v = value === "" ? null : Number(value);
        return { ...prev, [key]: { ...cur, [field]: v } };
      }
      if (field === "bico_search_per_page" || field === "bico_search_max_pages" || field === "max_search_keywords") {
        return { ...prev, [key]: { ...cur, [field]: Number(value) || 0 } };
      }
      if (field === "monthly_price_cents" || field === "annual_price_cents") {
        return { ...prev, [key]: { ...cur, [field]: Number(value) } };
      }
      return { ...prev, [key]: { ...cur, [field]: value } };
    });
  };

  if (me.data && me.data.is_admin !== true) return null;

  return (
    <div className="min-h-screen bg-background">
      <AppHeader />
      <main className="mx-auto max-w-5xl px-3 py-6 sm:px-4 sm:py-8">
        <div className="mb-6">
          <h1 className="text-2xl font-bold tracking-tight">Backoffice</h1>
          <p className="mt-1 text-sm text-muted-foreground">
            Moderação, equipe e configuração dos planos (Grátis, Biquinho, Bicudo, Bicão).
          </p>
        </div>

        <div className="mb-6 flex flex-wrap gap-2">
          <button
            type="button"
            onClick={() => setTab("moderacao")}
            className={`rounded-full border px-4 py-2 text-sm font-medium ${
              tab === "moderacao"
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border text-muted-foreground"
            }`}
          >
            Moderação
          </button>
          <button
            type="button"
            onClick={() => setTab("precos")}
            className={`rounded-full border px-4 py-2 text-sm font-medium ${
              tab === "precos"
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border text-muted-foreground"
            }`}
          >
            Planos
          </button>
        </div>

        {tab === "precos" ? (
          <div className="space-y-6">
            {(plansQuery.data ?? []).map((plan) => {
              const d = planDrafts[plan.key] ?? plan;
              return (
                <section key={plan.key} className="rounded-xl border border-border bg-card p-6 shadow-sm">
                  <h2 className="font-display text-lg font-semibold">
                    {plan.name}
                    {plan.metal_label ? (
                      <span className="ml-2 text-sm font-normal text-muted-foreground">({plan.metal_label})</span>
                    ) : null}
                  </h2>
                  <p className="mt-1 text-xs text-muted-foreground">Chave: {plan.key}</p>
                  <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                    <div>
                      <label className="text-sm font-medium">Nome exibido</label>
                      <Input className="mt-1" value={d.name ?? ""} onChange={(e) => updateDraft(plan.key, "name", e.target.value)} />
                    </div>
                    <div>
                      <label className="text-sm font-medium">Bicos novos / dia</label>
                      <Input
                        type="number"
                        min={0}
                        className="mt-1"
                        placeholder="vazio = ilimitado"
                        value={d.daily_bico_access_limit ?? ""}
                        onChange={(e) => updateDraft(plan.key, "daily_bico_access_limit", e.target.value)}
                      />
                    </div>
                    <div>
                      <label className="text-sm font-medium">Raio (km)</label>
                      <Input
                        type="number"
                        min={1}
                        className="mt-1"
                        placeholder="vazio = ilimitado"
                        value={d.search_radius_km ?? ""}
                        onChange={(e) => updateDraft(plan.key, "search_radius_km", e.target.value)}
                      />
                    </div>
                    {!plan.is_free ? (
                      <>
                        <div>
                          <label className="text-sm font-medium">Mensal (centavos)</label>
                          <Input
                            type="number"
                            min={0}
                            className="mt-1"
                            value={d.monthly_price_cents ?? 0}
                            onChange={(e) => updateDraft(plan.key, "monthly_price_cents", e.target.value)}
                          />
                        </div>
                        <div>
                          <label className="text-sm font-medium">Anual (centavos)</label>
                          <Input
                            type="number"
                            min={0}
                            className="mt-1"
                            value={d.annual_price_cents ?? 0}
                            onChange={(e) => updateDraft(plan.key, "annual_price_cents", e.target.value)}
                          />
                        </div>
                      </>
                    ) : null}
                    <div className="flex items-end gap-2">
                      <label className="flex items-center gap-2 text-sm font-medium">
                        <input
                          type="checkbox"
                          checked={d.can_search_bicos_by_title === true}
                          onChange={(e) => updateDraft(plan.key, "can_search_bicos_by_title", e.target.checked)}
                        />
                        Busca de bicos por nome
                      </label>
                    </div>
                    <div>
                      <label className="text-sm font-medium">Resultados por página</label>
                      <Input
                        type="number"
                        min={1}
                        className="mt-1"
                        value={d.bico_search_per_page ?? 5}
                        onChange={(e) => updateDraft(plan.key, "bico_search_per_page", e.target.value)}
                      />
                    </div>
                    <div>
                      <label className="text-sm font-medium">Máx. páginas de busca</label>
                      <Input
                        type="number"
                        min={1}
                        className="mt-1"
                        value={d.bico_search_max_pages ?? 6}
                        onChange={(e) => updateDraft(plan.key, "bico_search_max_pages", e.target.value)}
                      />
                    </div>
                    <div>
                      <label className="text-sm font-medium">Máx. palavras-chave no perfil</label>
                      <Input
                        type="number"
                        min={0}
                        max={50}
                        className="mt-1"
                        value={d.max_search_keywords ?? 0}
                        onChange={(e) => updateDraft(plan.key, "max_search_keywords", e.target.value)}
                      />
                    </div>
                    <div className="flex items-end gap-2">
                      <label className="flex items-center gap-2 text-sm font-medium">
                        <input
                          type="checkbox"
                          checked={d.can_search_people === true}
                          onChange={(e) => updateDraft(plan.key, "can_search_people", e.target.checked)}
                        />
                        Busca de profissionais (Ouro)
                      </label>
                    </div>
                  </div>
                  <Button
                    className="mt-4 rounded-full"
                    disabled={savePlanMut.isPending}
                    onClick={() => savePlanMut.mutate(plan.key)}
                  >
                    {savePlanMut.isPending ? "Salvando…" : `Salvar ${plan.name}`}
                  </Button>
                </section>
              );
            })}

            <section className="rounded-xl border border-border bg-card p-6 shadow-sm">
              <h2 className="font-display text-lg font-semibold">Conceder plano manualmente</h2>
              <p className="mt-1 text-sm text-muted-foreground">
                Para sócios, equipe ou cortesias. O utilizador precisa já ter conta no Bicano.
              </p>
              <form
                className="mt-4 grid gap-4 sm:grid-cols-2"
                onSubmit={(e) => {
                  e.preventDefault();
                  if (!grantEmail.trim()) {
                    toast.error("Informe o e-mail.");
                    return;
                  }
                  grantSubMut.mutate();
                }}
              >
                <div className="sm:col-span-2">
                  <label className="text-sm font-medium">E-mail do utilizador</label>
                  <Input
                    type="email"
                    className="mt-1"
                    placeholder="socio@email.com"
                    value={grantEmail}
                    onChange={(e) => setGrantEmail(e.target.value)}
                  />
                </div>
                <div>
                  <label className="text-sm font-medium">Plano</label>
                  <select
                    className="mt-1 flex h-10 w-full rounded-md border border-input bg-background px-3 text-sm"
                    value={grantTier}
                    onChange={(e) => setGrantTier(e.target.value as "biquinho" | "bicudo" | "bicao")}
                  >
                    <option value="biquinho">Biquinho (Bronze)</option>
                    <option value="bicudo">Bicudo (Prata)</option>
                    <option value="bicao">Bicão (Ouro)</option>
                  </select>
                </div>
                <div>
                  <label className="text-sm font-medium">Duração (dias)</label>
                  <Input
                    type="number"
                    min={1}
                    className="mt-1"
                    value={grantDays}
                    onChange={(e) => setGrantDays(e.target.value)}
                  />
                </div>
                <div className="flex flex-col justify-end gap-2 sm:col-span-2 sm:flex-row">
                  <Button type="submit" disabled={grantSubMut.isPending} className="rounded-full">
                    {grantSubMut.isPending ? "Concedendo…" : "Conceder plano"}
                  </Button>
                  <Button
                    type="button"
                    variant="outline"
                    className="rounded-full"
                    disabled={revokeSubMut.isPending || !grantEmail.trim()}
                    onClick={() => revokeSubMut.mutate()}
                  >
                    {revokeSubMut.isPending ? "Removendo…" : "Remover plano pago"}
                  </Button>
                </div>
              </form>
            </section>
          </div>
        ) : (
          <>
        <div className="mb-5 flex flex-wrap gap-2">
          {STATUS_FILTERS.map((f) => {
            const active = status === f.value;
            const badge = f.value ? counts[f.value] : undefined;
            return (
              <button
                key={f.value || "all"}
                onClick={() => setStatus(f.value)}
                className={`rounded-full border px-4 py-2 text-sm font-medium transition-colors ${
                  active
                    ? "border-primary bg-primary text-primary-foreground"
                    : "border-border bg-background text-muted-foreground hover:bg-accent"
                }`}
              >
                {f.label}
                {typeof badge === "number" && badge > 0 ? ` (${badge})` : ""}
              </button>
            );
          })}
        </div>

        {reportsQuery.isLoading ? (
          <p className="text-sm text-muted-foreground">Carregando denúncias…</p>
        ) : reports.length === 0 ? (
          <div className="rounded-xl border border-dashed border-border p-10 text-center">
            <p className="text-sm text-muted-foreground">Nenhuma denúncia neste filtro.</p>
          </div>
        ) : (
          <ul className="space-y-3">
            {reports.map((r) => (
              <li key={r.id} className="rounded-xl border border-border bg-card p-4 shadow-sm">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="rounded-full bg-muted px-2.5 py-0.5 text-xs font-medium">
                        {STATUS_LABELS[r.status]}
                      </span>
                      <span className="text-xs text-muted-foreground">
                        {new Date(r.inserted_at).toLocaleString("pt-BR")}
                      </span>
                    </div>
                    <p className="mt-2 font-semibold">{r.reason}</p>
                    {r.details && (
                      <p className="mt-1 whitespace-pre-wrap text-sm text-muted-foreground">
                        {r.details}
                      </p>
                    )}
                  </div>
                </div>

                <div className="mt-3 grid gap-2 text-sm sm:grid-cols-2">
                  <div className="rounded-lg bg-muted/50 p-3">
                    <p className="text-xs uppercase tracking-wide text-muted-foreground">Denunciado</p>
                    <p className="font-medium">
                      {r.reported_user?.name || "—"}
                      {r.reported_user?.deleted ? " (removido)" : ""}
                    </p>
                    <p className="text-xs text-muted-foreground">{r.reported_user?.email || "—"}</p>
                  </div>
                  <div className="rounded-lg bg-muted/50 p-3">
                    <p className="text-xs uppercase tracking-wide text-muted-foreground">Denunciante</p>
                    <p className="font-medium">{r.reporter?.name || "—"}</p>
                    <p className="text-xs text-muted-foreground">{r.reporter?.email || "—"}</p>
                  </div>
                </div>

                <div className="mt-4 flex flex-wrap gap-2">
                  {r.status !== "reviewing" && (
                    <Button
                      variant="outline"
                      size="sm"
                      disabled={statusMut.isPending}
                      onClick={() => statusMut.mutate({ id: r.id, next: "reviewing" })}
                    >
                      Marcar em análise
                    </Button>
                  )}
                  {r.status !== "dismissed" && (
                    <Button
                      variant="outline"
                      size="sm"
                      disabled={statusMut.isPending}
                      onClick={() => statusMut.mutate({ id: r.id, next: "dismissed" })}
                    >
                      Descartar
                    </Button>
                  )}
                  {r.status !== "actioned" && (
                    <Button
                      variant="outline"
                      size="sm"
                      disabled={statusMut.isPending}
                      onClick={() => statusMut.mutate({ id: r.id, next: "actioned" })}
                    >
                      Marcar resolvida
                    </Button>
                  )}
                  {!r.reported_user?.deleted && (
                    <Button
                      variant="destructive"
                      size="sm"
                      disabled={removeMut.isPending}
                      onClick={() => {
                        if (
                          window.confirm(
                            `Remover o usuário "${r.reported_user?.name || "denunciado"}"? Os dados serão anonimizados e os anúncios abertos cancelados.`
                          )
                        ) {
                          removeMut.mutate(r.id);
                        }
                      }}
                    >
                      Remover usuário
                    </Button>
                  )}
                </div>
              </li>
            ))}
          </ul>
        )}

        <section className="mt-12 rounded-xl border border-border bg-card p-4 shadow-sm">
          <h2 className="font-display text-lg font-semibold">Administradores</h2>
          <p className="mt-1 text-sm text-muted-foreground">
            Conceda acesso ao backoffice digitando o e-mail de um usuário já cadastrado. Só
            administradores enxergam esta área e este botão.
          </p>

          <form
            className="mt-4 flex flex-col gap-2 sm:flex-row"
            onSubmit={(e) => {
              e.preventDefault();
              const email = newAdminEmail.trim();
              if (!email) {
                toast.error("Informe o e-mail.");
                return;
              }
              grantMut.mutate(email);
            }}
          >
            <Input
              type="email"
              placeholder="email@dominio.com"
              value={newAdminEmail}
              onChange={(e) => setNewAdminEmail(e.target.value)}
              className="sm:max-w-xs"
            />
            <Button type="submit" disabled={grantMut.isPending} className="rounded-full">
              {grantMut.isPending ? "Concedendo…" : "Tornar admin"}
            </Button>
          </form>

          <ul className="mt-5 divide-y divide-border">
            {admins.map((a) => (
              <li key={a.id} className="flex items-center justify-between gap-3 py-3">
                <div className="min-w-0">
                  <p className="truncate font-medium">{a.name || "—"}</p>
                  <p className="truncate text-xs text-muted-foreground">{a.email}</p>
                </div>
                <Button
                  variant="outline"
                  size="sm"
                  disabled={revokeMut.isPending || a.id === me.data?.id}
                  title={a.id === me.data?.id ? "Você não pode remover seu próprio acesso." : undefined}
                  onClick={() => {
                    if (window.confirm(`Remover o acesso de admin de ${a.email}?`)) {
                      revokeMut.mutate(a.id);
                    }
                  }}
                >
                  Remover
                </Button>
              </li>
            ))}
            {admins.length === 0 && !adminsQuery.isLoading && (
              <li className="py-3 text-sm text-muted-foreground">Nenhum admin cadastrado ainda.</li>
            )}
          </ul>
        </section>
          </>
        )}
      </main>
    </div>
  );
}
