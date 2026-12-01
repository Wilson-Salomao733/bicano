import { getAuthToken, setAuthToken } from "@/lib/auth-token";

export type BicoFromApi = {
  id: string;
  title: string;
  description: string;
  latitude: number;
  longitude: number;
  address_text: string | null;
  pay_estimate: number | null;
  status: string;
  user_id: string;
  inserted_at: string;
  updated_at: string;
  /** Só na listagem "meus bicos": há contrato em pagamento/execução; não encerre o anúncio até resolver no chat */
  cancellation_blocked_hint?: string | null;
  distance_km?: number;
  owner?: { id: string; name: string | null; avatar_url: string | null } | null;
  owner_name?: string | null;
  owner_avatar_url?: string | null;
  owner_tier?: string;
  owner_is_bicao?: boolean;
  featured?: boolean;
  featured_until?: string | null;
  accepting_applications?: boolean;
  applications_closed_at?: string | null;
};

export type ChatConversationFromApi = {
  id: string;
  bico: { id: string; title: string; status: string; accepting_applications?: boolean };
  counterpart: {
    id: string;
    name: string;
    email: string | null;
    avatar_url?: string | null;
    bio?: string | null;
    tier?: string;
    tier_name?: string;
    rating_average?: number | null;
    rating_count?: number;
    recent_reviews?: ServiceReviewFromApi[];
  };
  requester_id: string;
  worker_id: string;
  my_review?: { rating: number; inserted_at: string } | null;
  inserted_at: string;
  last_message: { id: string; body: string; sender_id: string; inserted_at: string } | null;
};

export type ChatMessageFromApi = {
  id: string;
  body: string;
  sender_id: string;
  from_me: boolean;
  inserted_at: string;
};

export type ChatNotificationFromApi = {
  conversation_id: string;
  counterpart_id: string;
  counterpart_name: string;
  message_preview: string;
  inserted_at: string;
};

export type MeFromApi = {
  id: string;
  email: string;
  name: string | null;
  avatar_url?: string | null;
  bio?: string | null;
  search_keywords?: string[];
  home_address_text?: string | null;
  home_latitude?: number | null;
  home_longitude?: number | null;
  cpf_masked?: string | null;
  date_of_birth?: string | null;
  identity_verification_level?: string | null;
  identity_gate_complete?: boolean;
  /** Chave PIX (ou e-mail/telefone) informada pelo usuário para receber repasses da plataforma. */
  pix_receive_key?: string | null;
  /** Acesso ao backoffice de moderação. Concedido manualmente só para a equipe. */
  is_admin?: boolean;
  subscription?: SubscriptionStatusFromApi;
};

export type SubscriptionPlanFromApi = {
  key: "free" | "biquinho" | "bicudo" | "bicao";
  name: string;
  metal_label: string | null;
  sort_order: number;
  monthly_price_cents: number;
  annual_price_cents: number;
  monthly_price_brl: string;
  annual_price_brl: string;
  daily_bico_access_limit: number | null;
  search_radius_km: number | null;
  can_search_people: boolean;
  can_search_bicos_by_title: boolean;
  bico_search_per_page: number;
  bico_search_max_pages: number;
  max_search_keywords: number;
  is_free: boolean;
};

export type SubscriptionStatusFromApi = {
  tier: SubscriptionPlanFromApi["key"];
  tier_name: string;
  metal_label: string | null;
  subscription_active: boolean;
  subscription_active_until: string | null;
  purchased_tier: string;
  is_admin: boolean;
  daily_bico_access_limit: number | null;
  daily_bico_access_used: number;
  daily_bico_access_remaining: number | null;
  monthly_pin_reservations_limit: number;
  monthly_pin_reservations_used: number;
  monthly_pin_reservations_remaining: number;
  can_feature_bico: boolean;
  featured_bicos_used_this_month: number;
  featured_bicos_remaining_this_month: number;
  search_radius_km: number | null;
  can_search_people: boolean;
  can_search_bicos_by_title: boolean;
  bico_search_per_page: number;
  bico_search_max_pages: number;
  max_search_keywords: number;
  unlimited_daily_access: boolean;
  unlimited_radius: boolean;
  unlimited_chats: boolean;
};

