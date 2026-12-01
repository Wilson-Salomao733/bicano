import { cn } from "@/lib/utils";

const sizeClass = {
  sm: "h-9 w-9 min-h-9 min-w-9",
  md: "h-12 w-12 min-h-12 min-w-12",
  lg: "h-14 w-14 min-h-14 min-w-14",
} as const;

export type BrandMarkSize = keyof typeof sizeClass;

/** Logotipo Bicano (toucan) — ficheiro em `public/logo-bico.png`. */
export function BrandMark({
  className,
  size = "sm",
  alt = "Bicano",
}: {
  className?: string;
  size?: BrandMarkSize;
  /** Use string vazia para decorativo quando o texto «Bicano» está ao lado. */
  alt?: string;
}) {
  return (
    <img
      src="/logo-bico.png"
      alt={alt}
      width={512}
      height={512}
      decoding="async"
      className={cn(
        sizeClass[size],
        "shrink-0 rounded-xl bg-black object-contain shadow-glow ring-1 ring-white/10",
        className
      )}
    />
  );
}
