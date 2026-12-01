import { Job, categoryMeta } from "@/lib/jobs";
import { Plus, Minus, Locate, Layers } from "lucide-react";

type Props = {
  jobs: Job[];
  selectedId?: string | null;
  onSelect?: (id: string) => void;
};

export function MapMock({ jobs, selectedId, onSelect }: Props) {
  return (
    <div className="relative h-full w-full overflow-hidden bg-[var(--color-map-bg)]">
      {/* Stylised street grid */}
      <svg className="absolute inset-0 h-full w-full" viewBox="0 0 100 100" preserveAspectRatio="none">
        {/* park */}
        <path d="M5 70 Q 20 60 35 72 L 30 95 L 0 95 Z" fill="var(--color-map-park)" opacity="0.7" />
        <circle cx="85" cy="20" r="14" fill="var(--color-map-park)" opacity="0.6" />
        {/* water */}
        <path d="M0 0 L 22 0 L 18 18 Q 10 22 0 18 Z" fill="var(--color-map-water)" opacity="0.6" />

        {/* roads */}
        <g stroke="var(--color-map-road)" strokeLinecap="round">
          <line x1="0" y1="35" x2="100" y2="32" strokeWidth="3.5" />
          <line x1="0" y1="55" x2="100" y2="58" strokeWidth="3" />
          <line x1="0" y1="78" x2="100" y2="76" strokeWidth="2.5" />
          <line x1="20" y1="0" x2="22" y2="100" strokeWidth="3" />
          <line x1="50" y1="0" x2="48" y2="100" strokeWidth="3.5" />
          <line x1="75" y1="0" x2="78" y2="100" strokeWidth="2.5" />
          <line x1="35" y1="0" x2="36" y2="100" strokeWidth="1.5" opacity="0.5" />
          <line x1="62" y1="0" x2="63" y2="100" strokeWidth="1.5" opacity="0.5" />
          <line x1="0" y1="15" x2="100" y2="14" strokeWidth="1.5" opacity="0.5" />
          <line x1="0" y1="90" x2="100" y2="92" strokeWidth="1.5" opacity="0.5" />
        </g>

        {/* road labels */}
        <g fill="var(--color-muted-foreground)" fontSize="2.2" fontFamily="Inter, sans-serif" opacity="0.6">
          <text x="3" y="33">Av. Paulista</text>
          <text x="3" y="56">R. Augusta</text>
          <text x="55" y="13" transform="rotate(89 55 13)">R. Oscar Freire</text>
        </g>
      </svg>

      {/* User location pulse */}
      <div className="absolute" style={{ left: "50%", top: "50%", transform: "translate(-50%, -50%)" }}>
        <div className="relative">
          <div className="absolute inset-0 rounded-full bg-primary/40 animate-ping-slow" />
          <div className="relative h-4 w-4 rounded-full bg-primary ring-4 ring-background shadow-glow" />
        </div>
      </div>

      {/* Job pins */}
      {jobs.map((job, index) => {
        const meta = categoryMeta[job.category];
        const selected = job.id === selectedId;
        const left = job.x ?? ((index * 17 + 25) % 80) + 10;
        const top = job.y ?? ((index * 23 + 30) % 70) + 15;
        return (
          <button
            key={job.id}
            onClick={() => onSelect?.(job.id)}
            className="group absolute -translate-x-1/2 -translate-y-full transition-transform hover:scale-110"
            style={{ left: `${left}%`, top: `${top}%`, zIndex: selected ? 30 : 10 }}
          >
            <div
              className={`flex items-center gap-1.5 rounded-full px-2.5 py-1.5 shadow-card ring-2 ring-background transition-all ${
                selected ? "scale-110 ring-primary" : ""
              }`}
              style={{ background: meta.color, color: "white" }}
            >
              <span className="text-sm leading-none">{meta.emoji}</span>
              <span className="font-display text-xs font-bold leading-none">
                R${job.price}
              </span>
            </div>
            <div
              className="mx-auto h-2 w-2 -translate-y-1 rotate-45"
              style={{ background: meta.color }}
            />
          </button>
        );
      })}

      {/* Map controls */}
      <div className="absolute right-4 top-4 flex flex-col gap-2">
        <div className="flex flex-col overflow-hidden rounded-xl border border-border bg-card shadow-card">
          <button className="flex h-10 w-10 items-center justify-center transition-colors hover:bg-accent">
            <Plus className="h-4 w-4" />
          </button>
          <div className="h-px bg-border" />
          <button className="flex h-10 w-10 items-center justify-center transition-colors hover:bg-accent">
            <Minus className="h-4 w-4" />
          </button>
        </div>
        <button className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-card shadow-card transition-colors hover:bg-accent">
          <Layers className="h-4 w-4" />
        </button>
        <button className="flex h-10 w-10 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-glow transition-transform hover:scale-105">
          <Locate className="h-4 w-4" />
        </button>
      </div>

      {/* Mock disclaimer */}
      <div className="pointer-events-none absolute bottom-3 left-3 rounded-full bg-card/80 px-3 py-1 text-[10px] font-medium uppercase tracking-wider text-muted-foreground backdrop-blur">
        Mapa demonstrativo — Google Maps em breve
      </div>
    </div>
  );
}
