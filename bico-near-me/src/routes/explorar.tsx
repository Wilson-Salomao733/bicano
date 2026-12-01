import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { ExploreMapPanel } from "@/components/ExploreMapPanel";
import { JobCard } from "@/components/JobCard";
import { CategoryFilter } from "@/components/CategoryFilter";
import { Job, JobCategory, categoryMeta, formatPrice, bicosToJobs } from "@/lib/jobs";
import { fetchMe, fetchNearbyBicos, openChatForBico, searchBicosByTitle } from "@/lib/api";
import { PlusLimitDialog } from "@/components/PlusLimitDialog";
import { PlanUpgradeDialog } from "@/components/PlanUpgradeDialog";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { Button } from "@/components/ui/button";
import { Plus, SlidersHorizontal, X, Star, MapPin, Clock } from "lucide-react";
import { toast } from "sonner";

const DEFAULT_VIEW = { lat: -23.561414, lng: -46.655881 };

export const Route = createFileRoute("/explorar")({
  beforeLoad: () => requireAuth("/explorar"),
  head: () => ({
    meta: [
      { title: "Bicano — Bicos e trabalhos informais perto de você" },
      { name: "description", content: "Encontre oportunidades de trabalho informal próximas em tempo real." },
    ],
  }),
  component: ExploreScreen,
});

function useViewerCoords() {
  const [coords, setCoords] = useState(DEFAULT_VIEW);

  useEffect(() => {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition(
      (p) => setCoords({ lat: p.coords.latitude, lng: p.coords.longitude }),
      () => {},
      { maximumAge: 120_000, timeout: 15_000 }
    );
  }, []);

  return coords;
}

