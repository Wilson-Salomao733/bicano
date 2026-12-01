import { createFileRoute } from "@tanstack/react-router";
import { LandingPage } from "@/components/landing/Main";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "Bicano — Trabalhos informais perto de você" },
      {
        name: "description",
        content:
          "Bicano conecta quem precisa de um serviço com quem quer fazer um bico. Encontre oportunidades próximas em tempo real.",
      },
      { property: "og:title", content: "Bicano — Bicos perto de você" },
      {
        property: "og:description",
        content: "Trabalho rápido, dinheiro na mão.",
      },
    ],
  }),
  component: LandingPage,
});
