import { Link } from "@tanstack/react-router";
import { Button } from "@/components/ui/button";
import { categoryMeta } from "@/lib/jobs";

export function CategoriesSection() {
  return (
    <section id="categorias" className="scroll-mt-20 border-b border-border py-20">
      <div className="mx-auto max-w-7xl px-4">
        <div className="flex items-end justify-between gap-6">
          <div>
            <span className="nudge-hover text-xs font-semibold uppercase tracking-wider text-primary">
              Categorias
            </span>

            <h2 className="nudge-hover-block mt-2 font-display text-3xl font-bold md:text-4xl">
              Tem bico pra todo tipo de mão de obra.
            </h2>
          </div>

          <Button asChild variant="ghost" className="hidden rounded-full md:inline-flex">
            <Link to="/explorar">Ver todos →</Link>
          </Button>
        </div>

        <div className="mt-10 grid grid-cols-2 gap-3 md:grid-cols-3 lg:grid-cols-6">
          {Object.entries(categoryMeta).map(([key, meta]) => (
            <Link
              key={key}
              to="/explorar"
              style={
                {
                  "--cat-color": meta.color,
                } as React.CSSProperties
              }
              className="group rounded-2xl border border-border bg-card p-5 text-center transition-all duration-300 will-change-transform hover:-translate-y-1 hover:border-[color-mix(in_oklab,var(--cat-color)_55%,transparent)] hover:bg-[color-mix(in_oklab,var(--cat-color)_22%,transparent)] hover:shadow-[0_10px_30px_-12px_color-mix(in_oklab,var(--cat-color)_55%,transparent)]"
            >
              <div
                className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl text-2xl transition-transform duration-300 group-hover:scale-110 group-hover:rotate-3"
                style={{
                  background: `color-mix(in oklab, ${meta.color} 22%, transparent)`,
                }}
              >
                {meta.emoji}
              </div>

              <div className="mt-3 text-sm font-semibold">{meta.label}</div>
            </Link>
          ))}
        </div>
      </div>
    </section>
  );
}
