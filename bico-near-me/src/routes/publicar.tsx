import { createFileRoute, Link } from "@tanstack/react-router";
import { lazy, Suspense, useEffect, useRef, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { AppHeader } from "@/components/AppHeader";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { categoryMeta, JobCategory } from "@/lib/jobs";
import { createBico, fetchGeocode, fetchReverseGeocode, fetchPlaceAutocomplete, fetchMe, type PlacePredictionFromApi } from "@/lib/api";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { useQuery } from "@tanstack/react-query";
import { MapPin, Clock, Zap, Camera, ArrowRight, Check, LocateFixed, Loader2 } from "lucide-react";

/** Mapa pesado: carrega depois do formulário (chunk separado). */
const LocationPickerMap = lazy(() =>
  import("@/components/LocationPickerMap").then((m) => ({ default: m.LocationPickerMap }))
);

function MapSlotSkeleton() {
  return (
    <div className="flex h-64 items-center justify-center rounded-2xl border border-border bg-muted/40">
      <div className="flex flex-col items-center gap-2 text-muted-foreground">
        <Loader2 className="h-6 w-6 animate-spin" />
        <span className="text-xs font-medium uppercase tracking-wider">Carregando mapa…</span>
      </div>
    </div>
  );
}

export const Route = createFileRoute("/publicar")({
  beforeLoad: () => requireAuth("/publicar"),
  head: () => ({
    meta: [
      { title: "Contratar um bico — Bicano" },
      { name: "description", content: "Publique um serviço e receba propostas de profissionais perto de você." },
    ],
  }),
  component: PublishScreen,
});

function PublishScreen() {
  useRedirectIfUnauthenticated();
  const qc = useQueryClient();
  const [category, setCategory] = useState<JobCategory>("limpeza");
  const [urgent, setUrgent] = useState(false);
  const [priceUnit, setPriceUnit] = useState<"fixo" | "hora" | "dia">("fixo");
  const [submitted, setSubmitted] = useState(false);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [address, setAddress] = useState("");
  const [coords, setCoords] = useState<{ latitude: number; longitude: number } | null>(null);
  const [addressSuggestions, setAddressSuggestions] = useState<PlacePredictionFromApi[]>([]);
  const [showSuggestions, setShowSuggestions] = useState(false);
  const skipNextLookupRef = useRef(false);
  const [when, setWhen] = useState<"" | "hoje" | "amanha" | "semana_que_vem" | "mes_que_vem" | "personalizado">("");
  const [whenCustom, setWhenCustom] = useState("");
  const [priceRaw, setPriceRaw] = useState("");
  const [photoDataUrl, setPhotoDataUrl] = useState<string | null>(null);
  const [featureOnPublish, setFeatureOnPublish] = useState(false);
  /** Só monta o mapa depois do form pintar (evita travar /publicar). */
  const [showMap, setShowMap] = useState(false);

  useEffect(() => {
    let cancelled = false;
    let idleId: number | undefined;
    let timeoutId: number | undefined;

    const enable = () => {
      if (!cancelled) setShowMap(true);
    };

    const raf = requestAnimationFrame(() => {
      if ("requestIdleCallback" in window) {
        idleId = window.requestIdleCallback(enable, { timeout: 1500 });
      } else {
        timeoutId = window.setTimeout(enable, 400);
      }
    });

    return () => {
      cancelled = true;
      cancelAnimationFrame(raf);
      if (idleId != null && "cancelIdleCallback" in window) {
        window.cancelIdleCallback(idleId);
      }
      if (timeoutId != null) window.clearTimeout(timeoutId);
    };
  }, []);

  const me = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });
  const canFeature = me.data?.subscription?.can_feature_bico === true;
  const featuredRemaining = me.data?.subscription?.featured_bicos_remaining_this_month ?? 0;

  const cats = Object.keys(categoryMeta) as JobCategory[];

  useEffect(() => {
    if (skipNextLookupRef.current) {
      skipNextLookupRef.current = false;
      return;
    }
    const query = address.trim();
    if (query.length < 20) {
      setAddressSuggestions([]);
      return;
    }
    const handle = setTimeout(async () => {
      try {
        const res = await fetchPlaceAutocomplete(query);
        setAddressSuggestions(res.data.predictions);
        setShowSuggestions(true);
      } catch {
        setAddressSuggestions([]);
      }
    }, 300);
    return () => clearTimeout(handle);
  }, [address]);

  const selectSuggestion = async (description: string) => {
    skipNextLookupRef.current = true;
    setAddress(description);
    setAddressSuggestions([]);
    setShowSuggestions(false);
    try {
      const geo = await fetchGeocode(description);
      setCoords({ latitude: geo.data.latitude, longitude: geo.data.longitude });
      if (geo.data.formatted_address) {
        skipNextLookupRef.current = true;
        setAddress(geo.data.formatted_address);
      }
    } catch {
      // endereço fica como texto; o submit tenta geocode de novo
    }
  };

  const pickOnMap = async (lat: number, lng: number) => {
    setCoords({ latitude: lat, longitude: lng });
    skipNextLookupRef.current = true;
    setShowSuggestions(false);
    setAddressSuggestions([]);
    try {
      const geo = await fetchReverseGeocode(lat, lng);
      skipNextLookupRef.current = true;
      setAddress(geo.data.formatted_address || `${lat.toFixed(6)}, ${lng.toFixed(6)}`);
    } catch {
      skipNextLookupRef.current = true;
      setAddress(`${lat.toFixed(6)}, ${lng.toFixed(6)}`);
    }
  };

  const publish = useMutation({
    mutationFn: async () => {
      let lat: number;
      let lng: number;
      let addrText: string;

      if (coords) {
        lat = coords.latitude;
        lng = coords.longitude;
        addrText = address.trim() || `${lat.toFixed(6)}, ${lng.toFixed(6)}`;
      } else {
        const geo = await fetchGeocode(address.trim());
        lat = geo.data.latitude;
        lng = geo.data.longitude;
        addrText = geo.data.formatted_address ?? address.trim();
      }

      const pay = parseFloat(priceRaw.replace(",", "."));
      const unit = priceUnit === "fixo" ? "pagamento fixo" : priceUnit === "hora" ? "pagamento por hora" : "pagamento por dia";
      const whenLabel =
        when === "hoje"
          ? "Hoje"
          : when === "amanha"
            ? "Amanhã"
            : when === "semana_que_vem"
              ? "Semana que vem"
              : when === "mes_que_vem"
                ? "Mês que vem"
                : when === "personalizado"
                  ? whenCustom.trim()
                  : "";
      const photoInfo = photoDataUrl ? "\n\n[foto_anexada_no_publicar]" : "";
      const desc = `[${categoryMeta[category].label.toLowerCase()}]${urgent ? " (urgente)" : ""} · ${unit}${whenLabel ? ` · preferência: ${whenLabel}` : ""}\n\n${description.trim()}${photoInfo}`;

      await createBico({
        title: title.trim(),
        description: desc,
        latitude: lat,
        longitude: lng,
        address_text: addrText,
        pay_estimate: Number.isFinite(pay) && pay > 0 ? pay : undefined,
        feature: featureOnPublish && canFeature,
      });
    },
    onSuccess: async () => {
      await qc.invalidateQueries({ queryKey: ["bicos"] });
      await qc.invalidateQueries({ queryKey: ["me-bicos"] });
      setSubmitted(true);
      toast.success("Bico criado.");
    },
    onError: (e: Error) => {
      toast.error(e.message === "maps_api_not_configured" ? "Configure GOOGLE_MAPS_API_KEY no backend." : e.message);
    },
  });

  const useCurrentLocation = async () => {
    if (!navigator.geolocation) {
      toast.error("Geolocalização não suportada neste navegador.");
      return;
    }
    navigator.geolocation.getCurrentPosition(
      async (pos) => {
        const lat = pos.coords.latitude;
        const lng = pos.coords.longitude;
        setCoords({ latitude: lat, longitude: lng });
        try {
          const geo = await fetchReverseGeocode(lat, lng);
          skipNextLookupRef.current = true;
          setAddress(geo.data.formatted_address || `${lat.toFixed(6)}, ${lng.toFixed(6)}`);
          setShowSuggestions(false);
          toast.success("Localização atual preenchida.");
        } catch (e) {
          skipNextLookupRef.current = true;
          setAddress(`${lat.toFixed(6)}, ${lng.toFixed(6)}`);
          toast.error((e as Error).message || "Não foi possível converter sua localização em endereço.");
        }
      },
      () => toast.error("Não foi possível obter sua localização atual.")
    );
  };

  if (submitted) return <Success />;

  return (
    <div className="min-h-screen bg-background">
      <AppHeader />
      <section className="border-b border-border">
        <div className="mx-auto max-w-3xl px-4 py-10">
          <p className="text-xs font-medium uppercase tracking-wider text-muted-foreground">Contratar</p>
          <h1 className="mt-1 font-display text-3xl font-bold tracking-tight md:text-4xl">Publique seu bico</h1>
        </div>
      </section>

      <form className="mx-auto max-w-3xl space-y-8 px-4 py-10" onSubmit={(e) => { e.preventDefault(); publish.mutate(); }}>
        <Section number={1} title="Que tipo de bico?">
          <div className="grid grid-cols-2 gap-2 sm:grid-cols-3">
            {cats.map((c) => {
              const meta = categoryMeta[c];
              const active = category === c;
              return (
                <button key={c} type="button" onClick={() => setCategory(c)} className={`flex items-center gap-2 rounded-2xl border px-4 py-3 text-left text-sm transition-all ${active ? "border-primary bg-accent/40 shadow-card" : "border-border bg-card hover:border-primary/40"}`}>
                  <span className="text-lg">{meta.emoji}</span>
                  <span className="font-medium">{meta.label}</span>
                </button>
              );
            })}
          </div>
        </Section>

        <Section number={2} title="Conta o que precisa">
          <div className="space-y-4">
            <div className="space-y-1.5"><Label htmlFor="title">Título curto</Label><Input id="title" className="h-11" value={title} onChange={(e) => setTitle(e.target.value)} required minLength={2} /></div>
            <div className="space-y-1.5"><Label htmlFor="desc">Descrição</Label><textarea id="desc" rows={4} className="w-full rounded-md border border-input bg-transparent px-3 py-2 text-sm" value={description} onChange={(e) => setDescription(e.target.value)} required minLength={4} /></div>
            <div className="space-y-2 rounded-xl border border-dashed border-border bg-muted/30 px-4 py-4">
              <Label htmlFor="job-photo" className="inline-flex items-center gap-2 text-sm text-muted-foreground">
                <Camera className="h-4 w-4" /> Foto do bico
              </Label>
              <Input
                id="job-photo"
                type="file"
                accept="image/*"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (!file) return;
                  if (file.size > 2 * 1024 * 1024) {
                    toast.error("Imagem muito grande. Use ate 2MB.");
                    return;
                  }
                  const reader = new FileReader();
                  reader.onload = () => {
                    if (typeof reader.result === "string") setPhotoDataUrl(reader.result);
                  };
                  reader.readAsDataURL(file);
                }}
              />
              {photoDataUrl && (
                <div className="flex items-center gap-3">
                  <img src={photoDataUrl} alt="Preview do bico" className="h-14 w-14 rounded-md object-cover" />
                  <Button type="button" variant="outline" size="sm" onClick={() => setPhotoDataUrl(null)}>
                    Remover foto
                  </Button>
                </div>
              )}
            </div>
          </div>
        </Section>

        <Section number={3} title="Quando e onde">
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="addr">Endereço</Label>
              <div className="relative">
                <MapPin className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  id="addr"
                  className="h-11 pl-9"
                  value={address}
                  onChange={(e) => setAddress(e.target.value)}
                  onFocus={() => {
                    if (addressSuggestions.length > 0) setShowSuggestions(true);
                  }}
                  onBlur={() => setTimeout(() => setShowSuggestions(false), 150)}
                  autoComplete="off"
                  required
                />
                {showSuggestions && addressSuggestions.length > 0 && (
                  <ul className="absolute left-0 right-0 top-full z-20 mt-1 max-h-64 overflow-y-auto rounded-md border border-border bg-popover py-1 shadow-card">
                    {addressSuggestions.map((s) => (
                      <li key={s.place_id}>
                        <button
                          type="button"
                          className="flex w-full items-start gap-2 px-3 py-2 text-left text-sm hover:bg-accent"
                          onMouseDown={(e) => {
                            e.preventDefault();
                            void selectSuggestion(s.description);
                          }}
                        >
                          <MapPin className="mt-0.5 h-3.5 w-3.5 shrink-0 text-muted-foreground" />
                          <span>{s.description}</span>
                        </button>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
              <Button type="button" variant="outline" size="sm" className="mt-2 gap-1.5 rounded-full" onClick={useCurrentLocation}>
                <LocateFixed className="h-3.5 w-3.5" /> Usar minha localização atual
              </Button>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="when">Quando</Label>
              <div className="relative">
                <Clock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                <select
                  id="when"
                  className="h-11 w-full rounded-md border border-input bg-transparent pl-9 pr-3 text-sm"
                  value={when}
                  onChange={(e) => setWhen(e.target.value as typeof when)}
                >
                  <option value="">Selecione</option>
                  <option value="hoje">Hoje</option>
                  <option value="amanha">Amanhã</option>
                  <option value="semana_que_vem">Semana que vem</option>
                  <option value="mes_que_vem">Mês que vem</option>
                  <option value="personalizado">Escrever...</option>
                </select>
              </div>
              {when === "personalizado" && (
                <Input
                  className="mt-2 h-10"
                  placeholder="Ex: sexta a noite, depois das 18h"
                  value={whenCustom}
                  onChange={(e) => setWhenCustom(e.target.value)}
                />
              )}
            </div>
          </div>

          <div className="mt-4 space-y-2">
            <Label>Escolher no mapa</Label>
            {showMap ? (
              <Suspense fallback={<MapSlotSkeleton />}>
                <LocationPickerMap
                  latitude={coords?.latitude ?? null}
                  longitude={coords?.longitude ?? null}
                  onPick={(lat, lng) => void pickOnMap(lat, lng)}
                />
              </Suspense>
            ) : (
              <MapSlotSkeleton />
            )}
          </div>

          <button type="button" onClick={() => setUrgent(!urgent)} className={`mt-4 inline-flex items-center gap-2 rounded-full border px-3 py-1.5 text-xs font-medium ${urgent ? "border-destructive bg-destructive/10 text-destructive" : "border-border text-muted-foreground"}`}><Zap className="h-3.5 w-3.5" /> Marcar como urgente</button>
        </Section>

        <Section number={4} title="Quanto você paga">
          <div className="grid gap-4 sm:grid-cols-[1fr_auto]">
            <div className="space-y-1.5"><Label htmlFor="price">Valor (R$)</Label><Input id="price" type="number" className="h-11" value={priceRaw} onChange={(e) => setPriceRaw(e.target.value)} /></div>
            <div className="space-y-1.5"><Label>Unidade</Label><div className="flex h-11 items-center overflow-hidden rounded-md border border-border bg-card">{(["fixo", "hora", "dia"] as const).map((u) => <button key={u} type="button" onClick={() => setPriceUnit(u)} className={`h-full px-4 text-sm font-medium ${priceUnit === u ? "bg-primary text-primary-foreground" : "text-muted-foreground"}`}>{u === "fixo" ? "Fixo" : `/${u}`}</button>)}</div></div>
          </div>
        </Section>

        {canFeature && featuredRemaining > 0 ? (
          <label className="flex cursor-pointer items-start gap-3 rounded-2xl border border-amber-500/30 bg-amber-500/5 p-4">
            <input
              type="checkbox"
              className="mt-1"
              checked={featureOnPublish}
              onChange={(e) => setFeatureOnPublish(e.target.checked)}
            />
            <span className="text-sm">
              <strong className="text-foreground">Destacar no mapa (Bicão)</strong>
              <span className="mt-1 block text-muted-foreground">
                Pin especial até o fim do mês · {featuredRemaining} destaque(s) restante(s) este mês
              </span>
            </span>
          </label>
        ) : null}

        <div className="flex items-center justify-between gap-3 border-t border-border pt-6">
          <Link to="/explorar" className="text-sm text-muted-foreground hover:text-foreground">Cancelar</Link>
          <Button type="submit" className="h-11 gap-2 px-6 text-sm font-semibold" disabled={publish.isPending}>{publish.isPending ? "Publicando…" : <>Publicar bico <ArrowRight className="h-4 w-4" /></>}</Button>
        </div>
      </form>
    </div>
  );
}

function Section({ number, title, children }: { number: number; title: string; children: React.ReactNode }) {
  return <section><div className="mb-4 flex items-center gap-3"><div className="flex h-7 w-7 items-center justify-center rounded-full bg-primary font-display text-xs font-bold text-primary-foreground">{number}</div><h2 className="font-display text-lg font-semibold">{title}</h2></div>{children}</section>;
}

function Success() {
  useRedirectIfUnauthenticated();
  return (
    <div className="min-h-screen bg-background">
      <AppHeader />
      <div className="mx-auto flex max-w-md flex-col items-center px-6 py-20 text-center">
        <div className="flex h-16 w-16 items-center justify-center rounded-3xl bg-primary text-primary-foreground shadow-glow"><Check className="h-8 w-8" /></div>
        <h1 className="mt-6 font-display text-3xl font-bold">Bico publicado!</h1>
        <div className="mt-8 flex flex-col gap-2 sm:flex-row">
          <Button asChild className="h-11 px-6"><Link to="/perfil">Ver meus bicos</Link></Button>
          <Button asChild variant="outline" className="h-11 px-6"><Link to="/explorar">Voltar ao mapa</Link></Button>
        </div>
      </div>
    </div>
  );
}
