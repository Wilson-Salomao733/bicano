import { MapPin, MessageCircle, Wallet } from "lucide-react";

const STEPS = [
  {
    icon: MapPin,
    title: "1. Encontre",
    description: "Veja no mapa os bicos abertos perto de você, filtrados por categoria.",
  },
  {
    icon: MessageCircle,
    title: "2. Combine",
    description: "Converse direto pelo chat, alinhe valor, horário e detalhes.",
  },
  {
    icon: Wallet,
    title: "3. Receba",
    description: "Faça o serviço e receba na hora. A gente cuida da segurança.",
  },
];

export function HowItWorks() {
  return (
    <section id="como-funciona" className="scroll-mt-20 border-b border-border py-20">
      <div className="mx-auto max-w-7xl px-4">
        <div className="max-w-2xl">
          <span className="nudge-hover text-xs font-semibold uppercase tracking-wider text-primary">
            Como funciona
          </span>

          <h2 className="nudge-hover-block mt-2 font-display text-3xl font-bold md:text-4xl">
            Do bico ao boleto, em 3 passos.
          </h2>
        </div>

        <div className="mt-10 grid gap-5 md:grid-cols-3">
          {STEPS.map((step) => {
            const Icon = step.icon;

            return (
              <div
                key={step.title}
                className="group rounded-2xl border border-border bg-card p-6 transition-all duration-300 will-change-transform hover:-translate-y-1 hover:border-primary/40 hover:bg-accent/40 hover:shadow-glow"
              >
                <div className="flex h-11 w-11 items-center justify-center rounded-xl bg-primary/10 text-primary transition-transform duration-300 group-hover:scale-110 group-hover:rotate-3">
                  <Icon className="h-5 w-5" />
                </div>

                <h3 className="mt-4 font-display text-lg font-semibold transition-colors group-hover:text-primary">
                  {step.title}
                </h3>

                <p className="mt-1 text-sm text-muted-foreground">{step.description}</p>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
