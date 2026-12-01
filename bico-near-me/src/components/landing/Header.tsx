import { Link } from "@tanstack/react-router";
import { BrandMark } from "@/components/BrandMark";

function scrollToSection(id: string) {
  const target = document.getElementById(id);
  if (!target) return;

  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  target.scrollIntoView({ behavior: reduceMotion ? "auto" : "smooth", block: "start" });
  window.history.replaceState(null, "", `#${id}`);
}

const pill =
  "items-center rounded-full border border-white/10 bg-black/55 px-4 py-2 text-sm font-medium text-white backdrop-blur-md transition-colors hover:bg-white/10";

export function Header() {
  return (
    <header className="pointer-events-none fixed inset-x-0 top-0 z-40">
      <div className="mx-auto flex max-w-7xl items-center justify-between gap-3 px-4 py-4">
        <Link to="/" className={`${pill} pointer-events-auto inline-flex min-w-0 gap-2.5 py-1.5 pl-1.5 pr-3 sm:pr-4`}>
          <span className="inline-flex h-11 w-11 shrink-0 items-center justify-center overflow-hidden rounded-full bg-black">
            <BrandMark
              size="sm"
              alt=""
              className="h-16 w-16 min-h-16 min-w-16 rounded-none bg-transparent shadow-none ring-0"
            />
          </span>
          <span className="font-display text-base font-semibold tracking-tight">BICANO</span>
        </Link>

        <nav className="pointer-events-auto flex shrink-0 items-center gap-2">
          <button
            type="button"
            onClick={() => scrollToSection("como-funciona")}
            className={`${pill} hidden cursor-pointer lg:inline-flex`}
          >
            Como funciona
          </button>
          <button
            type="button"
            onClick={() => scrollToSection("categorias")}
            className={`${pill} hidden cursor-pointer lg:inline-flex`}
          >
            Categorias
          </button>
          <button
            type="button"
            onClick={() => scrollToSection("outros-produtos")}
            className={`${pill} hidden cursor-pointer lg:inline-flex`}
          >
            Outros produtos
          </button>
          <Link to="/login" className={`${pill} inline-flex shrink-0 px-3 sm:px-4`}>
            Entrar
          </Link>
          <Link to="/cadastro" className={`${pill} inline-flex shrink-0 px-3 sm:px-4`}>
            Criar conta
          </Link>
        </nav>
      </div>
    </header>
  );
}
