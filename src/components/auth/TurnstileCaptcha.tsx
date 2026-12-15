import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { RefreshCw, ShieldCheck } from "lucide-react";

type TurnstileWidgetId = string;
type WidgetStatus = "loading" | "verifying" | "verified" | "timeout" | "error";

declare global {
  interface Window {
    turnstile?: {
      render: (container: HTMLElement, options: Record<string, unknown>) => TurnstileWidgetId;
      remove: (widgetId: TurnstileWidgetId) => void;
    };
  }
}

let turnstileScript: Promise<void> | null = null;
const DEFAULT_TURNSTILE_SITE_KEY = "0x4AAAAAAFZDcuZbH-6YM_-A";
const VERIFY_TIMEOUT_MS = 10000;

function loadTurnstile(): Promise<void> {
  if (window.turnstile) return Promise.resolve();
  if (!turnstileScript) {
    turnstileScript = new Promise<void>((resolve, reject) => {
      const existing = document.querySelector<HTMLScriptElement>('script[data-turnstile="true"]');
      const script = existing || document.createElement("script");
      const onLoad = () => window.turnstile ? resolve() : reject(new Error("Turnstile did not initialize"));
      const onError = () => reject(new Error("Turnstile could not be loaded"));
      script.addEventListener("load", onLoad, { once: true });
      script.addEventListener("error", onError, { once: true });
      if (!existing) {
        script.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
        script.async = true;
        script.defer = true;
        script.dataset.turnstile = "true";
        document.head.appendChild(script);
      }
    }).catch((error) => {
      turnstileScript = null;
      throw error;
    });
  }
  return turnstileScript;
}

interface TurnstileCaptchaProps {
  onToken: (token: string) => void;
  onError?: (message: string) => void;
  resetKey?: number;
}

export function TurnstileCaptcha({ onToken, onError, resetKey = 0 }: TurnstileCaptchaProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const callbacksRef = useRef({ onToken, onError });
  const [status, setStatus] = useState<WidgetStatus>("loading");
  const [localReset, setLocalReset] = useState(0);
  const [widgetSize, setWidgetSize] = useState<"flexible" | "compact" | null>(null);
  const siteKey = import.meta.env.VITE_TURNSTILE_SITE_KEY?.trim() || DEFAULT_TURNSTILE_SITE_KEY;
  callbacksRef.current = { onToken, onError };

  // Measure available width before rendering Turnstile so we never mount a 300px
  // flexible widget inside a narrower mobile container and clip it.
  useLayoutEffect(() => {
    const container = containerRef.current;
    if (!container) return;
    const updateSize = (width: number) => {
      if (width <= 0) return;
      setWidgetSize(width < 302 ? "compact" : "flexible");
    };
    updateSize(container.getBoundingClientRect().width);
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(([entry]) => updateSize(entry.contentRect.width));
    observer.observe(container);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    if (!siteKey || !containerRef.current || !widgetSize) return;
    let disposed = false;
    let widgetId: TurnstileWidgetId | undefined;
    let timeoutId: ReturnType<typeof setTimeout> | undefined;
    setStatus("loading");
    callbacksRef.current.onToken("");

    loadTurnstile().then(() => {
      if (disposed || !containerRef.current || !window.turnstile) return;
      const isDark = document.documentElement.classList.contains("dark");
      widgetId = window.turnstile.render(containerRef.current, {
        sitekey: siteKey,
        size: widgetSize,
        appearance: "always",
        callback: (token: string) => {
          if (timeoutId) clearTimeout(timeoutId);
          setStatus(token ? "verified" : "verifying");
          callbacksRef.current.onToken(token);
        },
        "expired-callback": () => {
          setStatus("verifying");
          callbacksRef.current.onToken("");
        },
        "error-callback": () => {
          if (timeoutId) clearTimeout(timeoutId);
          setStatus("error");
          callbacksRef.current.onToken("");
          callbacksRef.current.onError?.("Security check failed to load. Please retry.");
          return true;
        },
        theme: isDark ? "dark" : "light",
      });
      setStatus("verifying");
      timeoutId = setTimeout(() => {
        if (!disposed) {
          setStatus((current) => (current === "verifying" ? "timeout" : current));
        }
      }, VERIFY_TIMEOUT_MS);
    }).catch(() => {
      if (!disposed) {
        setStatus("error");
        callbacksRef.current.onToken("");
        callbacksRef.current.onError?.("Security check could not be loaded. Check your connection and retry.");
      }
    });

    return () => {
      disposed = true;
      if (timeoutId) clearTimeout(timeoutId);
      if (widgetId && window.turnstile) window.turnstile.remove(widgetId);
    };
  }, [siteKey, resetKey, localReset, widgetSize]);

  if (!siteKey) {
    return <p role="status" className="text-xs text-destructive">Verification is not configured. Please contact the site administrator.</p>;
  }

  const minHeightClass = widgetSize === "compact" ? "min-h-[140px]" : "min-h-[68px]";

  return (
    <div className="flex w-full min-w-0 flex-col items-center justify-center gap-1.5">
      <div className={`relative flex ${minHeightClass} w-full min-w-0 items-center justify-center`}>
        {status === "loading" && (
          <div className="absolute inset-0 z-[1] flex items-center justify-center gap-2 rounded-xl border border-border/60 bg-muted/30 px-3 text-xs text-muted-foreground">
            <ShieldCheck className="h-4 w-4 shrink-0 text-primary/70 animate-pulse" />
            <span>Loading security check…</span>
          </div>
        )}
        <div
          ref={containerRef}
          className={`flex ${minHeightClass} w-full min-w-0 items-center justify-center`}
        />
      </div>
      {(status === "error" || status === "timeout") && (
        <div className="flex items-center justify-center gap-2 text-xs text-muted-foreground">
          <span role={status === "error" ? "alert" : "status"} className={status === "error" ? "text-destructive font-medium" : ""}>
            {status === "error" ? "Security check failed." : "Taking longer than usual."}
          </span>
          <button
            type="button"
            onClick={() => setLocalReset((n) => n + 1)}
            className="inline-flex min-h-9 items-center gap-1 rounded-lg px-2.5 font-semibold text-primary hover:bg-primary/10"
          >
            <RefreshCw className="h-3.5 w-3.5" /> Retry
          </button>
        </div>
      )}
    </div>
  );
}
