import { useJsApiLoader } from "@react-google-maps/api";

/** Opções únicas do loader — @react-google-maps/api só permite uma configuração por página. */
export const BICO_GOOGLE_MAPS_LOADER_ID = "bico-google-maps";
export const BICO_GOOGLE_MAPS_LIBRARIES: ("places")[] = ["places"];

export function useBicoGoogleMapsLoader(apiKey: string) {
  return useJsApiLoader({
    googleMapsApiKey: apiKey,
    id: BICO_GOOGLE_MAPS_LOADER_ID,
    libraries: BICO_GOOGLE_MAPS_LIBRARIES,
  });
}