export type SubscriptionPaymentFromApi = {
  id: string;
  tier: "biquinho" | "bicudo" | "bicao";
  tier_name: string;
  plan: "monthly" | "annual" | "manual";
  billing_period: "monthly" | "annual" | "manual";
  status: string;
  amount_cents: number;
  amount_brl: string;
  psp_provider: string | null;
  pix_copy_and_paste: string | null;
  paid_at: string | null;
  period_start: string | null;
  period_end: string | null;
  inserted_at: string | null;
};

export function getApiBase(): string {
  const raw = import.meta.env.VITE_API_URL;
  const productionFallback = "https://api.bicano.com.br";
  const devFallback = "http://127.0.0.1:4010";
  const configured =
    typeof raw === "string" && raw.trim() ? raw.trim().replace(/\/$/, "") : null;

  if (typeof window === "undefined") {
    return configured ?? devFallback;
  }

  const pageHost = window.location.hostname;
  const isProdSite =
    pageHost === "bicano.com.br" ||
    pageHost.endsWith(".bicano.com.br") ||
    pageHost.endsWith(".workers.dev");

  const base = configured ?? (isProdSite ? productionFallback : devFallback);

  try {
    const api = new URL(base.startsWith("http") ? base : `http://${base}`);
    const apiIsLoopback = api.hostname === "localhost" || api.hostname === "127.0.0.1";
    const pageFromLan = pageHost !== "localhost" && pageHost !== "127.0.0.1";

    if (apiIsLoopback && pageFromLan && !isProdSite) {
      api.hostname = pageHost;
      return api.origin.replace(/\/$/, "");
    }
  } catch {
    /* use base */
  }

  return base;
}

type ApiErrorBody = { error?: { message?: string; code?: string }; errors?: { detail?: string } };

async function parseBody(res: Response): Promise<unknown> {
  const text = await res.text();
  if (!text) return {};
  try {
    return JSON.parse(text);
  } catch {
    return {};
  }
}

export async function apiFetch<T>(path: string, init: RequestInit = {}): Promise<T> {
  const token = getAuthToken();
  const headers: HeadersInit = {
    Accept: "application/json",
    ...init.headers,
  };
  if (!(init.body instanceof FormData) && init.method && init.method !== "GET" && init.method !== "HEAD") {
    (headers as Record<string, string>)["Content-Type"] = "application/json";
  }
  if (token) (headers as Record<string, string>).Authorization = `Bearer ${token}`;

  let res: Response;
  try {
    res = await fetch(`${getApiBase()}${path}`, { ...init, headers });
  } catch {
    throw new Error("network_error");
  }
  const body = (await parseBody(res)) as T & ApiErrorBody;

  if (!res.ok) {
    if (res.status === 401) {
      const isCredentialForm =
        path.startsWith("/api/auth/login") ||
        path.startsWith("/api/auth/register") ||
        path.startsWith("/api/auth/google");
      if (!isCredentialForm) {
        if (token) setAuthToken(null);
        if (typeof window !== "undefined") {
          window.location.assign("/");
        }
      }
    }
    const msg =
      body?.error?.message ??
      body?.errors?.detail ??
      res.statusText ??
      "request_failed";
    const code = body?.error?.code;
    throw new Error(typeof code === "string" && code.trim() ? code : msg);
  }
  return body as T;
}

export function fetchNearbyBicos(lat: number, lng: number, radiusKm = 15) {
  const q = new URLSearchParams({
    latitude: String(lat),
    longitude: String(lng),
    radius_km: String(radiusKm),
  });
  return apiFetch<{ data: { bicos: BicoFromApi[] } }>(`/api/bicos?${q}`);
}

export type SearchPaginationFromApi = {
  page: number;
  per_page: number;
  total: number;
  total_pages: number;
  has_next: boolean;
  has_prev: boolean;
};

