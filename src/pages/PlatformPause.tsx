import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import {
  CalendarClock,
  CheckCircle2,
  Clock3,
  Lock,
  Mail,
  PlayCircle,
  Rocket,
  ShieldCheck,
  Users,
} from "lucide-react";
import { PAUSE_CONFIG, getPauseRemainingMs } from "@/config/pauseConfig";

const ROLLOUT = [
  {
    icon: ShieldCheck,
    label: "Administrators",
    detail: "Full access is live",
    state: "live" as const,
  },
  {
    icon: Users,
    label: "Early access group",
    detail: "Select students and teachers are already inside",
    state: "live" as const,
  },
  {
    icon: CalendarClock,
    label: "Everyone else",
    detail: `Access opens before ${PAUSE_CONFIG.displayDate}`,
    state: "soon" as const,
  },
];

function pad(value: number) {
  return value.toString().padStart(2, "0");
}

function useCountdown() {
  const [remainingMs, setRemainingMs] = useState<number | null>(() => {
    const ms = getPauseRemainingMs();
    return Number.isFinite(ms) ? ms : null;
  });

  useEffect(() => {
    const tick = () => {
      const ms = getPauseRemainingMs();
      setRemainingMs(Number.isFinite(ms) ? ms : null);
    };
    const timer = window.setInterval(tick, 1000);
    return () => window.clearInterval(timer);
  }, []);

  if (remainingMs === null) return null;

  const totalSeconds = Math.max(0, Math.floor(remainingMs / 1000));
  return {
    days: Math.floor(totalSeconds / 86400),
    hours: Math.floor((totalSeconds % 86400) / 3600),
    minutes: Math.floor((totalSeconds % 3600) / 60),
    seconds: totalSeconds % 60,
  };
}

