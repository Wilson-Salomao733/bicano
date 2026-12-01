import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { PasswordInput } from "@/components/PasswordInput";
import { BrandMark } from "@/components/BrandMark";
import { GoogleSignInButton } from "@/components/GoogleSignInButton";
import { loginWithGoogleIdToken, loginWithPassword } from "@/lib/api";
import { safeRedirectPath } from "@/lib/auth-handoff";
import { setAuthToken } from "@/lib/auth-token";
import { redirectIfAuthenticated } from "@/lib/auth-guard";
import { ArrowLeft, Mail, Lock } from "lucide-react";

export const Route = createFileRoute("/login")({
  validateSearch: (search: Record<string, unknown>) => ({
    next: typeof search.next === "string" ? search.next : undefined,
  }),
  beforeLoad: ({ search }) => redirectIfAuthenticated(search.next),
  head: () => ({
    meta: [
      { title: "Entrar — Bicano" },
      { name: "description", content: "Acesse sua conta Bicano e encontre bicos perto de você." },
    ],
  }),
  component: LoginScreen,
});

function LoginScreen() {
  const navigate = useNavigate();
  const { next: nextRaw } = Route.useSearch();
  const afterLogin = safeRedirectPath(nextRaw) ?? "/explorar";
  const qc = useQueryClient();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [acceptedTerms, setAcceptedTerms] = useState(false);

  const login = useMutation({
    mutationFn: async () => {
      const r = await loginWithPassword(email.trim(), password);
      setAuthToken(r.data.token);
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["me"] });
      toast.success(afterLogin === "/plus" ? "Entrou — escolha seu plano." : "Bem-vindo de volta!");
      navigate({ to: afterLogin });
    },
    onError: (e: Error) => {
      const m = e.message;
      toast.error(
        m === "network_error"
          ? "Não foi possível contactar o servidor. Verifique sua conexão e tente de novo."
          : m === "invalid_credentials"
          ? "E-mail ou senha incorretos."
          : m === "email_not_verified"
            ? "Confirme seu e-mail antes de entrar. Verifique a caixa de entrada e também a pasta de spam."
            : m === "oauth_only_account"
              ? "Esta conta foi criada com Google. Use o botão abaixo para entrar."
              : m
      );
    },
  });

  const loginGoogle = useMutation({
    mutationFn: async (idToken: string) => {
      const r = await loginWithGoogleIdToken(idToken);
      setAuthToken(r.data.token);
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["me"] });
      toast.success(afterLogin === "/plus" ? "Entrou — escolha seu plano." : "Bem-vindo de volta!");
      navigate({ to: afterLogin });
    },
    onError: (e: Error) => {
      const m = e.message;
      const msg =
        m === "google_oauth_not_configured"
          ? "Login Google indisponível: configure GOOGLE_CLIENT_ID no servidor."
          : m === "invalid_google_token"
            ? "Não foi possível validar a sessão Google. Tente de novo."
            : m === "google_account_conflict"
              ? "Este e-mail já está ligado a outra conta Google."
              : m;
      toast.error(msg);
    },
  });

  return (
    <div className="min-h-screen bg-background">
      <div className="mx-auto grid min-h-screen max-w-7xl grid-cols-1 lg:grid-cols-2">
        <aside className="relative hidden overflow-hidden border-r border-border bg-card lg:block">
          <img
            src="/login-hero.png"
            alt=""
            className="absolute inset-0 h-full w-full object-cover object-[50%_30%]"
            aria-hidden
          />
          <div
            className="absolute inset-0 bg-gradient-to-t from-card from-15% via-card/75 via-55% to-card/25"
            aria-hidden
          />
          <div className="absolute inset-0 bg-[radial-gradient(circle_at_30%_20%,oklch(1_0_0/0.06),transparent_60%)]" aria-hidden />
          <div className="relative z-10 flex h-full min-h-[32rem] flex-col justify-between p-10">
            <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
              <ArrowLeft className="h-4 w-4" /> Voltar
            </Link>
            <div>
              <BrandMark size="md" className="mb-6 rounded-2xl" alt="" />
              <h2 className="nudge-hover-block font-display text-4xl font-bold leading-tight tracking-tight">Bicos próximos.<br /><span className="text-muted-foreground">Renda hoje.</span></h2>
              <p className="nudge-hover-block nudge-hover-muted mt-4 max-w-sm text-sm text-muted-foreground">Entre para ver os bicos reais da sua região.</p>
            </div>
          </div>
        </aside>

        <main className="flex items-center justify-center p-6 sm:p-10">
          <div className="w-full max-w-sm">
            <Link to="/" className="mb-8 inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground lg:hidden">
              <ArrowLeft className="h-4 w-4" /> Voltar
            </Link>

            <h1 className="nudge-hover-block font-display text-3xl font-bold tracking-tight">Bem-vindo de volta</h1>
            <p className="nudge-hover-block nudge-hover-muted mt-2 text-sm text-muted-foreground">
              {afterLogin === "/plus"
                ? "Entre com a mesma conta do app para assinar um plano."
                : "Entre para ver os bicos perto de você."}
            </p>

            <form className="mt-8 space-y-4" onSubmit={(e) => { e.preventDefault(); if (!acceptedTerms) { toast.error("Aceite os Termos de Uso e a Política de Privacidade para entrar."); return; } login.mutate(); }}>
              <div className="space-y-1.5">
                <Label htmlFor="email" className="nudge-hover">E-mail</Label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                  <Input id="email" type="email" placeholder="voce@email.com" className="h-11 pl-9" value={email} onChange={(e) => setEmail(e.target.value)} required />
                </div>
              </div>

              <div className="space-y-1.5">
                <div className="flex items-center justify-between">
                  <Label htmlFor="password" className="nudge-hover">Senha</Label>
                  <Link to="/esqueci-senha" className="text-xs text-muted-foreground hover:text-foreground">Esqueci</Link>
                </div>
                <div className="relative">
                  <Lock className="pointer-events-none absolute left-3 top-1/2 z-10 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                  <PasswordInput id="password" placeholder="••••••••" className="h-11 pl-9" value={password} onChange={(e) => setPassword(e.target.value)} required minLength={8} />
                </div>
              </div>

              <label className="flex items-start gap-2 text-xs text-muted-foreground">
                <input
                  type="checkbox"
                  className="mt-0.5 h-4 w-4 rounded border-border"
                  checked={acceptedTerms}
                  onChange={(e) => setAcceptedTerms(e.target.checked)}
                />
                <span>
                  Li e concordo com os{" "}
                  <Link to="/termos" target="_blank" className="underline hover:text-foreground">Termos de Uso</Link> e a{" "}
                  <Link to="/privacidade" target="_blank" className="underline hover:text-foreground">Política de Privacidade</Link>.
                </span>
              </label>

              <Button type="submit" className="h-11 w-full text-sm font-semibold" disabled={login.isPending || !acceptedTerms}>{login.isPending ? "Entrando…" : "Entrar"}</Button>
            </form>

            <div className="my-6 flex items-center gap-3 text-xs text-muted-foreground">
              <span className="h-px flex-1 bg-border" /> ou continue com <span className="h-px flex-1 bg-border" />
            </div>
            <GoogleSignInButton
              onCredential={(jwt) => {
                if (!acceptedTerms) {
                  toast.error("Aceite os Termos de Uso e a Política de Privacidade para entrar.");
                  return;
                }
                loginGoogle.mutate(jwt);
              }}
              disabled={login.isPending || loginGoogle.isPending || !acceptedTerms}
            />

            <p className="mt-8 text-center text-sm text-muted-foreground">Ainda não tem conta? <Link to="/cadastro" className="font-semibold text-foreground hover:underline">Cadastre-se</Link></p>
          </div>
        </main>
      </div>
    </div>
  );
}
