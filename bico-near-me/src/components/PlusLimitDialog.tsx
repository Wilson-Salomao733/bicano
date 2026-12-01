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

type Props = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  subscription?: SubscriptionStatusFromApi | null;
};

export function PlusLimitDialog({ open, onOpenChange, subscription }: Props) {
  const limit = subscription?.daily_bico_access_limit ?? 0;
  const used = subscription?.daily_bico_access_used ?? limit;

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>Limite do seu plano</DialogTitle>
          <DialogDescription>
            Você já acessou {used} de {limit ?? "—"} bicos novos hoje no plano{" "}
            <strong>{subscription?.tier_name ?? "Grátis"}</strong>.
          </DialogDescription>
        </DialogHeader>
        <p className="text-sm text-muted-foreground">
          Faça upgrade para Biquinho, Bicudo ou Bicão e abra mais chats, veja bicos mais longe e
          desbloqueie busca de pessoas.
        </p>
        <DialogFooter className="gap-2 sm:gap-0">
          <Button variant="outline" onClick={() => onOpenChange(false)}>
            Agora não
          </Button>
          <Button asChild>
            <Link to="/plus" onClick={() => onOpenChange(false)}>
              Ver planos
            </Link>
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
