import { Link } from "@tanstack/react-router";
import { ChevronRight } from "lucide-react";
import { isPaidTier, TIER_VISUAL, type PaidTier } from "@/lib/subscription-tier-visual";
import { cn } from "@/lib/utils";

type PlanSummaryProps = {
  tier: string;
  tierName: string;
  metalLabel?: string | null;
  subtitle: string;
  actionLabel?: string;
  href?: string;
  className?: string;
};

function PlanImageHeader({ tier, metalLabel }: { tier: PaidTier; metalLabel?: string | null }) {
  const visual = TIER_VISUAL[tier];
  return (
    <div
      className="relative h-44 w-full bg-black bg-no-repeat"
      style={{
        backgroundImage: `url(${visual.image})`,
        backgroundSize: "auto 100%",
        backgroundPosition: "center",
      }}
    >
      <div className="absolute inset-x-0 bottom-0 h-16 bg-gradient-to-b from-transparent to-card" />
      {metalLabel ? (
        <span
          className={cn(
            "absolute bottom-3 left-4 z-[1] rounded-full border px-3 py-1 text-xs font-semibold",
            visual.badgeClass
          )}
        >
          {metalLabel}
        </span>
      ) : null}
    </div>
  );
}

function PlanSummaryBody({
  tierName,
  subtitle,
  actionLabel,
}: Pick<PlanSummaryProps, "tierName" | "subtitle" | "actionLabel">) {
  return (
    <div className="flex items-center justify-between gap-3 bg-card p-4 md:p-5">
      <div className="min-w-0 flex-1">
        <p className="font-display text-lg font-semibold">{tierName}</p>
        <p className="mt-1 text-sm text-muted-foreground">{subtitle}</p>
      </div>
      {actionLabel ? (
        <span className="flex shrink-0 items-center gap-1 text-sm font-medium text-primary">
          {actionLabel}
          <ChevronRight className="h-4 w-4 transition-transform group-hover:translate-x-0.5" />
        </span>
      ) : null}
    </div>
  );
}

export function SubscriptionPlanSummaryCard({
  tier,
  tierName,
  metalLabel,
  subtitle,
  actionLabel,
  href,
  className,
}: PlanSummaryProps) {
  const paid = isPaidTier(tier);

  const card = (
    <div
      className={cn(
        "overflow-hidden rounded-2xl border border-border bg-card",
        href && "transition-shadow hover:shadow-md",
        className
      )}
    >
      {paid ? <PlanImageHeader tier={tier} metalLabel={metalLabel} /> : null}
      <PlanSummaryBody tierName={tierName} subtitle={subtitle} actionLabel={actionLabel} />
    </div>
  );

  if (href) {
    return (
      <Link
        to={href}
        className="group block text-left focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2 focus-visible:ring-offset-background"
      >
        {card}
      </Link>
    );
  }

  return card;
}
