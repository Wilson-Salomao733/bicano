import { BrandMark } from "@/components/BrandMark";

export function Footer() {
  return (
    <footer className="border-t border-border bg-card/40 py-8">
      <div className="mx-auto flex max-w-7xl flex-col items-center justify-between gap-2 px-4 text-xs text-muted-foreground md:flex-row">
        <div className="flex items-center gap-2">
          <BrandMark size="sm" alt="" />
          <span className="nudge-hover nudge-hover-muted">
            © 2026 Bicano · Trabalho rápido, dinheiro na mão.
          </span>
        </div>

        <span className="nudge-hover nudge-hover-muted text-center">
          Um produto da{" "}
          <a
            href="https://nextoris.com.br"
            target="_blank"
            rel="noopener noreferrer"
            className="underline"
          >
            Nextoris
          </a>{" "}
          · NEXTORIS TECHNOLOGY INOVA SIMPLES (I.S.) · CNPJ 68.383.269/0001-38 · Feito com 🧡 no
          Brasil
        </span>
      </div>
    </footer>
  );
}
