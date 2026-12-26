import { useState } from "react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import SchoolLeaderboard from "@/components/rewards/SchoolLeaderboard";
import { Trophy } from "lucide-react";

export default function AdminRankings() {
  const [period, setPeriod] = useState<"monthly" | "lifetime">("lifetime");
  return <div className="space-y-5">
    <div className="flex flex-wrap items-end justify-between gap-3"><div><h2 className="text-2xl font-black">Student Rankings</h2><p className="text-sm text-muted-foreground">School wide leaderboard and student XP standings.</p></div><div className="flex rounded-xl border bg-card p-1"><Button size="sm" variant={period === "monthly" ? "default" : "ghost"} onClick={() => setPeriod("monthly")}>This month</Button><Button size="sm" variant={period === "lifetime" ? "default" : "ghost"} onClick={() => setPeriod("lifetime")}>All time</Button></div></div>
    <Card className="rounded-2xl"><CardHeader><CardTitle className="flex items-center gap-2"><Trophy className="h-5 w-5 text-amber-500" />School leaderboard</CardTitle><CardDescription>{period === "monthly" ? "XP earned this calendar month" : "All time XP standings"}</CardDescription></CardHeader><CardContent><SchoolLeaderboard period={period} /></CardContent></Card>
  </div>;
}
