import { useEffect, useState } from "react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { supabase } from "@/integrations/supabase/client";
import { ShoppingBag, Sparkles, Users, TrendingUp } from "lucide-react";

type Analytics = { purchase_count: number; xp_spent: number; buyers: number; active_items: number; items: Array<{ name: string; category: string; purchases: number; xp_spent: number }> };

export default function XpShopAnalytics() {
  const [data, setData] = useState<Analytics | null>(null);
  const [error, setError] = useState(false);
  useEffect(() => {
    let alive = true;
    (supabase as any).rpc("admin_xp_shop_analytics").then(({ data: result, error: requestError }: any) => {
      if (!alive) return;
      if (requestError) setError(true); else setData(result as Analytics);
    });
    return () => { alive = false; };
  }, []);

  if (error) return <Card><CardContent className="py-10 text-center text-sm text-muted-foreground">XP Shop analytics are unavailable. Apply the latest database migration and try again.</CardContent></Card>;
  if (!data) return <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">{[1, 2, 3, 4].map((n) => <div key={n} className="h-28 animate-pulse rounded-2xl bg-muted" />)}</div>;
  const cards = [
    { label: "Purchases", value: data.purchase_count, icon: ShoppingBag },
    { label: "XP spent", value: data.xp_spent.toLocaleString(), icon: Sparkles },
    { label: "Students shopping", value: data.buyers, icon: Users },
    { label: "Active items", value: data.active_items, icon: TrendingUp },
  ];
  return <div className="space-y-5">
    <div><h2 className="text-2xl font-black">XP Shop Analytics</h2><p className="text-sm text-muted-foreground">Purchases and XP spending across your school.</p></div>
    <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">{cards.map((item) => <Card key={item.label} className="rounded-2xl"><CardContent className="flex items-center gap-3 p-4"><span className="grid h-10 w-10 place-items-center rounded-xl bg-primary/10 text-primary"><item.icon className="h-5 w-5" /></span><div><p className="text-xs text-muted-foreground">{item.label}</p><p className="text-xl font-black tabular-nums">{item.value}</p></div></CardContent></Card>)}</div>
    <Card className="rounded-2xl"><CardHeader><CardTitle>Popular items</CardTitle><CardDescription>Top XP Shop purchases, with total XP spent.</CardDescription></CardHeader><CardContent className="space-y-2">{data.items.length ? data.items.map((item) => <div key={item.name} className="flex flex-wrap items-center justify-between gap-2 rounded-xl border p-3"><div><p className="font-semibold">{item.name}</p><Badge variant="secondary" className="mt-1">{item.category.replace(/_/g, " ")}</Badge></div><div className="text-right"><p className="font-bold">{item.purchases} purchase{item.purchases === 1 ? "" : "s"}</p><p className="text-xs text-muted-foreground">{item.xp_spent.toLocaleString()} XP spent</p></div></div>) : <p className="py-8 text-center text-sm text-muted-foreground">No XP Shop purchases yet.</p>}</CardContent></Card>
  </div>;
}
