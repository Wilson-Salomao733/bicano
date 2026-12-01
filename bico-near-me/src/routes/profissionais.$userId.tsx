import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useMutation, useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { AppHeader } from "@/components/AppHeader";
import { Button } from "@/components/ui/button";
import { fetchMe, fetchProfessionalProfile, openChatWithProfessional } from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { displayInitialLetter } from "@/lib/display-initial";
import { ArrowLeft, MessageCircle, Star } from "lucide-react";
import { PlanUpgradeDialog } from "@/components/PlanUpgradeDialog";
import { toast } from "sonner";

export const Route = createFileRoute("/profissionais/$userId")({
  beforeLoad: () => requireAuth("/explorar"),
  head: () => ({
    meta: [{ title: "Perfil do profissional — Bicano" }],
  }),
  component: ProfissionalProfileScreen,
});

function ProfissionalProfileScreen() {
  useRedirectIfUnauthenticated();
  const { userId } = Route.useParams();
  const navigate = useNavigate();

  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });

  const profile = useQuery({
    queryKey: ["professional-profile", userId],
    queryFn: async () => (await fetchProfessionalProfile(userId)).data.user,
    enabled: me.data?.subscription?.can_search_people === true,
  });

  const openChat = useMutation({
    mutationFn: () => openChatWithProfessional(userId),
  });
  const [upgradeOpen, setUpgradeOpen] = useState(false);

  if (me.data && me.data.subscription?.can_search_people !== true) {
    return (
      <div className="min-h-screen bg-background">
        <AppHeader />
        <main className="mx-auto max-w-lg px-4 py-16 text-center">
          <p className="text-muted-foreground">Perfil de profissionais disponível no plano Bicão.</p>
          <Button asChild className="mt-4 rounded-full">
            <Link to="/plus">Ver planos</Link>
          </Button>
        </main>
      </div>
    );
  }

  const u = profile.data;

  return (
    <div className="min-h-screen bg-background">
      <PlanUpgradeDialog
        open={upgradeOpen}
        onOpenChange={setUpgradeOpen}
        reason="people_search"
        subscription={me.data?.subscription}
      />
      <AppHeader />
      <main className="mx-auto max-w-2xl px-4 py-8">
        <Button variant="ghost" className="mb-4 -ml-2 rounded-full" asChild>
          <Link to="/buscar-profissionais">
            <ArrowLeft className="mr-2 h-4 w-4" />
            Voltar
          </Link>
        </Button>

        {profile.isLoading ? (
          <p className="text-sm text-muted-foreground">Carregando perfil…</p>
        ) : profile.isError || !u ? (
          <p className="text-sm text-destructive">Profissional não encontrado.</p>
        ) : (
          <div className="overflow-hidden rounded-3xl border border-border bg-card shadow-lg">
            <div className="bg-gradient-to-br from-primary/20 via-accent/30 to-card px-6 py-8">
              <div className="flex items-center gap-4">
                {u.avatar_url ? (
                  <img src={u.avatar_url} alt="" className="h-20 w-20 rounded-full object-cover ring-4 ring-background" />
                ) : (
                  <span className="flex h-20 w-20 items-center justify-center rounded-full bg-primary/20 font-display text-2xl font-bold text-primary ring-4 ring-background">
                    {displayInitialLetter(u.name, u.id)}
                  </span>
                )}
                <div>
                  <h1 className="font-display text-2xl font-bold">{u.name ?? "Profissional"}</h1>
                  {u.metal_label ? (
                    <span className="mt-1 inline-block rounded-full bg-background/80 px-2.5 py-0.5 text-xs font-semibold">
                      {u.tier_name} · {u.metal_label}
                    </span>
                  ) : null}
                  {u.rating_average != null ? (
                    <p className="mt-2 inline-flex items-center gap-1 text-sm text-muted-foreground">
                      <Star className="h-4 w-4 fill-warning text-warning" />
                      {u.rating_average} · {u.rating_count} avaliações
                    </p>
                  ) : (
                    <p className="mt-2 text-sm text-muted-foreground">Sem avaliações ainda</p>
                  )}
                </div>
              </div>
            </div>

            <div className="space-y-6 p-6">
              {u.bio ? (
                <section>
                  <h2 className="text-sm font-semibold uppercase tracking-wide text-muted-foreground">Sobre</h2>
                  <p className="mt-2 text-sm leading-relaxed">{u.bio}</p>
                </section>
              ) : null}

              {u.search_keywords && u.search_keywords.length > 0 ? (
                <section>
                  <h2 className="text-sm font-semibold uppercase tracking-wide text-muted-foreground">
                    Profissões
                  </h2>
                  <p className="mt-2 text-sm font-medium text-primary">{u.search_keywords.join(" · ")}</p>
                </section>
              ) : null}

              {u.recent_reviews?.length ? (
                <section>
                  <h2 className="text-sm font-semibold uppercase tracking-wide text-muted-foreground">Avaliações recentes</h2>
                  <ul className="mt-3 space-y-3">
                    {u.recent_reviews.map((r, i) => (
                      <li key={i} className="rounded-xl border border-border/70 bg-muted/20 p-3 text-sm">
                        <div className="flex items-center gap-1 font-medium">
                          <Star className="h-3.5 w-3.5 fill-warning text-warning" />
                          {r.rating}
                          {r.reviewer_name ? <span className="text-muted-foreground"> · {r.reviewer_name}</span> : null}
                        </div>
                        {r.comment ? <p className="mt-1 text-muted-foreground">{r.comment}</p> : null}
                      </li>
                    ))}
                  </ul>
                </section>
              ) : null}

              <Button
                size="lg"
                className="w-full gap-2 rounded-full shadow-glow"
                disabled={openChat.isPending || u.id === me.data?.id}
                onClick={async () => {
                  try {
                    const res = await openChat.mutateAsync();
                    void navigate({ to: "/chat", search: { conversationId: res.data.conversation.id } });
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
                <MessageCircle className="h-5 w-5" />
                {openChat.isPending ? "Abrindo chat…" : "Chamar no chat"}
              </Button>
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
