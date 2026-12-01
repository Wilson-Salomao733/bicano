import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { PasswordInput } from "@/components/PasswordInput";
import { BrandMark } from "@/components/BrandMark";
import { registerAccount } from "@/lib/api";
import { setAuthToken } from "@/lib/auth-token";
import { displayInitialLetter } from "@/lib/display-initial";
import { ArrowLeft } from "lucide-react";

export const Route = createFileRoute("/cadastro")({
  head: () => ({
    meta: [
      { title: "Criar conta — Bicano" },
      { name: "description", content: "Crie sua conta no Bicano em 1 minuto. Trabalhe ou contrate bicos perto de você." },
    ],
  }),
  component: SignupScreen,
});

function SignupScreen() {
  const navigate = useNavigate();
  const qc = useQueryClient();
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [cpf, setCpf] = useState("");
  const [dateOfBirth, setDateOfBirth] = useState("");
  const [acceptedTerms, setAcceptedTerms] = useState(false);

  const signup = useMutation({
    mutationFn: async () =>
      registerAccount({
        email: email.trim(),
        name: name.trim(),
        password,
        cpf: cpf.replace(/\D/g, ""),
        date_of_birth: dateOfBirth,
      }),
    onSuccess: async (res) => {
      await qc.invalidateQueries({ queryKey: ["me"] });
      // Cadastro nao deve autenticar automaticamente: sempre exigir confirmacao e login manual.
      setAuthToken(null);
      if ("token" in res.data) {
        toast.success("Conta criada. Confirme o e-mail para ativar e depois faça login. Se não achar na caixa de entrada, olhe no spam.");
      } else {
        toast.success("Enviamos um e-mail de confirmação. Verifique sua caixa de entrada — e também a pasta de spam.");
      }
      navigate({ to: "/login", replace: true });
    },
    onError: (e: Error) => {
      const msg = e.message;
      if (msg === "Esse e-mail já está em uso") {
        toast.error("Esse e-mail já está cadastrado. Faça login ou use outro e-mail.");
        return;
      }
      if (msg === "Este CPF já está cadastrado") {
        toast.error("Este CPF já está cadastrado em outra conta.");
        return;
      }
      if (msg === "validation_failed") {
        toast.error("Revise os dados do formulário e tente novamente.");
        return;
      }
      toast.error(msg || "Não foi possível criar a conta. Tente novamente.");
    },
  });

  return (
    <div className="min-h-screen bg-background">
      <div className="mx-auto max-w-2xl px-6 py-10">
        <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Voltar
        </Link>

        <div className="mt-8">
          {name.trim() ? (
            <div
              className="mb-4 inline-flex h-12 w-12 items-center justify-center rounded-2xl bg-primary font-display text-2xl font-bold uppercase text-primary-foreground"
              aria-hidden
            >
              {displayInitialLetter(name, email)}
            </div>
          ) : (
            <div className="mb-4" aria-hidden>
              <BrandMark size="md" className="rounded-2xl" alt="" />
            </div>
          )}
          <h1 className="nudge-hover-block font-display text-3xl font-bold tracking-tight">Crie sua conta</h1>
          <p className="nudge-hover-block nudge-hover-muted mt-2 text-sm text-muted-foreground">Em menos de 1 minuto você está dentro.</p>
        </div>

        <form
          className="mt-8 space-y-4"
          onSubmit={(e) => {
            e.preventDefault();
            const cpfDigits = cpf.replace(/\D/g, "");
            if (cpfDigits.length !== 11) {
              toast.error("Informe um CPF com 11 dígitos.");
              return;
            }
            if (!dateOfBirth) {
              toast.error("Informe sua data de nascimento.");
              return;
            }
            if (!acceptedTerms) {
              toast.error("Você precisa aceitar os Termos de Uso e a Política de Privacidade.");
              return;
            }
            signup.mutate();
          }}
        >
          <div className="space-y-1.5">
            <Label htmlFor="name" className="nudge-hover">Nome completo</Label>
            <Input
              id="name"
              className="h-11"
              placeholder="João Pereira"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
              minLength={2}
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="email" className="nudge-hover">E-mail</Label>
            <Input
              id="email"
              type="email"
              className="h-11"
              placeholder="voce@email.com"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="password" className="nudge-hover">Senha</Label>
            <PasswordInput
              id="password"
              className="h-11"
              placeholder="Mínimo 8 caracteres"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
              minLength={8}
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="cpf" className="nudge-hover">CPF</Label>
            <Input
              id="cpf"
              type="text"
              inputMode="numeric"
              autoComplete="off"
              className="h-11"
              placeholder="000.000.000-00 ou só números"
              value={cpf}
              onChange={(e) => setCpf(e.target.value)}
              required
            />
            <p className="nudge-hover-block nudge-hover-muted text-xs text-muted-foreground">Usamos o CPF para segurança da conta (validação sintática).</p>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="dob" className="nudge-hover">Data de nascimento</Label>
            <Input
              id="dob"
              type="date"
              className="h-11"
              value={dateOfBirth}
              onChange={(e) => setDateOfBirth(e.target.value)}
              required
              max={new Date().toISOString().slice(0, 10)}
            />
          </div>

          <label className="flex items-start gap-2 text-xs text-muted-foreground">
            <input
              type="checkbox"
              className="mt-0.5 h-4 w-4 rounded border-border"
              checked={acceptedTerms}
              onChange={(e) => setAcceptedTerms(e.target.checked)}
              required
            />
            <span>
              Li e concordo com os{" "}
              <Link to="/termos" target="_blank" className="underline hover:text-foreground">Termos de Uso</Link> e a{" "}
              <Link to="/privacidade" target="_blank" className="underline hover:text-foreground">Política de Privacidade</Link>,
              e com a política de tolerância zero a conteúdo abusivo.
            </span>
          </label>

          <Button type="submit" className="h-11 w-full text-sm font-semibold" disabled={signup.isPending || !acceptedTerms}>
            {signup.isPending ? "Criando…" : "Criar conta"}
          </Button>
        </form>

        <p className="mt-6 text-center text-sm text-muted-foreground">
          Já tem conta?{" "}
          <Link to="/login" className="font-semibold text-foreground hover:underline">Entrar</Link>
        </p>
      </div>
    </div>
  );
}
