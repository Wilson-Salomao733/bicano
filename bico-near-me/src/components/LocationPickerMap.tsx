import { useCallback, useEffect, useRef, useState } from "react";
import { GoogleMap, Marker } from "@react-google-maps/api";
import { Loader2 } from "lucide-react";
import { googleMapsBrowserKey } from "@/components/ExploreMapPanel";
import { useBicoGoogleMapsLoader } from "@/lib/google-maps-loader";

type Props = {
  latitude: number | null;
  longitude: number | null;
  onPick: (lat: number, lng: number) => void;
};

const DEFAULT_CENTER = { lat: -23.5505, lng: -46.6333 };

const mapOptions: google.maps.MapOptions = {
  mapTypeControl: false,
  streetViewControl: false,
  clickableIcons: false,
  fullscreenControl: false,
  gestureHandling: "greedy",
};

function MapSkeleton() {
  return (
    <div className="flex h-64 items-center justify-center rounded-2xl border border-border bg-muted/40">
      <div className="flex flex-col items-center gap-2 text-muted-foreground">
        <Loader2 className="h-6 w-6 animate-spin" />
        <span className="text-xs font-medium uppercase tracking-wider">Carregando mapa…</span>
      </div>
    </div>
  );
}

/**
 * Adia o Google Maps até depois do primeiro paint (e idle), para o formulário de
 * /publicar aparecer rápido — mesmo padrão do ExploreMapPanel em /explorar.
 */
export function LocationPickerMap({ latitude, longitude, onPick }: Props) {
  const [ready, setReady] = useState(false);

  useEffect(() => {
    let cancelled = false;
    let idleId: number | undefined;
    let timeoutId: number | undefined;

    const enable = () => {
      if (!cancelled) setReady(true);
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

  if (!ready) return <MapSkeleton />;

  const apiKey = googleMapsBrowserKey();
  if (!apiKey) {
    return (
      <div className="flex h-64 items-center justify-center rounded-2xl border border-dashed border-border bg-muted/30 p-4 text-center text-sm text-muted-foreground">
        Defina <code className="mx-1 font-mono text-xs">VITE_GOOGLE_MAPS_API_KEY</code> para escolher no mapa.
      </div>
    );
  }

  return <LocationPickerMapLoaded apiKey={apiKey} latitude={latitude} longitude={longitude} onPick={onPick} />;
}

function LocationPickerMapLoaded({
  apiKey,
  latitude,
  longitude,
  onPick,
}: Props & { apiKey: string }) {
  const { isLoaded, loadError } = useBicoGoogleMapsLoader(apiKey);
  const mapRef = useRef<google.maps.Map | null>(null);

  const hasPin = latitude != null && longitude != null && Number.isFinite(latitude) && Number.isFinite(longitude);
  const center = hasPin ? { lat: latitude!, lng: longitude! } : DEFAULT_CENTER;

  const onLoad = useCallback((map: google.maps.Map) => {
    mapRef.current = map;
  }, []);

  useEffect(() => {
    if (!mapRef.current || !hasPin) return;
    mapRef.current.panTo({ lat: latitude!, lng: longitude! });
  }, [hasPin, latitude, longitude]);

  if (loadError) {
    return (
      <div className="flex h-64 items-center justify-center rounded-2xl border border-border bg-muted/30 p-4 text-center text-sm text-muted-foreground">
        Não foi possível carregar o Google Maps.
      </div>
    );
  }

  if (!isLoaded) return <MapSkeleton />;

  return (
    <div className="overflow-hidden rounded-2xl border border-border">
      <GoogleMap
        mapContainerStyle={{ width: "100%", height: 280 }}
        center={center}
        zoom={hasPin ? 15 : 12}
        options={mapOptions}
        onLoad={onLoad}
        onClick={(e) => {
          const lat = e.latLng?.lat();
          const lng = e.latLng?.lng();
          if (lat == null || lng == null) return;
          onPick(lat, lng);
        }}
      >
        {hasPin ? (
          <Marker
            position={{ lat: latitude!, lng: longitude! }}
            draggable
            onDragEnd={(e) => {
              const lat = e.latLng?.lat();
              const lng = e.latLng?.lng();
              if (lat == null || lng == null) return;
              onPick(lat, lng);
            }}
          />
        ) : null}
      </GoogleMap>
      <p className="border-t border-border bg-muted/30 px-3 py-2 text-xs text-muted-foreground">
        Toque no mapa ou arraste o pin para definir onde o bico acontece.
      </p>
    </div>
  );
}
