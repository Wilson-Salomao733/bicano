import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { BrandMark } from "@/components/BrandMark";
import { resetPassword } from "@/lib/api";
import { ArrowLeft, Lock, XCircle } from "lucide-react";

export const Route = createFileRoute("/redefinir-senha")({
  validateSearch: (search: Record<string, unknown>) => ({
    token: typeof search.token === "string" ? search.token : "",
  }),
  head: () => ({
    meta: [{ title: "Redefinir senha — Bicano" }],
  }),
  component: ResetPasswordScreen,
});

function ResetPasswordScreen() {
  const { token } = Route.useSearch();
  const navigate = useNavigate();
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");

  const reset = useMutation({
    mutationFn: async () => resetPassword(token, password),
    onSuccess: () => {
      toast.success("Senha redefinida! Faça login com a nova senha.");
      navigate({ to: "/login", replace: true });
    },
    onError: (e: Error) => {
      toast.error(
        e.message === "invalid_or_expired_token"
          ? "Link inválido ou expirado. Peça um novo link de recuperação."
          : e.message,
      );
    },
  });

  if (!token) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background px-4">
        <div className="w-full max-w-md rounded-2xl border border-border bg-card p-6 text-center shadow-card">
          <XCircle className="mx-auto h-10 w-10 text-destructive" />
          <h1 className="mt-3 font-display text-2xl font-bold">Link inválido</h1>
          <p className="mt-2 text-sm text-muted-foreground">Token de redefinição ausente.</p>
          <Button asChild className="mt-6 h-11 w-full text-sm font-semibold">
            <Link to="/esqueci-senha">Pedir novo link</Link>
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="w-full max-w-sm">
        <Link to="/login" className="mb-8 inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Voltar para o login
        </Link>

        <div className="mb-6">
          <BrandMark size="md" className="mb-4 rounded-2xl" alt="" />
          <h1 className="nudge-hover-block font-display text-3xl font-bold tracking-tight">Criar nova senha</h1>
          <p className="nudge-hover-block nudge-hover-muted mt-2 text-sm text-muted-foreground">
            Escolha uma senha com no mínimo 8 caracteres.
          </p>
        </div>

        <form
          className="space-y-4"
          onSubmit={(e) => {
            e.preventDefault();
            if (password.length < 8) {
              toast.error("A senha deve ter no mínimo 8 caracteres.");
              return;
            }
            if (password !== confirm) {
              toast.error("As senhas não coincidem.");
              return;
            }
            reset.mutate();
          }}
        >
          <div className="space-y-1.5">
            <Label htmlFor="password" className="nudge-hover">Nova senha</Label>
            <div className="relative">
              <Lock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                id="password"
                type="password"
                placeholder="••••••••"
                className="h-11 pl-9"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                minLength={8}
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="confirm" className="nudge-hover">Confirmar nova senha</Label>
            <div className="relative">
              <Lock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                id="confirm"
                type="password"
                placeholder="••••••••"
                className="h-11 pl-9"
                value={confirm}
                onChange={(e) => setConfirm(e.target.value)}
                required
                minLength={8}
              />
            </div>
          </div>

          <Button type="submit" className="h-11 w-full text-sm font-semibold" disabled={reset.isPending}>
            {reset.isPending ? "Salvando…" : "Redefinir senha"}
          </Button>
        </form>
      </div>
    </div>
  );
}
