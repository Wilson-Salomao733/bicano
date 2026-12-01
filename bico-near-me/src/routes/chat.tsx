import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { useEffect, useMemo, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { AppHeader } from "@/components/AppHeader";
import { TierBadge } from "@/components/TierBadge";
import { requireAuth, useRedirectIfUnauthenticated } from "@/lib/auth-guard";
import { SERVICE_CONTRACTS_ENABLED } from "@/lib/features";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  acceptServiceAgreement,
  blockUser,
  cancelServiceAgreement,
  confirmAgreementComplete,
  createChatAgreement,
  createConversationReview,
  createServiceReview,
  deleteConversation,
  fetchChatAgreements,
  fetchChatMessages,
  fetchChats,
  fetchMe,
  markChatRead,
  reportUser,
  sendChatMessage,
  type ServiceAgreementFromApi,
} from "@/lib/api";
import { ArrowLeft, Ban, Check, CheckCheck, FileSignature, Flag, Loader2, MapPin, MoreVertical, Send, Star, Trash2 } from "lucide-react";
import QRCode from "react-qr-code";
import { toast } from "sonner";

export const Route = createFileRoute("/chat")({
  beforeLoad: () => requireAuth("/chat"),
  validateSearch: (search: Record<string, unknown>) => ({
    conversationId: typeof search.conversationId === "string" ? search.conversationId : undefined,
  }),
  head: () => ({
    meta: [
      { title: "Chat — Bicano" },
      { name: "description", content: "Converse com quem postou ou aceitou seu bico." },
    ],
  }),
  component: ChatScreen,
});

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
}

function fmtTime(iso: string) {
  const d = new Date(iso);
  if (Number.isNaN(d.valueOf())) return "";
  return d.toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
}

const AGREEMENT_STATUS_PT: Record<string, string> = {
  draft: "Rascunho",
  pending_acceptance: "Aguardando aceites",
  awaiting_payment: "Aguardando pagamento",
  paid_held: "Pago — em execução",
  completed: "Concluído (processando)",
  released: "Valores liberados",
  cancelled_before_pay: "Cancelado",
  disputed: "Em disputa",
  refunded: "Reembolsado",
};

function statusLabel(status: string) {
  return AGREEMENT_STATUS_PT[status] ?? status;
}

function acceptedBy(a: ServiceAgreementFromApi, userId: string) {
  return a.acceptances?.some((x) => x.user_id === userId) ?? false;
}

function reviewedBy(a: ServiceAgreementFromApi, userId: string) {
  return a.reviews?.some((x) => x.reviewer_id === userId) ?? false;
}


function hasBlockingAgreementForNewProposal(items: ServiceAgreementFromApi[] | undefined) {
  const block = new Set([
    "pending_acceptance",
    "awaiting_payment",
    "paid_held",
    "completed",
    "disputed",
  ]);
  return (items ?? []).find((a) => block.has(a.status)) ?? null;
}

