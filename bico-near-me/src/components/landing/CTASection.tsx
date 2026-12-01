import { Link } from "@tanstack/react-router";
import { ShieldCheck } from "lucide-react";
import { Button } from "@/components/ui/button";

export function CTASection() {
  return (
    <section className="py-20">
      <div className="mx-auto max-w-5xl px-4">
        <div className="relative overflow-hidden rounded-3xl border border-border bg-gradient-to-br from-primary/20 via-card to-accent/30 p-10 text-center md:p-16">
          <ShieldCheck className="mx-auto h-10 w-10 text-primary" />

          <h2 className="nudge-hover-block mt-4 font-display text-3xl font-bold md:text-4xl">
            Pronto pra começar seu próximo bico?
          </h2>

          <p className="nudge-hover-block nudge-hover-muted mx-auto mt-3 max-w-xl text-sm text-muted-foreground md:text-base">
            Cadastro em 30 segundos. Sem mensalidade. Sem letras miúdas.
          </p>

          <div className="mt-6 flex flex-wrap justify-center gap-3">
            <Button asChild size="lg" className="rounded-full shadow-glow">
              <Link to="/cadastro">Criar minha conta</Link>
            </Button>

            <Button asChild size="lg" variant="outline" className="rounded-full">
              <Link to="/explorar">Explorar bicos</Link>
            </Button>
          </div>
        </div>
      </div>
    </section>
  );
}
