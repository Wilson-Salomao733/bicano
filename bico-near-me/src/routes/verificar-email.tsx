import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useEffect } from "react";
import { useMutation } from "@tanstack/react-query";
import { verifyEmailToken } from "@/lib/api";
import { Button } from "@/components/ui/button";
import { CheckCircle2, Loader2, XCircle } from "lucide-react";

export const Route = createFileRoute("/verificar-email")({
  validateSearch: (search: Record<string, unknown>) => ({
    token: typeof search.token === "string" ? search.token : "",
  }),
  component: VerifyEmailScreen,
});

function VerifyEmailScreen() {
  const { token } = Route.useSearch();
  const navigate = useNavigate({ from: "/verificar-email" });

  const verify = useMutation({
    mutationFn: () => verifyEmailToken(token),
  });

  useEffect(() => {
    if (token) verify.mutate();
  }, [token]);

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="w-full max-w-md rounded-2xl border border-border bg-card p-6 text-center shadow-card">
        {!token && (
          <>
            <XCircle className="mx-auto h-10 w-10 text-destructive" />
            <h1 className="mt-3 font-display text-2xl font-bold">Link inválido</h1>
            <p className="mt-2 text-sm text-muted-foreground">Token de confirmação ausente.</p>
          </>
        )}

        {token && verify.isPending && (
          <>
            <Loader2 className="mx-auto h-10 w-10 animate-spin text-primary" />
            <h1 className="mt-3 font-display text-2xl font-bold">Confirmando e-mail...</h1>
            <p className="mt-2 text-sm text-muted-foreground">Aguarde um instante.</p>
          </>
        )}

        {token && verify.isSuccess && (
          <>
            <CheckCircle2 className="mx-auto h-10 w-10 text-success" />
            <h1 className="mt-3 font-display text-2xl font-bold">Conta confirmada!</h1>
            <p className="mt-2 text-sm text-muted-foreground">Seu e-mail foi validado. Agora você pode entrar.</p>
          </>
        )}

        {token && verify.isError && (
          <>
            <XCircle className="mx-auto h-10 w-10 text-destructive" />
            <h1 className="mt-3 font-display text-2xl font-bold">Não foi possível confirmar</h1>
            <p className="mt-2 text-sm text-muted-foreground">O link pode estar expirado ou inválido.</p>
          </>
        )}

        <div className="mt-6 flex items-center justify-center gap-2">
          <Button asChild>
            <Link to="/login">Ir para login</Link>
          </Button>
          <Button variant="outline" onClick={() => navigate({ to: "/cadastro" })}>
            Cadastrar novamente
          </Button>
        </div>
      </div>
    </div>
  );
}
