import React from "react";
import { Link } from "@tanstack/react-router";
import { Button } from "@/components/ui/button";
import { ArrowRight, Clock, MapPin, Sparkles } from "lucide-react";
import { categoryMeta, jobs as ALL_JOBS, formatPrice } from "@/lib/jobs";

export function Hero() {
  const featured = ALL_JOBS.slice(0, 3);

  return (
    <section className="relative overflow-hidden">
      <video
        className="pointer-events-none absolute inset-0 h-full w-full object-cover motion-reduce:hidden"
        autoPlay
        muted
        loop
        playsInline
        preload="metadata"
        aria-hidden="true"
      >
        <source src="/hero-loop.mp4" type="video/mp4" />
      </video>
      <div className="pointer-events-none absolute inset-0 bg-background/60" />
      <div className="pointer-events-none absolute inset-x-0 bottom-0 z-[1] h-56 bg-gradient-to-b from-transparent via-background/70 to-background" />

      <div className="relative z-10 mx-auto grid max-w-7xl items-center gap-10 px-4 pb-16 pt-24 sm:pb-20 sm:pt-28 md:grid-cols-[minmax(0,1fr)_22rem] md:gap-16 md:pb-28 md:pt-32">
        {/* Texto principal */}
        <div className="flex min-w-0 flex-col justify-center">
          <span className="nudge-hover inline-flex w-fit flex-row whitespace-nowrap items-center gap-1.5 rounded-full border border-border bg-card/60 px-3 py-1 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground sm:text-xs">
            <Sparkles className="h-3.5 w-3.5 text-primary" />
            Novo no Brasil
          </span>

          <h1 className="nudge-hover-block mt-4 font-display text-[2.25rem] font-bold leading-[1.05] tracking-tight text-balance sm:text-5xl md:text-6xl">
            Bico bom <span className="text-primary">é o que tá perto</span>.
          </h1>

          <p className="nudge-hover-block nudge-hover-muted mt-5 max-w-md text-pretty break-words text-base text-muted-foreground md:text-lg">
            Conectamos pessoas que precisam de um serviço a quem quer fazer um bico — em tempo real,
            com pagamento na hora e avaliações de verdade.
          </p>

          <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:flex-wrap">
            <Button asChild size="lg" className="w-full gap-2 rounded-full shadow-glow sm:w-auto">
              <Link to="/cadastro">
                Começar agora <ArrowRight className="h-4 w-4" />
              </Link>
            </Button>

            <Button asChild size="lg" variant="outline" className="w-full rounded-full sm:w-auto">
              <Link to="/login">Ver bicos no mapa</Link>
            </Button>
          </div>
        </div>

        {/* Card preview */}
        <div className="relative min-w-0 md:justify-self-end">
          <div className="pointer-events-none absolute -inset-3 rounded-3xl bg-gradient-to-br from-primary/15 via-transparent to-accent/20 blur-2xl" />

          <div className="relative w-full max-w-sm rounded-3xl border border-border bg-card p-3 shadow-card md:ml-auto">
            <div className="flex items-center justify-between gap-2">
              <span className="inline-flex items-center gap-1.5 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">
                <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-primary" />
                ao vivo
              </span>

              <span className="truncate text-xs text-muted-foreground">3 bicos perto de você</span>
            </div>

            <div className="mt-3 space-y-2">
              {featured.map((job) => {
                const meta = categoryMeta[job.category];

                return (
                  <Link
                    key={job.id}
                    to="/login"
                    style={
                      {
                        "--cat-color": meta.color,
                      } as React.CSSProperties
                    }
                    className="group flex items-center gap-2.5 rounded-2xl border border-border bg-background/50 p-2.5 transition-all duration-300 will-change-transform hover:-translate-y-0.5 hover:border-[color-mix(in_oklab,var(--cat-color)_55%,transparent)] hover:bg-[color-mix(in_oklab,var(--cat-color)_12%,transparent)] hover:shadow-[0_8px_24px_-12px_color-mix(in_oklab,var(--cat-color)_55%,transparent)]"
                  >
                    <div
                      className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl text-base transition-transform duration-300 group-hover:scale-110 group-hover:rotate-3"
                      style={{
                        background: `color-mix(in oklab, ${meta.color} 22%, transparent)`,
                      }}
                    >
                      {meta.emoji}
                    </div>

                    <div className="min-w-0 flex-1">
                      <div className="truncate text-sm font-semibold transition-colors group-hover:text-primary">
                        {job.title}
                      </div>

                      <div className="mt-0.5 flex items-center gap-1.5 text-xs text-muted-foreground">
                        <MapPin className="h-3 w-3 shrink-0" />
                        <span className="truncate">{job.distanceKm} km</span>

                        <Clock className="ml-1 h-3 w-3 shrink-0" />
                        <span className="truncate">{job.postedAt}</span>
                      </div>
                    </div>

                    <div className="shrink-0 text-right">
                      <div className="font-display text-sm font-bold text-primary">
                        {formatPrice(job)}
                      </div>
                    </div>
                  </Link>
                );
              })}
            </div>

            <Button asChild variant="ghost" className="mt-4 w-full rounded-full">
              <Link to="/login">Abrir mapa completo →</Link>
            </Button>
          </div>
        </div>
      </div>
    </section>
  );
}
