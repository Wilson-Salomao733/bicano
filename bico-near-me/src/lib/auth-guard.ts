import { useLayoutEffect } from "react";
import { redirect, useNavigate } from "@tanstack/react-router";
import { consumeAuthTokenFromHash, safeRedirectPath } from "@/lib/auth-handoff";
import { isAuthenticated } from "@/lib/auth-token";

/**
 * Rotas autenticadas: sem token → `/login?next=...` (ou landing se não houver destino).
 *
 * O token vive no `localStorage`, que não existe no SSR. Se rodássemos a checagem no servidor,
 * todo reload de rota protegida cairia em `/`. Por isso o `beforeLoad` só decide no cliente; durante
 * o SSR deixamos renderizar e o `useRedirectIfUnauthenticated` protege quem realmente não está logado.
 */
export function requireAuth(redirectPath?: string) {
  if (typeof window === "undefined") return;
  consumeAuthTokenFromHash();
  if (!isAuthenticated()) {
    const next = safeRedirectPath(redirectPath);
    if (next) {
      throw redirect({ to: "/login", search: { next } });
    }
    throw redirect({ to: "/" });
  }
}

export function redirectIfAuthenticated(next?: string) {
  if (typeof window === "undefined") return;
  consumeAuthTokenFromHash();
  if (isAuthenticated()) {
    throw redirect({ to: safeRedirectPath(next) ?? "/explorar" });
  }
}

/** Se o token sumir no cliente (ex.: outra aba ou limpeza do storage), sai da tela protegida sem depender só do `beforeLoad`. */
export function useRedirectIfUnauthenticated() {
  const navigate = useNavigate();
  useLayoutEffect(() => {
    consumeAuthTokenFromHash();
    if (!isAuthenticated()) {
      const next = safeRedirectPath(`${window.location.pathname}${window.location.search}`);
      void navigate({
        to: "/login",
        search: next ? { next } : undefined,
        replace: true,
      });
    }
  }, [navigate]);
}
