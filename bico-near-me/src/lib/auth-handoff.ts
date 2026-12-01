import { setAuthToken } from "@/lib/auth-token";

const HASH_PREFIX = "auth_token=";

/** Caminho interno seguro para redirecionamento pós-login (evita open redirect). */
export function safeRedirectPath(next: string | undefined): string | undefined {
  if (!next) return undefined;
  const path = next.trim();
  if (!path.startsWith("/") || path.startsWith("//")) return undefined;
  return path;
}

/**
 * Sessão vinda do app mobile: `https://bicano.com.br/plus#auth_token=...`
 * O fragmento não vai para o servidor nem para logs de referrer.
 */
export function consumeAuthTokenFromHash(): boolean {
  if (typeof window === "undefined") return false;
  const hash = window.location.hash.replace(/^#/, "");
  if (!hash.startsWith(HASH_PREFIX)) return false;

  const raw = hash.slice(HASH_PREFIX.length);
  const token = decodeURIComponent(raw).trim();
  if (!token) return false;

  setAuthToken(token);
  const url = new URL(window.location.href);
  url.hash = "";
  window.history.replaceState(null, "", `${url.pathname}${url.search}`);
  return true;
}