export function searchBicosByTitle(params: {
  q: string;
  page?: number;
  /** Explorar — exige localização e respeita raio do plano. */
  lat?: number;
  lng?: number;
  radiusKm?: number;
  /** Buscar bicos — catálogo inteiro, mais próximos primeiro (exige GPS). */
  unlimitedRadius?: boolean;
}) {
  const q = new URLSearchParams({
    q: params.q,
    page: String(params.page ?? 1),
  });
  if (params.unlimitedRadius) {
    if (params.lat == null || params.lng == null) {
      throw new Error("lat_lng_required");
    }
    q.set("unlimited_radius", "true");
    q.set("latitude", String(params.lat));
    q.set("longitude", String(params.lng));
  } else {
    if (params.lat == null || params.lng == null) {
      throw new Error("lat_lng_required");
    }
    q.set("latitude", String(params.lat));
    q.set("longitude", String(params.lng));
    if (params.radiusKm != null) q.set("radius_km", String(params.radiusKm));
  }
  return apiFetch<{ data: { bicos: BicoFromApi[]; pagination: SearchPaginationFromApi } }>(
    `/api/bicos/search?${q}`
  );
}

export type ProfessionalFromApi = {
  id: string;
  name: string | null;
  avatar_url: string | null;
  bio: string | null;
  search_keywords?: string[];
  rating_average: number | null;
  rating_count: number;
  tier: SubscriptionPlanFromApi["key"];
  tier_name: string;
  metal_label: string | null;
  distance_km?: number;
};

export type ProfessionalProfileFromApi = ProfessionalFromApi & {
  recent_reviews: Array<{
    rating: number;
    comment: string | null;
    reviewer_name: string | null;
    inserted_at: string;
  }>;
};

export function searchProfessionals(params: { q: string; page?: number; lat: number; lng: number }) {
  const q = new URLSearchParams({
    q: params.q,
    page: String(params.page ?? 1),
    latitude: String(params.lat),
    longitude: String(params.lng),
  });
  return apiFetch<{ data: { users: ProfessionalFromApi[]; pagination: SearchPaginationFromApi } }>(
    `/api/users/search?${q}`
  );
}

export function fetchProfessionalProfile(userId: string) {
  return apiFetch<{ data: { user: ProfessionalProfileFromApi } }>(`/api/users/${userId}/profile`);
}

export function openChatWithProfessional(workerId: string) {
  return apiFetch<{ data: { conversation: ChatConversationFromApi } }>("/api/chats", {
    method: "POST",
    body: JSON.stringify({ worker_id: workerId }),
  });
}

export function fetchReverseGeocode(lat: number, lng: number) {
  const q = new URLSearchParams({ latitude: String(lat), longitude: String(lng) });
  return apiFetch<{ data: { formatted_address: string } }>(`/api/maps/reverse-geocode?${q}`);
}

export function fetchGeocode(address: string) {
  const q = new URLSearchParams({ address });
  return apiFetch<{ data: { latitude: number; longitude: number; formatted_address: string } }>(`/api/maps/geocode?${q}`);
}

export type PlacePredictionFromApi = {
  description: string;
  place_id: string;
};

export function fetchPlaceAutocomplete(input: string) {
  const q = new URLSearchParams({ input });
  return apiFetch<{ data: { predictions: PlacePredictionFromApi[] } }>(`/api/maps/autocomplete?${q}`);
}

export function createBico(body: {
  title: string;
  description: string;
  latitude: number;
  longitude: number;
  address_text?: string | null;
  pay_estimate?: number | null;
  feature?: boolean;
}) {
  return apiFetch<{ data: { bico: BicoFromApi } }>("/api/bicos", {
    method: "POST",
    body: JSON.stringify(body),
  });
}

export function fetchMe() {
  return apiFetch<{ data: { user: MeFromApi } }>("/api/me");
}

export function fetchMyBicos() {
  return apiFetch<{ data: { bicos: BicoFromApi[] } }>("/api/me/bicos");
}

export type AuthUserPayload = Pick<
  MeFromApi,
  | "id"
  | "email"
  | "name"
  | "avatar_url"
  | "bio"
  | "cpf_masked"
  | "date_of_birth"
  | "identity_verification_level"
  | "identity_gate_complete"
  | "pix_receive_key"
>;

export function loginWithPassword(email: string, password: string) {
  return apiFetch<{ data: { token: string; user: AuthUserPayload } }>("/api/auth/login", {
    method: "POST",
    body: JSON.stringify({ email, password }),
  });
}

/** JWT de conta Google (GIS `credential`) — o backend valida com `GOOGLE_CLIENT_ID`. */
export function loginWithGoogleIdToken(idToken: string) {
  return apiFetch<{ data: { token: string; user: AuthUserPayload } }>("/api/auth/google", {
    method: "POST",
    body: JSON.stringify({ id_token: idToken }),
  });
}