export default function PlatformPause() {
  const countdown = useCountdown();
  const [videoFailed, setVideoFailed] = useState(false);

  return (
    <main className="min-h-[100dvh] bg-background px-5 py-12 sm:py-16">
      <div className="mx-auto flex w-full max-w-3xl flex-col items-center gap-8 text-center sm:gap-10">
        <header className="space-y-4">
          <span className="inline-flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/10 px-3 py-1 text-xs font-semibold text-emerald-700 dark:text-emerald-400">
            <Rocket className="h-3.5 w-3.5" aria-hidden="true" />
            {PAUSE_CONFIG.badge}
          </span>
          <h1 className="text-balance text-3xl font-black tracking-tight text-foreground sm:text-5xl">
            {PAUSE_CONFIG.title}
          </h1>
          <p className="mx-auto max-w-2xl text-balance text-sm leading-relaxed text-muted-foreground sm:text-base">
            {PAUSE_CONFIG.subtitle}
          </p>
        </header>

        <section
          aria-label="Rollout status"
          className="w-full rounded-2xl border border-border/80 bg-card p-4 text-left shadow-sm sm:p-5"
        >
          <ul className="space-y-3">
            {ROLLOUT.map(({ icon: Icon, label, detail, state }) => {
              const isLive = state === "live";
              return (
                <li key={label} className="flex items-start gap-3">
                  <span
                    className={
                      isLive
                        ? "mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-emerald-500/10 text-emerald-600 dark:text-emerald-400"
                        : "mt-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-amber-500/10 text-amber-600 dark:text-amber-400"
                    }
                  >
                    <Icon className="h-4 w-4" aria-hidden="true" />
                  </span>
                  <div className="min-w-0 flex-1">
                    <p className="text-sm font-semibold text-foreground">{label}</p>
                    <p className="text-xs leading-snug text-muted-foreground sm:text-[13px]">{detail}</p>
                  </div>
                  <span
                    className={
                      isLive
                        ? "inline-flex shrink-0 items-center gap-1 rounded-full bg-emerald-500/10 px-2 py-0.5 text-[11px] font-bold uppercase tracking-wide text-emerald-700 dark:text-emerald-400"
                        : "inline-flex shrink-0 items-center gap-1 rounded-full bg-amber-500/10 px-2 py-0.5 text-[11px] font-bold uppercase tracking-wide text-amber-700 dark:text-amber-400"
                    }
                  >
                    {isLive ? (
                      <CheckCircle2 className="h-3 w-3" aria-hidden="true" />
                    ) : (
                      <Clock3 className="h-3 w-3" aria-hidden="true" />
                    )}
                    {isLive ? "Live" : "Soon"}
                  </span>
                </li>
              );
            })}
          </ul>

          {countdown && (
            <div className="mt-4 rounded-xl border border-border/70 bg-muted/40 p-3 sm:p-4">
              <p className="text-center text-[11px] font-semibold uppercase tracking-wide text-muted-foreground">
                Everyone gets access in
              </p>
              <div className="mt-2 grid grid-cols-4 gap-2 text-center">
                {[
                  { value: countdown.days, label: "Days" },
                  { value: countdown.hours, label: "Hours" },
                  { value: countdown.minutes, label: "Mins" },
                  { value: countdown.seconds, label: "Secs" },
                ].map(({ value, label }) => (
                  <div key={label} className="rounded-lg bg-background py-2 shadow-sm">
                    <p className="text-lg font-black tabular-nums text-foreground sm:text-xl">
                      {pad(value)}
                    </p>
                    <p className="text-[10px] font-medium uppercase tracking-wide text-muted-foreground">
                      {label}
                    </p>
                  </div>
                ))}
              </div>
              <p className="mt-2 text-center text-[11px] text-muted-foreground">
                Full rollout by {PAUSE_CONFIG.displayDate}, {PAUSE_CONFIG.displayTime}
              </p>
            </div>
          )}
        </section>

        <section aria-label="Launch video" className="w-full">
          <div className="mb-3 flex items-center justify-center gap-2 text-sm font-semibold text-foreground">
            <PlayCircle className="h-4 w-4 text-primary" aria-hidden="true" />
            Watch the DLMS 2.0 launch video
          </div>
          <div className="overflow-hidden rounded-2xl border border-border/80 bg-black shadow-lg">
            {videoFailed ? (
              <div className="flex aspect-video w-full flex-col items-center justify-center gap-2 px-6 text-center">
                <PlayCircle className="h-8 w-8 text-white/60" aria-hidden="true" />
                <p className="text-sm font-semibold text-white">Launch video is being uploaded</p>
                <p className="max-w-sm text-xs text-white/70">
                  Check back shortly — or see everything that is new by signing in once your access
                  opens.
                </p>
              </div>
            ) : (
              <video
                className="aspect-video w-full bg-black"
                controls
                playsInline
                preload="metadata"
                poster={PAUSE_CONFIG.videoPoster}
                onError={() => setVideoFailed(true)}
              >
                <source src={PAUSE_CONFIG.videoSrc} type="video/mp4" />
                Your browser does not support the video tag.
              </video>
            )}
          </div>
        </section>

        <section className="w-full space-y-2 text-sm leading-relaxed text-muted-foreground">
          {PAUSE_CONFIG.paragraphs.map((paragraph) => (
            <p key={paragraph} className="text-balance">
              {paragraph}
            </p>
          ))}
        </section>

        <div className="flex w-full flex-col items-center gap-3 sm:flex-row sm:justify-center">
          <Link
            to="/login"
            className="inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-xl bg-primary px-5 py-3 text-sm font-semibold text-primary-foreground shadow-md transition-colors hover:bg-primary/90 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 sm:w-auto"
          >
            <Rocket className="h-4 w-4" aria-hidden="true" />
            Early access sign in
          </Link>
          <Link
            to="/admin-dashboard"
            className="inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-xl border border-border bg-card px-5 py-3 text-sm font-semibold text-foreground shadow-sm transition-colors hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 sm:w-auto"
          >
            <Lock className="h-4 w-4" aria-hidden="true" />
            Administrator access
          </Link>
        </div>

        <footer className="space-y-1 text-xs text-muted-foreground">
          <p>{PAUSE_CONFIG.author}</p>
          <p className="inline-flex items-center gap-1.5">
            <Mail className="h-3.5 w-3.5" aria-hidden="true" />
            <a href={`mailto:${PAUSE_CONFIG.supportEmail}`} className="font-semibold underline">
              {PAUSE_CONFIG.supportEmail}
            </a>
          </p>
        </footer>
      </div>
    </main>
  );
}
