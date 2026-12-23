import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { CheckCircle2, Gift, Map, ShieldCheck } from "lucide-react";

interface PassportStamp {
  key: string;
  label: string;
  desc: string;
  current: number;
  target: number;
  earned: boolean;
}

interface PassportStatus {
  season_key: string;
  season_label: string;
  stamps: PassportStamp[];
  earned_count: number;
  total_stamps: number;
  bonus_xp: number;
  bonus_ready: boolean;
  bonus_claimed: boolean;
}

export default function ReadingPassportCard({
  userId,
  onPointsClaimed,
}: {
  userId?: string;
  onPointsClaimed?: () => void;
}) {
  const { toast } = useToast();
  const [data, setData] = useState<PassportStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [claiming, setClaiming] = useState(false);

  const load = useCallback(async () => {
    if (!userId) return;
    try {
      const { data: res, error } = await (supabase as any).rpc("reading_passport_status");
      if (!error && res) setData(res as PassportStatus);
    } catch {
      // Ignore if migration not present
    } finally {
      setLoading(false);
    }
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  const claim = async () => {
    if (claiming || !data?.bonus_ready) return;
    setClaiming(true);
    try {
      const { data: res, error } = await (supabase as any).rpc("claim_passport_bonus");
      if (error) throw error;
      if (!res?.ok) {
        toast({
          title: "Cannot claim yet",
          description: res?.error || "Earn 4 stamps this month first.",
          variant: "destructive",
        });
        return;
      }
      toast({
        title: "Passport Complete!",
        description: `+${res.xp_awarded} XP bonus awarded for ${data.season_label}.`,
      });
      await load();
      onPointsClaimed?.();
    } catch (err: any) {
      toast({
        title: "Claim failed",
        description: err?.message || "Please try again.",
        variant: "destructive",
      });
    } finally {
      setClaiming(false);
    }
  };

  if (loading || !data) return null;

  const pct = Math.round((data.earned_count / Math.max(1, data.total_stamps)) * 100);

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <div className="flex items-start justify-between gap-2">
          <div>
            <CardTitle className="flex flex-wrap items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
              <span className="grid h-7 w-7 place-items-center rounded-xl bg-teal-500/15 text-teal-600 dark:text-teal-400">
                <Map className="h-4 w-4" />
              </span>
              <span>Reading Passport</span>
              <Badge variant="outline" className="text-[10px] font-bold">
                {data.season_label}
              </Badge>
            </CardTitle>
            <p className="mt-1 text-[11px] text-muted-foreground flex items-center gap-1">
              <ShieldCheck className="h-3 w-3 text-emerald-500" /> Stamps auto-verified · Collect 4/5 for +{data.bonus_xp} XP
            </p>
          </div>
          <span className="text-xs font-black tabular-nums text-foreground">
            {data.earned_count}/{data.total_stamps}
          </span>
        </div>
        <Progress value={pct} className="mt-2.5 h-2 bg-muted" />
      </CardHeader>

      <CardContent className="space-y-3 p-4 pt-0 sm:p-5 sm:pt-0">
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2">
          {data.stamps.map((stamp) => (
            <div
              key={stamp.key}
              className={`rounded-2xl border p-2.5 text-center transition-colors ${
                stamp.earned
                  ? "border-emerald-500/40 bg-emerald-500/10"
                  : "border-dashed border-border bg-muted/20"
              }`}
            >
              <div className="mx-auto mb-1 flex h-7 w-7 items-center justify-center rounded-full bg-background border border-border/60">
                {stamp.earned ? (
                  <CheckCircle2 className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
                ) : (
                  <span className="text-[10px] font-bold tabular-nums text-muted-foreground">
                    {Math.min(stamp.current, stamp.target)}/{stamp.target}
                  </span>
                )}
              </div>
              <p className="text-[11px] font-black text-foreground truncate">{stamp.label}</p>
              <p className="text-[10px] text-muted-foreground leading-tight mt-0.5">{stamp.desc}</p>
            </div>
          ))}
        </div>

        <div className="flex items-center justify-between gap-3 rounded-2xl border border-border/60 bg-muted/25 px-3.5 py-2.5">
          <div className="flex items-center gap-2 min-w-0 text-xs">
            <Gift className="h-4 w-4 text-teal-600 dark:text-teal-400 shrink-0" />
            <span className="truncate font-semibold text-foreground">
              {data.bonus_claimed
                ? `${data.season_label} bonus claimed!`
                : data.bonus_ready
                ? `Ready to claim +${data.bonus_xp} XP!`
                : `Earn ${Math.max(0, 4 - data.earned_count)} more stamp(s) for +${data.bonus_xp} XP`}
            </span>
          </div>
          <Button
            type="button"
            size="sm"
            disabled={!data.bonus_ready || data.bonus_claimed || claiming}
            onClick={() => void claim()}
            className="h-8 rounded-xl text-xs font-bold px-3 shrink-0"
          >
            {data.bonus_claimed ? "Claimed" : claiming ? "…" : `Claim +${data.bonus_xp}`}
          </Button>
        </div>
      </CardContent>
    </Card>
  );
}
