import { JobCategory, categoryMeta } from "@/lib/jobs";

type Props = {
  active: JobCategory | "todos";
  onChange: (c: JobCategory | "todos") => void;
};

export function CategoryFilter({ active, onChange }: Props) {
  const cats: ("todos" | JobCategory)[] = ["todos", ...(Object.keys(categoryMeta) as JobCategory[])];

  return (
    <div className="flex gap-2 overflow-x-auto px-1 py-2 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
      {cats.map((c) => {
        const isActive = c === active;
        const label = c === "todos" ? "Todos" : categoryMeta[c].label;
        const emoji = c === "todos" ? "✨" : categoryMeta[c].emoji;
        const catColor = c === "todos" ? null : categoryMeta[c].color;
        return (
          <button
            key={c}
            onClick={() => onChange(c)}
            style={catColor ? ({ "--cat-color": catColor } as React.CSSProperties) : undefined}
            className={`group flex shrink-0 items-center gap-1.5 rounded-full border px-4 py-2 text-sm font-medium transition-all duration-300 will-change-transform ${
              isActive
                ? "border-primary bg-primary text-primary-foreground shadow-glow"
                : catColor
                ? "border-border bg-card text-foreground hover:-translate-y-0.5 hover:border-[color-mix(in_oklab,var(--cat-color)_55%,transparent)] hover:bg-[color-mix(in_oklab,var(--cat-color)_18%,transparent)]"
                : "border-border bg-card text-foreground hover:-translate-y-0.5 hover:border-primary/40 hover:bg-accent/40"
            }`}
          >
            <span className="transition-transform duration-300 group-hover:scale-125">{emoji}</span>
            {label}
          </button>
        );
      })}
    </div>
  );
}
