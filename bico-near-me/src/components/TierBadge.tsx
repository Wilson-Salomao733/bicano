type Props = {
  tier?: string | null;
  size?: "sm" | "md";
  className?: string;
};

export function TierBadge({ tier, size = "sm", className = "" }: Props) {
  if (tier !== "bicao") return null;

  const px = size === "md" ? "h-6 w-6" : "h-4 w-4";

  return (
    <img
      src="/Bicao.png"
      alt="Bicão"
      title="Plano Bicão"
      className={`inline-block shrink-0 rounded-full object-cover ring-1 ring-amber-400/40 ${px} ${className}`}
    />
  );
}
