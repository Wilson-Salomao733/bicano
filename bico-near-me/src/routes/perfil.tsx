import { createFileRoute, Link } from "@tanstack/react-router";
import { useEffect, useMemo, useRef, useState } from "react";
import { useMutation, useQuery } from "@tanstack/react-query";
import { useNavigate } from "@tanstack/react-router";
import { useQueryClient } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { JobCard } from "@/components/JobCard";
import { bicosToJobs } from "@/lib/jobs";
import { createAvatarUpload, deleteMyAccount, fetchMe, fetchMyBicos, fetchReverseGeocode, updateBico, updateMyProfile } from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { setAuthToken } from "@/lib/auth-token";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Star, Wallet, Briefcase, TrendingUp, Camera } from "lucide-react";
import { displayInitialLetter } from "@/lib/display-initial";
import { displayProfileName } from "@/lib/display-name";
import { isPaidTier } from "@/lib/subscription-tier-visual";
import { SubscriptionPlanSummaryCard } from "@/components/SubscriptionPlanSummaryCard";
import { TierBadge } from "@/components/TierBadge";
import { toast } from "sonner";

export const Route = createFileRoute("/perfil")({
  beforeLoad: () => requireAuth("/perfil"),
  head: () => ({
    meta: [
      { title: "Meus bicos — Bicano" },
      { name: "description", content: "Acompanhe seus bicos aceitos, ganhos e avaliações no Bicano." },
    ],
  }),
  component: ProfileScreen,
});

