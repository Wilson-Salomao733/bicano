const otherProducts = [
  {
    tag: "01",
    title: "Nextoris Platform",
    pillar: "Saúde",
    desc: "Plataforma para clínicas de fisioterapia, odontologia, oftalmologia/óptica e estética, com agenda, evolução do paciente e análise visual por IA.",
    href: "https://nextoris.com.br",
    cta: "Abrir nextoris.com.br",
  },
  {
    tag: "02",
    title: "VestibuQuiz",
    pillar: "Educação",
    desc: "App de quizzes para quem está se preparando para o ENEM. Prática objetiva, no ritmo do estudante.",
    href: "https://vestibuquiz.com.br",
    cta: "Abrir vestibuquiz.com.br",
  },
  {
    tag: "03",
    title: "Meu Menu 3D",
    pillar: "Restaurantes",
    desc: "Cardápio digital com QR na mesa, foto do prato em realidade aumentada e pedidos direto na cozinha. Para restaurantes, bares e food halls.",
    href: "https://meumenu3d.com.br",
    cta: "Abrir meumenu3d.com.br",
  },
] as const;

export function OtherProductsSection() {
  return (
    <section id="outros-produtos" className="scroll-mt-20 border-b border-border py-20">
      <div className="mx-auto max-w-7xl px-4">
        <div className="max-w-2xl">
          <span className="text-xs font-semibold uppercase tracking-wider text-primary">
            Outros produtos
          </span>

          <h2 className="mt-2 font-display text-3xl font-bold md:text-4xl">
            Saúde, educação e restaurantes também fazem parte
          </h2>

          <p className="mt-3 text-sm text-muted-foreground md:text-base">
            O Bicano é da Nextoris, uma empresa que apoia muitos setores. Além do emprego, mantemos
            a plataforma clínica, o VestibuQuiz e o Meu Menu 3D.
          </p>
        </div>

        <div className="mt-10 grid gap-4 md:grid-cols-3">
          {otherProducts.map((p) => (
            <article
              key={p.tag}
              className="group flex flex-col rounded-2xl border border-border bg-card p-6 transition-all duration-300 hover:-translate-y-1 hover:border-primary/50"
            >
              <div className="flex items-center justify-between">
                <span className="font-display text-sm font-semibold text-muted-foreground">
                  {p.tag}
                </span>
                <span className="rounded-full bg-primary/15 px-3 py-1 text-xs font-medium text-primary">
                  {p.pillar}
                </span>
              </div>

              <h3 className="mt-5 font-display text-xl font-semibold">{p.title}</h3>

              <p className="mt-2 flex-1 text-sm leading-relaxed text-muted-foreground">{p.desc}</p>

              <a
                href={p.href}
                target="_blank"
                rel="noopener noreferrer"
                className="mt-5 inline-flex text-sm font-semibold transition-colors group-hover:text-primary"
              >
                {p.cta}
              </a>
            </article>
          ))}
        </div>
      </div>
    </section>
  );
}
