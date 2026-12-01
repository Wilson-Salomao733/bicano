import { formatDistanceToNow } from "date-fns";
import { ptBR } from "date-fns/locale";
import type { BicoFromApi } from "@/lib/api";

export type JobCategory =
  | "limpeza"
  | "entrega"
  | "reforma"
  | "jardim"
  | "tech"
  | "eventos"
  | "aula"
  | "outros";

export type Job = {
  id: string;
  ownerId: string;
  title: string;
  category: JobCategory;
  poster: string;
  posterAvatarUrl?: string | null;
  posterRating?: number | null;
  price: number;
  priceUnit: "fixo" | "hora" | "dia";
  distanceKm: number | null;
  durationMin?: number | null;
  postedAt: string;
  address: string;
  description: string;
  urgent?: boolean;
  latitude?: number;
  longitude?: number;
  /** Posição percentual no mapa mock (somente UI de fallback) */
  x?: number;
  y?: number;
  /** Dono não pode encerrar o anúncio até o fluxo contratual no chat ser concluído */
  cancellationBlockedHint?: string | null;
  ownerTier?: string;
  ownerIsBicao?: boolean;
  featured?: boolean;
  acceptingApplications?: boolean;
};

export const categoryMeta: Record<JobCategory, { label: string; emoji: string; color: string }> = {
  limpeza: { label: "Limpeza", emoji: "🧹", color: "oklch(0.65 0.15 230)" },
  entrega: { label: "Entregas", emoji: "📦", color: "oklch(0.7 0.19 45)" },
  reforma: { label: "Reformas", emoji: "🔨", color: "oklch(0.55 0.18 320)" },
  jardim: { label: "Jardinagem", emoji: "🌿", color: "oklch(0.62 0.14 155)" },
  tech: { label: "Tecnologia", emoji: "💻", color: "oklch(0.5 0.15 270)" },
  eventos: { label: "Eventos", emoji: "🎉", color: "oklch(0.7 0.18 25)" },
  aula: { label: "Aula", emoji: "📚", color: "oklch(0.58 0.17 285)" },
  outros: { label: "Outros", emoji: "🧩", color: "oklch(0.63 0.03 250)" },
};

export const jobs: Job[] = [
  {
    id: "1",
    ownerId: "mock-owner-1",
    title: "Montar 3 móveis da Tok&Stok",
    category: "reforma",
    poster: "Marina S.",
    posterRating: 4.9,
    price: 180,
    priceUnit: "fixo",
    distanceKm: 0.6,
    durationMin: 120,
    postedAt: "há 12 min",
    address: "R. Augusta, 1200 — Consolação",
    description: "Tenho uma estante, uma mesa e uma cômoda já desembaladas. Preciso de alguém com ferramenta própria.",
    x: 42,
    y: 38,
  },
  {
    id: "2",
    ownerId: "mock-owner-2",
    title: "Entrega rápida de bolo (moto)",
    category: "entrega",
    poster: "Confeitaria Doce",
    posterRating: 4.8,
    price: 35,
    priceUnit: "fixo",
    distanceKm: 1.2,
    durationMin: 40,
    postedAt: "há 3 min",
    address: "R. Oscar Freire, 500",
    description: "Retirar bolo na confeitaria e entregar em endereço a 4km. Cuidado com a embalagem.",
    urgent: true,
    x: 68,
    y: 52,
  },
  {
    id: "3",
    ownerId: "mock-owner-3",
    title: "Faxina apartamento 2 quartos",
    category: "limpeza",
    poster: "Carlos R.",
    posterRating: 5,
    price: 28,
    priceUnit: "hora",
    distanceKm: 2.1,
    durationMin: 240,
    postedAt: "há 1 h",
    address: "Rua dos Pinheiros, 88",
    description: "Limpeza pesada, cerca de 4h. Material disponível no local.",
    x: 28,
    y: 62,
  },
];

export function inferJobCategory(title: string, description: string): JobCategory {
  const t = `${title} ${description}`.toLowerCase();
  if (/entreg|motoboy|ifood|rappi|delivery|correio/.test(t)) return "entrega";
  if (/faxin|limpez|limpar|limpador|faxineir/.test(t)) return "limpeza";
  if (/grama|jardin|paisag|plant|quintal/.test(t)) return "jardim";
  if (/reform|pintur|marcen|móvel|movel|montar|montagem|furadeira/.test(t)) return "reforma";
  if (/comput|internet|roteador|wi\s*[-]?fi|wifi|smart\s*tv|configur/.test(t)) return "tech";
  if (/festa|evento|gar[cç]om|anivers|casamento|catering/.test(t)) return "eventos";
  if (/aula|professor|professora|refor[cç]o|ensino|tutor|ingl[eê]s|matem[aá]tica/.test(t)) return "aula";
  return "outros";
}

function posterLabel(userId: string, ownerName?: string | null) {
  if (ownerName?.trim()) return ownerName.trim();
  return `Anunciante · ${userId.replace(/-/g, "").slice(0, 6)}`;
}

function postedRelative(iso: string) {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return formatDistanceToNow(d, { addSuffix: true, locale: ptBR });
}

export function bicosToJobs(items: BicoFromApi[]): Job[] {
  return items.map((b) => {
    const pay = typeof b.pay_estimate === "number" && b.pay_estimate > 0 ? b.pay_estimate : 0;
    return {
      id: b.id,
      ownerId: b.user_id,
      title: b.title,
      description: b.description,
      category: inferJobCategory(b.title, b.description),
      poster: posterLabel(b.user_id, b.owner_name ?? b.owner?.name ?? null),
      posterAvatarUrl: b.owner_avatar_url ?? b.owner?.avatar_url ?? null,
      posterRating: null,
      price: Math.round(pay),
      priceUnit: "fixo" as const,
      distanceKm: typeof b.distance_km === "number" ? Math.round(b.distance_km * 10) / 10 : null,
      durationMin: null,
      postedAt: postedRelative(b.inserted_at) || "recente",
      address: b.address_text?.trim() || "Endereço no mapa",
      urgent: false,
      latitude: b.latitude,
      longitude: b.longitude,
      cancellationBlockedHint: b.cancellation_blocked_hint ?? null,
      ownerTier: b.owner_tier,
      ownerIsBicao: b.owner_is_bicao === true,
      featured: b.featured === true,
      acceptingApplications: b.accepting_applications !== false,
    };
  });
}

export function formatPrice(j: Job) {
  if (!j.price || j.price <= 0) return "A combinar";
  const v = j.price.toLocaleString("pt-BR", {
    style: "currency",
    currency: "BRL",
    maximumFractionDigits: 0,
  });
  const unit = j.priceUnit === "fixo" ? "" : `/${j.priceUnit}`;
  return `${v}${unit}`;
}
