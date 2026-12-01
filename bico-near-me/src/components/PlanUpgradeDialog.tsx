import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Link } from "@tanstack/react-router";
import type { SubscriptionStatusFromApi } from "@/lib/api";

export type PlanUpgradeReason = "bico_search" | "people_search";

const COPY: Record<
  PlanUpgradeReason,
  { title: string; description: string; detail: string; cta: string }
> = {
  bico_search: {
    title: "Busca completa no Bicudo+",
    description:
      "No plano Grátis ou Biquinho você só filtra os bicos já carregados perto de você.",
    detail:
      "A partir do Bicudo (Prata), a busca por título varre todo o seu raio do plano e encontra mais resultados — ex: jardineiro, eletricista.",
    cta: "Ver planos Bicudo+",
  },
  people_search: {
    title: "Busca de profissionais no Bicão",
    description: "Encontrar profissionais por profissão e chamar no chat é exclusivo do plano Bicão (Ouro).",
    detail: "Faça upgrade para contratar profissionais diretamente pelo Bicano.",
    cta: "Ver plano Bicão",
  },
};

type Props = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  reason: PlanUpgradeReason;
  subscription?: SubscriptionStatusFromApi | null;
};

export function PlanUpgradeDialog({ open, onOpenChange, reason, subscription }: Props) {
  const copy = COPY[reason];

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>{copy.title}</DialogTitle>
          <DialogDescription>
            {copy.description}
            {subscription?.tier_name ? (
              <>
                {" "}
                Seu plano atual: <strong>{subscription.tier_name}</strong>.
              </>
            ) : null}
          </DialogDescription>
        </DialogHeader>
        <p className="text-sm text-muted-foreground">{copy.detail}</p>
        <DialogFooter className="gap-2 sm:gap-0">
          <Button variant="outline" onClick={() => onOpenChange(false)}>
            Agora não
          </Button>
          <Button asChild>
            <Link to="/plus" onClick={() => onOpenChange(false)}>
              {copy.cta}
            </Link>
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
