/** Nome curto para cabeçalhos — evita e-mail inteiro a estourar o layout. */
export function displayProfileName(name?: string | null, email?: string | null): string {
  const trimmed = (name ?? "").trim();
  if (trimmed) {
    if (trimmed.includes("@")) {
      const local = trimmed.split("@")[0]?.trim();
      if (local) return local;
    }
    return trimmed;
  }
  const local = email?.split("@")[0]?.trim();
  return local || "Usuário";
}