export type RegisterAccountResponse =
  | { data: { message: string } }
  | { data: { token: string; user: AuthUserPayload } };

export function registerAccount(body: {
  email: string;
  name: string;
  password: string;
  cpf: string;
  date_of_birth: string;
  pix_receive_key?: string | null;
}) {
  return apiFetch<RegisterAccountResponse>("/api/auth/register", {
    method: "POST",
    body: JSON.stringify(body),
  });
}

export function verifyEmailToken(token: string) {
  const q = new URLSearchParams({ token });
  return apiFetch<{ data: { message: string; user: { id: string; email: string; name: string | null } } }>(
    `/api/auth/verify-email?${q}`
  );
}

/** Pede o e-mail de redefinição de senha. Resposta é sempre neutra (não revela se o e-mail existe). */
export function requestPasswordReset(email: string) {
  return apiFetch<{ data: { message: string } }>("/api/auth/forgot-password", {
    method: "POST",
    body: JSON.stringify({ email }),
  });
}

/** Define a nova senha a partir do token recebido por e-mail. */
export function resetPassword(token: string, password: string) {
  return apiFetch<{ data: { message: string } }>("/api/auth/reset-password", {
    method: "POST",
    body: JSON.stringify({ token, password }),
  });
}

export function updateMyProfile(body: {
  name: string;
  avatar_url?: string | null;
  bio?: string | null;
  search_keywords?: string[];
  home_address_text?: string | null;
  home_latitude?: number | null;
  home_longitude?: number | null;
  pix_receive_key?: string | null;
}) {
  return apiFetch<{ data: { user: MeFromApi } }>("/api/me", {
    method: "PATCH",
    body: JSON.stringify(body),
  });
}

export type PresignedAvatarUpload = {
  upload_url: string;
  public_url: string;
  key: string;
  method: "PUT";
  headers?: Record<string, string>;
  expires_in: number;
};

export function createAvatarUpload(contentType: string) {
  return apiFetch<{ data: PresignedAvatarUpload }>("/api/uploads/avatar", {
    method: "POST",
    body: JSON.stringify({ content_type: contentType }),
  });
}

export function updateBico(id: string, body: Partial<Pick<BicoFromApi, "status" | "title" | "description">>) {
  return apiFetch<{ data: { bico: BicoFromApi } }>(`/api/bicos/${id}`, {
    method: "PATCH",
    body: JSON.stringify(body),
  });
}

export function fetchChats() {
  return apiFetch<{ data: { conversations: ChatConversationFromApi[] } }>("/api/chats");
}

export function openChatForBico(bicoId: string, opts?: { lockPin?: boolean }) {
  return apiFetch<{ data: { conversation: ChatConversationFromApi } }>("/api/chats", {
    method: "POST",
    body: JSON.stringify({ bico_id: bicoId, lock_pin: opts?.lockPin === true }),
  });
}

export function featureBico(bicoId: string) {
  return apiFetch<{ data: { bico: BicoFromApi } }>(`/api/bicos/${bicoId}/feature`, {
    method: "POST",
  });
}

export function fetchChatMessages(conversationId: string) {
  return apiFetch<{ data: { conversation: ChatConversationFromApi; messages: ChatMessageFromApi[] } }>(
    `/api/chats/${conversationId}/messages`
  );
}

export function sendChatMessage(conversationId: string, body: string) {
  return apiFetch<{ data: { message: ChatMessageFromApi } }>(`/api/chats/${conversationId}/messages`, {
    method: "POST",
    body: JSON.stringify({ body }),
  });
}

export function fetchChatNotifications() {
  return apiFetch<{ data: { unread_count: number; notifications: ChatNotificationFromApi[] } }>(
    "/api/chats/notifications"
  );
}

export function markChatRead(conversationId: string) {
  return apiFetch<{ data: { ok: boolean } }>(`/api/chats/${conversationId}/read`, {
    method: "POST",
  });
}

export function deleteConversation(conversationId: string) {
  return apiFetch<{ data: { ok: boolean } }>(`/api/chats/${conversationId}`, {
    method: "DELETE",
  });
}

export function reportUser(body: { reported_user_id: string; reason: string; details?: string; conversation_id?: string }) {
  return apiFetch<{ data: { ok: boolean } }>("/api/reports", {
    method: "POST",
    body: JSON.stringify(body),
  });
}

