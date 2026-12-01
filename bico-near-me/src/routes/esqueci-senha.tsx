import { createFileRoute, Link } from "@tanstack/react-router";
import { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { BrandMark } from "@/components/BrandMark";
import { requestPasswordReset } from "@/lib/api";
import { ArrowLeft, Mail, CheckCircle2 } from "lucide-react";

export const Route = createFileRoute("/esqueci-senha")({
  head: () => ({
    meta: [
      { title: "Recuperar senha — Bicano" },
      { name: "description", content: "Receba um link por e-mail para redefinir a senha da sua conta Bicano." },
    ],
  }),
  component: ForgotPasswordScreen,
});

function ForgotPasswordScreen() {
  const [email, setEmail] = useState("");

  const request = useMutation({
    mutationFn: async () => requestPasswordReset(email.trim()),
    onError: (e: Error) => {
      toast.error(e.message);
    },
  });

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="w-full max-w-sm">
        <Link to="/login" className="mb-8 inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Voltar para o login
        </Link>

        {request.isSuccess ? (
          <div className="rounded-2xl border border-border bg-card p-6 text-center shadow-card">
            <CheckCircle2 className="mx-auto h-10 w-10 text-success" />
            <h1 className="mt-3 font-display text-2xl font-bold">Verifique seu e-mail</h1>
            <p className="mt-2 text-sm text-muted-foreground">
              Se existir uma conta com <span className="font-medium text-foreground">{email.trim()}</span>, enviamos um link
              para redefinir a senha. O link expira em 1 hora. Se não achar na caixa de entrada, dê uma olhada no spam.
            </p>
            <Button asChild className="mt-6 h-11 w-full text-sm font-semibold">
              <Link to="/login">Ir para o login</Link>
            </Button>
          </div>
        ) : (
          <>
            <div className="mb-6">
              <BrandMark size="md" className="mb-4 rounded-2xl" alt="" />
              <h1 className="nudge-hover-block font-display text-3xl font-bold tracking-tight">Esqueceu a senha?</h1>
              <p className="nudge-hover-block nudge-hover-muted mt-2 text-sm text-muted-foreground">
                Informe seu e-mail e enviaremos um link para criar uma nova senha.
              </p>
            </div>

            <form
              className="space-y-4"
              onSubmit={(e) => {
                e.preventDefault();
                request.mutate();
              }}
            >
              <div className="space-y-1.5">
                <Label htmlFor="email" className="nudge-hover">E-mail</Label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                  <Input
                    id="email"
                    type="email"
                    placeholder="voce@email.com"
                    className="h-11 pl-9"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    required
                  />
                </div>
              </div>

              <Button type="submit" className="h-11 w-full text-sm font-semibold" disabled={request.isPending}>
                {request.isPending ? "Enviando…" : "Enviar link de recuperação"}
              </Button>
            </form>

            <p className="mt-6 text-center text-sm text-muted-foreground">
              Lembrou a senha?{" "}
              <Link to="/login" className="font-semibold text-foreground hover:underline">Entrar</Link>
            </p>
          </>
        )}
      </div>
    </div>
  );
}
