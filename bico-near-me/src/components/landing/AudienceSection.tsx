import { Link } from "@tanstack/react-router";
import { Button } from "@/components/ui/button";
import { Briefcase, Hammer } from "lucide-react";

export function AudienceSection() {
  return (
    <section className="border-b border-border bg-card/30 py-20">
      <div className="mx-auto grid max-w-7xl gap-6 px-4 md:grid-cols-2">
        {/* Prestadores */}
        <div className="group rounded-3xl border border-border bg-background p-8 transition-all duration-300 will-change-transform hover:-translate-y-1 hover:border-primary/40 hover:shadow-glow">
          <Hammer className="h-8 w-8 text-primary transition-transform duration-300 group-hover:scale-110 group-hover:-rotate-6" />

          <h3 className="mt-4 font-display text-2xl font-bold transition-colors group-hover:text-primary">
            Quero fazer bicos
          </h3>

          <p className="mt-2 text-sm text-muted-foreground">
            Aceite serviços perto de você, monte sua agenda e ganhe sem depender de patrão.
          </p>

          <Button asChild className="mt-6 rounded-full">
            <Link to="/cadastro">Sou prestador</Link>
          </Button>
        </div>

        {/* Contratantes */}
        <div className="group rounded-3xl border border-border bg-background p-8 transition-all duration-300 will-change-transform hover:-translate-y-1 hover:border-primary/40 hover:shadow-glow">
          <Briefcase className="h-8 w-8 text-primary transition-transform duration-300 group-hover:scale-110 group-hover:rotate-6" />

          <h3 className="mt-4 font-display text-2xl font-bold transition-colors group-hover:text-primary">
            Preciso contratar
          </h3>

          <p className="mt-2 text-sm text-muted-foreground">
            Publique seu bico em 1 minuto. Receba propostas de pessoas avaliadas e perto de você.
          </p>

          <Button asChild variant="outline" className="mt-6 rounded-full">
            <Link to="/publicar">Publicar um bico</Link>
          </Button>
        </div>
      </div>
    </section>
  );
}