function ChatScreen() {
  useRedirectIfUnauthenticated();
  const { conversationId } = Route.useSearch();
  const navigate = useNavigate({ from: "/chat" });
  const queryClient = useQueryClient();
  const [activeId, setActiveId] = useState<string | null>(conversationId ?? null);
  const [showThreadMobile, setShowThreadMobile] = useState<boolean>(Boolean(conversationId));
  const [draft, setDraft] = useState("");
  const [openProfile, setOpenProfile] = useState(false);
  const [hireOpen, setHireOpen] = useState(false);
  const [hireAmount, setHireAmount] = useState("");
  const [hireAddress, setHireAddress] = useState("");
  const [hireNotes, setHireNotes] = useState("");
  const [reviewAgreementId, setReviewAgreementId] = useState<string | null>(null);
  const [reviewRating, setReviewRating] = useState(5);
  const [reviewComment, setReviewComment] = useState("");
  const [reportOpen, setReportOpen] = useState(false);
  const [reportReason, setReportReason] = useState("");
  const [reportDetails, setReportDetails] = useState("");
  const scrollRef = useRef<HTMLDivElement>(null);

  const meQuery = useQuery({
    queryKey: ["me"],
    queryFn: async () => (await fetchMe()).data.user,
  });
  const me = meQuery.data;

  const chatsQuery = useQuery({
    queryKey: ["chats"],
    queryFn: async () => (await fetchChats()).data.conversations,
    refetchInterval: 10_000,
  });

  useEffect(() => {
    if (conversationId) {
      setActiveId(conversationId);
      setShowThreadMobile(true);
    }
  }, [conversationId]);

  useEffect(() => {
    if (!activeId && (chatsQuery.data?.length ?? 0) > 0) {
      setActiveId(chatsQuery.data![0].id);
    }
  }, [chatsQuery.data, activeId]);

  const activeConversation = useMemo(
    () => chatsQuery.data?.find((c) => c.id === activeId) ?? null,
    [activeId, chatsQuery.data]
  );

  const isRequester = Boolean(me && activeConversation && me.id === activeConversation.requester_id);

  const messagesQuery = useQuery({
    queryKey: ["chat-messages", activeId],
    queryFn: async () => (await fetchChatMessages(activeId!)).data,
    enabled: Boolean(activeId),
    refetchInterval: 5_000,
  });

  const agreementsQuery = useQuery({
    queryKey: ["chat-agreements", activeId],
    queryFn: async () => (await fetchChatAgreements(activeId!)).data.agreements,
    enabled: SERVICE_CONTRACTS_ENABLED && Boolean(activeId),
    refetchInterval: (query) => {
      const rows = query.state.data as ServiceAgreementFromApi[] | undefined;
      if (rows?.some((a) => a.status === "awaiting_payment")) return 3000;
      return 8000;
    },
  });

  useEffect(() => {
    if (!activeId) return;
    void markChatRead(activeId)
      .then(() => queryClient.invalidateQueries({ queryKey: ["chat-notifications"] }))
      .catch(() => {});
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [activeId]);

  const sendMutation = useMutation({
    mutationFn: async () => {
      if (!activeId) throw new Error("missing_conversation");
      const text = draft.trim();
      if (!text) return null;
      return sendChatMessage(activeId, text);
    },
    onSuccess: () => {
      setDraft("");
      queryClient.invalidateQueries({ queryKey: ["chat-messages", activeId] });
      queryClient.invalidateQueries({ queryKey: ["chats"] });
      queryClient.invalidateQueries({ queryKey: ["chat-agreements", activeId] });
    },
    onError: (e: Error) => toast.error(e.message || "Nao foi possivel enviar sua mensagem."),
  });

  const invalidateAgreements = () => {
    if (activeId) queryClient.invalidateQueries({ queryKey: ["chat-agreements", activeId] });
  };

  const hireMutation = useMutation({
    mutationFn: async () => {
      if (!activeId) throw new Error("missing_conversation");
      const raw = hireAmount.trim().replace(/\s/g, "").replace(",", ".");
      const n = Number(raw);
      if (!Number.isFinite(n) || n <= 0) throw new Error("Informe um valor válido maior que zero (ex.: 150 ou 150,50).");
      const amountStr = n.toFixed(2);
      const res = await createChatAgreement(activeId, {
        amount: amountStr,
        service_address_text: hireAddress.trim() || undefined,
        notes: hireNotes.trim() || undefined,
      });
      await acceptServiceAgreement(res.data.agreement.id);
      return res;
    },
    onSuccess: () => {
      toast.success("Contrato criado — você já aceitou do seu lado.");
      invalidateAgreements();
      setHireOpen(false);
      setHireAmount("");
      setHireAddress("");
      setHireNotes("");
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível criar o contrato."),
  });

  const acceptAgreementMut = useMutation({
    mutationFn: (aid: string) => acceptServiceAgreement(aid),
    onSuccess: () => {
      toast.success("Aceite registrado.");
      invalidateAgreements();
    },
    onError: (e: Error) => toast.error(e.message || "Aceite falhou."),
  });

  const confirmMut = useMutation({
    mutationFn: (aid: string) => confirmAgreementComplete(aid),
    onSuccess: () => {
      toast.success("Trabalho concluído e valores liberados.");
      invalidateAgreements();
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível confirmar."),
  });

  const cancelMut = useMutation({
    mutationFn: (aid: string) => cancelServiceAgreement(aid),
    onSuccess: () => {
      toast.success("Contrato cancelado antes do pagamento.");
      invalidateAgreements();
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível cancelar."),
  });

  const reviewMut = useMutation({
    mutationFn: async () => {
      if (!reviewAgreementId) throw new Error("missing_agreement");
      return createServiceReview(reviewAgreementId, {
        rating: reviewRating,
        comment: reviewComment.trim() || undefined,
      });
    },
    onSuccess: () => {
      toast.success("Avaliação publicada.");
      setReviewAgreementId(null);
      setReviewRating(5);
      setReviewComment("");
      invalidateAgreements();
      queryClient.invalidateQueries({ queryKey: ["chats"] });
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível avaliar."),
  });

  const conversationReviewMut = useMutation({
    mutationFn: (rating: number) => {
      if (!activeId) throw new Error("missing_conversation");
      return createConversationReview(activeId, { rating });
    },
    onSuccess: () => {
      toast.success("Avaliação publicada.");
      queryClient.invalidateQueries({ queryKey: ["chats"] });
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível avaliar."),
  });

  const counterpartId = activeConversation?.counterpart.id ?? null;

  const deleteConvMut = useMutation({
    mutationFn: (id: string) => deleteConversation(id),
    onSuccess: (_res, id) => {
      toast.success("Conversa excluída.");
      if (id === activeId) {
        setActiveId(null);
        setShowThreadMobile(false);
        navigate({ to: "/chat", search: { conversationId: undefined } });
      }
      queryClient.invalidateQueries({ queryKey: ["chats"] });
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível excluir a conversa."),
  });

  const blockMut = useMutation({
    mutationFn: (id: string) => blockUser(id),
    onSuccess: () => {
      toast.success("Usuário bloqueado. Vocês não trocam mais mensagens.");
      setActiveId(null);
      setShowThreadMobile(false);
      navigate({ to: "/chat", search: { conversationId: undefined } });
      queryClient.invalidateQueries({ queryKey: ["chats"] });
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível bloquear."),
  });

  const reportMut = useMutation({
    mutationFn: async () => {
      if (!counterpartId) throw new Error("missing_user");
      const reason = reportReason.trim();
      if (reason.length < 2) throw new Error("Descreva o motivo da denúncia.");
      return reportUser({
        reported_user_id: counterpartId,
        reason,
        details: reportDetails.trim() || undefined,
        conversation_id: activeId ?? undefined,
      });
    },
    onSuccess: () => {
      toast.success("Denúncia enviada. Nossa equipe analisa em até 24h.");
      setReportOpen(false);
      setReportReason("");
      setReportDetails("");
    },
    onError: (e: Error) => toast.error(e.message || "Não foi possível enviar a denúncia."),
  });

  useEffect(() => {
    scrollRef.current?.scrollTo({ top: scrollRef.current.scrollHeight, behavior: "smooth" });
  }, [messagesQuery.data?.messages, activeId]);

  const blockingProposal = useMemo(
    () => hasBlockingAgreementForNewProposal(agreementsQuery.data),
    [agreementsQuery.data]
  );

  return (
    <div className="flex min-h-screen flex-col bg-background">
      <AppHeader />
      <div className="mx-auto flex min-h-0 w-full max-w-7xl flex-1 px-4 py-4 md:py-6">
        <div className="grid h-[calc(100dvh-7rem)] min-h-0 w-full overflow-hidden rounded-3xl border border-border bg-card shadow-card md:grid-cols-[340px_minmax(0,1fr)]">
          <aside className={`${showThreadMobile ? "hidden" : "flex"} min-h-0 flex-col overflow-hidden border-r border-border md:flex`}>
            <div className="border-b border-border p-4">
              <h2 className="font-display text-lg font-bold">Conversas</h2>
              <p className="text-xs text-muted-foreground">{chatsQuery.data?.length ?? 0} bicos em conversa</p>
            </div>
            <div className="min-h-0 flex-1 overflow-y-auto">
              {(chatsQuery.data ?? []).map((c) => (
                <button
                  key={c.id}
                  onClick={() => {
                    setActiveId(c.id);
                    setShowThreadMobile(true);
                    navigate({ to: "/chat", search: { conversationId: c.id } });
                  }}
                  className={`flex w-full items-start gap-3 border-b border-border/60 p-4 text-left transition-colors hover:bg-accent/40 ${
                    c.id === activeId ? "bg-accent/60" : ""
                  }`}
                >
                  {c.counterpart.avatar_url ? (
                    <img
                      src={c.counterpart.avatar_url}
                      alt={c.counterpart.name}
                      className="h-11 w-11 rounded-full object-cover"
                    />
                  ) : (
                    <div className="flex h-11 w-11 items-center justify-center rounded-full bg-gradient-to-br from-primary to-primary/40 text-sm font-bold text-primary-foreground">
                      {initials(c.counterpart.name)}
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-2">
                      <span className="flex min-w-0 items-center gap-1 truncate font-semibold">
                        <span className="truncate">{c.counterpart.name}</span>
                        <TierBadge tier={c.counterpart.tier} />
                      </span>
                      <span className="shrink-0 text-[10px] text-muted-foreground">
                        {c.last_message ? fmtTime(c.last_message.inserted_at) : ""}
                      </span>
                    </div>
                    <div className="truncate text-xs text-muted-foreground">{c.bico.title}</div>
                    <div className="mt-1 truncate text-xs text-foreground/80">
                      {c.last_message?.body ?? "Conversa iniciada. Envie a primeira mensagem."}
                    </div>
                  </div>
                </button>
              ))}
            </div>
          </aside>

          <section className={`${showThreadMobile ? "flex" : "hidden"} min-h-0 min-w-0 flex-col overflow-hidden md:flex`}>
            <div className="flex shrink-0 items-center gap-3 border-b border-border p-4">
              <button
                type="button"
                onClick={() => setShowThreadMobile(false)}
                className="rounded-full p-1 hover:bg-accent md:hidden"
                aria-label="Voltar para conversas"
              >
                <ArrowLeft className="h-5 w-5" />
              </button>
              {activeConversation?.counterpart.avatar_url ? (
                <img
                  src={activeConversation.counterpart.avatar_url}
                  alt={activeConversation.counterpart.name}
                  className="h-11 w-11 cursor-pointer rounded-full object-cover"
                  onClick={() => setOpenProfile(true)}
                />
              ) : (
                <div
                  className="flex h-11 w-11 cursor-pointer items-center justify-center rounded-full bg-gradient-to-br from-primary to-primary/40 text-sm font-bold text-primary-foreground"
                  onClick={() => setOpenProfile(true)}
                >
                  {activeConversation ? initials(activeConversation.counterpart.name) : "?"}
                </div>
              )}
              <div className="min-w-0 flex-1">
                <div className="flex items-center gap-1.5 truncate font-display font-semibold">
                  <span className="truncate">{activeConversation?.counterpart.name ?? "Selecione uma conversa"}</span>
                  <TierBadge tier={activeConversation?.counterpart.tier} size="md" />
                </div>
                <div className="truncate text-xs text-muted-foreground">
                  {activeConversation?.counterpart.email ?? ""}
                </div>
              </div>
              {activeConversation ? (
                <DropdownMenu>
                  <DropdownMenuTrigger
                    className="rounded-full p-2 text-muted-foreground hover:bg-accent hover:text-foreground"
                    aria-label="Opções da conversa"
                  >
                    <MoreVertical className="h-5 w-5" />
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end" className="w-52">
                    <DropdownMenuItem onClick={() => setReportOpen(true)}>
                      <Flag className="mr-2 h-4 w-4" /> Denunciar usuário
                    </DropdownMenuItem>
                    <DropdownMenuItem
                      onClick={() => {
                        if (!counterpartId) return;
                        if (confirm("Bloquear este usuário? Vocês não poderão mais trocar mensagens e a conversa some da sua lista.")) {
                          blockMut.mutate(counterpartId);
                        }
                      }}
                    >
                      <Ban className="mr-2 h-4 w-4" /> Bloquear usuário
                    </DropdownMenuItem>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem
                      className="text-destructive focus:text-destructive"
                      onClick={() => {
                        if (activeId && confirm("Excluir esta conversa? Ela some da sua lista (reaparece se houver nova mensagem).")) {
                          deleteConvMut.mutate(activeId);
                        }
                      }}
                    >
                      <Trash2 className="mr-2 h-4 w-4" /> Excluir conversa
                    </DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
              ) : null}
            </div>

            {activeConversation && me && !activeConversation.my_review ? (
              <div className="flex shrink-0 flex-wrap items-center gap-2 border-b border-border bg-accent/20 px-4 py-2.5">
                <span className="text-xs text-muted-foreground">
                  Avaliar {isRequester ? "prestador" : "contratante"}:
                </span>
                <div className="flex gap-1">
                  {[1, 2, 3, 4, 5].map((rating) => (
                    <button
                      key={rating}
                      type="button"
                      disabled={conversationReviewMut.isPending}
                      className="rounded-md px-2 py-1 text-sm text-yellow-500 hover:bg-yellow-500/10 disabled:opacity-50"
                      onClick={() => conversationReviewMut.mutate(rating)}
                    >
                      {rating}★
                    </button>
                  ))}
                </div>
              </div>
            ) : null}
            {activeConversation?.my_review ? (
              <p className="shrink-0 border-b border-border bg-accent/10 px-4 py-2 text-xs text-muted-foreground">
                Sua avaliação: {activeConversation.my_review.rating}★
              </p>
            ) : null}

            {activeConversation ? (
              <div className="max-h-[min(26svh,168px)] min-h-0 shrink-0 overflow-y-auto overscroll-contain border-b border-border md:max-h-[min(30svh,200px)]">
                <div className="border-b border-border bg-accent/30 px-4 py-2.5">
                  <div className="min-w-0 space-y-2">
                    <div className="text-[10px] font-semibold uppercase tracking-wider text-primary">Bico em andamento</div>
                    <div className="truncate text-sm font-semibold">{activeConversation.bico.title}</div>
                    <div className="flex items-center gap-1 text-xs text-muted-foreground">
                      <MapPin className="h-3 w-3 shrink-0" />{" "}
                      {SERVICE_CONTRACTS_ENABLED
                        ? "Combine detalhes no chat; o contrato formaliza valor e endereço."
                        : "Combine detalhes e o serviço diretamente no chat."}
                    </div>

                    {SERVICE_CONTRACTS_ENABLED && !me && <p className="text-xs text-muted-foreground">Carregando seu perfil…</p>}
                    {SERVICE_CONTRACTS_ENABLED && me && (
                      <p
                        className={`rounded-lg border px-2.5 py-2 text-xs leading-snug ${
                          isRequester
                            ? "border-primary/30 bg-primary/5 text-foreground"
                            : "border-border bg-background/80 text-muted-foreground"
                        }`}
                      >
                        {isRequester ? (
                          <>
                            <span className="font-semibold text-primary">Você é o contratante</span> (publicou este bico). Use{" "}
                            <strong>Contratar</strong> para enviar proposta ao prestador.
                          </>
                        ) : (
                          <>
                            <span className="font-semibold text-foreground">Você é o prestador.</span>{" "}
                            <strong>Contratar</strong> aparece só para quem publicou o bico. Aceite o contrato abaixo quando receber.
                          </>
                        )}
                      </p>
                    )}
                    {SERVICE_CONTRACTS_ENABLED && me && isRequester && (
                      <Button
                        type="button"
                        variant="default"
                        size="default"
                        className="w-full gap-1.5 sm:w-auto"
                        disabled={!me.identity_gate_complete || Boolean(blockingProposal)}
                        title={
                          blockingProposal
                            ? "Cancele o contrato em aberto antes do pagamento ou conclua o fluxo atual para enviar nova proposta."
                            : !me.identity_gate_complete
                              ? "Complete CPF e data de nascimento em Perfil para gerar um contrato."
                              : undefined
                        }
                        onClick={() => {
                          setHireOpen(true);
                          setHireNotes(`Serviço: ${activeConversation.bico.title}`);
                        }}
                      >
                        <FileSignature className="h-4 w-4" />
                        Contratar (propor contrato)
                      </Button>
                    )}
                    {SERVICE_CONTRACTS_ENABLED && me && isRequester && blockingProposal ? (
                      <p className="text-[11px] leading-snug text-amber-800 dark:text-amber-200">
                        Contrato ativo ({statusLabel(blockingProposal.status)}). Cancelar nos Acordos ou conclua o fluxo para nova
                        proposta.
                      </p>
                    ) : null}
                  </div>
                </div>

                {SERVICE_CONTRACTS_ENABLED && me && (
                  <div className="space-y-2 bg-muted/15 px-4 py-3">
                    {!me.identity_gate_complete && (
                      <p className="text-xs text-amber-800 dark:text-amber-200">
                        Para criar ou aceitar contratos, complete seu{" "}
                        <Link to="/perfil" className="font-semibold underline">
                          perfil com CPF e data de nascimento
                        </Link>
                        .
                      </p>
                    )}
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-[10px] font-semibold uppercase tracking-wider text-muted-foreground">Acordos</span>
                      {agreementsQuery.isFetching && <Loader2 className="h-3.5 w-3.5 animate-spin text-muted-foreground" />}
                    </div>
                    {(agreementsQuery.data ?? []).length === 0 && (
                      <p className="text-xs text-muted-foreground">
                        {isRequester
                          ? "Nenhum contrato ainda. Use Contratar quando fecharem valor e local."
                          : "Nenhum contrato ainda. O contratante pode enviar uma proposta com Contratar."}
                      </p>
                    )}
                    <ul className="space-y-2">
                      {(agreementsQuery.data ?? []).map((a) => {
                        const mine = acceptedBy(a, me.id);
                        const hirerSigned = acceptedBy(a, a.hirer_id);
                        const workerSigned = acceptedBy(a, a.provider_id);
                        const pspPr = String(a.payment_intent?.psp_provider ?? "").toLowerCase();
                        const hasPixCode = Boolean(a.payment_intent?.pix_copy_and_paste);
                        const hasPixTicket = Boolean(a.payment_intent?.pix_ticket_url);
                        const hasAnyPaySurface = hasPixCode || hasPixTicket;
                        const canAccept = a.status === "pending_acceptance" && !mine;
                        const canCancel =
                          isRequester &&
                          (a.status === "pending_acceptance" || a.status === "awaiting_payment") &&
                          !cancelMut.isPending;

                        return (
                          <li
                            key={a.id}
                            className="rounded-xl border border-border bg-card/80 px-3 py-2 text-sm shadow-sm"
                          >
                            <div className="flex flex-wrap items-center justify-between gap-2">
                              <span className="font-semibold tabular-nums">
                                R$ {Number(a.amount).toLocaleString("pt-BR", { minimumFractionDigits: 2 })}
                              </span>
                              <span className="rounded-full bg-primary/10 px-2 py-0.5 text-[11px] font-medium text-primary">
                                {statusLabel(a.status)}
                              </span>
                            </div>
                            {a.status === "cancelled_before_pay" ? (
                              <p className="mt-1 text-[11px] leading-snug text-muted-foreground">
                                Cancelado pelo contratante antes do pagamento. Os aceites abaixo só mostram até onde este contrato
                                chegou; você pode receber nova proposta quando não houver mais contrato ativo.
                              </p>
                            ) : (
                              <p className="mt-1 text-[11px] text-muted-foreground">
                                Aceites: contratante {hirerSigned ? "ok" : "pendente"} · prestador{" "}
                                {workerSigned ? "ok" : "pendente"}
                              </p>
                            )}
                            {canAccept && (
                              <Button
                                type="button"
                                size="sm"
                                variant="outline"
                                className="mt-2 w-full gap-1"
                                disabled={!me.identity_gate_complete || acceptAgreementMut.isPending}
                                title={!me.identity_gate_complete ? "Complete seus dados em Perfil." : undefined}
                                onClick={() => acceptAgreementMut.mutate(a.id)}
                              >
                                {acceptAgreementMut.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
                                Aceitar contrato
                              </Button>
                            )}
                            {a.status === "pending_acceptance" && hirerSigned && !workerSigned && isRequester && (
                              <p className="mt-2 text-xs text-muted-foreground">Aguardando o prestador aceitar o contrato.</p>
                            )}
                            {a.status === "awaiting_payment" && isRequester && (
                              <div className="mt-2 space-y-2">
                                {a.payment_intent?.pix_copy_and_paste ? (
                                  <div className="rounded-lg border border-border bg-background p-2">
                                    <Label className="text-[10px] text-muted-foreground">PIX — escaneie ou copie</Label>
                                    <div className="mt-2 flex flex-col items-center gap-3 sm:flex-row sm:items-start">
                                      <div className="shrink-0 rounded-md bg-white p-2 shadow-sm ring-1 ring-black/10">
                                        <QRCode
                                          value={a.payment_intent.pix_copy_and_paste}
                                          size={168}
                                          level="M"
                                          fgColor="#000000"
                                          bgColor="#ffffff"
                                        />
                                      </div>
                                      <div className="min-w-0 flex-1 space-y-2">
                                        <p className="break-all font-mono text-[11px] leading-snug text-foreground">
                                          {a.payment_intent.pix_copy_and_paste}
                                        </p>
                                        <Button
                                          type="button"
                                          variant="secondary"
                                          size="sm"
                                          className="w-full"
                                          onClick={() => {
                                            void navigator.clipboard.writeText(
                                              a.payment_intent!.pix_copy_and_paste!
                                            );
                                            toast.success("Código PIX copiado.");
                                          }}
                                        >
                                          Copiar código PIX
                                        </Button>
                                      </div>
                                    </div>
                                  </div>
                                ) : null}
                                {pspPr === "asaas" && a.payment_intent?.pix_ticket_url ? (
                                  <div className="space-y-1">
                                    <Button
                                      type="button"
                                      variant="outline"
                                      size="sm"
                                      className="w-full"
                                      onClick={() =>
                                        window.open(a.payment_intent!.pix_ticket_url!, "_blank", "noopener,noreferrer")
                                      }
                                    >
                                      Abrir página do PIX (Asaas)
                                    </Button>
                                    <p className="text-[10px] leading-snug text-muted-foreground">
                                      Página oficial Asaas com QR Code e copia-e-cola. Após o pagamento, o status atualiza por
                                      webhook (URL pública) ou polling (recarregue esta tela).
                                    </p>
                                  </div>
                                ) : null}
                                {!hasAnyPaySurface ? (
                                  <p className="text-[10px] text-muted-foreground">
                                    Aguardando dados de pagamento do servidor (aceites mútuos e{" "}
                                    <span className="font-mono">PSP_ADAPTER=asaas</span>).
                                  </p>
                                ) : null}
                                <p className="text-[10px] text-muted-foreground">
                                  {pspPr === "asaas" ? (
                                    <>
                                      Pague pelo seu app do banco escaneando o QR ou colando o código PIX. Após confirmar,
                                      o status muda quando o Asaas notificar (webhook em URL pública) ou na próxima consulta
                                      desta tela (polling).
                                    </>
                                  ) : (
                                    <>Depois de pagar, o estado muda quando o PSP confirmar o pagamento (webhook).</>
                                  )}
                                </p>
                              </div>
                            )}
                            {a.status === "paid_held" && isRequester && (
                              <Button
                                type="button"
                                className="mt-2 w-full gap-1"
                                disabled={confirmMut.isPending}
                                onClick={() => confirmMut.mutate(a.id)}
                              >
                                {confirmMut.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
                                Marcar trabalho concluído e liberar
                              </Button>
                            )}
                            {canCancel && (
                              <Button
                                type="button"
                                variant="ghost"
                                size="sm"
                                className="mt-1 w-full text-destructive hover:text-destructive"
                                disabled={cancelMut.isPending}
                                onClick={() => {
                                  if (confirm("Cancelar este contrato antes do pagamento?")) cancelMut.mutate(a.id);
                                }}
                              >
                                Cancelar contrato
                              </Button>
                            )}
                          </li>
                        );
                      })}
                    </ul>
                  </div>
                )}
              </div>
            ) : null}

            <div
              ref={scrollRef}
              className="min-h-0 flex-1 basis-0 space-y-3 overflow-y-auto overscroll-contain bg-background/40 p-4"
            >
              {messagesQuery.isLoading && <div className="text-sm text-muted-foreground">Carregando mensagens...</div>}
              {(messagesQuery.data?.messages ?? []).map((m) => (
                <div key={m.id} className={`flex ${m.from_me ? "justify-end" : "justify-start"}`}>
                  <div
                    className={`max-w-[78%] rounded-2xl px-4 py-2 text-sm shadow-sm ${
                      m.from_me
                        ? "rounded-br-md bg-primary text-primary-foreground"
                        : "rounded-bl-md bg-card text-foreground"
                    }`}
                  >
                    <p className="whitespace-pre-wrap leading-snug">{m.body}</p>
                    <div
                      className={`mt-1 flex items-center justify-end gap-1 text-[10px] ${
                        m.from_me ? "text-primary-foreground/70" : "text-muted-foreground"
                      }`}
                    >
                      {fmtTime(m.inserted_at)}
                      {m.from_me ? <CheckCheck className="h-3 w-3" /> : <Check className="h-3 w-3 opacity-0" />}
                    </div>
                  </div>
                </div>
              ))}
              {!messagesQuery.isLoading && (messagesQuery.data?.messages.length ?? 0) === 0 && (
                <div className="text-sm text-muted-foreground">Sem mensagens ainda. Envie a primeira.</div>
              )}
            </div>

            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (!draft.trim() || !activeId || sendMutation.isPending) return;
                sendMutation.mutate();
              }}
              className="flex shrink-0 items-center gap-2 border-t border-border bg-card/90 p-3 backdrop-blur-sm"
            >
              <Input
                value={draft}
                onChange={(e) => setDraft(e.target.value)}
                placeholder={activeId ? "Escreva uma mensagem..." : "Selecione uma conversa"}
                className="h-11 flex-1 rounded-full border-border bg-background px-4"
                disabled={!activeId || sendMutation.isPending}
              />
              <Button
                type="submit"
                size="icon"
                className="h-11 w-11 rounded-full shadow-glow"
                disabled={!activeId || !draft.trim() || sendMutation.isPending}
              >
                <Send className="h-4 w-4" />
              </Button>
            </form>
          </section>
        </div>
      </div>
      {SERVICE_CONTRACTS_ENABLED ? (
      <>
      <Dialog open={hireOpen} onOpenChange={setHireOpen}>
        <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Propor contrato</DialogTitle>
            <DialogDescription>
              Valor combinado e endereço do serviço. A taxa da plataforma é definida pelo Bicano. O prestador precisará aceitar no
              chat.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="space-y-1.5">
              <Label htmlFor="hire-amount">Valor total (R$)</Label>
              <Input
                id="hire-amount"
                inputMode="decimal"
                placeholder="Ex.: 150 ou 150,50"
                value={hireAmount}
                onChange={(e) => setHireAmount(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="hire-addr">Endereço do serviço</Label>
              <Textarea
                id="hire-addr"
                rows={2}
                placeholder="Onde será feito o serviço?"
                value={hireAddress}
                onChange={(e) => setHireAddress(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="hire-notes">Observações</Label>
              <Textarea
                id="hire-notes"
                rows={3}
                placeholder="Prazo, materiais incluídos, etc."
                value={hireNotes}
                onChange={(e) => setHireNotes(e.target.value)}
              />
            </div>
          </div>
          <DialogFooter className="gap-2">
            <Button type="button" variant="outline" onClick={() => setHireOpen(false)}>
              Voltar
            </Button>
            <Button type="button" disabled={hireMutation.isPending} onClick={() => hireMutation.mutate()}>
              {hireMutation.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
              Criar e aceitar como contratante
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(reviewAgreementId)} onOpenChange={(open) => !open && setReviewAgreementId(null)}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Avaliar serviço</DialogTitle>
            <DialogDescription>
              A avaliação só fica disponível depois que o contratante confirma que o serviço foi feito.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="space-y-1.5">
              <Label>Nota</Label>
              <div className="flex gap-1">
                {[1, 2, 3, 4, 5].map((value) => (
                  <button
                    key={value}
                    type="button"
                    className={`rounded-md p-1 ${value <= reviewRating ? "text-yellow-500" : "text-muted-foreground"}`}
                    onClick={() => setReviewRating(value)}
                    aria-label={`Nota ${value}`}
                  >
                    <Star className="h-6 w-6 fill-current" />
                  </button>
                ))}
              </div>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="review-comment">Comentário opcional</Label>
              <Textarea
                id="review-comment"
                rows={3}
                maxLength={1000}
                placeholder="Conte como foi a experiência."
                value={reviewComment}
                onChange={(e) => setReviewComment(e.target.value)}
              />
            </div>
          </div>
          <DialogFooter className="gap-2">
            <Button type="button" variant="outline" onClick={() => setReviewAgreementId(null)}>
              Voltar
            </Button>
            <Button type="button" disabled={reviewMut.isPending} onClick={() => reviewMut.mutate()}>
              {reviewMut.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
              Publicar avaliação
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
      </>
      ) : null}

      <Dialog open={reportOpen} onOpenChange={setReportOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Denunciar usuário</DialogTitle>
            <DialogDescription>
              Conteúdo abusivo, golpe, assédio ou spam? Conte o que houve. Analisamos todas as denúncias em até 24 horas e
              tomamos as medidas cabíveis (remoção de conteúdo e/ou do usuário).
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="space-y-1.5">
              <Label htmlFor="report-reason">Motivo</Label>
              <Input
                id="report-reason"
                placeholder="Ex.: golpe, assédio, conteúdo ofensivo"
                value={reportReason}
                onChange={(e) => setReportReason(e.target.value)}
                maxLength={120}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="report-details">Detalhes (opcional)</Label>
              <Textarea
                id="report-details"
                rows={4}
                maxLength={4000}
                placeholder="Descreva o que aconteceu."
                value={reportDetails}
                onChange={(e) => setReportDetails(e.target.value)}
              />
            </div>
          </div>
          <DialogFooter className="gap-2">
            <Button type="button" variant="outline" onClick={() => setReportOpen(false)}>
              Voltar
            </Button>
            <Button type="button" disabled={reportMut.isPending} onClick={() => reportMut.mutate()}>
              {reportMut.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
              Enviar denúncia
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {openProfile && activeConversation && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 p-4" onClick={() => setOpenProfile(false)}>
          <div className="w-full max-w-sm rounded-2xl border border-border bg-card p-5 shadow-xl" onClick={(e) => e.stopPropagation()}>
            <div className="flex items-center gap-3">
              {activeConversation.counterpart.avatar_url ? (
                <img
                  src={activeConversation.counterpart.avatar_url}
                  alt={activeConversation.counterpart.name}
                  className="h-16 w-16 rounded-full object-cover"
                />
              ) : (
                <div className="flex h-16 w-16 items-center justify-center rounded-full bg-muted text-lg font-semibold">
                  {initials(activeConversation.counterpart.name)}
                </div>
              )}
              <div className="min-w-0">
                <div className="flex items-center gap-1.5 truncate font-display text-lg font-semibold">
                  <span className="truncate">{activeConversation.counterpart.name}</span>
                  <TierBadge tier={activeConversation.counterpart.tier} size="md" />
                </div>
                <div className="truncate text-xs text-muted-foreground">
                  {activeConversation.counterpart.email ?? ""}
                </div>
                <div className="mt-1 text-xs text-muted-foreground">
                  {activeConversation.counterpart.rating_count
                    ? `${activeConversation.counterpart.rating_average?.toFixed(1)} ★ · ${activeConversation.counterpart.rating_count} avaliação(ões)`
                    : "Ainda sem avaliações verificadas"}
                </div>
              </div>
            </div>
            <div className="mt-4 rounded-xl border border-border bg-background p-3 text-sm text-muted-foreground">
              {activeConversation.counterpart.bio?.trim() || "Este perfil ainda não adicionou uma descrição."}
            </div>
            {(activeConversation.counterpart.recent_reviews ?? []).length > 0 ? (
              <div className="mt-3 space-y-2">
                <div className="text-xs font-semibold uppercase tracking-wide text-muted-foreground">Avaliações verificadas</div>
                {(activeConversation.counterpart.recent_reviews ?? []).map((review) => (
                  <div key={review.id} className="rounded-xl border border-border bg-background p-3 text-sm">
                    <div className="text-xs font-semibold text-foreground">
                      {review.rating} ★ {review.reviewer_name ? `· ${review.reviewer_name}` : ""}
                    </div>
                    {review.comment ? <p className="mt-1 text-muted-foreground">{review.comment}</p> : null}
                  </div>
                ))}
              </div>
            ) : null}
            <div className="mt-4 flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap gap-2">
                <Button
                  variant="ghost"
                  size="sm"
                  className="gap-1.5 text-muted-foreground hover:text-foreground"
                  onClick={() => {
                    setOpenProfile(false);
                    setReportOpen(true);
                  }}
                >
                  <Flag className="h-4 w-4" /> Denunciar
                </Button>
                <Button
                  variant="ghost"
                  size="sm"
                  className="gap-1.5 text-destructive hover:text-destructive"
                  onClick={() => {
                    if (counterpartId && confirm("Bloquear este usuário? Vocês não poderão mais trocar mensagens.")) {
                      setOpenProfile(false);
                      blockMut.mutate(counterpartId);
                    }
                  }}
                >
                  <Ban className="h-4 w-4" /> Bloquear
                </Button>
              </div>
              <Button variant="outline" onClick={() => setOpenProfile(false)}>
                Fechar
              </Button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
