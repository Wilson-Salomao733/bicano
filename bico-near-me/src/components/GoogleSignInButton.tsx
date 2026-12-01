import { useLayoutEffect, useRef } from "react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { loadGoogleIdentity } from "@/lib/google-identity";
import { cn } from "@/lib/utils";

type Props = {
  /** JWT `credential` devolvido pelo GIS após o utilizador escolher a conta. */
  onCredential: (idToken: string) => void;
  disabled?: boolean;
  className?: string;
};

function GoogleGlyph() {
  return (
    <svg className="h-4 w-4" viewBox="0 0 24 24" aria-hidden>
      <path
        fill="#EA4335"
        d="M12 10.2v3.9h5.5c-.2 1.4-1.7 4.2-5.5 4.2-3.3 0-6-2.7-6-6.1s2.7-6.1 6-6.1c1.9 0 3.1.8 3.8 1.5l2.6-2.5C16.7 3.6 14.6 2.7 12 2.7 6.9 2.7 2.7 6.9 2.7 12s4.2 9.3 9.3 9.3c5.4 0 8.9-3.8 8.9-9.1 0-.6-.1-1.1-.2-1.6L12 10.2z"
      />
    </svg>
  );
}

export function GoogleSignInButton({ onCredential, disabled, className }: Props) {
  const hostRef = useRef<HTMLDivElement>(null);
  const onCredentialRef = useRef(onCredential);
  onCredentialRef.current = onCredential;

  const clientId = (import.meta.env.VITE_GOOGLE_CLIENT_ID ?? "").trim();

  useLayoutEffect(() => {
    if (!clientId || !hostRef.current) return;

    const el = hostRef.current;
    let cancelled = false;
    let ro: ResizeObserver | undefined;

    void loadGoogleIdentity()
      .then(() => {
        if (cancelled || !hostRef.current || !window.google?.accounts?.id) return;

        window.google.accounts.id.initialize({
          client_id: clientId,
          callback: (res) => {
            if (res.credential) onCredentialRef.current(res.credential);
          },
        });

        const paint = () => {
          if (cancelled || !hostRef.current || !window.google?.accounts?.id) return;
          hostRef.current.innerHTML = "";
          const w = Math.max(hostRef.current.offsetWidth, 200);
          window.google.accounts.id.renderButton(hostRef.current, {
            type: "standard",
            theme: "outline",
            size: "large",
            text: "continue_with",
            width: w,
            locale: "pt_BR",
          });
        };

        paint();
        ro = new ResizeObserver(paint);
        ro.observe(el);
      })
      .catch(() => {
        toast.error("Não foi possível carregar o login da Google.");
      });

    return () => {
      cancelled = true;
      ro?.disconnect();
      el.innerHTML = "";
    };
  }, [clientId]);

  if (!clientId) {
    return (
      <Button
        type="button"
        variant="outline"
        className={cn("h-11 w-full gap-2", className)}
        disabled={disabled}
        onClick={() =>
          toast.error("Login com Google não configurado. Defina VITE_GOOGLE_CLIENT_ID (o mesmo Web Client ID que GOOGLE_CLIENT_ID no backend).")
        }
      >
        <GoogleGlyph /> Google
      </Button>
    );
  }

  return (
    <div
      className={cn(
        "flex min-h-11 w-full items-center justify-center [&_iframe]:max-w-full",
        disabled && "pointer-events-none opacity-50",
        className
      )}
    >
      <div ref={hostRef} className="flex w-full min-h-11 items-center justify-center" />
    </div>
  );
}