export function blockUser(userId: string) {
  return apiFetch<{ data: { ok: boolean } }>(`/api/users/${userId}/block`, {
    method: "POST",
    body: JSON.stringify({}),
  });
}

export function unblockUser(userId: string) {
  return apiFetch<{ data: { ok: boolean } }>(`/api/users/${userId}/block`, {
    method: "DELETE",
  });
}

export function deleteMyAccount() {
  return apiFetch<{ data: { ok: boolean } }>("/api/me", {
    method: "DELETE",
  });
}

export type AdminReportUserBrief = {
  id: string;
  name: string | null;
  email: string | null;
  avatar_url: string | null;
  deleted: boolean;
} | null;

export type AdminReportFromApi = {
  id: string;
  reason: string;
  details: string | null;
  status: "open" | "reviewing" | "actioned" | "dismissed";
  inserted_at: string;
  reporter: AdminReportUserBrief;
  reported_user: AdminReportUserBrief;
  conversation_id: string | null;
};

export type AdminReportsResponse = {
  data: {
    counts: Record<string, number>;
    reports: AdminReportFromApi[];
  };
};

export function fetchAdminReports(status?: string) {
  const q = status ? `?${new URLSearchParams({ status })}` : "";
  return apiFetch<AdminReportsResponse>(`/api/admin/reports${q}`);
}

export function updateAdminReportStatus(id: string, status: AdminReportFromApi["status"]) {
  return apiFetch<{ data: { report: AdminReportFromApi } }>(`/api/admin/reports/${id}`, {
    method: "PATCH",
    body: JSON.stringify({ status }),
  });
}

export function adminRemoveReportedUser(id: string) {
  return apiFetch<{ data: { report: AdminReportFromApi } }>(`/api/admin/reports/${id}/remove-user`, {
    method: "POST",
    body: JSON.stringify({}),
  });
}

export type AdminUserFromApi = {
  id: string;
  name: string | null;
  email: string | null;
  avatar_url: string | null;
};

export function fetchAdmins() {
  return apiFetch<{ data: { admins: AdminUserFromApi[] } }>("/api/admin/admins");
}

export function grantAdmin(email: string) {
  return apiFetch<{ data: { admin: AdminUserFromApi } }>("/api/admin/admins", {
    method: "POST",
    body: JSON.stringify({ email }),
  });
}

export function revokeAdmin(id: string) {
  return apiFetch<{ data: { ok: boolean } }>(`/api/admin/admins/${id}`, {
    method: "DELETE",
  });
}

export function fetchSubscriptionPlans() {
  return apiFetch<{ data: { plans: SubscriptionPlanFromApi[] } }>("/api/subscriptions/plans");
}

export function fetchSubscriptionStatus() {
  return apiFetch<{ data: { subscription: SubscriptionStatusFromApi; plans: SubscriptionPlanFromApi[] } }>(
    "/api/subscriptions/status"
  );
}

export function checkoutSubscription(tier: "biquinho" | "bicudo" | "bicao", billing_period: "monthly" | "annual") {
  return apiFetch<{ data: { payment: SubscriptionPaymentFromApi } }>("/api/subscriptions/checkout", {
    method: "POST",
    body: JSON.stringify({ tier, billing_period }),
  });
}

export function fetchSubscriptionPayment(id: string) {
  return apiFetch<{ data: { payment: SubscriptionPaymentFromApi } }>(`/api/subscriptions/payments/${id}`);
}

export function fetchAdminSubscriptionPlans() {
  return apiFetch<{ data: { plans: SubscriptionPlanFromApi[] } }>("/api/admin/subscription-plans");
}

export function updateAdminSubscriptionPlan(
  key: SubscriptionPlanFromApi["key"],
  body: Partial<{
    name: string;
    metal_label: string;
    monthly_price_cents: number;
    annual_price_cents: number;
    daily_bico_access_limit: number | null;
    search_radius_km: number | null;
    can_search_people: boolean;
    can_search_bicos_by_title: boolean;
    bico_search_per_page: number;
    bico_search_max_pages: number;
    max_search_keywords: number;
  }>
) {
  return apiFetch<{ data: { plan: SubscriptionPlanFromApi } }>(`/api/admin/subscription-plans/${key}`, {
    method: "PATCH",
    body: JSON.stringify(body),
  });
}

