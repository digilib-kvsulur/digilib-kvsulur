import { useCallback, useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { ArrowDownLeft, ArrowLeft, ArrowLeftRight, ArrowUpRight, History, Loader2, RefreshCw, ShieldCheck, User as UserIcon, Zap } from "lucide-react";
import FriendTradesPanel from "@/features/trading/FriendTradesPanel";
import { listFriendTrades } from "@/features/trading/api";

type LedgerRow = {
  id: string;
  actor_id: string | null;
  delta: number;
  balance_after: number;
  event_type: "opening_balance" | "credit" | "debit" | "trade_in" | "trade_out";
  description: string;
  created_at: string;
};

type HistoryResponse = {
  balance: number;
  earned: number;
  deducted: number;
  traded_in?: number;
  traded_out?: number;
  event_count: number;
  events: LedgerRow[];
};

const PAGE_SIZE = 50;
const number = (value: unknown) => Number(value ?? 0).toLocaleString("en-IN");

const PointsHistoryPage = () => {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const queryUserId = searchParams.get("userId");
  const [userId, setUserId] = useState("");
  const [profile, setProfile] = useState<any>(null);
  const [students, setStudents] = useState<any[]>([]);
  const [isStaff, setIsStaff] = useState(false);
  const [rows, setRows] = useState<LedgerRow[]>([]);
  const [summary, setSummary] = useState<HistoryResponse>({ balance: 0, earned: 0, deducted: 0, event_count: 0, events: [] });
  const [filter, setFilter] = useState<"all" | "credit" | "debit" | "trade">("all");
  const [showTrades, setShowTrades] = useState(false);
  const [pendingTradeCount, setPendingTradeCount] = useState(0);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState("");
  const historyOffset = useRef(0);

  const fetchHistory = useCallback(async (targetId: string, append = false) => {
    if (!targetId) return;
    append ? setLoadingMore(true) : setLoading(true);
    setError("");
    try {
      const [profileResult, historyResult] = await Promise.all([
        supabase.from("profiles").select("id, first_name, last_name, student_class, admission_number, role").eq("id", targetId).single(),
        supabase.rpc("get_point_history", { p_user_id: targetId, p_limit: PAGE_SIZE, p_offset: append ? historyOffset.current : 0 }),
      ]);
      if (profileResult.error) throw profileResult.error;
      if (historyResult.error) throw historyResult.error;
      const payload = historyResult.data as unknown as HistoryResponse;
      setProfile(profileResult.data);
      setSummary(payload);
      setRows(previous => append ? [...previous, ...(payload.events || [])] : (payload.events || []));
      historyOffset.current = (append ? historyOffset.current : 0) + (payload.events || []).length;
    } catch (cause: any) {
      console.error("Unable to load point history", cause);
      setError(cause?.message || "Could not load points history.");
      if (!append) { setRows([]); setProfile(null); }
    } finally {
      setLoading(false);
      setLoadingMore(false);
    }
  }, []);

  useEffect(() => {
    let cancelled = false;
    const init = async () => {
      setLoading(true);
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) { navigate("/login"); return; }
      const { data: ownProfile, error: ownProfileError } = await supabase.from("profiles").select("id, role").eq("id", user.id).single();
      if (ownProfileError) { setError(ownProfileError.message); setLoading(false); return; }
      const staff = ownProfile.role === "admin" || ownProfile.role === "teacher";
      if (cancelled) return;
      setIsStaff(staff);
      let targetId = user.id;
      if (staff) {
        const { data } = await supabase.from("profiles").select("id, first_name, last_name, student_class, admission_number, points").eq("role", "student").order("first_name");
        if (cancelled) return;
        setStudents(data || []);
        // Staff opening the ledger without a student deep link should land on
        // a real student account instead of an empty admin history.
        targetId = queryUserId || data?.[0]?.id || user.id;
      }
      if (cancelled) return;
      setUserId(targetId);
      await fetchHistory(targetId);
      if (!staff) {
        listFriendTrades("incoming", 20)
          .then((res) => { if (!cancelled) setPendingTradeCount(res.incoming_pending || 0); })
          .catch(() => { /* trading migration optional */ });
      }
    };
    void init();
    return () => { cancelled = true; };
  }, [fetchHistory, navigate, queryUserId]);

  const selectStudent = (id: string) => {
    setUserId(id);
    setSearchParams({ userId: id });
    setRows([]);
    historyOffset.current = 0;
  };
  const filteredRows = rows.filter(row => {
    if (filter === "all") return true;
    if (filter === "trade") return row.event_type === "trade_in" || row.event_type === "trade_out";
    return filter === "credit" ? row.delta > 0 : row.delta < 0;
  });
  const hasMore = rows.length < summary.event_count;

  return (
    <main className="min-h-screen bg-background px-3 py-4 sm:px-4 sm:py-8">
      <div className="mx-auto max-w-4xl space-y-4 sm:space-y-6">
        <header className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-center gap-2.5 sm:gap-3">
            <Button variant="ghost" size="icon" className="shrink-0" onClick={() => navigate(-1)} aria-label="Go back"><ArrowLeft className="h-5 w-5" /></Button>
            <div className="min-w-0">
              <h1 className="flex items-center gap-2 text-xl sm:text-2xl font-extrabold truncate"><Zap className="h-5 w-5 sm:h-6 sm:w-6 shrink-0 text-primary" />Points history</h1>
              <p className="text-xs sm:text-sm text-muted-foreground">A clear record of every change to the account balance.</p>
            </div>
          </div>
          {!isStaff && profile && (
            <Button
              type="button"
              variant={showTrades ? "default" : "outline"}
              size="sm"
              className="gap-1.5 rounded-xl font-bold w-full sm:w-auto"
              onClick={() => setShowTrades((prev) => !prev)}
            >
              <ArrowLeftRight className="h-4 w-4" />
              {showTrades ? "Hide Trades" : "Trade with Friends"}
              {pendingTradeCount > 0 && (
                <span className={`rounded-full px-1.5 py-0.5 text-[10px] font-black leading-none ${showTrades ? "bg-primary-foreground/25 text-primary-foreground" : "bg-emerald-600 text-white"}`}>
                  {pendingTradeCount}
                </span>
              )}
            </Button>
          )}
          {isStaff && students.length > 0 && (
            <div className="flex items-center gap-2 rounded-xl border bg-card p-1.5 sm:p-2 w-full sm:w-auto">
              <UserIcon className="ml-1.5 h-4 w-4 shrink-0 text-muted-foreground" />
              <Select value={userId} onValueChange={selectStudent}>
                <SelectTrigger className="w-full sm:w-[250px] border-0 shadow-none focus:ring-0 h-9 text-xs sm:text-sm">
                  <SelectValue placeholder="Choose a student" />
                </SelectTrigger>
                <SelectContent className="max-h-72">
                  {students.map(student => (
                    <SelectItem key={student.id} value={student.id}>
                      {student.first_name} {student.last_name} · {number(student.points)} XP
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          )}
        </header>

        {profile && (
          <Card className="border-primary/20 bg-gradient-to-r from-primary/10 to-background">
            <CardContent className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 sm:gap-4 p-4 sm:p-5">
              <div className="min-w-0">
                <div className="flex flex-wrap items-center gap-1.5 sm:gap-2">
                  <h2 className="text-base sm:text-lg font-bold truncate">{profile.first_name} {profile.last_name}</h2>
                  <Badge variant="outline" className="capitalize text-[10px] sm:text-xs">{profile.role}</Badge>
                  {profile.student_class && <Badge variant="secondary" className="text-[10px] sm:text-xs">Class {profile.student_class}</Badge>}
                  {profile.admission_number && <span className="text-xs text-muted-foreground">Adm. {profile.admission_number}</span>}
                </div>
                <p className="mt-1 text-xs sm:text-sm text-muted-foreground">{isStaff ? "Account balance and verified point ledger" : "Your current account balance"}</p>
              </div>
              <div className="flex items-baseline justify-between sm:block rounded-2xl bg-primary/10 px-4 py-2.5 sm:px-5 sm:py-3 sm:text-right">
                <p className="text-2xl sm:text-3xl font-black text-primary tabular-nums">{number(summary.balance)}</p>
                <p className="text-[10px] sm:text-xs font-semibold uppercase tracking-wide text-muted-foreground">Current points</p>
              </div>
            </CardContent>
          </Card>
        )}

        <section className="grid grid-cols-3 gap-2 sm:gap-3">
          <Card><CardContent className="p-3 sm:p-4"><p className="text-base sm:text-2xl font-extrabold text-emerald-600 tabular-nums truncate">+{number(summary.earned)}</p><p className="text-[10px] sm:text-xs text-muted-foreground mt-0.5">Credited</p></CardContent></Card>
          <Card><CardContent className="p-3 sm:p-4"><p className="text-base sm:text-2xl font-extrabold text-rose-600 tabular-nums truncate">−{number(summary.deducted)}</p><p className="text-[10px] sm:text-xs text-muted-foreground mt-0.5">Deducted</p></CardContent></Card>
          <Card><CardContent className="p-3 sm:p-4"><p className="text-base sm:text-2xl font-extrabold tabular-nums truncate">{number(summary.event_count)}</p><p className="text-[10px] sm:text-xs text-muted-foreground mt-0.5">Entries</p></CardContent></Card>
        </section>
        <p className="-mt-2 text-[11px] sm:text-xs text-muted-foreground leading-relaxed">For accounts that existed before point tracking, credited totals include the starting balance recorded at setup.</p>

        {!isStaff && showTrades && profile && (
          <Card className="border-emerald-500/30">
            <CardContent className="p-4 sm:p-5">
              <FriendTradesPanel
                currentPoints={summary.balance}
                onPendingCountChange={setPendingTradeCount}
                onTradeChanged={() => {
                  historyOffset.current = 0;
                  void fetchHistory(userId);
                }}
              />
            </CardContent>
          </Card>
        )}

        <Card>
          <CardHeader className="p-4 sm:p-6 pb-3">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div>
                <CardTitle className="flex items-center gap-2 text-base sm:text-lg"><History className="h-4 w-4 text-primary shrink-0" />Account activity</CardTitle>
                <CardDescription className="text-xs sm:text-sm">Each entry shows the change and the balance after it was applied.</CardDescription>
              </div>
              <div className="flex items-center gap-1.5 sm:gap-2">
                {(["all", "credit", "debit", "trade"] as const).map(value => (
                  <Button
                    key={value}
                    size="sm"
                    variant={filter === value ? "default" : "outline"}
                    className="h-8 px-2.5 sm:px-3 text-xs flex-1 sm:flex-none"
                    onClick={() => setFilter(value)}
                  >
                    {value === "all" ? "All" : value === "credit" ? "Added" : value === "debit" ? "Deducted" : "Trades"}
                  </Button>
                ))}
                <Button size="icon" variant="outline" className="h-8 w-8 shrink-0" aria-label="Refresh history" onClick={() => void fetchHistory(userId)}>
                  <RefreshCw className="h-3.5 w-3.5" />
                </Button>
              </div>
            </div>
          </CardHeader>
          <CardContent className="space-y-2 p-3 pt-0 sm:p-6 sm:pt-0">
            {loading ? (
              <div className="flex items-center justify-center gap-2 py-12 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" />Loading point history…</div>
            ) : error ? (
              <div className="py-8 text-center">
                <p className="text-sm text-destructive">{error}</p>
                <Button className="mt-3" variant="outline" onClick={() => void fetchHistory(userId)}>Try again</Button>
                <p className="mt-3 text-xs text-muted-foreground">If this is the new point history, apply the canonical points ledger migration in Supabase first.</p>
              </div>
            ) : filteredRows.length === 0 ? (
              <div className="py-10 text-center text-sm text-muted-foreground">No {filter === "all" ? "point" : filter} entries yet.</div>
            ) : filteredRows.map(row => {
              const positive = row.delta >= 0;
              const opening = row.event_type === "opening_balance";
              const isTrade = row.event_type === "trade_in" || row.event_type === "trade_out";
              return (
                <div key={row.id} className="flex items-start sm:items-center gap-2.5 sm:gap-3 rounded-xl border bg-card p-3 sm:p-4">
                  <div className={`flex h-9 w-9 sm:h-10 sm:w-10 shrink-0 items-center justify-center rounded-xl ${isTrade ? "bg-indigo-100 text-indigo-700 dark:bg-indigo-950 dark:text-indigo-300" : positive ? "bg-emerald-100 text-emerald-700 dark:bg-emerald-950 dark:text-emerald-300" : "bg-rose-100 text-rose-700 dark:bg-rose-950 dark:text-rose-300"}`}>
                    {isTrade ? <ArrowLeftRight className="h-4 w-4 sm:h-5 sm:w-5" /> : positive ? <ArrowDownLeft className="h-4 w-4 sm:h-5 sm:w-5" /> : <ArrowUpRight className="h-4 w-4 sm:h-5 sm:w-5" />}
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="flex items-start justify-between gap-2">
                      <p className="text-xs sm:text-sm font-semibold leading-snug break-words">{row.description}</p>
                      <div className="shrink-0 text-right tabular-nums">
                        <p className={`text-xs sm:text-sm font-bold leading-tight ${positive ? "text-emerald-600 dark:text-emerald-400" : "text-rose-600 dark:text-rose-400"}`}>
                          {positive ? "+" : "−"}{number(Math.abs(row.delta))}
                        </p>
                        <p className="text-[10px] text-muted-foreground whitespace-nowrap mt-0.5">Bal. {number(row.balance_after)}</p>
                      </div>
                    </div>
                    <div className="mt-1.5 flex flex-wrap items-center gap-1.5 sm:gap-2">
                      <Badge variant="outline" className="text-[10px] px-1.5 py-0 h-5">
                        {opening
                          ? "Starting balance"
                          : row.event_type === "trade_in"
                            ? "Trade received"
                            : row.event_type === "trade_out"
                              ? "Trade sent"
                              : positive
                                ? "Credit"
                                : "Deduction"}
                      </Badge>
                      {!isTrade && row.actor_id && row.actor_id !== userId && (
                        <Badge variant="secondary" className="gap-1 text-[10px] px-1.5 py-0 h-5"><ShieldCheck className="h-3 w-3" />Staff</Badge>
                      )}
                      <span className="text-[10px] sm:text-xs text-muted-foreground whitespace-nowrap">
                        {new Date(row.created_at).toLocaleString("en-IN", { dateStyle: "medium", timeStyle: "short" })}
                      </span>
                    </div>
                  </div>
                </div>
              );
            })}
            {!loading && !error && hasMore && (
              <div className="pt-2 text-center">
                <Button variant="outline" disabled={loadingMore} onClick={() => void fetchHistory(userId, true)}>
                  {loadingMore && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Load older entries
                </Button>
              </div>
            )}
          </CardContent>
        </Card>
      </div>
    </main>
  );
};

export default PointsHistoryPage;
