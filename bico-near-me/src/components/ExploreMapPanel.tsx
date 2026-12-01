import { Circle, GoogleMap, Marker } from "@react-google-maps/api";
import { Locate, Loader2, Minus, Plus, Search } from "lucide-react";
import type { Job, JobCategory } from "@/lib/jobs";
import { categoryMeta } from "@/lib/jobs";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useBicoGoogleMapsLoader } from "@/lib/google-maps-loader";
import { useCallback, useEffect, useRef, useState } from "react";

const categoryPinHex: Record<JobCategory, string> = {
  limpeza: "#0284c7",
  entrega: "#ea580c",
  reforma: "#9333ea",
  jardim: "#16a34a",
  tech: "#4f46e5",
  eventos: "#dc2626",
  aula: "#7c3aed",
  outros: "#64748b",
};

function pinDataUrl(background: string, emoji: string): string {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="128" height="152" viewBox="0 0 128 152">
    <path d="M64 148c24-42 62-74 62-116A62 62 0 1062 146z" fill="${background}" stroke="#ffffff" stroke-width="10" stroke-linejoin="round"/>
    <text x="64" y="72" font-size="40" text-anchor="middle">${emoji}</text>
  </svg>`;
  return `data:image/svg+xml;charset=UTF-8,${encodeURIComponent(svg)}`;
}

export function googleMapsBrowserKey(): string {
  const k = import.meta.env.VITE_GOOGLE_MAPS_API_KEY;
  return typeof k === "string" ? k.trim() : "";
}

type GeoSource = "default" | "gps";

export type ExploreMapPanelProps = {
  viewerCenter: { lat: number; lng: number };
  geoSource: GeoSource;
  jobs: Job[];
  selectedId: string | null;
  onSelect: (id: string) => void;
  overlay?: React.ReactNode;
  bicoTitleQuery?: string;
  onBicoTitleQueryChange?: (value: string) => void;
  onBicoTitleSearch?: () => void;
  searchingBicos?: boolean;
};

const mapOptions: google.maps.MapOptions = {
  mapTypeControl: false,
  streetViewControl: false,
  clickableIcons: false,
  fullscreenControl: true,
  gestureHandling: "greedy",
};

function MapSkeleton() {
  return (
    <div className="relative flex flex-1 items-center justify-center bg-muted/40">
      <div className="flex flex-col items-center gap-3 text-muted-foreground">
        <Loader2 className="h-8 w-8 animate-spin" />
        <span className="text-xs font-medium uppercase tracking-wider">Carregando mapa…</span>
      </div>
    </div>
  );
}

function MissingKeyBanner() {
  return (
    <div className="flex flex-1 flex-col items-center justify-center gap-3 bg-muted/30 p-8 text-center text-sm">
      <p className="text-muted-foreground">
        {import.meta.env.DEV ? (
          <>
            Defina{" "}
            <code className="rounded-md bg-muted px-2 py-1 font-mono text-xs">VITE_GOOGLE_MAPS_API_KEY</code> no arquivo{" "}
            <span className="font-medium">.env.local</span> e reinicie o Vite.
          </>
        ) : (
          <>O mapa não carregou — chave do Google Maps ausente no deploy. Contacte o suporte.</>
        )}
      </p>
    </div>
  );
}

export function ExploreMapPanel(props: ExploreMapPanelProps) {
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    let cancelled = false;
    let idleId: number | undefined;
    let timeoutId: number | undefined;

    const enable = () => {
      if (!cancelled) setMounted(true);
    };

    const raf = requestAnimationFrame(() => {
      if ("requestIdleCallback" in window) {
        idleId = window.requestIdleCallback(enable, { timeout: 1500 });
      } else {
        timeoutId = window.setTimeout(enable, 350);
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

  if (!mounted) return <MapSkeleton />;

  const key = googleMapsBrowserKey();
  if (!key) return <MissingKeyBanner />;

  return <ExploreMapGate apiKey={key} {...props} />;
}

function ExploreMapGate(props: ExploreMapPanelProps & { apiKey: string }) {
  const { apiKey, ...rest } = props;

  const { isLoaded, loadError } = useBicoGoogleMapsLoader(apiKey);

  if (loadError) {
    return (
      <div className="flex flex-1 items-center justify-center p-8 text-center text-sm text-destructive">
        Não foi possível carregar o Google Maps. Verifique cobrança, APIs ativas (Maps JavaScript e Places)
        e restrições desta chave no Google Cloud Console.
      </div>
    );
  }

  if (!isLoaded) return <MapSkeleton />;

  return <ExploreMapBody {...rest} />;
}

function ExploreMapBody({
  viewerCenter,
  geoSource,
  jobs,
  selectedId,
  onSelect,
  overlay,
  bicoTitleQuery = "",
  onBicoTitleQueryChange,
  onBicoTitleSearch,
  searchingBicos = false,
}: ExploreMapPanelProps) {
  const mapRef = useRef<google.maps.Map | null>(null);
  const gpsApplied = useRef(false);

  const applyGpsIfNeeded = useCallback(() => {
    const map = mapRef.current;
    if (!map || gpsApplied.current || geoSource !== "gps") return;
    gpsApplied.current = true;
    map.panTo(viewerCenter);
    map.setZoom(14);
  }, [geoSource, viewerCenter.lat, viewerCenter.lng, viewerCenter]);

  const onLoad = useCallback(
    (map: google.maps.Map) => {
      mapRef.current = map;
      applyGpsIfNeeded();
    },
    [applyGpsIfNeeded]
  );

  const onUnmount = useCallback(() => {
    mapRef.current = null;
  }, []);

  useEffect(() => {
    applyGpsIfNeeded();
  }, [applyGpsIfNeeded]);

  const panToViewer = () => {
    const map = mapRef.current;
    map?.panTo(viewerCenter);
    map?.setZoom(14);
  };

  const zoomBy = (delta: number) => {
    const map = mapRef.current;
    if (!map) return;
    const z = map.getZoom() ?? 14;
    map.setZoom(z + delta);
  };

  return (
    <div className="flex h-full min-h-[320px] flex-1 flex-col">
      <div className="flex shrink-0 flex-wrap items-center gap-2 border-b border-border bg-card/90 px-3 py-2.5 shadow-sm backdrop-blur-md">
        <div className="relative min-w-[200px] max-w-xl flex-1">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={bicoTitleQuery}
            onChange={(e) => onBicoTitleQueryChange?.(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                onBicoTitleSearch?.();
              }
            }}
            placeholder='Filtrar bico — ex: jardineiro, eletricista…'
            className="h-10 border-border bg-background pl-9 pr-3 text-sm"
            aria-label="Filtrar bico por título"
            autoComplete="off"
          />
          {searchingBicos ? (
            <Loader2 className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 animate-spin text-muted-foreground" />
          ) : null}
        </div>
        <Button type="button" variant="secondary" size="sm" className="h-10 gap-1.5" onClick={panToViewer}>
          <Locate className="h-4 w-4" />
          Eu
        </Button>
        <div className="flex overflow-hidden rounded-lg border border-border">
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="h-10 w-10 rounded-none px-0"
            onClick={() => zoomBy(1)}
            aria-label="Aproximar"
          >
            <Plus className="h-4 w-4" />
          </Button>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="h-10 w-10 rounded-none border-l border-border px-0"
            onClick={() => zoomBy(-1)}
            aria-label="Afastar"
          >
            <Minus className="h-4 w-4" />
          </Button>
        </div>
      </div>

      <div className="relative min-h-[280px] flex-1">
        <GoogleMap
          mapContainerStyle={{ width: "100%", height: "100%" }}
          center={{ lat: viewerCenter.lat, lng: viewerCenter.lng }}
          zoom={13}
          onLoad={onLoad}
          onUnmount={onUnmount}
          options={{
            ...mapOptions,
          }}
          mapContainerClassName="absolute inset-0 min-h-[280px]"
        >
          <Circle
            center={viewerCenter}
            radius={220}
            options={{
              strokeColor: "#6366f1",
              strokeOpacity: 0.45,
              strokeWeight: 1,
              fillColor: "#6366f1",
              fillOpacity: 0.06,
            }}
          />

          <Marker
            position={viewerCenter}
            icon={{
              path: google.maps.SymbolPath.CIRCLE,
              fillColor: "#6366f1",
              fillOpacity: 1,
              scale: 7,
              strokeColor: "#ffffff",
              strokeWeight: 3,
            }}
          />

          {jobs.map((job) => {
            if (job.latitude == null || job.longitude == null) return null;

            const meta = categoryMeta[job.category];
            const hex = job.featured ? "#f59e0b" : job.ownerIsBicao ? "#d97706" : categoryPinHex[job.category];
            const url = pinDataUrl(hex, meta.emoji);
            const selected = job.id === selectedId;
            const pinScale = job.featured ? 1.15 : 1;

            return (
              <Marker
                key={job.id}
                position={{ lat: job.latitude, lng: job.longitude }}
                title={`${job.title} · ${job.price > 0 ? `R$${job.price}` : "A combinar"}${job.featured ? " · Destaque" : ""}`}
                zIndex={selected ? 999 : job.featured ? 300 : job.ownerIsBicao ? 200 : 100}
                onClick={() => onSelect(job.id)}
                icon={{
                  url,
                  scaledSize: selected
                    ? new google.maps.Size(48 * pinScale, 56 * pinScale)
                    : new google.maps.Size(42 * pinScale, 50 * pinScale),
                  anchor: selected
                    ? new google.maps.Point(24 * pinScale, 56 * pinScale)
                    : new google.maps.Point(21 * pinScale, 50 * pinScale),
                }}
              />
            );
          })}
        </GoogleMap>

        {overlay && (
          <div className="pointer-events-none absolute inset-0 z-10 flex items-end justify-stretch p-4 md:justify-start">
            <div className="pointer-events-auto w-full md:max-w-sm">{overlay}</div>
          </div>
        )}

        <div className="pointer-events-none absolute bottom-3 left-3 z-[5] max-w-[min(100%-1.5rem,22rem)] rounded-full border border-border/80 bg-background/85 px-3 py-1.5 text-[10px] font-medium uppercase tracking-wider text-muted-foreground backdrop-blur-sm">
          Google Maps · bicos perto de você
        </div>
      </div>
    </div>
  );
}
