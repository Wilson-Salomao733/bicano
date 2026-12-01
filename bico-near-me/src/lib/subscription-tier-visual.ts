export type PaidTier = "biquinho" | "bicudo" | "bicao";

export const TIER_VISUAL: Record<
  PaidTier,
  { image: string; badgeClass: string; selectedRing: string; glow: string }
> = {
  biquinho: {
    image: "/biquinho.png",
    badgeClass: "border-amber-700/50 bg-amber-900/80 text-amber-100 backdrop-blur-sm",
    selectedRing: "ring-amber-500/50 border-amber-600/60",
    glow: "shadow-[0_0_40px_-8px_rgba(217,119,6,0.45)]",
  },
  bicudo: {
    image: "/Bicudo.png",
    badgeClass: "border-slate-400/40 bg-slate-800/80 text-slate-100 backdrop-blur-sm",
    selectedRing: "ring-slate-400/50 border-slate-400/50",
    glow: "shadow-[0_0_40px_-8px_rgba(148,163,184,0.4)]",
  },
  bicao: {
    image: "/Bicao.png",
    badgeClass: "border-yellow-600/50 bg-yellow-900/80 text-yellow-50 backdrop-blur-sm",
    selectedRing: "ring-yellow-500/50 border-yellow-600/50",
    glow: "shadow-[0_0_48px_-6px_rgba(234,179,8,0.5)]",
  },
};

export function isPaidTier(tier: string): tier is PaidTier {
  return tier === "biquinho" || tier === "bicudo" || tier === "bicao";
}