function ExploreScreen() {
  useRedirectIfUnauthenticated();
  const navigate = useNavigate({ from: "/explorar" });
  const viewer = useViewerCoords();
  const openChat = useMutation({
    mutationFn: ({ bicoId, lockPin }: { bicoId: string; lockPin?: boolean }) =>
      openChatForBico(bicoId, { lockPin }),
  });
  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });

  const [category, setCategory] = useState<JobCategory | "todos">("todos");
  const [selected, setSelected] = useState<string | null>(null);
  const [plusLimitOpen, setPlusLimitOpen] = useState(false);
  const [upgradeOpen, setUpgradeOpen] = useState(false);
  const [titleInput, setTitleInput] = useState("");
  const [titleQuery, setTitleQuery] = useState("");
  const center = viewer;
  const geoSource = "gps";

  const radiusKm = me.data?.subscription?.search_radius_km ?? 15;
  const canSearchByTitle = me.data?.subscription?.can_search_bicos_by_title === true;

  const nearby = useQuery({
    queryKey: ["bicos", center.lat, center.lng, radiusKm],
    queryFn: async () => (await fetchNearbyBicos(center.lat, center.lng, radiusKm)).data.bicos,
  });

  const titleSearch = useQuery({
    queryKey: ["bicos-title-inline", center.lat, center.lng, titleQuery, radiusKm],
    queryFn: async () =>
      (
        await searchBicosByTitle({
          lat: center.lat,
          lng: center.lng,
          q: titleQuery,
          page: 1,
          radiusKm,
        })
      ).data,
    enabled: Boolean(titleQuery.trim()) && canSearchByTitle,
  });

  const jobs = useMemo(() => {
    if (!titleQuery.trim()) {
      return bicosToJobs(nearby.data ?? []);
    }
    if (canSearchByTitle && titleSearch.data) {
      return bicosToJobs(titleSearch.data.bicos);
    }
    const q = titleQuery.toLowerCase();
    return bicosToJobs(nearby.data ?? []).filter((j) => j.title.toLowerCase().includes(q));
  }, [titleQuery, canSearchByTitle, titleSearch.data, nearby.data]);

  const filtered = useMemo(
    () => (category === "todos" ? jobs : jobs.filter((j) => j.category === category)),
    [category, jobs]
  );

  const listJobs = titleQuery.trim() ? filtered : filtered.slice(0, 10);
  const selectedJob = filtered.find((j) => j.id === selected) ?? null;
  const searchingBicos = titleQuery.trim() ? titleSearch.isFetching : false;

  const handleTitleSearch = () => {
    const q = titleInput.trim();
    setTitleQuery(q);
    setSelected(null);
    if (q && !canSearchByTitle) {
      setUpgradeOpen(true);
    }
  };

  const handleOpenChat = async (job: Job, lockPin = false) => {
    if (job.ownerId === me.data?.id) {
      toast.error("Você não pode combinar no próprio bico.");
      return;
    }
    if (job.acceptingApplications === false && !lockPin) {
      toast.error("Este bico não está mais aceitando candidatos.");
      return;
    }

    try {
      const result = await openChat.mutateAsync({ bicoId: job.id, lockPin });
      const conversationId = result.data.conversation.id;
      if (lockPin) toast.success("Chat aberto e pin reservado para você este mês.");
      navigate({ to: "/chat", search: { conversationId } });
    } catch (e) {
      const msg = e instanceof Error ? e.message : "";
      if (msg === "plus_chat_limit_reached" || msg === "subscription_chat_limit_reached") {
        setPlusLimitOpen(true);
        return;
      }
      if (msg === "pin_reservation_limit_reached") {
        toast.error("Você já reservou um pin este mês.");
        return;
      }
      if (msg === "bico_applications_closed") {
        toast.error("Este bico não está mais aceitando candidatos.");
        return;
      }
      if (msg === "subscription_bico_search_forbidden") {
        setUpgradeOpen(true);
        return;
      }
      toast.error(
        msg === "forbidden" ? "Você não pode abrir chat para esse bico." : "Nao foi possivel abrir o chat desse bico."
      );
    }
  };

  const canLockPin =
    (me.data?.subscription?.monthly_pin_reservations_remaining ?? 0) > 0;

  return (
    <div className="flex min-h-screen flex-col bg-background">
      <PlusLimitDialog open={plusLimitOpen} onOpenChange={setPlusLimitOpen} subscription={me.data?.subscription} />
      <PlanUpgradeDialog
        open={upgradeOpen}
        onOpenChange={setUpgradeOpen}
        reason="bico_search"
        subscription={me.data?.subscription}
      />
      <AppHeader />

      <section className="border-b border-border bg-gradient-to-br from-accent/40 via-background to-background">
        <div className="mx-auto max-w-7xl px-4 py-8 md:py-10">
          <div className="flex flex-col gap-3 md:flex-row md:items-end md:justify-between">
            <div className="group">
              <span className="inline-flex items-center gap-1.5 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold uppercase tracking-wider text-primary transition-all duration-300 group-hover:bg-primary/20 group-hover:shadow-glow">
                <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-primary" />
                {nearby.isLoading || titleSearch.isLoading
                  ? "Carregando bicos…"
                  : titleQuery.trim()
                    ? `${filtered.length} bicos para "${titleQuery}"`
                    : `${filtered.length} bicos no mapa`}
              </span>
              <h1 className="mt-3 font-display text-3xl font-bold tracking-tight transition-transform duration-300 group-hover:-translate-y-0.5 md:text-4xl">
                O bico do dia <br className="md:hidden" />
                <span className="text-primary">tá no mapa.</span>
              </h1>
            </div>
            <Button size="lg" className="gap-2 rounded-full shadow-glow transition-all duration-300 hover:-translate-y-1 hover:shadow-[0_10px_30px_-10px_hsl(var(--primary)/0.6)]" asChild>
              <Link to="/publicar">
                <Plus className="h-4 w-4 transition-transform duration-300 group-hover:rotate-90" /> Postar um bico
              </Link>
            </Button>
          </div>

          <div className="mt-6">
            <CategoryFilter active={category} onChange={setCategory} />
          </div>
        </div>
      </section>

      <section className="mx-auto w-full max-w-7xl flex-1 px-4 py-6">
        <div className="flex flex-col gap-5 xl:flex-row xl:items-stretch xl:gap-6">
          <div className="flex min-h-[min(70vh,700px)] flex-1 flex-col overflow-hidden rounded-3xl border border-border bg-card shadow-xl ring-1 ring-border/50">
            <ExploreMapPanel
              viewerCenter={center}
              geoSource={geoSource}
              jobs={filtered}
              selectedId={selected}
              onSelect={setSelected}
              bicoTitleQuery={titleInput}
              onBicoTitleQueryChange={setTitleInput}
              onBicoTitleSearch={handleTitleSearch}
              searchingBicos={searchingBicos}
              overlay={
                selectedJob ? (
                  <SelectedJobPopover
                    job={selectedJob}
                    onClose={() => setSelected(null)}
                    onAccept={() => handleOpenChat(selectedJob)}
                    onLockPin={() => handleOpenChat(selectedJob, true)}
                    canLockPin={canLockPin}
                    isAccepting={openChat.isPending}
                  />
                ) : null
              }
            />
          </div>

          <aside className="flex w-full shrink-0 flex-col gap-3 xl:w-[400px] xl:max-w-[400px]">
            <div className="flex items-center justify-between">
              <h2 className="font-display text-lg font-semibold">
                {titleQuery.trim() ? `Resultados · "${titleQuery}"` : "Próximos a você"}
              </h2>
              {titleQuery.trim() ? (
                <button
                  type="button"
                  className="text-xs font-medium text-muted-foreground hover:text-foreground"
                  onClick={() => {
                    setTitleInput("");
                    setTitleQuery("");
                    setSelected(null);
                  }}
                >
                  Limpar busca
                </button>
              ) : (
                <button type="button" className="group inline-flex items-center gap-1.5 rounded-full border border-border bg-card px-3 py-1.5 text-xs font-medium transition-all duration-200 hover:-translate-y-0.5 hover:border-primary/40 hover:bg-accent hover:shadow-card">
                  <SlidersHorizontal className="h-3.5 w-3.5 transition-transform duration-300 group-hover:rotate-180" /> Filtros
                </button>
              )}
            </div>
            <div className="flex max-h-[640px] flex-col gap-3 overflow-y-auto px-1 py-2 pr-2 lg:max-h-[640px]">
              {!nearby.isLoading &&
                !titleSearch.isLoading &&
                listJobs.map((j) => (
                  <div key={j.id} className="rounded-2xl">
                    <JobCard job={j} active={j.id === selected} onClick={() => setSelected(j.id)} />
                    <div className="mt-2 flex flex-col gap-2 px-1">
                      <Button
                        type="button"
                        size="sm"
                        className="w-full rounded-full"
                        disabled={openChat.isPending || j.ownerId === me.data?.id || j.acceptingApplications === false}
                        onClick={() => void handleOpenChat(j)}
                      >
                        {openChat.isPending ? "Abrindo..." : j.acceptingApplications === false ? "Candidaturas fechadas" : "Abrir chat"}
                      </Button>
                      {canLockPin && j.acceptingApplications !== false && j.ownerId !== me.data?.id ? (
                        <Button
                          type="button"
                          size="sm"
                          variant="outline"
                          className="w-full rounded-full border-amber-500/40 text-amber-700 dark:text-amber-300"
                          disabled={openChat.isPending}
                          onClick={() => void handleOpenChat(j, true)}
                        >
                          Travar pin (1×/mês)
                        </Button>
                      ) : null}
                    </div>
                  </div>
                ))}
              {(nearby.isLoading || titleSearch.isLoading) && (
                <div className="rounded-2xl border border-dashed border-border bg-card/50 p-8 text-center text-sm text-muted-foreground">
                  Buscando bicos…
                </div>
              )}
              {!nearby.isLoading && !titleSearch.isLoading && filtered.length === 0 && (
                <div className="rounded-2xl border border-dashed border-border bg-card/50 p-8 text-center text-sm text-muted-foreground">
                  {titleQuery.trim()
                    ? `Nenhum bico com "${titleQuery}" perto de você.`
                    : "Nenhum bico nessa área ou categoria."}
                </div>
              )}
            </div>
          </aside>
        </div>
      </section>
    </div>
  );
}

