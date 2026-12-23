import { useEffect, useState } from "react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";

const REACTIONS: Array<{ key: "heart" | "fire" | "book"; emoji: string; label: string }> = [
  { key: "heart", emoji: "❤️", label: "Love it" },
  { key: "fire", emoji: "🔥", label: "Must read" },
  { key: "book", emoji: "📚", label: "Helpful" },
];

export function ReviewReactionsBar({
  reviewId,
  authorId,
  currentUserId,
}: {
  reviewId: string;
  authorId: string;
  currentUserId: string | null;
}) {
  const { toast } = useToast();
  const [counts, setCounts] = useState<Record<string, number>>({});
  const [mine, setMine] = useState<Set<string>>(new Set());
  const [busy, setBusy] = useState(false);

  const load = async () => {
    try {
      const { data, error } = await (supabase as any)
        .from("book_review_reactions")
        .select("emoji, user_id")
        .eq("review_id", reviewId);
      if (error || !Array.isArray(data)) return;
      const nextCounts: Record<string, number> = {};
      const nextMine = new Set<string>();
      for (const row of data) {
        nextCounts[row.emoji] = (nextCounts[row.emoji] || 0) + 1;
        if (currentUserId && row.user_id === currentUserId) {
          nextMine.add(row.emoji);
        }
      }
      setCounts(nextCounts);
      setMine(nextMine);
    } catch {
      // Ignore if migration not yet applied
    }
  };

  useEffect(() => {
    void load();
  }, [reviewId, currentUserId]);

  const toggle = async (key: "heart" | "fire" | "book") => {
    if (!currentUserId || busy) return;
    if (currentUserId === authorId) {
      toast({ title: "Own review", description: "You cannot react to your own review." });
      return;
    }
    setBusy(true);
    try {
      const { data, error } = await (supabase as any).rpc("toggle_book_review_reaction", {
        p_review_id: reviewId,
        p_emoji: key,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({ title: "Action blocked", description: data?.error || "Could not react.", variant: "destructive" });
        return;
      }
      await load();
    } catch (err: any) {
      toast({ title: "Reaction failed", description: err?.message || "Try again.", variant: "destructive" });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="flex flex-wrap items-center gap-1.5 pt-1.5">
      {REACTIONS.map((r) => {
        const active = mine.has(r.key);
        const count = counts[r.key] || 0;
        return (
          <button
            key={r.key}
            type="button"
            title={r.label}
            disabled={!currentUserId || busy || currentUserId === authorId}
            onClick={() => void toggle(r.key)}
            className={`inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[11px] font-semibold transition-colors disabled:opacity-50 ${
              active
                ? "border-primary/40 bg-primary/10 text-primary"
                : "border-slate-200 bg-slate-50 text-slate-600 hover:bg-slate-100"
            }`}
          >
            <span>{r.emoji}</span>
            {count > 0 && <span className="tabular-nums">{count}</span>}
          </button>
        );
      })}
    </div>
  );
}
