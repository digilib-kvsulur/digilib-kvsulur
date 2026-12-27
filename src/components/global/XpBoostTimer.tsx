import { useEffect, useRef, useState } from "react";
import { Zap } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";

export default function XpBoostTimer() {
  const [expiresAt, setExpiresAt] = useState<number | null>(null);
  const [now, setNow] = useState(Date.now());
  const [creditFlash, setCreditFlash] = useState<{ id: number; amount: number } | null>(null);
  const expiresAtRef = useRef<number>(0);

  useEffect(() => {
    let alive = true;
    let knownPoints: number | null = null;
    let activeUserId: string | null = null;
    let flashId = 0;
    let hideFlash: number | undefined;
    const refresh = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) { if (alive) setExpiresAt(null); return; }
      activeUserId = user.id;
      const [{ data, error }, profileResult] = await Promise.all([
        (supabase as any).rpc("active_xp_boost_until"),
        supabase.from("profiles").select("points").eq("id", user.id).maybeSingle(),
      ]);
      if (profileResult.data && knownPoints === null) knownPoints = Number(profileResult.data.points || 0);
      if (alive && !error) setExpiresAt(data ? new Date(data).getTime() : null);
    };
    void refresh();
    const refreshId = window.setInterval(() => void refresh(), 15000);
    const tickId = window.setInterval(() => setNow(Date.now()), 1000);
    const onBoostChanged = () => void refresh();
    window.addEventListener("xp-boost-changed", onBoostChanged);
    const profileChannel = supabase
      .channel(`xp-credit-flash:${crypto.randomUUID()}`)
      .on("postgres_changes", { event: "UPDATE", schema: "public", table: "profiles" }, (payload) => {
        if (!activeUserId || (payload.new as { id?: string }).id !== activeUserId) return;
        const nextPoints = Number((payload.new as { points?: number }).points || 0);
        if (knownPoints !== null && nextPoints > knownPoints && expiresAtRef.current > Date.now()) {
          const amount = nextPoints - knownPoints;
          flashId += 1;
          setCreditFlash({ id: flashId, amount });
          if (hideFlash !== undefined) window.clearTimeout(hideFlash);
          hideFlash = window.setTimeout(() => setCreditFlash(null), 1900);
        }
        knownPoints = nextPoints;
      })
      .subscribe();
    const { data: { subscription } } = supabase.auth.onAuthStateChange(() => {
      window.setTimeout(() => void refresh(), 0);
    });
    return () => {
      alive = false;
      window.clearInterval(refreshId);
      window.clearInterval(tickId);
      window.removeEventListener("xp-boost-changed", onBoostChanged);
      void supabase.removeChannel(profileChannel);
      if (hideFlash !== undefined) window.clearTimeout(hideFlash);
      subscription.unsubscribe();
    };
  }, []);

  useEffect(() => { expiresAtRef.current = expiresAt || 0; }, [expiresAt]);

  const remaining = expiresAt ? Math.max(0, expiresAt - now) : 0;
  useEffect(() => { if (expiresAt && remaining === 0) setExpiresAt(null); }, [expiresAt, remaining]);
  if (!remaining) return null;

  const totalSeconds = Math.ceil(remaining / 1000);
  const days = Math.floor(totalSeconds / 86400);
  const hours = Math.floor((totalSeconds % 86400) / 3600);
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  const seconds = totalSeconds % 60;
  const clock = days > 0
    ? `${days}d ${String(hours).padStart(2, "0")}h ${String(minutes).padStart(2, "0")}m`
    : hours > 0
      ? `${String(hours).padStart(2, "0")}h ${String(minutes).padStart(2, "0")}m ${String(seconds).padStart(2, "0")}s`
      : `${String(minutes).padStart(2, "0")}m ${String(seconds).padStart(2, "0")}s`;

  return (
    <>
    {creditFlash && <div key={creditFlash.id} aria-live="polite" className="fixed bottom-[calc(var(--bottom-nav-h)+var(--safe-bottom)+82px)] left-1/2 z-[var(--z-fab)] -translate-x-1/2 rounded-full border border-amber-200/40 bg-gradient-to-r from-violet-700 via-fuchsia-600 to-amber-500 px-4 py-2 text-sm font-black text-white shadow-xl animate-in fade-in slide-in-from-bottom-3 duration-200 sm:bottom-32 sm:left-auto sm:right-5 sm:translate-x-0">
      <span className="inline-flex items-center gap-2"><Zap className="h-4 w-4 fill-amber-200 text-amber-200" />2× XP added <span className="tabular-nums">+{creditFlash.amount.toLocaleString()} XP</span></span>
    </div>}
    <div
      role="status"
      aria-live="off"
      className="fixed bottom-[calc(var(--bottom-nav-h)+var(--safe-bottom)+12px)] left-1/2 z-[var(--z-fab)] flex w-max max-w-[calc(100vw-24px)] -translate-x-1/2 flex-nowrap items-center gap-2 rounded-2xl border border-violet-200/20 bg-gradient-to-r from-violet-950 via-indigo-950 to-violet-900 px-3 py-2.5 text-white shadow-[0_12px_32px_-10px_rgba(76,29,149,0.65)] ring-1 ring-white/10 backdrop-blur-xl sm:bottom-20 sm:left-auto sm:right-5 sm:translate-x-0 lg:bottom-20 lg:right-5"
    >
      <span className="grid h-8 w-8 shrink-0 place-items-center rounded-xl bg-amber-300/15 ring-1 ring-amber-200/20">
        <Zap className="h-4 w-4 fill-amber-300 text-amber-300" />
      </span>
      <span className="shrink-0 whitespace-nowrap text-xs font-extrabold tracking-wide">2× XP</span>
      <span className="h-5 w-px shrink-0 bg-white/20" aria-hidden="true" />
      <span className="shrink-0 whitespace-nowrap font-mono text-xs font-semibold tabular-nums text-violet-100">{clock}</span>
    </div>
    </>
  );
}
