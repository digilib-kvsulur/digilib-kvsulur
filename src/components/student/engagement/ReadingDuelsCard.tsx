import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { Check, ShieldCheck, Swords, X } from "lucide-react";

interface ReadingDuel {
  id: string;
  status: "pending" | "active" | "completed" | "declined";
  is_challenger: boolean;
  opponent_name: string;
  opponent_class: string | null;
  my_score: number;
  opponent_score: number;
  ends_at: string | null;
  you_won: boolean;
  winner_id: string | null;
}

export default function ReadingDuelsCard({ userId }: { userId?: string }) {
  const { toast } = useToast();
  const [duels, setDuels] = useState<ReadingDuel[]>([]);
  const [admInput, setAdmInput] = useState("");
  const [busy, setBusy] = useState(false);
  const [loaded, setLoaded] = useState(false);

  const load = useCallback(async () => {
    if (!userId) return;
    try {
      const { data, error } = await (supabase as any).rpc("list_reading_duels");
      if (!error && Array.isArray(data)) setDuels(data as ReadingDuel[]);
    } catch {
      // Ignore if migration not present
    } finally {
      setLoaded(true);
    }
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  const challenge = async (e: React.FormEvent) => {
    e.preventDefault();
    const adm = admInput.trim();
    if (!adm || busy) return;
    setBusy(true);
    try {
      const { data, error } = await (supabase as any).rpc("create_reading_duel", {
        p_opponent_admission: adm,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: "Cannot start duel",
          description: data?.error || "Try again.",
          variant: "destructive",
        });
        return;
      }
      setAdmInput("");
      toast({ title: "Challenge Sent!", description: "Waiting for your classmate to accept." });
      await load();
    } catch (err: any) {
      toast({
        title: "Duel error",
        description: err?.message || "Could not create duel.",
        variant: "destructive",
      });
    } finally {
      setBusy(false);
    }
  };

  const respond = async (duelId: string, accept: boolean) => {
    if (busy) return;
    setBusy(true);
    try {
      const { data, error } = await (supabase as any).rpc("respond_reading_duel", {
        p_duel_id: duelId,
        p_accept: accept,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({ title: "Error", description: data?.error, variant: "destructive" });
        return;
      }
      toast({
        title: accept ? "Duel Started!" : "Duel Declined",
        description: accept ? "7-day reading race is live. Every quiz, chapter & borrow counts!" : undefined,
      });
      await load();
    } catch (err: any) {
      toast({ title: "Error", description: err?.message, variant: "destructive" });
    } finally {
      setBusy(false);
    }
  };

  if (!loaded) return null;

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <CardTitle className="flex flex-wrap items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
          <span className="grid h-7 w-7 place-items-center rounded-xl bg-sky-500/15 text-sky-600 dark:text-sky-400">
            <Swords className="h-4 w-4" />
          </span>
          <span>7-Day Reading Duels</span>
          <Badge variant="outline" className="text-[10px] font-bold">
            Winner +30 XP
          </Badge>
        </CardTitle>
        <p className="mt-1 text-[11px] text-muted-foreground flex items-center gap-1">
          <ShieldCheck className="h-3 w-3 text-emerald-500" /> Auto-scored from verified quizzes (+1), chapters (+1) & borrows (+2). Max 2 active.
        </p>
      </CardHeader>

      <CardContent className="space-y-3 p-4 pt-0 sm:p-5 sm:pt-0">
        <form onSubmit={challenge} className="flex gap-2">
          <Input
            placeholder="Classmate's Admission No."
            value={admInput}
            onChange={(e) => setAdmInput(e.target.value)}
            className="h-9 text-xs rounded-xl"
            disabled={busy}
          />
          <Button
            type="submit"
            size="sm"
            disabled={busy || !admInput.trim()}
            className="h-9 rounded-xl text-xs font-bold px-3.5 shrink-0"
          >
            Challenge
          </Button>
        </form>

        {duels.length > 0 && (
          <div className="space-y-2">
            {duels.map((d) => {
              const total = Math.max(1, d.my_score + d.opponent_score);
              const myPct = Math.round((d.my_score / total) * 100);
              return (
                <div
                  key={d.id}
                  className="rounded-2xl border border-border/60 bg-muted/20 p-3 space-y-2"
                >
                  <div className="flex items-center justify-between gap-2">
                    <div className="min-w-0">
                      <p className="text-xs font-bold text-foreground truncate">
                        vs {d.opponent_name}
                        {d.opponent_class ? ` (${d.opponent_class})` : ""}
                      </p>
                      <p className="text-[10px] text-muted-foreground">
                        {d.status === "pending"
                          ? d.is_challenger
                            ? "Waiting for response"
                            : "Invited you to a 7-day duel!"
                          : d.status === "completed"
                          ? d.winner_id
                            ? d.you_won
                              ? "You won! +30 XP awarded"
                              : "Match ended — try a rematch!"
                            : "Match ended in a tie!"
                          : `Active · You ${d.my_score} – ${d.opponent_score} ${d.opponent_name}`}
                      </p>
                    </div>
                    {d.status === "pending" && !d.is_challenger ? (
                      <div className="flex gap-1.5 shrink-0">
                        <Button
                          size="sm"
                          disabled={busy}
                          onClick={() => void respond(d.id, true)}
                          className="h-7 px-2.5 text-[11px] font-bold"
                        >
                          <Check className="h-3 w-3 mr-0.5" /> Accept
                        </Button>
                        <Button
                          size="sm"
                          variant="ghost"
                          disabled={busy}
                          onClick={() => void respond(d.id, false)}
                          className="h-7 px-2 text-[11px]"
                        >
                          <X className="h-3.5 w-3.5" />
                        </Button>
                      </div>
                    ) : (
                      <Badge variant="secondary" className="text-[10px] capitalize shrink-0">
                        {d.status}
                      </Badge>
                    )}
                  </div>

                  {d.status === "active" && (
                    <Progress value={myPct} className="h-2 bg-muted" />
                  )}
                </div>
              );
            })}
          </div>
        )}
      </CardContent>
    </Card>
  );
}
