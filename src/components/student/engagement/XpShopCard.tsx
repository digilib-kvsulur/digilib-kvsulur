import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { Award, CheckCircle2, Shield, ShoppingBag, Sparkles, Snowflake } from "lucide-react";

interface ShopItem {
  key: string;
  category: "perk" | "frame" | "title";
  name: string;
  description: string;
  cost_xp: number;
  owned: boolean;
  equipped: boolean;
}

interface ShopState {
  points: number;
  streak_freezes: number;
  active_frame: string | null;
  active_title: string | null;
  items: ShopItem[];
}

export default function XpShopCard({
  userId,
  onBalanceChanged,
}: {
  userId?: string;
  onBalanceChanged?: () => void;
}) {
  const { toast } = useToast();
  const [state, setState] = useState<ShopState | null>(null);
  const [loading, setLoading] = useState(true);
  const [busyKey, setBusyKey] = useState<string | null>(null);

  const load = useCallback(async () => {
    if (!userId) return;
    try {
      const { data, error } = await (supabase as any).rpc("xp_shop_state");
      if (!error && data) setState(data as ShopState);
    } catch {
      // Ignore if migration not present
    } finally {
      setLoading(false);
    }
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  const handleBuy = async (item: ShopItem) => {
    if (busyKey) return;
    setBusyKey(item.key);
    try {
      const { data, error } = await (supabase as any).rpc("buy_xp_shop_item", {
        p_item_key: item.key,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: "Cannot purchase",
          description: data?.error || "Try again later.",
          variant: "destructive",
        });
        return;
      }
      toast({
        title: `Unlocked: ${item.name}`,
        description: `Spent ${item.cost_xp} XP.`,
      });
      await load();
      onBalanceChanged?.();
    } catch (err: any) {
      toast({
        title: "Purchase failed",
        description: err?.message || "Please try again.",
        variant: "destructive",
      });
    } finally {
      setBusyKey(null);
    }
  };

  const handleEquip = async (item: ShopItem) => {
    if (busyKey) return;
    setBusyKey(item.key);
    try {
      const { data, error } = await (supabase as any).rpc("equip_xp_cosmetic", {
        p_item_key: item.key,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: "Could not equip",
          description: data?.error || "Please try again.",
          variant: "destructive",
        });
        return;
      }
      toast({ title: `Equipped: ${item.name}` });
      await load();
      onBalanceChanged?.();
    } catch (err: any) {
      toast({
        title: "Could not equip",
        description: err?.message || "Please try again.",
        variant: "destructive",
      });
    } finally {
      setBusyKey(null);
    }
  };

  if (loading || !state) return null;

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <CardTitle className="flex items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
              <span className="grid h-7 w-7 place-items-center rounded-xl bg-amber-500/15 text-amber-600 dark:text-amber-400">
                <ShoppingBag className="h-4 w-4" />
              </span>
              <span>XP Perk Shop</span>
            </CardTitle>
            <p className="mt-1 text-[11px] text-muted-foreground">
              Spend earned XP on Streak Freezes, avatar frames & titles. Non-refundable.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <Badge variant="outline" className="text-[11px] font-bold gap-1">
              <Snowflake className="h-3 w-3 text-sky-500" />
              {state.streak_freezes}/2 Freezes
            </Badge>
            <Badge className="bg-amber-500/15 text-amber-700 dark:text-amber-300 border-amber-500/30 text-[11px] font-black tabular-nums">
              {Number(state.points).toLocaleString()} XP
            </Badge>
          </div>
        </div>
      </CardHeader>

      <CardContent className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 p-4 pt-0 sm:p-5 sm:pt-0">
        {state.items.map((item) => {
          const isMaxFreeze = item.key === "streak_freeze" && state.streak_freezes >= 2;
          const canAfford = state.points >= item.cost_xp;
          const Icon =
            item.category === "perk"
              ? Shield
              : item.category === "frame"
              ? Sparkles
              : Award;
          return (
            <div
              key={item.key}
              className="flex flex-col justify-between gap-2.5 rounded-2xl border border-border/60 bg-muted/20 p-3"
            >
              <div className="flex items-start gap-2.5">
                <div className="grid h-8 w-8 shrink-0 place-items-center rounded-xl bg-background border border-border/60 text-primary">
                  <Icon className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <p className="text-xs font-bold text-foreground truncate">{item.name}</p>
                  <p className="text-[11px] text-muted-foreground leading-snug mt-0.5">
                    {item.description}
                  </p>
                </div>
              </div>

              <div className="flex items-center justify-between gap-2 pt-1 border-t border-border/40">
                <span className="text-[11px] font-black tabular-nums text-amber-600 dark:text-amber-400">
                  {item.owned ? "Owned" : `${item.cost_xp} XP`}
                </span>
                {item.equipped ? (
                  <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border-emerald-500/30 text-[10px] font-bold">
                    <CheckCircle2 className="mr-1 h-3 w-3" /> Equipped
                  </Badge>
                ) : item.owned ? (
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    disabled={busyKey !== null}
                    onClick={() => void handleEquip(item)}
                    className="h-7 rounded-lg text-[11px] font-bold px-2.5"
                  >
                    Equip
                  </Button>
                ) : (
                  <Button
                    type="button"
                    size="sm"
                    disabled={!canAfford || isMaxFreeze || busyKey !== null}
                    onClick={() => void handleBuy(item)}
                    className="h-7 rounded-lg text-[11px] font-bold px-2.5"
                  >
                    {isMaxFreeze ? "Max (2)" : busyKey === item.key ? "…" : "Buy"}
                  </Button>
                )}
              </div>
            </div>
          );
        })}
      </CardContent>
    </Card>
  );
}
