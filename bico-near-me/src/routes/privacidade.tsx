import { createFileRoute, Link } from "@tanstack/react-router";
import { BrandMark } from "@/components/BrandMark";
import { ArrowLeft } from "lucide-react";

export const Route = createFileRoute("/privacidade")({
  head: () => ({
    meta: [
      { title: "Política de Privacidade — Bicano" },
      { name: "description", content: "Como o Bicano coleta, usa e protege seus dados pessoais." },
    ],
  }),
  component: PrivacyScreen,
});

const UPDATED_AT = "6 de junho de 2026";

function PrivacyScreen() {
  return (
    <div className="min-h-screen bg-background">
      <div className="mx-auto max-w-3xl px-6 py-10">
        <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-4 w-4" /> Voltar
        </Link>

        <div className="mt-8">
          <BrandMark size="md" className="mb-4 rounded-2xl" alt="" />
          <h1 className="font-display text-3xl font-bold tracking-tight">Política de Privacidade</h1>
          <p className="mt-2 text-sm text-muted-foreground">Última atualização: {UPDATED_AT}</p>
        </div>

        <div className="prose-bico mt-8 space-y-6 text-sm leading-relaxed text-muted-foreground">
          <section>
            <p>
              Esta Política descreve como o Bicano trata seus dados pessoais, em conformidade com a Lei Geral de Proteção de
              Dados (LGPD — Lei nº 13.709/2018).
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">1. Dados que coletamos</h2>
            <p>
              Coletamos os dados que você fornece ao se cadastrar e usar a plataforma, como nome, e-mail, senha (armazenada
              de forma criptografada), CPF, data de nascimento, chave PIX, foto de perfil e mensagens trocadas no chat.
              Também coletamos dados de uso e de localização aproximada para mostrar bicos próximos.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">2. Como usamos seus dados</h2>
            <p>
              Usamos seus dados para criar e gerenciar sua conta, conectar contratantes e prestadores, viabilizar acordos e
              pagamentos, prevenir fraudes, cumprir obrigações legais e melhorar a plataforma. O CPF e a data de nascimento
              são usados para identificação nas partes dos acordos e na assinatura de contratos.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">3. Compartilhamento</h2>
            <p>
              Compartilhamos dados estritamente necessários com provedores de pagamento (PSP), serviços de e-mail,
              armazenamento e mapas, sempre para viabilizar o funcionamento da plataforma. Não vendemos seus dados pessoais.
              Parte das informações de perfil (como nome e avaliações) fica visível para a outra parte de um acordo.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">4. Armazenamento e segurança</h2>
            <p>
              Adotamos medidas técnicas e organizacionais para proteger seus dados, incluiando criptografia de senha e
              controle de acesso. Mantemos os dados pelo tempo necessário para as finalidades descritas ou conforme exigido
              por lei.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">5. Seus direitos</h2>
            <p>
              Você pode solicitar acesso, correção, portabilidade ou exclusão dos seus dados, além de revogar
              consentimentos, nos termos da LGPD. Para exercer esses direitos, entre em contato conosco.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">6. Cookies</h2>
            <p>
              Utilizamos cookies e tecnologias semelhantes para manter sua sessão ativa e melhorar sua experiência. Você
              pode gerenciar os cookies nas configurações do seu navegador.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">7. Contato do encarregado</h2>
            <p>
              Para questões sobre privacidade e proteção de dados, escreva para{" "}
              <a href="mailto:bicanoapp@gmail.com" className="font-medium text-foreground underline">bicanoapp@gmail.com</a>.
            </p>
          </section>
        </div>

        <div className="mt-10 border-t border-border pt-6 text-sm text-muted-foreground">
          Veja também os{" "}
          <Link to="/termos" className="font-semibold text-foreground hover:underline">Termos de Uso</Link>.
        </div>
      </div>
    </div>
  );
}
