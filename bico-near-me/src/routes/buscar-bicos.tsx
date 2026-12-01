import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { JobCard } from "@/components/JobCard";
import { PlusLimitDialog } from "@/components/PlusLimitDialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { fetchMe, openChatForBico, searchBicosByTitle } from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { bicosToJobs, type Job } from "@/lib/jobs";
import { ChevronLeft, ChevronRight, Search } from "lucide-react";
import { toast } from "sonner";

const DEFAULT_VIEW = { lat: -23.561414, lng: -46.655881 };

type SearchParams = { q?: string; page?: number };

export const Route = createFileRoute("/buscar-bicos")({
  validateSearch: (search: Record<string, unknown>): SearchParams => ({
    q: typeof search.q === "string" ? search.q : "",
    page: typeof search.page === "number" ? search.page : Number(search.page) || 1,
  }),
  beforeLoad: () => requireAuth("/buscar-bicos"),
  head: () => ({
    meta: [{ title: "Buscar bicos — Bicano" }],
  }),
  component: BuscarBicosScreen,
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

function BuscarBicosScreen() {
  useRedirectIfUnauthenticated();
  const navigate = useNavigate({ from: "/buscar-bicos" });
  const { q: urlQ = "", page = 1 } = Route.useSearch();
  const [input, setInput] = useState(urlQ);
  const [plusLimitOpen, setPlusLimitOpen] = useState(false);
  const viewer = useViewerCoords();

  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });

  const perPage = me.data?.subscription?.bico_search_per_page ?? 5;
  const maxPages = me.data?.subscription?.bico_search_max_pages ?? 6;
  const maxResults = perPage * maxPages;

  useEffect(() => {
    setInput(urlQ);
  }, [urlQ]);

  const search = useQuery({
    queryKey: ["bicos-search", urlQ, page, viewer.lat, viewer.lng],
    queryFn: async () =>
      (
        await searchBicosByTitle({
          q: urlQ,
          page,
          lat: viewer.lat,
          lng: viewer.lng,
          unlimitedRadius: true,
        })
      ).data,
    enabled: Boolean(urlQ.trim()) && me.data?.subscription?.can_search_bicos_by_title === true,
  });

  const openChat = useMutation({
    mutationFn: ({ bicoId, lockPin }: { bicoId: string; lockPin?: boolean }) =>
      openChatForBico(bicoId, { lockPin }),
  });

  const jobs = useMemo(() => bicosToJobs(search.data?.bicos ?? []), [search.data?.bicos]);

  if (me.data && me.data.subscription?.can_search_bicos_by_title !== true) {
    return (
      <div className="min-h-screen bg-background">
        <AppHeader />
        <main className="mx-auto max-w-lg px-4 py-16 text-center">
          <h1 className="font-display text-2xl font-bold">Busca por nome</h1>
          <p className="mt-3 text-muted-foreground">
            Disponível a partir do plano Bicudo (Prata). Busque bicos como &quot;eletricista&quot; e veja os mais
            próximos.
          </p>
          <Button asChild className="mt-6 rounded-full">
            <Link to="/plus">Ver planos</Link>
          </Button>
        </main>
      </div>
    );
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const q = input.trim();
    if (!q) return;
    void navigate({ search: { q, page: 1 } });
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
      if (lockPin) toast.success("Chat aberto e pin reservado para você este mês.");
      void navigate({ to: "/chat", search: { conversationId: result.data.conversation.id } });
    } catch (e) {
      const msg = e instanceof Error ? e.message : "";
      if (msg === "subscription_chat_limit_reached" || msg === "plus_chat_limit_reached") {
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
      toast.error(msg === "forbidden" ? "Você não pode abrir chat para esse bico." : "Não foi possível abrir o chat.");
    }
  };

  const canLockPin = (me.data?.subscription?.monthly_pin_reservations_remaining ?? 0) > 0;

  const pagination = search.data?.pagination;

  return (
    <div className="min-h-screen bg-background">
      <PlusLimitDialog open={plusLimitOpen} onOpenChange={setPlusLimitOpen} subscription={me.data?.subscription} />
      <AppHeader />
      <main className="mx-auto max-w-3xl px-4 py-8">
        <div className="rounded-3xl border border-border bg-gradient-to-br from-primary/10 via-card to-card p-6 shadow-sm">
          <h1 className="font-display text-3xl font-bold tracking-tight">Buscar bicos</h1>
          <p className="mt-2 text-sm text-muted-foreground">
            Digite o tipo de serviço — ex: eletricista, pintor, frete. Mostramos os{" "}
            <strong>mais próximos</strong> de você, {perPage} por página (até {maxResults} no total), sem limite
            de distância.
          </p>

          <form onSubmit={handleSubmit} className="relative mt-5">
            <Search className="pointer-events-none absolute left-4 top-1/2 h-5 w-5 -translate-y-1/2 text-muted-foreground" />
            <Input
              value={input}
              onChange={(e) => setInput(e.target.value)}
              placeholder="Ex: eletricista, mudança, design…"
              className="h-12 rounded-full border-primary/20 bg-background pl-12 pr-28 text-base shadow-inner"
            />
            <Button type="submit" className="absolute right-1.5 top-1.5 h-9 rounded-full px-5">
              Buscar
            </Button>
          </form>
        </div>

        {urlQ ? (
          <div className="mt-8 space-y-3">
            {search.isLoading ? (
              <p className="text-sm text-muted-foreground">Buscando bicos…</p>
            ) : jobs.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-border p-10 text-center text-sm text-muted-foreground">
                Nenhum bico aberto com &quot;{urlQ}&quot; no título.
              </div>
            ) : (
              jobs.map((job) => (
                <div key={job.id}>
                  <JobCard job={job} />
                  <Button
                    className="mt-2 w-full rounded-full"
                    disabled={openChat.isPending || job.ownerId === me.data?.id || job.acceptingApplications === false}
                    onClick={() => void handleOpenChat(job)}
                  >
                    {openChat.isPending ? "Abrindo…" : job.acceptingApplications === false ? "Candidaturas fechadas" : "Abrir chat"}
                  </Button>
                  {canLockPin && job.acceptingApplications !== false && job.ownerId !== me.data?.id ? (
                    <Button
                      variant="outline"
                      className="mt-2 w-full rounded-full border-amber-500/40"
                      disabled={openChat.isPending}
                      onClick={() => void handleOpenChat(job, true)}
                    >
                      Travar pin (1×/mês)
                    </Button>
                  ) : null}
                </div>
              ))
            )}

            {pagination && pagination.total_pages > 1 ? (
              <div className="flex items-center justify-center gap-2 pt-4">
                <Button
                  variant="outline"
                  size="icon"
                  className="rounded-full"
                  disabled={!pagination.has_prev}
                  onClick={() => void navigate({ search: { q: urlQ, page: Math.max(1, page - 1) } })}
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                {Array.from({ length: pagination.total_pages }, (_, i) => i + 1).map((p) => (
                  <Button
                    key={p}
                    variant={p === page ? "default" : "outline"}
                    size="sm"
                    className="min-w-9 rounded-full"
                    onClick={() => void navigate({ search: { q: urlQ, page: p } })}
                  >
                    {p}
                  </Button>
                ))}
                <Button
                  variant="outline"
                  size="icon"
                  className="rounded-full"
                  disabled={!pagination.has_next}
                  onClick={() => void navigate({ search: { q: urlQ, page: page + 1 } })}
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            ) : null}
          </div>
        ) : null}
      </main>
    </div>
  );
}