export function adminGrantSubscription(email: string, tier: "biquinho" | "bicudo" | "bicao", days: number) {
  return apiFetch<{
    data: { user: { id: string; email: string; name: string | null; subscription: SubscriptionStatusFromApi } };
  }>("/api/admin/subscriptions/grant", {
    method: "POST",
    body: JSON.stringify({ email, tier, days }),
  });
}

export function adminRevokeSubscription(email: string) {
  return apiFetch<{
    data: { user: { id: string; email: string; name: string | null; subscription: SubscriptionStatusFromApi } };
  }>("/api/admin/subscriptions/revoke", {
    method: "POST",
    body: JSON.stringify({ email }),
  });
}

export type ServiceAgreementAcceptanceFromApi = {
  user_id: string;
  accepted_at: string;
};

export type ServiceReviewFromApi = {
  id: string;
  service_agreement_id: string | null;
  conversation_id?: string | null;
  reviewer_id: string;
  reviewee_id: string;
  reviewer_name: string | null;
  rating: number;
  comment: string | null;
  inserted_at: string;
};

export type PaymentIntentSummaryFromApi = {
  id: string;
  status: string;
  amount_gross: string;
  platform_fee_amount: string;
  recipient_net_amount: string;
  pix_copy_and_paste: string | null;
  /** URL pública opcional do comprovante / página PIX hospedada pelo PSP. */
  pix_ticket_url?: string | null;
  /** ex.: asaas | noop — define qual UI de pagamento o front pode oferecer */
  psp_provider?: string | null;
} | null;

export type ServiceAgreementFromApi = {
  id: string;
  conversation_id: string;
  bico_id: string | null;
  hirer_id: string;
  provider_id: string;
  amount: string;
  fee_percent: string;
  status: string;
  service_address_text: string | null;
  notes: string | null;
  snapshot_hash: string | null;
  completed_at: string | null;
  released_at: string | null;
  disputed_at: string | null;
  dispute_notes: string | null;
  acceptances: ServiceAgreementAcceptanceFromApi[];
  reviews: ServiceReviewFromApi[];
  payment_intent: PaymentIntentSummaryFromApi;
};

export type ServiceAgreementDetailFromApi = ServiceAgreementFromApi & {
  snapshot_text: string | null;
};

export function fetchChatAgreements(conversationId: string) {
  return apiFetch<{ data: { agreements: ServiceAgreementFromApi[] } }>(`/api/chats/${conversationId}/agreements`);
}

export function createChatAgreement(
  conversationId: string,
  body: {
    amount: string;
    service_address_text?: string | null;
    notes?: string | null;
  }
) {
  return apiFetch<{ data: { agreement: ServiceAgreementDetailFromApi } }>(`/api/chats/${conversationId}/agreements`, {
    method: "POST",
    body: JSON.stringify(body),
  });
}

export function acceptServiceAgreement(agreementId: string) {
  return apiFetch<{ data: { agreement: ServiceAgreementDetailFromApi } }>(`/api/agreements/${agreementId}/accept`, {
    method: "POST",
    body: JSON.stringify({}),
  });
}

export function confirmAgreementComplete(agreementId: string) {
  return apiFetch<{ data: { agreement: ServiceAgreementDetailFromApi } }>(
    `/api/agreements/${agreementId}/confirm-complete`,
    { method: "POST", body: JSON.stringify({}) }
  );
}

export function cancelServiceAgreement(agreementId: string) {
  return apiFetch<{ data: { agreement: ServiceAgreementDetailFromApi } }>(`/api/agreements/${agreementId}/cancel`, {
    method: "POST",
    body: JSON.stringify({}),
  });
}

export function createConversationReview(
  conversationId: string,
  body: { rating: number; comment?: string | null }
) {
  return apiFetch<{ data: { review: ServiceReviewFromApi } }>(`/api/chats/${conversationId}/reviews`, {
    method: "POST",
    body: JSON.stringify(body),
  });
}

export function createServiceReview(agreementId: string, body: { rating: number; comment?: string | null }) {
  return apiFetch<{ data: { review: ServiceReviewFromApi } }>(`/api/agreements/${agreementId}/reviews`, {
    method: "POST",
    body: JSON.stringify(body),
  });
}
