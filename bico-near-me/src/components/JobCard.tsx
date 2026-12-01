import { TierBadge } from "@/components/TierBadge";
import { Job, categoryMeta, formatPrice } from "@/lib/jobs";
import { Clock, MapPin, Star, Zap } from "lucide-react";

type Props = {
  job: Job;
  active?: boolean;
  onClick?: () => void;
  variant?: "list" | "compact";
};

export function JobCard({ job, active, onClick, variant = "list" }: Props) {
  const meta = categoryMeta[job.category];

  return (
    <button
      onClick={onClick}
      style={{ "--cat-color": meta.color } as React.CSSProperties}
      className={`group w-full rounded-2xl border bg-card p-4 text-left transition-all duration-300 will-change-transform hover:-translate-y-1 hover:shadow-card ${
        active
          ? "border-primary shadow-glow"
          : "border-border hover:border-[color-mix(in_oklab,var(--cat-color)_55%,transparent)] hover:bg-[color-mix(in_oklab,var(--cat-color)_10%,transparent)] hover:shadow-[0_10px_28px_-12px_color-mix(in_oklab,var(--cat-color)_55%,transparent)]"
      }`}
    >
      <div className="flex items-start gap-3">
        <div
          className="flex h-12 w-12 shrink-0 items-center justify-center rounded-xl text-xl transition-transform duration-300 group-hover:scale-110 group-hover:rotate-3"
          style={{ background: `color-mix(in oklab, ${meta.color} 18%, transparent)` }}
        >
          {meta.emoji}
        </div>
        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-2">
            <h3 className="font-display text-base font-semibold leading-tight">{job.title}</h3>
            <div className="text-right">
              <div className="font-display text-lg font-bold text-primary leading-none">
                {formatPrice(job)}
              </div>
            </div>
          </div>
          <p className="mt-0.5 text-xs text-muted-foreground">
            <span className="inline-flex items-center gap-1.5">
              {job.posterAvatarUrl ? (
                <img
                  src={job.posterAvatarUrl}
                  alt={job.poster}
                  className="h-5 w-5 rounded-full object-cover"
                />
              ) : (
                <span className="h-5 w-5 rounded-full bg-muted" />
              )}
              <span>{job.poster}</span>
              <TierBadge tier={job.ownerTier} />
              {job.posterRating != null && (
                <>
                  · <Star className="mb-0.5 inline h-3 w-3 fill-warning text-warning" /> {job.posterRating}
                </>
              )}
            </span>
          </p>

          {variant === "list" && (
            <p className="mt-2 line-clamp-2 text-sm text-muted-foreground">{job.description}</p>
          )}

          <div className="mt-3 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-muted-foreground">
            {job.distanceKm != null ? (
              <span className="inline-flex items-center gap-1">
                <MapPin className="h-3 w-3" />
                {job.distanceKm} km
              </span>
            ) : job.address ? (
              <span className="inline-flex items-center gap-1">
                <MapPin className="h-3 w-3" />
                {job.address}
              </span>
            ) : null}
            {job.durationMin != null && job.durationMin > 0 && (
              <span className="inline-flex items-center gap-1">
                <Clock className="h-3 w-3" />~
                {job.durationMin >= 60 ? `${Math.round(job.durationMin / 60)}h` : `${job.durationMin}min`}
              </span>
            )}
            <span>{job.postedAt}</span>
            {job.urgent && (
              <span className="ml-auto inline-flex items-center gap-1 rounded-full bg-destructive/10 px-2 py-0.5 font-semibold text-destructive">
                <Zap className="h-3 w-3" /> Urgente
              </span>
            )}
          </div>
        </div>
      </div>
    </button>
  );
}
