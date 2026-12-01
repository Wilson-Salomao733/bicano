/** Uma letra para avatar placeholder (nome ou parte local do e-mail). */
import { displayProfileName } from "@/lib/display-name";

export function displayInitialLetter(name?: string | null, email?: string | null): string {
  const n = displayProfileName(name, email);
  if (n && n !== "Usuário") return n.slice(0, 1).toLocaleUpperCase("pt-BR");
  const local = email?.split("@")[0]?.trim();
  if (local) return local.slice(0, 1).toLocaleUpperCase("pt-BR");
  return "?";
}