function ProfileScreen() {
  useRedirectIfUnauthenticated();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const me = useQuery({ queryKey: ["me"], queryFn: async () => (await fetchMe()).data.user });
  const mine = useQuery({
    queryKey: ["me-bicos"],
    queryFn: async () => (await fetchMyBicos()).data.bicos,
  });

  const openRaw = useMemo(() => (mine.data ?? []).filter((b) => b.status === "open"), [mine.data]);
  const otherRaw = useMemo(() => (mine.data ?? []).filter((b) => b.status !== "open"), [mine.data]);
  const openJobs = useMemo(() => bicosToJobs(openRaw), [openRaw]);
  const otherJobs = useMemo(() => bicosToJobs(otherRaw), [otherRaw]);

  const total = (mine.data ?? []).reduce((sum, b) => sum + (b.pay_estimate || 0), 0);
  const displayName = displayProfileName(me.data?.name, me.data?.email);
  const [name, setName] = useState("");
  const [avatarUrl, setAvatarUrl] = useState("");
  const [avatarFile, setAvatarFile] = useState<File | null>(null);
  const [bio, setBio] = useState("");
  const [searchKeywords, setSearchKeywords] = useState<string[]>([]);
  const [keywordDraft, setKeywordDraft] = useState("");
  const [homeAddressText, setHomeAddressText] = useState("");
  const [homeLatitude, setHomeLatitude] = useState<number | null>(null);
  const [homeLongitude, setHomeLongitude] = useState<number | null>(null);
  const [locatingHome, setLocatingHome] = useState(false);
  const bioMax = 500;
  const maxKeywords = me.data?.subscription?.max_search_keywords ?? 0;
  const maxKeywordLength = 40;
  const maxAvatarSizeBytes = 2 * 1024 * 1024;
  const avatarInputRef = useRef<HTMLInputElement>(null);
  const avatarChanged = (avatarUrl || "") !== (me.data?.avatar_url ?? "");

  const handleAvatarFile = (file: File | undefined) => {
    if (!file) return;
    if (file.size > maxAvatarSizeBytes) {
      toast.error("Imagem muito grande. Use ate 2MB.");
      return;
    }
    if (!file.type.startsWith("image/")) {
      toast.error("Escolha um arquivo de imagem.");
      return;
    }
    setAvatarFile(file);
    setAvatarUrl(URL.createObjectURL(file));
  };

  useEffect(() => {
    if (!me.data) return;
    setName(me.data.name ?? "");
    setAvatarUrl(me.data.avatar_url ?? "");
    setAvatarFile(null);
    setBio(me.data.bio ?? "");
    setSearchKeywords(me.data.search_keywords ?? []);
    setKeywordDraft("");
    setHomeAddressText(me.data.home_address_text ?? "");
    setHomeLatitude(me.data.home_latitude ?? null);
    setHomeLongitude(me.data.home_longitude ?? null);
  }, [me.data]);

  const addKeyword = () => {
    const raw = keywordDraft.trim().toLowerCase().replace(/\s+/g, " ");
    if (!raw) return;
    if (raw.length > maxKeywordLength) {
      toast.error(`Cada palavra-chave pode ter no máximo ${maxKeywordLength} caracteres.`);
      return;
    }
    if (searchKeywords.includes(raw)) {
      setKeywordDraft("");
      return;
    }
    if (searchKeywords.length >= maxKeywords) {
      toast.error(`Você pode cadastrar no máximo ${maxKeywords} palavras-chave.`);
      return;
    }
    setSearchKeywords((prev) => [...prev, raw]);
    setKeywordDraft("");
  };

  const useCurrentLocationForHome = async () => {
    if (!navigator.geolocation) {
      toast.error("Geolocalização não disponível neste navegador.");
      return;
    }
    setLocatingHome(true);
    try {
      const pos = await new Promise<GeolocationPosition>((resolve, reject) => {
        navigator.geolocation.getCurrentPosition(resolve, reject, { enableHighAccuracy: true, timeout: 15000 });
      });
      const lat = pos.coords.latitude;
      const lng = pos.coords.longitude;
      setHomeLatitude(lat);
      setHomeLongitude(lng);
      try {
        const geo = await fetchReverseGeocode(lat, lng);
        setHomeAddressText(geo.data.formatted_address || homeAddressText);
      } catch {
        // coords bastam
      }
      toast.success("Localização capturada.");
    } catch {
      toast.error("Não foi possível obter a localização. Verifique as permissões do navegador.");
    } finally {
      setLocatingHome(false);
    }
  };

  const profileMutation = useMutation({
    mutationFn: async () => {
      let nextAvatarUrl: string | null = avatarUrl.trim() || null;

      if (avatarFile) {
        const upload = (await createAvatarUpload(avatarFile.type || "image/jpeg")).data;
        const res = await fetch(upload.upload_url, {
          method: upload.method,
          headers: { ...(upload.headers ?? {}), "Content-Type": avatarFile.type || "image/jpeg" },
          body: avatarFile,
        });

        if (!res.ok) throw new Error("avatar_upload_failed");
        nextAvatarUrl = upload.public_url;
      }

      const hasHomeCoords = homeLatitude != null && homeLongitude != null;
      return updateMyProfile({
        name: name.trim(),
        avatar_url: nextAvatarUrl,
        bio: bio.trim() || null,
        search_keywords: searchKeywords,
        home_address_text: homeAddressText.trim() || null,
        home_latitude: hasHomeCoords ? homeLatitude : null,
        home_longitude: hasHomeCoords ? homeLongitude : null,
      });
    },
    onSuccess: async () => {
      toast.success("Perfil atualizado.");
      setAvatarFile(null);
      await qc.invalidateQueries({ queryKey: ["me"] });
    },
    onError: () => toast.error("Nao foi possivel salvar o perfil."),
  });

  const closeBicoMutation = useMutation({
    mutationFn: (bicoId: string) => updateBico(bicoId, { status: "cancelled" }),
    onSuccess: async () => {
      toast.success("Bico encerrado.");
      await qc.invalidateQueries({ queryKey: ["me-bicos"] });
      await qc.invalidateQueries({ queryKey: ["bicos"] });
    },
    onError: (e: Error) => toast.error(e.message || "Nao foi possivel encerrar o bico."),
  });

  const signOut = async () => {
    setAuthToken(null);
    await qc.invalidateQueries({ queryKey: ["me"] });
    navigate({ to: "/" });
  };

  const deleteAccountMutation = useMutation({
    mutationFn: () => deleteMyAccount(),
    onSuccess: async () => {
      setAuthToken(null);
      await qc.invalidateQueries({ queryKey: ["me"] });
      toast.success("Sua conta foi excluída.");
      navigate({ to: "/" });
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível excluir a conta."),
  });

  const onDeleteAccount = () => {
    const ok = confirm(
      "Excluir sua conta permanentemente?\n\nSeus dados pessoais serão removidos e seus anúncios abertos encerrados. Esta ação não pode ser desfeita."
    );
    if (!ok) return;
    const confirmText = prompt('Para confirmar, digite EXCLUIR:');
    if ((confirmText ?? "").trim().toUpperCase() !== "EXCLUIR") {
      toast.error("Exclusão cancelada.");
      return;
    }
    deleteAccountMutation.mutate();
  };

  return (
    <div className="min-h-screen bg-background">
      <AppHeader />
      <section className="border-b border-border bg-gradient-to-br from-accent/40 to-background">
        <div className="mx-auto max-w-7xl px-4 py-10">
          <div className="flex flex-col gap-6 md:flex-row md:items-center md:justify-between">
            <div className="flex items-center gap-4">
              <div className="relative shrink-0">
                <input
                  ref={avatarInputRef}
                  type="file"
                  accept="image/*"
                  className="hidden"
                  onChange={(e) => {
                    handleAvatarFile(e.target.files?.[0]);
                    e.target.value = "";
                  }}
                />
                <button
                  type="button"
                  onClick={() => avatarInputRef.current?.click()}
                  className="group relative block h-20 w-20 overflow-hidden rounded-3xl ring-4 ring-background shadow-glow"
                  title="Alterar foto de perfil"
                  aria-label="Alterar foto de perfil"
                >
                  {avatarUrl ? (
                    <img src={avatarUrl} alt={displayName} className="h-20 w-20 object-cover" />
                  ) : (
                    <span className="flex h-20 w-20 items-center justify-center bg-gradient-to-br from-primary to-primary/60 font-display text-3xl font-bold uppercase text-primary-foreground">
                      {me.data ? displayInitialLetter(me.data.name, me.data.email) : "?"}
                    </span>
                  )}
                  <span className="absolute inset-x-0 bottom-0 flex items-center justify-center gap-1 bg-black/55 py-1 text-[10px] font-medium text-white opacity-0 transition-opacity group-hover:opacity-100">
                    <Camera className="h-3 w-3" /> Alterar
                  </span>
                </button>
                {avatarUrl && (
                  <button
                    type="button"
                    onClick={() => {
                      setAvatarUrl("");
                      setAvatarFile(null);
                    }}
                    className="absolute -right-1 -top-1 flex h-6 w-6 items-center justify-center rounded-full border border-border bg-background text-xs text-muted-foreground shadow-sm hover:text-foreground"
                    title="Remover foto"
                    aria-label="Remover foto"
                  >
                    ×
                  </button>
                )}
              </div>
              <div className="min-w-0 flex-1">
                <p className="text-xs font-medium uppercase tracking-wider text-muted-foreground">Olá,</p>
                <h1 className="flex min-w-0 items-center gap-2 font-display text-2xl font-bold md:text-3xl">
                  <span className="min-w-0 truncate">{displayName}</span>
                  <TierBadge tier={me.data?.subscription?.tier} size="md" className="shrink-0" />
                </h1>
                <p className="mt-1 inline-flex items-center gap-1 text-sm text-muted-foreground"><Star className="h-4 w-4 fill-warning text-warning" /> conta ativa · {mine.data?.length ?? 0} bicos</p>
                {avatarChanged && (
                  <p className="mt-1 text-xs text-primary">Foto alterada — clique em “Salvar perfil” para confirmar.</p>
                )}
                <Button variant="outline" size="sm" className="mt-3 rounded-full" onClick={signOut}>
                  Sair
                </Button>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-3">
              <Stat icon={<Wallet className="h-4 w-4" />} label="Valor publicado" value={total > 0 ? total.toLocaleString("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 }) : "—"} />
              <Stat icon={<Briefcase className="h-4 w-4" />} label="Abertos" value={String(openJobs.length)} />
              <Stat icon={<TrendingUp className="h-4 w-4" />} label="Encerrados" value={String(otherJobs.length)} />
            </div>
          </div>
        </div>
      </section>

      <section className="mx-auto max-w-7xl px-4 py-8">
        <div className="rounded-2xl border border-border bg-card p-4 md:p-5">
          <h2 className="font-display text-xl font-semibold">Perfil publico</h2>
          <p className="mt-1 text-xs text-muted-foreground">Adicione foto e descricao para passar mais confianca.</p>
          <form
            className="mt-4 grid gap-3"
            onSubmit={(e) => {
              e.preventDefault();
              if (!name.trim()) {
                toast.error("Informe seu nome.");
                return;
              }
              if (bio.length > bioMax) {
                toast.error(`A descricao deve ter no maximo ${bioMax} caracteres.`);
                return;
              }
              profileMutation.mutate();
            }}
          >
            <Input value={name} onChange={(e) => setName(e.target.value)} placeholder="Seu nome" />
            <div className="space-y-1">
              <Textarea
                value={bio}
                onChange={(e) => setBio(e.target.value)}
                maxLength={bioMax}
                placeholder="Fale um pouco sobre voce..."
                className="min-h-24"
              />
              <div className="text-right text-xs text-muted-foreground">
                {bio.length}/{bioMax}
              </div>
            </div>
            <div>
              <Button type="submit" className="rounded-full" disabled={profileMutation.isPending}>
                {profileMutation.isPending ? "Salvando..." : "Salvar perfil"}
              </Button>
            </div>
          </form>
        </div>

        <div className="mt-4 rounded-2xl border border-border bg-card p-4 md:p-5">
          <h2 className="font-display text-xl font-semibold">Palavras-chave para busca</h2>
          <p className="mt-1 text-xs text-muted-foreground">
            Profissões ou serviços que você oferece. O limite depende do seu plano ({maxKeywords}{" "}
            {maxKeywords === 1 ? "palavra-chave" : "palavras-chave"}).
          </p>
          <div className="mt-3 flex flex-wrap gap-2">
            {searchKeywords.map((kw) => (
              <button
                key={kw}
                type="button"
                className="inline-flex items-center gap-1 rounded-full border border-border bg-background px-3 py-1 text-sm"
                onClick={() => setSearchKeywords((prev) => prev.filter((k) => k !== kw))}
              >
                {kw}
                <span aria-hidden>×</span>
              </button>
            ))}
          </div>
          <div className="mt-3 flex gap-2">
            <Input
              value={keywordDraft}
              onChange={(e) => setKeywordDraft(e.target.value)}
              placeholder="Ex.: jardineiro, eletricista"
              maxLength={maxKeywordLength}
              onKeyDown={(e) => {
                if (e.key === "Enter") {
                  e.preventDefault();
                  addKeyword();
                }
              }}
            />
            <Button
              type="button"
              variant="outline"
              className="rounded-full"
              disabled={searchKeywords.length >= maxKeywords}
              onClick={addKeyword}
            >
              Adicionar
            </Button>
          </div>
          <p className="mt-2 text-right text-xs text-muted-foreground">
            {searchKeywords.length}/{maxKeywords}
          </p>
        </div>

        <div className="mt-4 rounded-2xl border border-border bg-card p-4 md:p-5">
          <h2 className="font-display text-xl font-semibold">Endereço casa</h2>
          <p className="mt-1 text-xs text-muted-foreground">
            Usado para aparecer nas buscas de profissionais próximos (raio de 50 km). Não é mostrado
            publicamente.
          </p>
          <div className="mt-3 grid gap-3">
            <div className="space-y-1">
              <Label htmlFor="home-address">Endereço</Label>
              <Input
                id="home-address"
                value={homeAddressText}
                onChange={(e) => setHomeAddressText(e.target.value)}
                placeholder="Rua, bairro, cidade…"
              />
            </div>
            <Button
              type="button"
              variant="outline"
              className="w-fit rounded-full"
              disabled={locatingHome}
              onClick={() => void useCurrentLocationForHome()}
            >
              {locatingHome ? "Obtendo localização…" : "Usar minha localização"}
            </Button>
            {homeLatitude != null && homeLongitude != null ? (
              <p className="text-xs text-muted-foreground">
                Localização salva · {homeLatitude.toFixed(5)}, {homeLongitude.toFixed(5)}
              </p>
            ) : (
              <p className="text-xs text-muted-foreground">
                Sem coordenadas ainda — use a localização para entrar nas buscas por proximidade.
              </p>
            )}
            <div>
              <Button
                type="button"
                className="rounded-full"
                disabled={profileMutation.isPending}
                onClick={() => profileMutation.mutate()}
              >
                {profileMutation.isPending ? "Salvando..." : "Salvar palavras-chave e endereço"}
              </Button>
            </div>
          </div>
        </div>

        {me.data?.is_admin ? (
          <div className="mb-8 rounded-2xl border border-primary/30 bg-primary/5 p-4 md:p-5">
            <h2 className="font-display text-xl font-semibold">Backoffice</h2>
            <p className="mt-1 text-sm text-muted-foreground">
              Área da equipe para Operações manuais, denúncias, e processos internos.
            </p>
            <Button asChild className="mt-4 rounded-full">
              <Link to="/backoffice">Abrir backoffice</Link>
            </Button>
          </div>
        ) : null}

        <div className="mb-8">
          <h2 className="mb-3 font-display text-xl font-semibold">Seu plano</h2>
          {me.data?.subscription && isPaidTier(me.data.subscription.tier) ? (
            <SubscriptionPlanSummaryCard
              href="/plus"
              tier={me.data.subscription.tier}
              tierName={`${me.data.subscription.tier_name} ativo`}
              metalLabel={me.data.subscription.metal_label}
              subtitle={[
                me.data.subscription.subscription_active_until
                  ? `Válido até ${new Date(me.data.subscription.subscription_active_until).toLocaleDateString("pt-BR")}`
                  : null,
                me.data.subscription.unlimited_chats
                  ? "Chats ilimitados."
                  : `${me.data.subscription.daily_bico_access_remaining ?? "—"} bicos novos restantes hoje.`,
              ]
                .filter(Boolean)
                .join(" · ")}
              actionLabel="Ver plano"
            />
          ) : (
            <SubscriptionPlanSummaryCard
              href="/plus"
              tier="free"
              tierName="Plano Grátis"
              subtitle={`${me.data?.subscription?.daily_bico_access_remaining ?? "—"} bicos novos restantes hoje · raio ${me.data?.subscription?.search_radius_km ?? "—"} km.`}
              actionLabel="Ver planos"
            />
          )}
        </div>

        <h2 className="font-display text-xl font-semibold">Bicos abertos</h2>
        <div className="mt-4 grid gap-3 md:grid-cols-2">
          {openJobs.length > 0 ? (
            openJobs.map((j) => {
              const blocked = Boolean(j.cancellationBlockedHint);
              return (
                <div key={j.id} className="space-y-2">
                  <JobCard job={j} />
                  {blocked ? (
                    <p className="rounded-xl border border-amber-500/30 bg-amber-500/5 px-3 py-2 text-xs text-amber-900 dark:text-amber-100">
                      {j.cancellationBlockedHint}
                    </p>
                  ) : null}
                  <Button
                    variant="outline"
                    className="w-full rounded-full"
                    onClick={() => closeBicoMutation.mutate(j.id)}
                    disabled={closeBicoMutation.isPending || blocked}
                    title={blocked ? j.cancellationBlockedHint ?? undefined : undefined}
                  >
                    Encerrar bico
                  </Button>
                </div>
              );
            })
          ) : (
            <div className="rounded-2xl border border-dashed border-border bg-card/40 p-6 text-sm text-muted-foreground md:col-span-2">
              Nada aqui ainda — publique em <Link className="underline" to="/publicar">Contratar</Link>.
            </div>
          )}
        </div>

        <h2 className="mt-10 font-display text-xl font-semibold">Histórico</h2>
        <div className="mt-4 grid gap-3 md:grid-cols-2 lg:grid-cols-3">
          {otherJobs.length > 0 ? otherJobs.map((j) => <JobCard key={j.id} job={j} variant="compact" />) : <div className="rounded-2xl border border-dashed border-border bg-card/40 p-6 text-sm text-muted-foreground lg:col-span-3">Sem registros nesta lista.</div>}
        </div>

        <div className="mt-10 rounded-2xl border border-destructive/30 bg-destructive/5 p-4 md:p-5">
          <h2 className="font-display text-xl font-semibold text-destructive">Excluir conta</h2>
          <p className="mt-1 max-w-2xl text-sm text-muted-foreground">
            Ao excluir sua conta, removemos seus dados pessoais (nome, e-mail, foto, CPF e chave PIX) e encerramos seus
            anúncios abertos. Registros legais/financeiros de contratos já realizados podem ser retidos pelo prazo exigido
            por lei. Esta ação é permanente.
          </p>
          <Button
            type="button"
            variant="destructive"
            className="mt-4 rounded-full"
            onClick={onDeleteAccount}
            disabled={deleteAccountMutation.isPending}
          >
            {deleteAccountMutation.isPending ? "Excluindo…" : "Excluir minha conta"}
          </Button>
        </div>
      </section>
    </div>
  );
}

function Stat({ icon, label, value }: { icon: React.ReactNode; label: string; value: string }) {
  return <div className="rounded-2xl border border-border bg-card p-3"><div className="flex items-center gap-1.5 text-xs text-muted-foreground">{icon} {label}</div><div className="mt-1 font-display text-lg font-bold">{value}</div></div>;
}
