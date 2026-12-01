import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { fetchMe, openChatWithProfessional, searchProfessionals } from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { displayInitialLetter } from "@/lib/display-initial";
import { ChevronLeft, ChevronRight, Search, Star } from "lucide-react";
import { PlanUpgradeDialog } from "@/components/PlanUpgradeDialog";
import { toast } from "sonner";

type SearchParams = { q?: string; page?: number };

export const Route = createFileRoute("/buscar-profissionais")({
  validateSearch: (search: Record<string, unknown>): SearchParams => ({
    q: typeof search.q === "string" ? search.q : "",
    page: typeof search.page === "number" ? search.page : Number(search.page) || 1,
  }),
  beforeLoad: () => requireAuth("/buscar-profissionais"),
  head: () => ({
    meta: [{ title: "Buscar profissionais — Bicano" }],
  }),
  component: BuscarProfissionaisScreen,
});

function BuscarProfissionaisScreen() {
  useRedirectIfUnauthenticated();
  const navigate = useNavigate({ from: "/buscar-profissionais" });
  const { q: urlQ = "", page = 1 } = Route.useSearch();
  const [input, setInput] = useState(urlQ);
  const [upgradeOpen, setUpgradeOpen] = useState(false);
  const [coords, setCoords] = useState<{ lat: number; lng: number } | null>(null);
  const [locating, setLocating] = useState(true);

  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });

  useEffect(() => {
    setInput(urlQ);
  }, [urlQ]);

  useEffect(() => {
    let cancelled = false;
    if (!navigator.geolocation) {
      setLocating(false);
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        if (!cancelled) {
          setCoords({ lat: pos.coords.latitude, lng: pos.coords.longitude });
          setLocating(false);
        }
      },
      () => {
        if (!cancelled) {
          setCoords(null);
          setLocating(false);
          toast.error("Ative a localização para buscar profissionais num raio de 50 km.");
        }
      },
      { enableHighAccuracy: true, timeout: 15000 }
    );
    return () => {
      cancelled = true;
    };
  }, []);

  const search = useQuery({
    queryKey: ["professionals-search", urlQ, page, coords?.lat, coords?.lng],
    queryFn: async () => {
      if (!coords) throw new Error("location_required");
      return (await searchProfessionals({ q: urlQ, page, lat: coords.lat, lng: coords.lng })).data;
    },
    enabled:
      Boolean(urlQ.trim()) && me.data?.subscription?.can_search_people === true && coords != null,
  });

  const openChat = useMutation({
    mutationFn: (workerId: string) => openChatWithProfessional(workerId),
  });

  if (me.data && me.data.subscription?.can_search_people !== true) {
    return (
      <div className="min-h-screen bg-background">
        <AppHeader />
        <main className="mx-auto max-w-lg px-4 py-16 text-center">
          <h1 className="font-display text-2xl font-bold">Busca de profissionais</h1>
          <p className="mt-3 text-muted-foreground">
            Disponível no plano Bicão (Ouro). Encontre profissionais por profissão num raio de 50
            km e chame direto no chat.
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
    if (!coords) {
      toast.error("Ative a localização para buscar profissionais próximos.");
      return;
    }
    void navigate({ search: { q, page: 1 } });
  };

  const pagination = search.data?.pagination;
  const users = search.data?.users ?? [];

  return (
    <div className="min-h-screen bg-background">
      <PlanUpgradeDialog
        open={upgradeOpen}
        onOpenChange={setUpgradeOpen}
        reason="people_search"
        subscription={me.data?.subscription}
      />
      <AppHeader />
      <main className="mx-auto max-w-3xl px-4 py-8">
        <h1 className="font-display text-3xl font-bold tracking-tight">Buscar profissionais</h1>
        <p className="mt-2 text-sm text-muted-foreground">
          Encontre profissionais por profissão num raio de 50 km. Resultados: Ouro → Prata → Bronze,
          depois os mais próximos. Exclusivo do plano Bicão.
        </p>

        <form onSubmit={handleSubmit} className="relative mt-6">
          <Search className="pointer-events-none absolute left-4 top-1/2 h-5 w-5 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={input}
            onChange={(e) => setInput(e.target.value)}
            placeholder="Profissão…"
            className="h-12 rounded-full pl-12 pr-28 text-base"
          />
          <Button type="submit" className="absolute right-1.5 top-1.5 h-9 rounded-full px-5">
            Buscar
          </Button>
        </form>

        {locating ? (
          <p className="mt-6 text-sm text-muted-foreground">Obtendo sua localização…</p>
        ) : null}

        {!locating && !coords ? (
          <p className="mt-6 text-sm text-muted-foreground">
            Ative a localização do navegador para buscar profissionais num raio de 50 km.
          </p>
        ) : null}

        {urlQ && coords ? (
          <div className="mt-8 space-y-3">
            {search.isLoading ? (
              <p className="text-sm text-muted-foreground">Buscando…</p>
            ) : users.length === 0 ? (
              <div className="rounded-2xl border border-dashed border-border p-10 text-center text-sm text-muted-foreground">
                Nenhum profissional encontrado para &quot;{urlQ}&quot; num raio de 50 km.
              </div>
            ) : (
              users.map((u) => (
                <article
                  key={u.id}
                  className="flex items-center gap-4 rounded-2xl border border-border bg-card p-4 shadow-sm transition hover:border-primary/30"
                >
                  <Link
                    to="/profissionais/$userId"
                    params={{ userId: u.id }}
                    className="flex min-w-0 flex-1 items-center gap-4"
                  >
                    {u.avatar_url ? (
                      <img src={u.avatar_url} alt="" className="h-14 w-14 shrink-0 rounded-full object-cover" />
                    ) : (
                      <span className="flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-primary/15 font-display text-lg font-semibold text-primary">
                        {displayInitialLetter(u.name, u.id)}
                      </span>
                    )}
                    <div className="min-w-0">
                      <h2 className="truncate font-display text-lg font-semibold">{u.name ?? "Profissional"}</h2>
                      {u.search_keywords && u.search_keywords.length > 0 ? (
                        <p className="mt-0.5 truncate text-xs font-medium text-primary">
                          {u.search_keywords.join(" · ")}
                        </p>
                      ) : null}
                      {u.bio ? <p className="mt-0.5 line-clamp-2 text-sm text-muted-foreground">{u.bio}</p> : null}
                      <div className="mt-1 flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
                        {u.rating_average != null ? (
                          <span className="inline-flex items-center gap-1">
                            <Star className="h-3 w-3 fill-warning text-warning" />
                            {u.rating_average} ({u.rating_count})
                          </span>
                        ) : null}
                        {u.metal_label ? (
                          <span className="rounded-full bg-muted px-2 py-0.5 font-medium">{u.metal_label}</span>
                        ) : null}
                        {u.distance_km != null ? <span>{u.distance_km} km</span> : null}
                      </div>
                    </div>
                  </Link>
                  <Button
                    className="shrink-0 rounded-full"
                    disabled={openChat.isPending || u.id === me.data?.id}
                    onClick={async () => {
                      try {
                        const res = await openChat.mutateAsync(u.id);
                        void navigate({
                          to: "/chat",
                          search: { conversationId: res.data.conversation.id },
                        });
                      } catch (e) {
                        const msg = e instanceof Error ? e.message : "";
                        if (msg === "subscription_people_search_forbidden") {
                          setUpgradeOpen(true);
                          return;
                        }
                        toast.error(msg || "Não foi possível abrir o chat.");
                      }
                    }}
                  >
                    Chamar
                  </Button>
                </article>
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
