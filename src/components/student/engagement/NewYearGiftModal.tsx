import { useCallback, useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import {
  Gift,
  PartyPopper,
  Play,
  RotateCcw,
  ShoppingBag,
  Sparkles,
  Volume2,
  VolumeX,
  X,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import NewYearFireworksCanvas, {
  type NewYearFireworksHandle,
} from "./NewYearFireworksCanvas";

type NewYearGiftStatus = {
  opens_at?: string;
  closes_at?: string;
  server_now?: string;
  opened: boolean;
  claimable: boolean;
  claimed: boolean;
  xp_awarded?: number;
  cosmetic_key?: string | null;
  cosmetic_name?: string;
};

type AnimationStage = "idle-2026" | "countdown" | "transition" | "celebrate-2027";
type GiftBoxState = "wrapped" | "shaking" | "opening" | "revealed";

const SHOW_FROM = new Date("2026-12-30T00:00:00+05:30").getTime();
const OPEN_AT = new Date("2027-01-01T00:00:00+05:30").getTime();
const CLOSE_AT = new Date("2027-01-02T00:00:00+05:30").getTime();
const DISMISS_STORAGE_KEY = "dlms_ny2027_dismissed_v1";

function getCountdownParts(ms: number) {
  const total = Math.max(0, Math.floor(ms / 1000));
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const seconds = total % 60;
  return {
    hours: String(hours).padStart(2, "0"),
    minutes: String(minutes).padStart(2, "0"),
    seconds: String(seconds).padStart(2, "0"),
  };
}

/** Lightweight Web Audio synthesizer for tasteful celebration chimes. */
function useCelebrationSound(enabled: boolean) {
  const ctxRef = useRef<AudioContext | null>(null);

  const ensureCtx = useCallback(() => {
    if (!enabled || typeof window === "undefined") return null;
    const AudioCtx =
      window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return null;
    if (!ctxRef.current) ctxRef.current = new AudioCtx();
    if (ctxRef.current.state === "suspended") {
      void ctxRef.current.resume().catch(() => undefined);
    }
    return ctxRef.current;
  }, [enabled]);

  const playTone = useCallback(
    (freq: number, delay: number, duration: number, gainPeak = 0.08, type: OscillatorType = "sine") => {
      const ctx = ensureCtx();
      if (!ctx) return;
      const now = ctx.currentTime + delay;
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(freq, now);
      gain.gain.setValueAtTime(0.0001, now);
      gain.gain.exponentialRampToValueAtTime(gainPeak, now + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + duration + 0.04);
    },
    [ensureCtx]
  );

  const playTick = useCallback(() => playTone(660, 0, 0.14, 0.05, "triangle"), [playTone]);

  const playRevealFanfare = useCallback(() => {
    const notes = [523.25, 659.25, 783.99, 1046.5, 1318.5]; // C5 E5 G5 C6 E6
    notes.forEach((n, idx) => playTone(n, idx * 0.075, 0.55, 0.065, idx === notes.length - 1 ? "triangle" : "sine"));
  }, [playTone]);

  const playGiftUnwrap = useCallback(() => {
    const notes = [587.33, 739.99, 880, 1174.66, 1479.98]; // D major sparkle
    notes.forEach((n, idx) => playTone(n, idx * 0.06, 0.72, 0.075, "sine"));
  }, [playTone]);

  const playPop = useCallback(() => playTone(420 + Math.random() * 280, 0, 0.11, 0.025, "sine"), [playTone]);

  return { playTick, playRevealFanfare, playGiftUnwrap, playPop };
}

/** Custom sculpted SVG gift box with animated lid and light burst. */
function GiftBoxArt({ boxState }: { boxState: GiftBoxState }) {
  const isShaking = boxState === "shaking";
  const isOpening = boxState === "opening";

  return (
    <div className="relative mx-auto flex h-32 w-32 items-end justify-center sm:h-36 sm:w-36" aria-hidden="true">
      {/* Golden aura behind gift */}
      <div
        className={`absolute inset-2 rounded-full blur-2xl transition-all duration-700 ${
          isOpening
            ? "scale-150 bg-amber-300/75"
            : isShaking
              ? "scale-125 bg-amber-400/55"
              : "bg-amber-400/30"
        }`}
      />
      {/* Light beam erupting upward when opened */}
      {isOpening && (
        <div
          className="ny-beam-rise pointer-events-none absolute bottom-14 left-1/2 h-40 w-24 -translate-x-1/2 rounded-full bg-gradient-to-t from-amber-300/95 via-yellow-100/80 to-transparent blur-md"
        />
      )}

      <div
        className={`relative h-28 w-28 sm:h-32 sm:w-32 ${
          isShaking ? "ny-gift-shake" : !isOpening ? "ny-gift-float" : ""
        }`}
      >
        {/* Box body */}
        <svg viewBox="0 0 120 120" className="h-full w-full overflow-visible drop-shadow-[0_14px_24px_rgba(0,0,0,0.45)]">
          <defs>
            <linearGradient id="nyBoxGrad" x1="0" y1="0" x2="1" y2="1">
              <stop offset="0%" stopColor="#6366f1" />
              <stop offset="50%" stopColor="#4f46e5" />
              <stop offset="100%" stopColor="#312e81" />
            </linearGradient>
            <linearGradient id="nyRibbonGrad" x1="0" y1="0" x2="1" y2="1">
              <stop offset="0%" stopColor="#fef08a" />
              <stop offset="50%" stopColor="#f59e0b" />
              <stop offset="100%" stopColor="#d97706" />
            </linearGradient>
            <linearGradient id="nyLidGrad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#818cf8" />
              <stop offset="100%" stopColor="#4338ca" />
            </linearGradient>
          </defs>

          {/* Soft glow inside box when lid flies off */}
          {isOpening && (
            <ellipse cx="60" cy="52" rx="38" ry="11" fill="#fef08a" opacity="0.95" />
          )}

          {/* Base */}
          <rect x="20" y="52" width="80" height="58" rx="9" fill="url(#nyBoxGrad)" stroke="rgba(255,255,255,0.22)" strokeWidth="1.5" />
          {/* Side shading */}
          <rect x="60" y="52" width="40" height="58" rx="9" fill="rgba(15,23,42,0.18)" />
          {/* Vertical gold ribbon */}
          <rect x="52" y="52" width="16" height="58" fill="url(#nyRibbonGrad)" />
          {/* Subtle shimmer line */}
          <rect x="24" y="56" width="6" height="50" rx="3" fill="rgba(255,255,255,0.18)" />

          {/* Lid + Bow group */}
          <g className={isOpening ? "ny-lid-fly" : ""}>
            {/* Bow left & right loops */}
            <path
              d="M60 36 C44 12, 20 18, 28 34 C33 43, 50 40, 60 36 Z"
              fill="url(#nyRibbonGrad)"
              stroke="#fef9c3"
              strokeWidth="1"
            />
            <path
              d="M60 36 C76 12, 100 18, 92 34 C87 43, 70 40, 60 36 Z"
              fill="url(#nyRibbonGrad)"
              stroke="#fef9c3"
              strokeWidth="1"
            />
            {/* Inner bow depth */}
            <path d="M56 34 C46 21, 33 24, 37 32 C40 37, 50 36, 56 34 Z" fill="rgba(146,64,14,0.38)" />
            <path d="M64 34 C74 21, 87 24, 83 32 C80 37, 70 36, 64 34 Z" fill="rgba(146,64,14,0.38)" />
            {/* Lid bar */}
            <rect x="14" y="36" width="92" height="20" rx="6" fill="url(#nyLidGrad)" stroke="rgba(255,255,255,0.3)" strokeWidth="1.5" />
            {/* Lid ribbon */}
            <rect x="52" y="36" width="16" height="20" fill="url(#nyRibbonGrad)" />
            {/* Center knot */}
            <ellipse cx="60" cy="36" rx="9" ry="7" fill="#fde047" stroke="#b45309" strokeWidth="1" />
          </g>
        </svg>
      </div>
    </div>
  );
}

interface NewYearGiftModalProps {
  userId: string;
  userName?: string | null;
  onClaimed?: () => void;
  onOpenXpShop?: () => void;
}

export default function NewYearGiftModal({
  userId,
  userName,
  onClaimed,
  onOpenXpShop,
}: NewYearGiftModalProps) {
  const { toast } = useToast();
  const fireworksRef = useRef<NewYearFireworksHandle | null>(null);
  const clockOffsetRef = useRef(0);
  const sequenceTimersRef = useRef<number[]>([]);
  const midnightTriggeredRef = useRef(false);

  const [status, setStatus] = useState<NewYearGiftStatus | null>(null);
  const [rpcError, setRpcError] = useState<string | null>(null);
  const [now, setNow] = useState(() => Date.now());
  const [isOpen, setIsOpen] = useState<boolean>(() => {
    try {
      return window.sessionStorage.getItem(DISMISS_STORAGE_KEY) !== "1";
    } catch {
      return true;
    }
  });
  const [soundEnabled, setSoundEnabled] = useState(true);
  const [stage, setStage] = useState<AnimationStage>(() =>
    Date.now() >= OPEN_AT ? "transition" : "idle-2026"
  );
  const [countdownBeat, setCountdownBeat] = useState<number>(3);
  const [isPreview, setIsPreview] = useState(false);
  const [boxState, setBoxState] = useState<GiftBoxState>("wrapped");
  const [claiming, setClaiming] = useState(false);
  const [displayedXp, setDisplayedXp] = useState(0);
  const [transitionKey, setTransitionKey] = useState(0);

  const sound = useCelebrationSound(soundEnabled);

  useEffect(() => {
    if (!isOpen || typeof document === "undefined") return;

    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.body.style.overflow = previousOverflow;
    };
  }, [isOpen]);

  const clearSequenceTimers = useCallback(() => {
    sequenceTimersRef.current.forEach((id) => window.clearTimeout(id));
    sequenceTimersRef.current = [];
  }, []);

  const schedule = useCallback((fn: () => void, ms: number) => {
    const id = window.setTimeout(fn, ms);
    sequenceTimersRef.current.push(id);
  }, []);

  const loadStatus = useCallback(async () => {
    const { data, error } = await (supabase as any).rpc("new_year_gift_status");
    if (error) {
      setRpcError(error.message || "Gift service unavailable");
      return;
    }
    if (data) {
      const parsed = data as NewYearGiftStatus;
      setRpcError(null);
      setStatus(parsed);
      if (parsed.server_now) {
        const serverMs = new Date(parsed.server_now).getTime();
        if (!Number.isNaN(serverMs)) {
          clockOffsetRef.current = serverMs - Date.now();
        }
      }
      if (parsed.claimed) {
        setBoxState("revealed");
        setDisplayedXp(parsed.xp_awarded ?? 500);
      }
    }
  }, [userId]);

  useEffect(() => {
    void loadStatus();
    const poll = window.setInterval(() => void loadStatus(), 30000);
    return () => window.clearInterval(poll);
  }, [loadStatus]);

  // 1-second synced clock tick
  useEffect(() => {
    const tick = window.setInterval(() => {
      setNow(Date.now() + clockOffsetRef.current);
    }, 1000);
    return () => window.clearInterval(tick);
  }, []);

  // Animate XP count-up when revealed freshly
  const animateXpCount = useCallback((target: number) => {
    const start = performance.now();
    const duration = 950;
    const step = (ts: number) => {
      const progress = Math.min(1, (ts - start) / duration);
      const eased = 1 - Math.pow(1 - progress, 3);
      setDisplayedXp(Math.round(target * eased));
      if (progress < 1) window.requestAnimationFrame(step);
    };
    setDisplayedXp(0);
    window.requestAnimationFrame(step);
  }, []);

  // Full 2026 -> 2027 choreography
  const playTransitionSequence = useCallback(
    (previewMode: boolean) => {
      clearSequenceTimers();
      setIsPreview(previewMode);
      setTransitionKey((k) => k + 1);
      setStage("countdown");
      setCountdownBeat(3);
      sound.playTick();
      fireworksRef.current?.launchRocketSalvo(4);

      schedule(() => {
        setCountdownBeat(2);
        sound.playTick();
      }, 460);

      schedule(() => {
        setCountdownBeat(1);
        sound.playTick();
        fireworksRef.current?.launchRocketSalvo(5);
      }, 920);

      schedule(() => {
        setStage("transition");
        sound.playRevealFanfare();
        fireworksRef.current?.launchFinale();
      }, 1380);

      schedule(() => {
        setStage("celebrate-2027");
      }, 2480);
    },
    [clearSequenceTimers, schedule, sound]
  );

  // Trigger grand 2026 -> 2027 celebration automatically when opening at/after midnight
  const inWindow = now >= SHOW_FROM && now < CLOSE_AT;
  const opened = status?.opened || now >= OPEN_AT;

  useEffect(() => {
    if (!isOpen || !inWindow) return;
    if (opened && !midnightTriggeredRef.current) {
      midnightTriggeredRef.current = true;
      const id = window.setTimeout(() => {
        playTransitionSequence(false);
      }, 250);
      return () => window.clearTimeout(id);
    }
  }, [isOpen, inWindow, opened, playTransitionSequence]);

  useEffect(() => () => clearSequenceTimers(), [clearSequenceTimers]);

  // Escape key closes modal
  useEffect(() => {
    if (!isOpen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setIsOpen(false);
        try {
          window.sessionStorage.setItem(DISMISS_STORAGE_KEY, "1");
        } catch {
          // ignore
        }
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [isOpen]);

  const handleClose = () => {
    clearSequenceTimers();
    setIsOpen(false);
    try {
      window.sessionStorage.setItem(DISMISS_STORAGE_KEY, "1");
    } catch {
      // ignore
    }
  };

  const handleReopen = () => {
    setIsOpen(true);
    if (opened) {
      playTransitionSequence(false);
    } else {
      setStage("idle-2026");
    }
  };

  const handleClaim = async () => {
    if (claiming || boxState !== "wrapped") return;
    setClaiming(true);
    setBoxState("shaking");
    sound.playTick();

    const [{ data, error }] = await Promise.all([
      (supabase as any).rpc("claim_new_year_gift"),
      new Promise((resolve) => window.setTimeout(resolve, 680)),
    ]);

    if (error) {
      setClaiming(false);
      setBoxState("wrapped");
      toast({
        title: "Couldn’t unwrap the New Year gift",
        description:
          rpcError && error.message?.includes("does not exist")
            ? "The New Year gift backend update is pending deployment."
            : error.message,
        variant: "destructive",
      });
      void loadStatus();
      return;
    }

    const awarded = data?.xp_awarded ?? 500;
    const cosmeticName = data?.cosmetic_name ?? "a New Year surprise";

    setBoxState("opening");
    sound.playGiftUnwrap();
    fireworksRef.current?.launchFinale();
    fireworksRef.current?.launchConfettiRain(110);

    setStatus({
      opened: true,
      claimable: false,
      claimed: true,
      xp_awarded: awarded,
      cosmetic_key: data?.cosmetic_key ?? null,
      cosmetic_name: cosmeticName,
    });

    schedule(() => {
      setBoxState("revealed");
      setClaiming(false);
      animateXpCount(awarded);
      toast({
        title: "Happy New Year 2027!",
        description: `You unlocked +${awarded} XP and ${cosmeticName}.`,
      });
      onClaimed?.();
    }, 820);
  };

  const handleUserBurst = useCallback(() => {
    sound.playPop();
  }, [sound]);

  if (!inWindow) return null;

  const remaining = getCountdownParts(OPEN_AT - now);
  const firstName = userName?.trim().split(/\s+/)[0] || "";
  const isClaimed = Boolean(status?.claimed);
  const isClaimable = Boolean(status ? status.claimable : opened);

  // Floating corner launcher pill when minimized
  if (!isOpen) {
    const pill = (
      <button
        type="button"
        onClick={handleReopen}
        aria-label="Open New Year 2027 Gift Pop-up"
        className="ny-pill-glow group fixed bottom-20 right-3 z-[60] flex items-center gap-2.5 rounded-full border border-amber-300/60 bg-gradient-to-r from-[#0f172a] via-[#1e1b4b] to-[#312e81] px-4 py-2.5 text-left text-amber-100 transition-transform duration-200 hover:scale-105 active:scale-95 sm:bottom-5 sm:right-5"
      >
        <span className="grid h-8 w-8 place-items-center rounded-full bg-gradient-to-br from-amber-300 to-rose-400 text-slate-950 shadow-inner transition-transform duration-300 group-hover:rotate-12">
          <Gift className="h-4 w-4" />
        </span>
        <span className="pr-1">
          <span className="block text-[11px] font-black uppercase tracking-[0.14em] text-amber-300">
            {isClaimed ? "2027 Claimed" : opened ? "Open 2027 Gift" : "New Year 2027"}
          </span>
          <span className="block text-[10px] font-medium text-indigo-100/80">
            {opened
              ? "Replay fireworks"
              : `${remaining.hours}:${remaining.minutes}:${remaining.seconds}`}
          </span>
        </span>
      </button>
    );
    return typeof document !== "undefined" ? createPortal(pill, document.body) : pill;
  }

  const modal = (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="ny-2027-title"
      style={{ backgroundColor: "rgba(4, 6, 19, 0.94)" }}
      className="fixed inset-0 z-[9999] flex h-[100dvh] w-screen items-center justify-center overflow-hidden bg-slate-950/95 p-3 pb-[max(0.75rem,env(safe-area-inset-bottom))] pt-[max(0.75rem,env(safe-area-inset-top))] backdrop-blur-md animate-in fade-in duration-300 sm:p-6"
    >
      {/* Drifting midnight aurora nebula */}
      <div className="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden="true">
        <div className="ny-aurora absolute -left-24 -top-24 h-[28rem] w-[28rem] rounded-full bg-indigo-600/30 blur-[110px]" />
        <div className="ny-aurora-delayed absolute -bottom-24 -right-16 h-[30rem] w-[30rem] rounded-full bg-amber-500/20 blur-[120px]" />
        <div className="ny-aurora absolute left-1/2 top-1/3 h-[22rem] w-[22rem] -translate-x-1/2 rounded-full bg-rose-500/20 blur-[120px]" />
      </div>

      {/* Interactive full-screen fireworks & confetti canvas */}
      <NewYearFireworksCanvas
        ref={fireworksRef}
        intensity={stage === "transition" || stage === "celebrate-2027" ? "celebrate" : "calm"}
        onUserBurst={handleUserBurst}
        className="absolute inset-0 cursor-crosshair"
      />

      {/* Luxury glassmorphic celebration pop-up card */}
      <div className="ny-border-glow relative z-10 max-h-[calc(100dvh-1.5rem)] w-full max-w-[27rem] overflow-y-auto overscroll-contain rounded-[1.75rem] p-4 text-white [scrollbar-width:none] [&::-webkit-scrollbar]:hidden backdrop-blur-xl animate-in zoom-in-95 fade-in duration-500 sm:max-h-[calc(100dvh-3rem)] sm:max-w-[29rem] sm:rounded-[2rem] sm:p-6">
        {/* Top utility bar */}
        <div className="flex items-center justify-between gap-2">
          <span className="inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full border border-amber-300/35 bg-amber-400/10 px-3 py-1 text-[10px] font-black uppercase tracking-[0.14em] text-amber-200 sm:tracking-[0.16em]">
            <Sparkles className="h-3 w-3 shrink-0 text-amber-300" />
            {opened ? "New Year 2027" : "Midnight Countdown"}
          </span>

          <div className="flex shrink-0 items-center gap-1.5">
            <button
              type="button"
              onClick={() => setSoundEnabled((prev) => !prev)}
              aria-label={soundEnabled ? "Mute celebration sounds" : "Enable celebration sounds"}
              className="grid h-9 w-9 place-items-center rounded-full border border-white/15 bg-white/5 text-white/85 transition hover:bg-white/15 hover:text-white active:scale-95"
            >
              {soundEnabled ? <Volume2 className="h-4 w-4" /> : <VolumeX className="h-4 w-4" />}
            </button>
            <button
              type="button"
              onClick={handleClose}
              aria-label="Minimize New Year gift pop-up"
              className="grid h-9 w-9 place-items-center rounded-full border border-white/15 bg-white/5 text-white/85 transition hover:bg-white/15 hover:text-white active:scale-95"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </div>

        {/* Center Hero Stage: 2026 -> 2027 Transition */}
        <div className="relative mt-3.5 flex min-h-[118px] flex-col items-center justify-center overflow-hidden rounded-2xl border border-white/10 bg-black/30 px-4 py-4 sm:mt-4 sm:min-h-[136px] sm:py-5">
          {/* Shockwave ring on transition */}
          {stage === "transition" && (
            <>
              <div
                key={`wave-a-${transitionKey}`}
                className="ny-shockwave pointer-events-none absolute left-1/2 top-1/2 h-24 w-24 rounded-full border-amber-300/80"
              />
              <div
                key={`wave-b-${transitionKey}`}
                className="ny-shockwave pointer-events-none absolute left-1/2 top-1/2 h-24 w-24 rounded-full border-rose-300/60"
                style={{ animationDelay: "180ms" }}
              />
              <div
                key={`sweep-${transitionKey}`}
                className="ny-light-sweep pointer-events-none absolute inset-y-0 w-24 bg-gradient-to-r from-transparent via-amber-200/45 to-transparent"
              />
            </>
          )}

          {stage === "idle-2026" && (
            <div className="text-center animate-in fade-in duration-300">
              <p className="text-[11px] font-bold uppercase tracking-[0.26em] text-indigo-200/80">
                Farewell
              </p>
              <div className="ny-year-2026 mt-1 text-6xl font-black tracking-tight tabular-nums sm:text-7xl">
                2026
              </div>
              <p className="mt-1 text-xs font-medium text-amber-200/85">
                Get ready to step into <span className="font-black text-amber-300">2027</span>
              </p>
            </div>
          )}

          {stage === "countdown" && (
            <div className="flex flex-col items-center">
              <span className="text-[10px] font-black uppercase tracking-[0.28em] text-amber-200/85">
                Almost Midnight
              </span>
              <span
                key={`beat-${countdownBeat}-${transitionKey}`}
                className="ny-count-beat ny-year-text mt-1 text-7xl font-black leading-none tabular-nums sm:text-8xl"
              >
                {countdownBeat}
              </span>
            </div>
          )}

          {stage === "transition" && (
            <div key={`flip-${transitionKey}`} className="flex flex-col items-center">
              <span className="text-[10px] font-black uppercase tracking-[0.3em] text-amber-200 animate-in fade-in duration-500">
                Here Comes
              </span>
              <div className="mt-1 flex items-center text-6xl font-black tracking-tight tabular-nums sm:text-7xl">
                <span className="ny-year-text ny-digit-pulse">2</span>
                <span className="ny-year-text ny-digit-pulse" style={{ animationDelay: "60ms" }}>0</span>
                <span className="ny-year-text ny-digit-pulse" style={{ animationDelay: "120ms" }}>2</span>
                <span className="relative inline-flex h-[1.12em] w-[0.65em] items-center justify-center overflow-hidden">
                  <span className="ny-digit-exit ny-year-2026 absolute inset-0 flex items-center justify-center">
                    6
                  </span>
                  <span className="ny-digit-enter ny-year-text absolute inset-0 flex items-center justify-center">
                    7
                  </span>
                </span>
              </div>
            </div>
          )}

          {stage === "celebrate-2027" && (
            <div className="text-center animate-in fade-in zoom-in-95 duration-500">
              <p className="flex items-center justify-center gap-1.5 text-[11px] font-black uppercase tracking-[0.24em] text-amber-300">
                <PartyPopper className="h-3.5 w-3.5" />
                Happy New Year
                <PartyPopper className="h-3.5 w-3.5 -scale-x-100" />
              </p>
              <div className="ny-year-text mt-1 text-6xl font-black leading-none tracking-tight tabular-nums sm:text-7xl">
                2027
              </div>
              <p className="mt-1.5 text-xs text-indigo-100/85">
                {firstName
                  ? `Here’s to brilliant stories & new adventures, ${firstName}!`
                  : "A brand new chapter of reading, joy & discovery."}
              </p>
            </div>
          )}
        </div>

        {/* Title & Body Area */}
        <div className="mt-4 text-center">
          <h2 id="ny-2027-title" className="text-balance text-lg font-black tracking-tight text-white sm:text-xl">
            {isClaimed
              ? "Your 2027 Gift is Unlocked!"
              : opened
                ? "A Special New Year Gift for You"
                : "New Year 2027 Gift Countdown"}
          </h2>
          <p className="mx-auto mt-1 max-w-[22rem] text-balance text-xs leading-relaxed text-indigo-100/75 sm:text-[13px]">
            {isClaimed
              ? "Cheers to another brilliant year of reading together!"
              : opened
                ? "Tap the gift box to unwrap 500 XP and a surprise cosmetic!"
                : "Unlocks at 12:00 AM IST tonight — tap outside for fireworks!"}
          </p>
        </div>

        {/* Countdown Clock OR Gift Reveal Section */}
        {!opened && !isClaimed ? (
          <div className="mt-4 space-y-4">
            {/* Flip-clock tiles */}
            <div className="grid grid-cols-3 gap-2.5 sm:gap-3" aria-live="polite">
              {[
                { label: "Hours", value: remaining.hours },
                { label: "Minutes", value: remaining.minutes },
                { label: "Seconds", value: remaining.seconds },
              ].map((unit) => (
                <div
                  key={unit.label}
                  className="relative overflow-hidden rounded-2xl border border-amber-300/25 bg-white/[0.06] py-3 text-center shadow-inner"
                >
                  <div className="pointer-events-none absolute inset-x-0 top-1/2 h-px bg-black/40" />
                  <span className="block text-3xl font-black tabular-nums tracking-tight text-amber-200 sm:text-4xl">
                    {unit.value}
                  </span>
                  <span className="mt-0.5 block text-[10px] font-bold uppercase tracking-[0.18em] text-indigo-200/75">
                    {unit.label}
                  </span>
                </div>
              ))}
            </div>

            {stage === "idle-2026" ? (
              <div className="flex flex-col gap-2 sm:flex-row">
                <Button
                  type="button"
                  onClick={() => playTransitionSequence(true)}
                  className="h-11 flex-1 rounded-xl bg-gradient-to-r from-amber-400 via-yellow-300 to-rose-400 font-black text-slate-950 shadow-lg shadow-amber-500/25 transition hover:brightness-105 active:scale-[0.98]"
                >
                  <Play className="mr-2 h-4 w-4 fill-current" />
                  Preview 2026 → 2027
                </Button>
                <Button
                  type="button"
                  variant="outline"
                  onClick={() => {
                    fireworksRef.current?.launchFinale();
                    sound.playRevealFanfare();
                  }}
                  className="h-11 rounded-xl border-white/20 bg-white/5 font-bold text-white hover:bg-white/15 hover:text-white"
                >
                  <Sparkles className="mr-1.5 h-4 w-4 text-amber-300" />
                  Fireworks
                </Button>
              </div>
            ) : (
              <div className="flex flex-wrap items-center justify-center gap-2">
                {isPreview && (
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      clearSequenceTimers();
                      setIsPreview(false);
                      setStage("idle-2026");
                    }}
                    className="rounded-xl border-white/20 bg-white/5 text-xs font-bold text-white hover:bg-white/15 hover:text-white"
                  >
                    Back to countdown
                  </Button>
                )}
                <Button
                  type="button"
                  size="sm"
                  onClick={() => playTransitionSequence(true)}
                  className="rounded-xl bg-gradient-to-r from-amber-400 to-yellow-300 text-xs font-black text-slate-950 hover:brightness-105"
                >
                  <RotateCcw className="mr-1.5 h-3.5 w-3.5" />
                  Replay 2026 → 2027
                </Button>
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    fireworksRef.current?.launchFinale();
                    sound.playRevealFanfare();
                  }}
                  className="rounded-xl border-white/20 bg-white/5 text-xs font-bold text-white hover:bg-white/15 hover:text-white"
                >
                  <Sparkles className="mr-1.5 h-3.5 w-3.5 text-amber-300" />
                  More fireworks
                </Button>
              </div>
            )}

            <p className="text-center text-[11px] font-medium text-indigo-200/65">
              Gift unlocks automatically at 12:00 AM IST on 1 January 2027
            </p>
          </div>
        ) : isClaimed || boxState === "revealed" ? (
          <div className="ny-reward-pop mt-4 space-y-3.5">
            <div className="rounded-2xl border border-amber-300/35 bg-gradient-to-br from-amber-400/15 via-white/[0.06] to-rose-400/15 p-4 text-center shadow-inner">
              <div className="mx-auto mb-2 grid h-11 w-11 place-items-center rounded-full bg-gradient-to-br from-amber-300 to-yellow-500 text-slate-950 shadow-lg shadow-amber-500/35">
                <Sparkles className="h-5 w-5" />
              </div>
              <p className="text-3xl font-black tracking-tight text-amber-300 tabular-nums">
                +{displayedXp || status?.xp_awarded || 500} XP
              </p>
              <div className="mt-2 inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/10 px-3 py-1">
                <span className="text-[10px] font-bold uppercase tracking-[0.14em] text-amber-200/90">
                  Cosmetic
                </span>
                <span className="text-xs font-extrabold text-white">
                  {status?.cosmetic_name ?? "Surprise Cosmetic"}
                </span>
              </div>
              <p className="mt-1.5 text-[11px] text-indigo-100/70">
                Added to your account & collection
              </p>
            </div>

            <div className="flex flex-col gap-2 sm:flex-row">
              {onOpenXpShop && (
                <Button
                  type="button"
                  onClick={() => {
                    handleClose();
                    onOpenXpShop();
                  }}
                  className="h-11 flex-1 rounded-xl bg-gradient-to-r from-amber-400 via-yellow-300 to-amber-500 font-black text-slate-950 shadow-lg shadow-amber-500/20 hover:brightness-105 active:scale-[0.98]"
                >
                  <ShoppingBag className="mr-2 h-4 w-4" />
                  View in XP Shop
                </Button>
              )}
              <Button
                type="button"
                variant="outline"
                onClick={() => playTransitionSequence(false)}
                className="h-11 flex-1 rounded-xl border-white/20 bg-white/5 font-bold text-white hover:bg-white/15 hover:text-white active:scale-[0.98]"
              >
                <RotateCcw className="mr-1.5 h-4 w-4 text-amber-300" />
                Replay 2026 → 2027
              </Button>
            </div>
          </div>
        ) : (
          <div className="mt-3 space-y-3">
            <button
              type="button"
              onClick={handleClaim}
              disabled={!isClaimable || claiming}
              className="group mx-auto block rounded-2xl p-1 transition focus:outline-none focus-visible:ring-2 focus-visible:ring-amber-300 disabled:cursor-not-allowed"
              aria-label="Unwrap your New Year 2027 gift"
            >
              <GiftBoxArt boxState={boxState} />
            </button>

            <Button
              type="button"
              onClick={handleClaim}
              disabled={!isClaimable || claiming}
              className="h-12 w-full rounded-xl bg-gradient-to-r from-amber-400 via-yellow-300 to-rose-400 text-sm font-black text-slate-950 shadow-xl shadow-amber-500/30 transition hover:brightness-105 active:scale-[0.98]"
            >
              <Gift className="mr-2 h-4 w-4" />
              {boxState === "opening"
                ? "Unwrapping magic…"
                : claiming
                  ? "Opening your gift…"
                  : isClaimable
                    ? "Unwrap My 2027 Gift (500 XP + Surprise)"
                    : "Gift window closed"}
            </Button>

            <div className="flex items-center justify-center gap-2">
              <button
                type="button"
                onClick={() => playTransitionSequence(false)}
                className="inline-flex items-center gap-1 rounded-full border border-white/15 bg-white/5 px-3 py-1 text-[11px] font-semibold text-indigo-100/85 transition hover:bg-white/15 hover:text-white"
              >
                <RotateCcw className="h-3 w-3 text-amber-300" />
                Replay animation
              </button>
              <button
                type="button"
                onClick={() => {
                  fireworksRef.current?.launchFinale();
                  sound.playRevealFanfare();
                }}
                className="inline-flex items-center gap-1 rounded-full border border-white/15 bg-white/5 px-3 py-1 text-[11px] font-semibold text-indigo-100/85 transition hover:bg-white/15 hover:text-white"
              >
                <Sparkles className="h-3 w-3 text-amber-300" />
                Burst fireworks
              </button>
            </div>
          </div>
        )}

        {/* Footer tip */}
        <p className="mt-3.5 text-balance text-center text-[10px] font-medium tracking-wide text-indigo-200/55">
          Tap anywhere outside this card to launch fireworks ✨
        </p>
      </div>
    </div>
  );

  return typeof document !== "undefined" ? createPortal(modal, document.body) : modal;
}
