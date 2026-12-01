import { createFileRoute, Link } from "@tanstack/react-router";
import { BrandMark } from "@/components/BrandMark";
import { ArrowLeft } from "lucide-react";

export const Route = createFileRoute("/termos")({
  head: () => ({
    meta: [
      { title: "Termos de Uso — Bicano" },
      { name: "description", content: "Termos de Uso da plataforma Bicano." },
    ],
  }),
  component: TermsScreen,
});

const UPDATED_AT = "6 de junho de 2026";

function TermsScreen() {
  return (
    <div className="min-h-screen bg-background">
      <div className="mx-auto max-w-3xl px-6 py-10">
        <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Voltar
        </Link>

        <div className="mt-8">
          <BrandMark size="md" className="mb-4 rounded-2xl" alt="" />
          <h1 className="font-display text-3xl font-bold tracking-tight">Termos de Uso</h1>
          <p className="mt-2 text-sm text-muted-foreground">Última atualização: {UPDATED_AT}</p>
        </div>

        <div className="prose-bico mt-8 space-y-6 text-sm leading-relaxed text-muted-foreground">
          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">1. Aceitação dos termos</h2>
            <p>
              Ao criar uma conta ou usar a plataforma Bicano ("Bicano", "plataforma", "nós"), você concorda com estes Termos de
              Uso e com a nossa{" "}
              <Link to="/privacidade" className="font-medium text-foreground underline">Política de Privacidade</Link>. Se
              você não concordar, não utilize a plataforma.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">2. O que é o Bicano</h2>
            <p>
              O Bicano é uma plataforma que conecta pessoas que precisam de serviços ("contratantes") a pessoas que oferecem
              esses serviços ("prestadores"). O Bicano é um intermediário: não somos empregadores dos prestadores nem parte
              dos serviços prestados entre os usuários.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">3. Cadastro e conta</h2>
            <p>
              Para usar o Bicano você deve ter pelo menos 18 anos e fornecer informações verdadeiras, completas e atualizadas,
              incluindo nome, e-mail, CPF e data de nascimento. Você é responsável por manter a confidencialidade da sua
              senha e por todas as atividades realizadas na sua conta.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">4. Acordos de serviço e pagamentos</h2>
            <p>
              Contratante e prestador podem firmar acordos de serviço dentro da plataforma, com valor, descrição e
              assinatura digital de ambas as partes. Os pagamentos são processados por provedores de pagamento (PSP)
              parceiros. O Bicano pode cobrar uma taxa de intermediação sobre o valor do serviço, informada antes da
              confirmação do acordo.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">5. Responsabilidades dos usuários</h2>
            <p>
              Os usuários se comprometem a agir com boa-fé, cumprir os acordos firmados, não publicar conteúdo ilegal,
              ofensivo ou fraudulento e não burlar a plataforma (por exemplo, combinando pagamentos por fora para evitar
              taxas). A qualidade, segurança e legalidade dos serviços são de responsabilidade do prestador.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">6. Limitação de responsabilidade</h2>
            <p>
              O Bicano não se responsabiliza por danos decorrentes da relação entre contratante e prestador, pela execução
              dos serviços ou por condutas dos usuários. A plataforma é oferecida "como está", sem garantias de
              disponibilidade ininterrupta.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">7. Suspensão e encerramento</h2>
            <p>
              Podemos suspender ou encerrar contas que violem estes Termos, a legislação aplicável ou que apresentem risco
              à segurança da plataforma e dos demais usuários.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">8. Alterações</h2>
            <p>
              Podemos atualizar estes Termos periodicamente. Mudanças relevantes serão comunicadas pelos canais da
              plataforma. O uso continuado após as alterações representa concordância com a nova versão.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">9. Contato</h2>
            <p>
              Dúvidas sobre estes Termos podem ser enviadas para{" "}
              <a href="mailto:bicanoapp@gmail.com" className="font-medium text-foreground underline">bicanoapp@gmail.com</a>.
            </p>
          </section>
        </div>

        <div className="mt-10 border-t border-border pt-6 text-sm text-muted-foreground">
          Veja também a{" "}
          <Link to="/privacidade" className="font-semibold text-foreground hover:underline">Política de Privacidade</Link>.
        </div>
      </div>
    </div>
  );
}