function SelectedJobPopover({
  job,
  onClose,
  onAccept,
  onLockPin,
  canLockPin,
  isAccepting,
}: {
  job: Job;
  onClose: () => void;
  onAccept: () => void;
  onLockPin: () => void;
  canLockPin: boolean;
  isAccepting: boolean;
}) {
  const meta = categoryMeta[job.category];
  return (
    <div className="rounded-2xl border border-border bg-card/95 p-4 shadow-glow backdrop-blur-xl">
      <div className="flex items-start gap-3">
        <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-xl" style={{ background: `color-mix(in oklab, ${meta.color} 20%, transparent)` }}>
          {meta.emoji}
        </div>
        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-2">
            <h3 className="font-display text-base font-semibold leading-tight">{job.title}</h3>
            <button type="button" onClick={onClose} className="-mr-1 -mt-1 rounded-full p-1 text-muted-foreground hover:bg-accent">
              <X className="h-4 w-4" />
            </button>
          </div>
          <p className="text-xs text-muted-foreground">
            <span className="inline-flex items-center gap-1.5">
              {job.posterAvatarUrl ? (
                <img src={job.posterAvatarUrl} alt={job.poster} className="h-5 w-5 rounded-full object-cover" />
              ) : (
                <span className="h-5 w-5 rounded-full bg-muted" />
              )}
              {job.poster}
            </span>
            {job.posterRating != null && <> · <Star className="mb-0.5 inline h-3 w-3 fill-warning text-warning" /> {job.posterRating}</>}
          </p>
          <div className="mt-2 flex items-center gap-3 text-xs text-muted-foreground">
            <span className="inline-flex items-center gap-1"><MapPin className="h-3 w-3" />{job.distanceKm != null ? `${job.distanceKm} km` : job.address}</span>
            <span className="inline-flex items-center gap-1"><Clock className="h-3 w-3" />{job.postedAt}</span>
          </div>
          <p className="mt-2 line-clamp-2 text-xs text-muted-foreground">{job.description}</p>
        </div>
      </div>
      <div className="mt-3 flex flex-col gap-2 border-t border-border pt-3">
        <div className="flex items-center justify-between gap-2">
          <div>
            <div className="text-[10px] uppercase tracking-wider text-muted-foreground">Pagamento</div>
            <div className="font-display text-xl font-bold text-primary">{formatPrice(job)}</div>
          </div>
          <Button
            className="gap-1 rounded-full shadow-glow"
            onClick={onAccept}
            disabled={isAccepting || job.acceptingApplications === false}
          >
            {isAccepting ? "Abrindo chat..." : job.acceptingApplications === false ? "Candidaturas fechadas" : "Abrir chat"}
          </Button>
        </div>
        {canLockPin && job.acceptingApplications !== false ? (
          <Button
            variant="outline"
            className="w-full rounded-full border-amber-500/40 text-amber-700 dark:text-amber-300"
            onClick={onLockPin}
            disabled={isAccepting}
          >
            Travar pin (1×/mês)
          </Button>
        ) : null}
      </div>
    </div>
  );
}
