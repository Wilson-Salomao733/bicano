import { Link, useNavigate } from "@tanstack/react-router";
import { Bell, Search, Users } from "lucide-react";
import { useQuery } from "@tanstack/react-query";
import { FormEvent, useState } from "react";
import { BrandMark } from "@/components/BrandMark";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { isAuthenticated } from "@/lib/auth-token";
import { fetchChatNotifications, fetchMe } from "@/lib/api";
import { displayInitialLetter } from "@/lib/display-initial";
import { toast } from "sonner";

export function AppHeader() {
  const logged = isAuthenticated();
  const navigate = useNavigate();
  const homeTo = logged ? "/explorar" : "/";
  const [peopleQuery, setPeopleQuery] = useState("");
  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
    enabled: logged,
  });
  const chatNotifications = useQuery({
    queryKey: ["chat-notifications"],
    queryFn: async () => (await fetchChatNotifications()).data,
    enabled: logged,
    refetchInterval: 10_000,
  });
  const unread = chatNotifications.data?.unread_count ?? 0;
  const canSearchPeople = me.data?.subscription?.can_search_people === true;
  const canSearchBicos = me.data?.subscription?.can_search_bicos_by_title === true;

  const handlePeopleSearch = (e: FormEvent) => {
    e.preventDefault();
    const q = peopleQuery.trim();
    if (!q) return;
    void navigate({ to: "/buscar-profissionais", search: { q, page: 1 } });
  };

  return (
    <header className="sticky top-0 z-40 border-b border-border bg-background/85 backdrop-blur-xl">
      <div className="mx-auto flex h-16 max-w-7xl items-center justify-between gap-3 px-3 sm:h-20 sm:gap-4 sm:px-4">
        <Link to={homeTo} className="group flex shrink-0 items-center gap-2.5">
          <BrandMark size="md" alt="" className="transition-transform duration-300 group-hover:scale-110" />
          <span className="font-display text-2xl font-bold tracking-tight transition-colors group-hover:text-primary">BICANO</span>
        </Link>

        {logged && canSearchPeople ? (
          <form
            onSubmit={handlePeopleSearch}
            className="hidden min-w-0 flex-1 px-2 md:block md:max-w-xl md:px-4"
          >
            <div className="relative">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={peopleQuery}
                onChange={(e) => setPeopleQuery(e.target.value)}
                placeholder="Buscar profissionais…"
                className="h-11 rounded-full border-border/80 bg-muted/40 pl-10 pr-4 shadow-inner"
              />
            </div>
          </form>
        ) : (
          <div className="hidden flex-1 md:block" />
        )}

        <nav className="hidden items-center gap-1 md:flex">
          <Link
            to="/explorar"
            className="rounded-full px-4 py-2.5 text-base font-medium text-muted-foreground transition-all duration-200 hover:-translate-y-0.5 hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Explorar
          </Link>
          {canSearchBicos ? (
            <Link
              to="/buscar-bicos"
              className="rounded-full px-4 py-2.5 text-base font-medium text-muted-foreground transition-all duration-200 hover:-translate-y-0.5 hover:bg-accent hover:text-foreground"
              activeProps={{ className: "bg-accent text-foreground" }}
            >
              Buscar bicos
            </Link>
          ) : null}
          <Link
            to="/chat"
            search={{ conversationId: undefined }}
            className="rounded-full px-4 py-2.5 text-base font-medium text-muted-foreground transition-all duration-200 hover:-translate-y-0.5 hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Chat
          </Link>
          <Link
            to="/perfil"
            className="rounded-full px-4 py-2.5 text-base font-medium text-muted-foreground transition-all duration-200 hover:-translate-y-0.5 hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Meus bicos
          </Link>
        </nav>

        <div className="flex items-center gap-2">
          {!logged && (
            <Button asChild variant="ghost" className="hidden h-10 rounded-full px-4 text-base sm:inline-flex">
              <Link to="/login">Entrar</Link>
            </Button>
          )}
          <Button asChild className="hidden h-10 rounded-full px-5 text-base sm:inline-flex">
            <Link to="/publicar">Contratar</Link>
          </Button>
          <Button
            variant="ghost"
            size="icon"
            className="relative h-11 w-11 rounded-full transition-transform duration-200 hover:scale-110"
            onClick={() => {
              const first = chatNotifications.data?.notifications?.[0];
              if (first) {
                toast(`Você tem uma mensagem de ${first.counterpart_name}`);
              } else {
                toast("Sem mensagens novas.");
              }
            }}
          >
            <Bell className="h-5 w-5" />
            {unread > 0 ? (
              <span className="absolute -right-0.5 -top-0.5 inline-flex h-4 min-w-4 items-center justify-center rounded-full bg-primary px-1 text-[10px] font-bold text-primary-foreground">
                {unread > 9 ? "9+" : unread}
              </span>
            ) : null}
          </Button>
          <Link
            to="/perfil"
            className="ml-1 block h-11 w-11 overflow-hidden rounded-full ring-2 ring-background transition-transform duration-200 hover:scale-110"
            aria-label="Meu perfil"
          >
            {logged && me.data?.avatar_url ? (
              <img src={me.data.avatar_url} alt="" className="h-full w-full object-cover" />
            ) : (
              <span className="flex h-full w-full items-center justify-center bg-gradient-to-br from-primary to-primary/60 font-display text-sm font-semibold uppercase text-primary-foreground">
                {logged && me.data ? displayInitialLetter(me.data.name, me.data.email) : "?"}
              </span>
            )}
          </Link>
        </div>
      </div>
      {logged ? (
        <nav className="mx-auto flex max-w-7xl items-center gap-1 overflow-x-auto border-t border-border/70 px-3 py-2 text-sm md:hidden">
          {canSearchPeople ? (
            <Link
              to="/buscar-profissionais"
              className="inline-flex shrink-0 items-center gap-1 rounded-full bg-muted/60 px-3 py-1.5 font-medium text-foreground"
            >
              <Users className="h-3.5 w-3.5" />
              Profissionais
            </Link>
          ) : null}
          <Link
            to="/explorar"
            className="shrink-0 rounded-full px-3 py-1.5 font-medium text-muted-foreground transition-colors hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Explorar
          </Link>
          {canSearchBicos ? (
            <Link
              to="/buscar-bicos"
              className="shrink-0 rounded-full px-3 py-1.5 font-medium text-muted-foreground transition-colors hover:bg-accent hover:text-foreground"
              activeProps={{ className: "bg-accent text-foreground" }}
            >
              Buscar bicos
            </Link>
          ) : null}
          <Link
            to="/chat"
            search={{ conversationId: undefined }}
            className="shrink-0 rounded-full px-3 py-1.5 font-medium text-muted-foreground transition-colors hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Chat
          </Link>
          <Link
            to="/perfil"
            className="shrink-0 rounded-full px-3 py-1.5 font-medium text-muted-foreground transition-colors hover:bg-accent hover:text-foreground"
            activeProps={{ className: "bg-accent text-foreground" }}
          >
            Meus bicos
          </Link>
          <Link
            to="/publicar"
            className="ml-auto shrink-0 rounded-full bg-primary px-3 py-1.5 font-semibold text-primary-foreground"
          >
            Publicar
          </Link>
        </nav>
      ) : null}
    </header>
  );
}
