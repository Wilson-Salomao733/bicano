import { createFileRoute, Link } from "@tanstack/react-router";
import { BrandMark } from "@/components/BrandMark";
import { ArrowLeft } from "lucide-react";

export const Route = createFileRoute("/excluir-conta")({
  head: () => ({
    meta: [
      { title: "Excluir conta e dados — Bicano" },
      {
        name: "description",
        content: "Como solicitar a exclusão da conta e dos dados pessoais no Bicano.",
      },
    ],
  }),
  component: DeleteAccountScreen,
});

function DeleteAccountScreen() {
  return (
    <div className="min-h-screen bg-background">
      <div className="mx-auto max-w-3xl px-6 py-10">
        <Link
          to="/"
          className="inline-flex items-center gap-2 text-sm text-muted-foreground hover:text-foreground"
        >
          <ArrowLeft className="h-4 w-4" /> Voltar
        </Link>

        <div className="mt-8">
          <BrandMark size="md" className="mb-4 rounded-2xl" alt="" />
          <h1 className="font-display text-3xl font-bold tracking-tight">
            Excluir conta e dados — Bicano
          </h1>
          <p className="mt-2 text-sm text-muted-foreground">
            NEXTORIS TECHNOLOGY INOVA SIMPLES (I.S.) — desenvolvedor do app Bicano
          </p>
        </div>

        <div className="prose-bico mt-8 space-y-6 text-sm leading-relaxed text-muted-foreground">
          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">
              Como solicitar a exclusão
            </h2>
            <ol className="mt-2 list-decimal space-y-2 pl-5">
              <li>
                Envie um e-mail para{" "}
                <a
                  href="mailto:bicanoapp@gmail.com?subject=Exclusao%20de%20conta%20Bicano"
                  className="font-medium text-foreground underline"
                >
                  bicanoapp@gmail.com
                </a>{" "}
                com o assunto <strong className="text-foreground">Exclusão de conta Bicano</strong>.
              </li>
              <li>
                Informe o <strong className="text-foreground">e-mail cadastrado</strong> na conta
                que deseja excluir e, se possível, o nome completo usado no perfil.
              </li>
              <li>
                Confirme no e-mail que deseja excluir a conta e os dados associados. Podemos pedir
                uma confirmação adicional para evitar exclusões indevidas.
              </li>
            </ol>
            <p className="mt-3">
              Também pode pedir a exclusão pelo chat de suporte ou pelo e-mail de contato indicado
              no Google Play / App Store, usando as mesmas informações.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">Prazo</h2>
            <p>
              Após confirmar o pedido, processamos a exclusão em até{" "}
              <strong className="text-foreground">30 dias</strong>. Você receberá um e-mail quando a
              conta for excluída.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">Dados excluídos</h2>
            <p>Quando a conta é excluída, removemos ou anonimizamos, conforme aplicável:</p>
            <ul className="mt-2 list-disc space-y-1 pl-5">
              <li>dados de perfil (nome, e-mail, CPF, data de nascimento, foto);</li>
              <li>bicos publicados e candidaturas;</li>
              <li>mensagens de chat associadas à conta;</li>
              <li>preferências e dados de uso ligados à conta;</li>
              <li>chave PIX e dados de cobrança guardados no Bicano.</li>
            </ul>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">
              Dados que podem ser mantidos
            </h2>
            <p>
              Podemos manter, pelo período exigido por lei ou para defesa de direitos, registros
              mínimos de transações / pagamentos, logs de segurança e informações necessárias a
              obrigações fiscais ou regulatórias. Esses dados não são usados para outros fins.
            </p>
            <p className="mt-2">
              Assinaturas feitas pela App Store ou Google Play devem ser canceladas também na loja
              correspondente; a exclusão da conta no Bicano não cancela automaticamente a cobrança
              da loja.
            </p>
          </section>

          <section>
            <h2 className="font-display text-lg font-semibold text-foreground">
              Exclusão parcial de dados
            </h2>
            <p>
              Se quiser corrigir ou apagar dados específicos sem excluir a conta inteira (por
              exemplo, foto de perfil ou um bico), escreva para o mesmo e-mail descrevendo o que
              deseja alterar. Atendemos esses pedidos nos termos da LGPD.
            </p>
          </section>
        </div>

        <div className="mt-10 border-t border-border pt-6 text-sm text-muted-foreground">
          Veja também a{" "}
          <Link to="/privacidade" className="font-semibold text-foreground hover:underline">
            Política de Privacidade
          </Link>
          .
        </div>
      </div>
    </div>
  );
}
