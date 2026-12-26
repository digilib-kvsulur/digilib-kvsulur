import { useEffect, useState } from "react";
import { Zap } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";

export default function XpBoostTimer() {
  const [expiresAt, setExpiresAt] = useState<number | null>(null);
  const [now, setNow] = useState(Date.now());

  useEffect(() => {
    let alive = true;
    const refresh = async () => {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) { if (alive) setExpiresAt(null); return; }
      const { data, error } = await (supabase as any).rpc("active_xp_boost_until");
      if (alive && !error) setExpiresAt(data ? new Date(data).getTime() : null);
    };
    void refresh();
    const refreshId = window.setInterval(() => void refresh(), 15000);
    const tickId = window.setInterval(() => setNow(Date.now()), 1000);
    const onBoostChanged = () => void refresh();
    window.addEventListener("xp-boost-changed", onBoostChanged);
    const { data: { subscription } } = supabase.auth.onAuthStateChange(() => {
      window.setTimeout(() => void refresh(), 0);
    });
    return () => {
      alive = false;
      window.clearInterval(refreshId);
      window.clearInterval(tickId);
      window.removeEventListener("xp-boost-changed", onBoostChanged);
      subscription.unsubscribe();
    };
  }, []);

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
    <div role="status" aria-live="off" className="fixed bottom-3 left-1/2 z-[100] -translate-x-1/2 flex items-center gap-2 rounded-full border border-violet-300/70 bg-violet-950 px-3.5 py-2 text-xs font-bold text-white shadow-lg sm:bottom-4">
      <Zap className="h-4 w-4 fill-amber-300 text-amber-300" />
      <span>2× XP</span>
      <span className="font-mono tabular-nums text-violet-100">{clock}</span>
    </div>
  );
}
