import { useCallback, useEffect, useState } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import MysteryGiftSpin from "@/components/student/engagement/MysteryGiftSpin";
import FriendTradesPanel from "@/features/trading/FriendTradesPanel";
import CreateTradeDialog from "@/features/trading/CreateTradeDialog";
import { listFriendTrades } from "@/features/trading/api";
import {
  getFrameClass,
  getCosmeticLabel,
  getNameStyleClass,
  getTitleMeta,
} from "@/lib/cosmetics";
import {
  ArrowLeftRight,
  Award,
  CheckCircle2,
  Lock,
  Palette,
  Search,
  Shield,
  ShoppingBag,
  Snowflake,
  Sparkles,
  Zap,
} from "lucide-react";
import { getCosmeticIcon, getCosmeticPalette, getXpShopIconSrc } from "@/lib/cosmeticIcons";

type CategoryFilter = string;

interface ShopItem {
  key: string;
  category: string;
  name: string;
  description: string;
  cost_xp: number;
  xp_multiplier?: number;
  duration_hours?: number;
  rarity?: string;
  cosmetic_slot?: string | null;
  seasonal_note?: string | null;
  owned: boolean;
  equipped: boolean;
  req_type?: string;
  req_value?: number;
  req_label?: string | null;
  req_current?: number;
  req_met?: boolean;
}

interface ShopState {
  points: number;
  streak_freezes: number;
  active_frame: string | null;
  active_title: string | null;
  active_name_style: string | null;
  active_cosmetics?: Record<string, string>;
  active_xp_2x_until: string | null;
  items: ShopItem[];
}

const CATEGORIES: Array<{ id: CategoryFilter; label: string }> = [
  { id: "all", label: "All" },
  { id: "avatar", label: "Identity" },
  { id: "frame", label: "Avatar rings" },
  { id: "banner", label: "Banners" },
  { id: "theme", label: "Themes" },
  { id: "name_style", label: "Name colours" },
  { id: "title", label: "Titles" },
  { id: "card_background", label: "Card art" },
  { id: "entry_effect", label: "Entry effects" },
  { id: "companion", label: "Companions" },
  { id: "bookmark", label: "Bookmarks" },
  { id: "highlighter", label: "Highlighters" },
  { id: "progress_bar", label: "Progress bars" },
  { id: "streak_icon", label: "Streak icons" },
  { id: "bookshelf", label: "Bookshelves" },
  { id: "stats_card", label: "Stats cards" },
  { id: "subject_icon", label: "Subject icons" },
  { id: "showcase_slot", label: "Showcase slots" },
  { id: "perk", label: "Perks" },
  { id: "xp_boost", label: "XP boosts" },
];

const RARITY_STYLE: Record<string, string> = {
  common: "border-slate-300 bg-slate-100 text-slate-700 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200",
  rare: "border-sky-300 bg-sky-50 text-sky-800 dark:border-sky-800 dark:bg-sky-950/50 dark:text-sky-200",
  epic: "border-violet-300 bg-violet-50 text-violet-800 dark:border-violet-800 dark:bg-violet-950/50 dark:text-violet-200",
  legendary: "border-amber-300 bg-gradient-to-r from-amber-100 to-yellow-50 text-amber-900 dark:border-amber-700 dark:from-amber-950/50 dark:to-yellow-950/40 dark:text-amber-200",
  legacy: "border-zinc-300 bg-zinc-100 text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-300",
};

const rarityName = (value?: string) => value ? `${value[0].toUpperCase()}${value.slice(1)}` : "Common";

const ITEM_PLACEMENT: Record<string, string> = {
  avatar: "Your avatar", frame: "Avatar ring", banner: "Profile header", title: "Under your name",
  companion: "Beside your avatar", theme: "Student dashboard", card_background: "Profile card",
  entry_effect: "Profile opening", name_style: "Your name", bookmark: "Study bookmarks",
  bookshelf: "Reading stats", stats_card: "Profile stats", highlighter: "Selected study text",
  progress_bar: "Chapter progress", streak_icon: "Daily streak", subject_icon: "Subject tab",
  showcase_slot: "Earned badges",
};
const boostCost = (hours: number) => {
  const tiers: Array<[number, number]> = [[1, 120], [6, 400], [24, 900], [72, 2200], [168, 4500]];
  const index = tiers.findIndex(([limit]) => hours <= limit);
  const [h1, c1] = tiers[Math.max(0, index - 1)];
  const [h2, c2] = tiers[Math.max(0, index)];
  return Math.round(c1 + ((hours - h1) / (h2 - h1 || 1)) * (c2 - c1));
};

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
  const [filter, setFilter] = useState<CategoryFilter>("all");
  const [searchQuery, setSearchQuery] = useState("");
  const [sortBy, setSortBy] = useState<"featured" | "price-low" | "price-high" | "rarity-high" | "name">("featured");
  const [shopView, setShopView] = useState<"shop" | "inventory" | "mystery" | "trades">("shop");
  const [confirmItem, setConfirmItem] = useState<ShopItem | null>(null);
  const [tradeItemKey, setTradeItemKey] = useState<string | null>(null);
  const [pendingTradeCount, setPendingTradeCount] = useState(0);
  const [boostHours, setBoostHours] = useState(24);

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

  const loadPendingTrades = useCallback(async () => {
    if (!userId) return;
    try {
      const res = await listFriendTrades("incoming", 20);
      setPendingTradeCount(res.incoming_pending || 0);
    } catch {
      // Ignore if trading migration not yet applied
    }
  }, [userId]);

  useEffect(() => {
    void load();
    void loadPendingTrades();
  }, [load, loadPendingTrades]);

  const handleBuy = async (item: ShopItem) => {
    if (busyKey) return;
    setBusyKey(item.key);
    try {
      const isBoost = item.category === "xp_boost";
      const { data, error } = isBoost
        ? await (supabase as any).rpc("buy_custom_xp_boost", { p_duration_hours: boostHours })
        : await (supabase as any).rpc("buy_xp_shop_item", { p_item_key: item.key });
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
        title: item.category === "xp_boost" ? "2× XP boost activated!" : `Unlocked: ${item.name}!`,
        description: item.category === "xp_boost"
          ? `Your boost is active through ${new Date(data.boost_ends_at).toLocaleString()}. Any active boost was extended.`
          : item.key === "streak_renew"
            ? "Your streak has been restored. You can renew once every 30 days."
          : `Spent ${Number(item.cost_xp).toLocaleString()} XP. Your earned-XP rank is unchanged.`,
      });
      if (isBoost) {
        window.dispatchEvent(new Event("xp-boost-changed"));
      }
      setConfirmItem(null);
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

  const handleToggleEquip = async (item: ShopItem) => {
    if (busyKey) return;
    setBusyKey(item.key);
    try {
      const { data, error } = await (supabase as any).rpc("equip_xp_cosmetic", {
        p_item_key: item.key,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: "Could not update",
          description: data?.error || "Please try again.",
          variant: "destructive",
        });
        return;
      }
      toast({
        title: item.equipped ? `Unequipped ${item.name}` : `Equipped ${item.name}!`,
        description: item.equipped ? undefined : "Now showing on the leaderboard.",
      });
      await load();
      onBalanceChanged?.();
    } catch (err: any) {
      toast({
        title: "Could not update",
        description: err?.message || "Please try again.",
        variant: "destructive",
      });
    } finally {
      setBusyKey(null);
    }
  };

  if (loading || !state) return null;

  const ownedItems = state.items.filter((item) => item.owned);
  const visibleItems = state.items.filter((item) =>
    item.category !== "xp_boost" &&
    item.owned === (shopView === "inventory") &&
    (filter === "all" || item.category === filter) &&
    `${item.name} ${item.description} ${item.category} ${item.rarity || ""}`.toLowerCase().includes(searchQuery.trim().toLowerCase())
  ).sort((a, b) => {
    if (sortBy === "price-low") return a.cost_xp - b.cost_xp || a.name.localeCompare(b.name);
    if (sortBy === "price-high") return b.cost_xp - a.cost_xp || a.name.localeCompare(b.name);
    if (sortBy === "name") return a.name.localeCompare(b.name);
    if (sortBy === "rarity-high") {
      const rarityOrder: Record<string, number> = { legendary: 4, epic: 3, rare: 2, common: 1, legacy: 0 };
      return (rarityOrder[b.rarity || "common"] || 0) - (rarityOrder[a.rarity || "common"] || 0) || a.name.localeCompare(b.name);
    }
    return 0;
  });
  const boostTemplate = state.items.find((item) => item.category === "xp_boost");
  const showBoostCard = shopView === "shop" && Boolean(boostTemplate) && (filter === "all" || filter === "xp_boost") &&
    "2× xp boost custom duration xp boosts".includes(searchQuery.trim().toLowerCase());

  return (
    <Card className="overflow-hidden rounded-[1.75rem] border border-indigo-200/70 bg-gradient-to-br from-white via-violet-50/35 to-amber-50/50 shadow-[0_18px_55px_-38px_rgba(79,70,229,0.4)] dark:border-indigo-900/60 dark:from-slate-950 dark:via-indigo-950/20 dark:to-amber-950/10">
      <CardHeader className="p-4 sm:p-5 pb-3 space-y-3">
        <div className="relative isolate overflow-hidden rounded-2xl border border-white/60 bg-gradient-to-br from-indigo-600 via-violet-600 to-fuchsia-500 p-4 text-white shadow-lg shadow-violet-950/10 sm:p-5 dark:border-white/10">
          <div aria-hidden="true" className="pointer-events-none absolute -right-7 -top-10 h-36 w-36 rounded-full bg-amber-300/25 blur-2xl" />
          <div aria-hidden="true" className="pointer-events-none absolute -bottom-16 left-1/3 h-32 w-48 rounded-full bg-cyan-300/20 blur-2xl" />
          <div className="relative flex flex-wrap items-start justify-between gap-4">
            <div className="max-w-xl">
              <div className="mb-2 inline-flex items-center gap-1.5 rounded-full border border-white/20 bg-white/10 px-2.5 py-1 text-[10px] font-black uppercase tracking-[0.16em] text-white/90">
                <ShoppingBag className="h-3.5 w-3.5" /> Your little corner of the library
              </div>
              <CardTitle className="text-xl font-black tracking-tight text-white sm:text-2xl">Make your profile feel like you.</CardTitle>
              <p className="mt-1.5 max-w-lg text-xs leading-relaxed text-white/80 sm:text-sm">
                You earned this XP by showing up and learning. Spend a little on a look you love, or save it for a bigger treat.
              </p>
            </div>
            <div className="flex flex-wrap items-center gap-2">
            {state.active_xp_2x_until && new Date(state.active_xp_2x_until).getTime() > Date.now() && (
              <Badge className="whitespace-nowrap border border-white/20 bg-white/15 text-[10px] font-black text-white">
                <Zap className="mr-1 h-3 w-3" /> 2× XP active
              </Badge>
            )}
            <Badge className="gap-1 border border-white/20 bg-white/10 text-[11px] font-bold text-white">
              <Snowflake className="h-3 w-3 text-cyan-200" /> {state.streak_freezes}/2 streak shields
            </Badge>
            <Badge className="gap-1 border border-amber-200/30 bg-amber-300 text-amber-950 text-[12px] font-black tabular-nums shadow-sm">
              <Sparkles className="h-3.5 w-3.5" /> {Number(state.points).toLocaleString()} XP
            </Badge>
            </div>
          </div>
        </div>

        <div role="group" aria-label="XP Shop views" className="grid grid-cols-2 sm:grid-cols-4 gap-1.5 rounded-xl bg-muted/50 p-1">
          <button
            type="button"
            onClick={() => setShopView("shop")}
            aria-pressed={shopView === "shop"}
            className={`rounded-lg px-3 py-2 text-xs font-bold transition-colors ${shopView === "shop" ? "bg-gradient-to-r from-indigo-600 to-violet-600 text-white shadow-md shadow-violet-500/20" : "text-muted-foreground hover:text-foreground"}`}
          >
            Shop
          </button>
          <button
            type="button"
            onClick={() => setShopView("inventory")}
            aria-pressed={shopView === "inventory"}
            className={`rounded-lg px-3 py-2 text-xs font-bold transition-colors ${shopView === "inventory" ? "bg-gradient-to-r from-indigo-600 to-violet-600 text-white shadow-md shadow-violet-500/20" : "text-muted-foreground hover:text-foreground"}`}
          >
            My Inventory ({ownedItems.length})
          </button>
          <button
            type="button"
            onClick={() => setShopView("mystery")}
            aria-pressed={shopView === "mystery"}
            className={`rounded-lg px-2 py-2 text-xs font-bold transition-colors ${shopView === "mystery" ? "bg-gradient-to-r from-fuchsia-600 to-rose-500 text-white shadow-md shadow-rose-500/20" : "text-muted-foreground hover:text-foreground"}`}
          >
            Mystery Gift
          </button>
          <button
            type="button"
            onClick={() => setShopView("trades")}
            aria-pressed={shopView === "trades"}
            className={`flex items-center justify-center gap-1 rounded-lg px-2 py-2 text-xs font-bold transition-colors ${shopView === "trades" ? "bg-gradient-to-r from-emerald-600 to-teal-600 text-white shadow-md shadow-emerald-500/20" : "text-muted-foreground hover:text-foreground"}`}
          >
            <ArrowLeftRight className="h-3.5 w-3.5 shrink-0" />
            <span>Trades</span>
            {pendingTradeCount > 0 && (
              <span className={`rounded-full px-1.5 py-0.5 text-[10px] font-black leading-none ${shopView === "trades" ? "bg-white/25 text-white" : "bg-emerald-600 text-white"}`}>
                {pendingTradeCount}
              </span>
            )}
          </button>
        </div>

        {shopView !== "mystery" && shopView !== "trades" && <div className="grid gap-2 sm:grid-cols-[minmax(0,1fr)_auto]">
          <label className="relative block">
            <Search aria-hidden="true" className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
            <Input value={searchQuery} onChange={(event) => setSearchQuery(event.target.value)} placeholder="Find an item, style, or theme…" aria-label={shopView === "inventory" ? "Search your cosmetic inventory" : "Search XP shop items"} className="h-10 rounded-xl pl-9 pr-16 text-sm" />
            {searchQuery && <Button type="button" variant="ghost" size="sm" onClick={() => setSearchQuery("")} aria-label="Clear search" className="absolute right-1 top-1/2 h-8 -translate-y-1/2 px-2 text-xs">Clear</Button>}
          </label>
          <select value={sortBy} onChange={(event) => setSortBy(event.target.value as typeof sortBy)} aria-label="Sort items" className="h-10 rounded-xl border border-input bg-background px-3 text-sm font-semibold text-foreground">
            <option value="featured">Featured order</option><option value="price-low">Price: low to high</option><option value="price-high">Price: high to low</option><option value="rarity-high">Rarity: highest first</option><option value="name">Name: A to Z</option>
          </select>
        </div>}

        {/* Category Filter Chips */}
        {shopView !== "mystery" && shopView !== "trades" && <div role="group" className="no-scrollbar flex gap-1.5 overflow-x-auto overscroll-x-contain pb-1" aria-label="Cosmetic categories">
          {CATEGORIES.map((cat) => {
            const count = state.items.filter((item) => item.owned === (shopView === "inventory") && (cat.id === "all" || item.category === cat.id)).length;
            return (
            <button
              key={cat.id}
              type="button"
              onClick={() => setFilter(cat.id)}
              aria-pressed={filter === cat.id}
              className={`shrink-0 rounded-full px-3 py-1 text-[11px] font-bold transition-colors border ${
                filter === cat.id
                  ? "bg-primary text-primary-foreground border-primary"
                  : "bg-muted/40 text-muted-foreground border-border/60 hover:bg-muted hover:text-foreground"
              }`}
            >
              {cat.label}<span className={`ml-1.5 rounded-full px-1.5 py-0.5 text-[9px] ${filter === cat.id ? "bg-primary-foreground/20" : "bg-background/80"}`}>{count}</span>
            </button>
          );})}
        </div>}
      </CardHeader>

      <CardContent className="p-4 pt-0 sm:p-5 sm:pt-0">
        {shopView === "trades" ? (
          <FriendTradesPanel
            currentPoints={state.points}
            onPendingCountChange={setPendingTradeCount}
            onTradeChanged={() => {
              void load();
              void loadPendingTrades();
              onBalanceChanged?.();
            }}
          />
        ) : shopView === "mystery" ? (
          <MysteryGiftSpin
            points={state.points}
            onReward={async () => {
              await load();
              onBalanceChanged?.();
            }}
          />
        ) : <>
        <div aria-live="polite" className="mb-2 text-[11px] text-muted-foreground">{visibleItems.length + (showBoostCard ? 1 : 0)} {visibleItems.length + (showBoostCard ? 1 : 0) === 1 ? "item" : "items"} {searchQuery ? `matching “${searchQuery}”` : shopView === "inventory" ? "in this view" : "available"}</div>
        <h3 className="mb-3 text-xs font-black uppercase tracking-wider text-muted-foreground">
          {shopView === "inventory" ? "Your collection" : "Find your next favourite"}
        </h3>
        {visibleItems.length === 0 && !showBoostCard ? (
          <div className="rounded-2xl border border-dashed border-border p-6 text-center text-sm text-muted-foreground">
            {shopView === "inventory" ? "Your inventory is empty. Buy an item from the Shop to see it here." : searchQuery ? `No items found for “${searchQuery}”. Try another search or category.` : "No items match this category."}
          </div>
        ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
        {showBoostCard && boostTemplate && (() => {
          const cost = boostCost(boostHours);
          const active = Boolean(state.active_xp_2x_until && new Date(state.active_xp_2x_until).getTime() > Date.now());
          return <article className="relative flex flex-col justify-between gap-3 overflow-hidden rounded-2xl border border-violet-400/60 bg-gradient-to-br from-violet-500/15 via-fuchsia-500/5 to-amber-500/10 p-3.5 shadow-sm">
            <span className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-violet-500 via-fuchsia-500 to-amber-400" />
            <div className="space-y-2">
              <div className="flex items-center justify-between"><Badge variant="outline" className="text-[9px] font-black uppercase">Custom</Badge><Zap className="h-5 w-5 text-violet-500" /></div>
              <h3 className="text-sm font-bold">2× XP Boost</h3>
              <p className="text-[11px] text-muted-foreground">Choose how long your boost lasts. It extends any active boost.</p>
              <label className="block text-xs font-bold">Duration: {boostHours} hours
                <input aria-label="2× XP boost duration in hours" type="range" min="1" max="168" value={boostHours} onChange={(event) => setBoostHours(Number(event.target.value))} className="mt-2 w-full accent-violet-600" />
              </label>
              <p className="text-[11px] text-muted-foreground">Estimated cost: <strong className="text-amber-600">{cost.toLocaleString()} XP</strong></p>
              {active && <span className="text-[10px] font-semibold text-emerald-600">Extends active boost</span>}
            </div>
            <div className="flex items-center justify-between border-t border-border/40 pt-2"><span className="text-[11px] font-black text-amber-600">{cost.toLocaleString()} XP</span>
              <Button type="button" size="sm" disabled={state.points < cost || busyKey !== null} onClick={() => setConfirmItem({ ...boostTemplate, key: "boost_2x_custom", name: `2× XP Boost · ${boostHours} hours`, duration_hours: boostHours, cost_xp: cost })} className="h-7 rounded-lg text-[11px] font-bold">{active ? "Extend" : "Buy"}</Button>
            </div>
          </article>;
        })()}
        {visibleItems.map((item) => {
          const isMaxFreeze = item.key === "streak_freeze" && state.streak_freezes >= 2;
          const reqMet = item.req_met !== false;
          const hasReq = Boolean(item.req_label && (item.req_value || 0) > 0);
          const canAfford = state.points >= item.cost_xp;
          const boostActive = item.category === "xp_boost" && Boolean(
            state.active_xp_2x_until && new Date(state.active_xp_2x_until).getTime() > Date.now()
          );
          const titleMeta = item.category === "title" ? getTitleMeta(item.key) : null;
          const nameStyle = item.category === "name_style" ? getNameStyleClass(item.key) : "";
          const frameClass = item.category === "frame" ? getFrameClass(item.key) : "";
          const itemSlot = item.cosmetic_slot || item.category;
          const rarity = item.rarity || "common";
          const rarityStyle = RARITY_STYLE[rarity] || RARITY_STYLE.common;
          const rarityAccent: Record<string, [string, string, string]> = {
            common: ["#64748b", "#e2e8f0", "#f8fafc"], rare: ["#0284c7", "#bae6fd", "#f0f9ff"],
            epic: ["#7c3aed", "#ddd6fe", "#f5f3ff"], legendary: ["#d97706", "#fde68a", "#fffbeb"],
            legacy: ["#71717a", "#e4e4e7", "#fafafa"],
          };
          const [accentA, accentB, accentSoft] = rarityAccent[rarity] || getCosmeticPalette(item.key);
          const Icon = getCosmeticIcon(item.key, item.cosmetic_slot || item.category);
          const iconSrc = getXpShopIconSrc(item.key, item.category) || getXpShopIconSrc(item.name, item.category);
          const displayName = item.name.replace(/\s+animated$/i, "");

          return (
            <article
              key={item.key}
              aria-labelledby={`xp-item-${item.key}`}
              aria-describedby={`xp-item-desc-${item.key}`}
              style={{
                background: item.equipped
                  ? "linear-gradient(145deg, rgba(16,185,129,.12), rgba(16,185,129,.035))"
                  : `linear-gradient(145deg, ${accentB}2e, ${accentSoft}73 55%, transparent)`,
                borderColor: item.equipped ? "rgba(16,185,129,.52)" : `${accentA}70`,
              }}
              className="group relative flex flex-col justify-between gap-3 overflow-hidden rounded-2xl border p-3.5 shadow-sm transition-all duration-200 hover:-translate-y-0.5 hover:shadow-lg hover:shadow-indigo-950/10 dark:bg-slate-950/50"
            >
              <span aria-hidden="true" className="absolute inset-x-0 top-0 h-1" style={{ background: `linear-gradient(90deg, ${accentA}, ${accentB}, ${accentA})` }} />
              <div className="space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <Badge variant="outline" aria-label={`${rarityName(rarity)} rarity`} className={`h-5 px-2 text-[9px] font-black uppercase tracking-wide ${rarityStyle}`}>
                    {rarityName(rarity)}
                  </Badge>
                  <span className="text-[9px] font-bold uppercase tracking-wide text-muted-foreground">{itemSlot.replace(/_/g, " ")}</span>
                </div>
                <div className="flex items-center gap-3">
                  <div
                    aria-hidden="true"
                    style={{ background: `linear-gradient(145deg, ${accentB}, ${accentSoft})`, borderColor: `${accentA}90`, boxShadow: `0 7px 18px -12px ${accentA}cc` }}
                    className={`grid h-[5.25rem] w-[5.25rem] shrink-0 place-items-center rounded-2xl border text-2xl transition-transform duration-200 group-hover:scale-105 ${iconSrc ? "" : frameClass}`}
                  >
                    <Icon className="absolute h-9 w-9" strokeWidth={1.6} style={{ color: accentA }} />
                    {iconSrc ? (
                      <img
                        src={iconSrc}
                        alt=""
                        aria-hidden="true"
                        loading="lazy"
                        className="relative h-full w-full rounded-[inherit] object-contain p-1"
                        onError={(event) => { event.currentTarget.style.display = "none"; }}
                      />
                    ) : null}
                  </div>
                  <div className="min-w-0 flex-1">
                    <h3 id={`xp-item-${item.key}`} className={`text-base font-bold leading-snug ${nameStyle || "text-foreground"}`}>
                      {displayName}
                    </h3>
                    <p id={`xp-item-desc-${item.key}`} className="text-[11px] text-muted-foreground leading-snug mt-0.5 line-clamp-3">
                      {item.description}
                    </p>
                  </div>
                </div>

                {item.category === "xp_boost" && (
                  <div className="flex flex-wrap items-center gap-1.5">
                    <Badge className="bg-violet-500/10 text-violet-700 dark:text-violet-300 border-violet-500/25 text-[10px] font-bold">
                      2× XP · {item.duration_hours && item.duration_hours >= 24
                        ? `${item.duration_hours / 24} day${item.duration_hours === 24 ? "" : "s"}`
                        : `${item.duration_hours} hour${item.duration_hours === 1 ? "" : "s"}`}
                    </Badge>
                    {boostActive && <span className="text-[10px] font-semibold text-emerald-600 dark:text-emerald-400">Extends active boost</span>}
                  </div>
                )}
                {item.category === "perk" && item.key === "streak_renew" && (
                  <Badge variant="outline" className="border-orange-400/30 bg-orange-500/10 text-[10px] font-bold text-orange-700 dark:text-orange-300">
                    24h restore window · once every 30 days
                  </Badge>
                )}
                {item.seasonal_note && (
                  <Badge variant="outline" className="border-fuchsia-400/30 bg-fuchsia-500/10 text-[10px] font-bold text-fuchsia-700 dark:text-fuchsia-300">
                    Event-inspired · {item.seasonal_note}
                  </Badge>
                )}

                {/* Live Leaderboard Preview */}
                {titleMeta && (
                  <div className="pt-0.5">
                    <span className={`inline-flex items-center rounded-full border px-2 py-0.5 text-[10px] font-bold ${titleMeta.className}`}>
                      Preview: {titleMeta.label}
                    </span>
                  </div>
                )}

                {item.category !== "title" && item.category !== "frame" && item.category !== "name_style" && item.category !== "perk" && item.category !== "xp_boost" && (
                  <div className="pt-0.5">
                    <span className="inline-flex max-w-full items-center gap-1 rounded-lg border border-white/60 bg-white/70 px-2 py-1 text-[10px] text-muted-foreground shadow-sm dark:border-white/10 dark:bg-slate-950/50">
                      <span className="font-semibold">Shows in</span>
                      <span aria-hidden="true">·</span>
                      <span className="truncate font-bold text-foreground">{ITEM_PLACEMENT[item.category] || getCosmeticLabel(item.key)}</span>
                    </span>
                  </div>
                )}

                {/* Unlock Requirement Badge */}
                {hasReq && !item.owned && (
                  <div className={`inline-flex items-center gap-1 rounded-lg px-2 py-0.5 text-[10px] font-semibold border ${
                    reqMet
                      ? "bg-emerald-500/10 text-emerald-700 border-emerald-500/25 dark:text-emerald-300"
                      : "bg-amber-500/10 text-amber-700 border-amber-500/25 dark:text-amber-300"
                  }`}>
                    {reqMet ? (
                      <CheckCircle2 className="h-3 w-3 shrink-0" />
                    ) : (
                      <Lock className="h-3 w-3 shrink-0" />
                    )}
                    <span>
                      {item.req_label} ({Math.min(item.req_current || 0, item.req_value || 0)}/{item.req_value})
                    </span>
                  </div>
                )}
              </div>

              <div className="flex items-center justify-between gap-2 pt-2 border-t border-border/40">
                <span className="text-[11px] font-black tabular-nums text-amber-600 dark:text-amber-400">
                  {item.owned ? "Owned" : `${Number(item.cost_xp).toLocaleString()} XP`}
                </span>
                {item.equipped ? (
                  <div className="flex items-center gap-1.5">
                    {item.category !== "perk" && item.category !== "xp_boost" && (
                      <Button
                        type="button"
                        size="sm"
                        variant="ghost"
                        aria-label={`Trade ${item.name} with a friend`}
                        disabled={busyKey !== null}
                        onClick={() => setTradeItemKey(item.key)}
                        className="h-7 rounded-lg px-2 text-[11px] font-bold text-muted-foreground hover:text-primary"
                      >
                        <ArrowLeftRight className="h-3 w-3" />
                      </Button>
                    )}
                    <Button
                      type="button"
                      size="sm"
                      variant="outline"
                      aria-label={`Unequip ${item.name}`}
                      disabled={busyKey !== null}
                      onClick={() => void handleToggleEquip(item)}
                      className="h-7 rounded-lg text-[11px] font-bold px-2.5 border-emerald-500/40 text-emerald-700 dark:text-emerald-300"
                    >
                      <CheckCircle2 className="mr-1 h-3 w-3" /> Equipped
                    </Button>
                  </div>
                ) : item.owned ? (
                  <div className="flex items-center gap-1.5">
                    {item.category !== "perk" && item.category !== "xp_boost" && (
                      <Button
                        type="button"
                        size="sm"
                        variant="ghost"
                        aria-label={`Trade ${item.name} with a friend`}
                        disabled={busyKey !== null}
                        onClick={() => setTradeItemKey(item.key)}
                        className="h-7 rounded-lg px-2 text-[11px] font-bold text-muted-foreground hover:text-primary"
                      >
                        <ArrowLeftRight className="mr-1 h-3 w-3" /> Trade
                      </Button>
                    )}
                    <Button
                      type="button"
                      size="sm"
                      variant="outline"
                      aria-label={`Equip ${item.name}`}
                      disabled={busyKey !== null}
                      onClick={() => void handleToggleEquip(item)}
                      className="h-7 rounded-lg text-[11px] font-bold px-2.5"
                    >
                      Equip
                    </Button>
                  </div>
                ) : (
                  <Button
                    type="button"
                    size="sm"
                    aria-label={isMaxFreeze ? "Maximum of two Streak Freezes reached" : !reqMet ? `Unlock ${item.name} first` : `${boostActive ? "Extend" : "Buy"} ${item.name} for ${Number(item.cost_xp).toLocaleString()} XP`}
                    disabled={!reqMet || !canAfford || isMaxFreeze || busyKey !== null}
                    onClick={() => setConfirmItem(item)}
                    className="h-7 rounded-lg text-[11px] font-bold px-2.5"
                  >
                    {isMaxFreeze ? "Max (2)" : !reqMet ? "Locked" : busyKey === item.key ? "…" : boostActive ? "Extend" : "Buy"}
                  </Button>
                )}
              </div>
            </article>
          );
        })}
        </div>
        )}
        </>}
      </CardContent>

      {/* Confirmation dialog to prevent accidental single-click XP spending */}
      <Dialog
        open={Boolean(confirmItem)}
        onOpenChange={(open) => {
          if (!open && busyKey === null) setConfirmItem(null);
        }}
      >
        <DialogContent className="w-[calc(100vw-2rem)] max-w-sm rounded-2xl">
          <DialogHeader>
            <DialogTitle className="text-base font-black">Confirm Purchase</DialogTitle>
            <DialogDescription className="text-xs">
              {confirmItem?.category === "xp_boost"
                ? "This boost starts immediately. Buying another boost extends the active end time; boosts do not stack above 2×."
                : "XP Shop purchases are final and cannot be refunded."}
            </DialogDescription>
          </DialogHeader>

          {confirmItem && (
            <div className="space-y-3 py-1">
              <div className="rounded-xl border border-border/70 bg-muted/30 p-3 flex items-center gap-3">
                <div
                  className={`grid h-10 w-10 shrink-0 place-items-center rounded-full bg-background border border-border/60 text-primary ${
                    confirmItem.category === "frame" ? getFrameClass(confirmItem.key) : ""
                  }`}
                >
                  {confirmItem.category === "xp_boost" ? (
                    <Zap className="h-4.5 w-4.5" />
                  ) : confirmItem.category === "perk" ? (
                    <Shield className="h-4.5 w-4.5" />
                  ) : confirmItem.category === "frame" ? (
                    <Sparkles className="h-4.5 w-4.5" />
                  ) : confirmItem.category === "name_style" ? (
                    <Palette className="h-4.5 w-4.5" />
                  ) : (
                    <Award className="h-4.5 w-4.5" />
                  )}
                </div>
                <div className="min-w-0">
                  <p
                    className={`text-sm font-bold truncate ${
                      confirmItem.category === "name_style"
                        ? getNameStyleClass(confirmItem.key)
                        : "text-foreground"
                    }`}
                  >
                    {confirmItem.name}
                  </p>
                  {confirmItem.category === "title" && getTitleMeta(confirmItem.key) && (
                    <span
                      className={`mt-1 inline-flex items-center rounded-full border px-2 py-0.5 text-[10px] font-bold ${
                        getTitleMeta(confirmItem.key)!.className
                      }`}
                    >
                      {getTitleMeta(confirmItem.key)!.label}
                    </span>
                  )}
                </div>
              </div>

              <div className="rounded-xl border border-border/60 bg-background px-3 py-2.5 text-xs space-y-1.5 tabular-nums">
                <div className="flex justify-between">
                  <span className="text-muted-foreground">Current XP</span>
                  <span className="font-bold">{Number(state.points).toLocaleString()} XP</span>
                </div>
                <div className="flex justify-between">
                  <span className="text-muted-foreground">Item cost</span>
                  <span className="font-bold text-rose-600 dark:text-rose-400">
                    −{Number(confirmItem.cost_xp).toLocaleString()} XP
                  </span>
                </div>
                <div className="flex justify-between border-t border-border/50 pt-1.5">
                  <span className="font-semibold text-foreground">Balance after</span>
                  <span className="font-black text-emerald-600 dark:text-emerald-400">
                    {Math.max(0, state.points - confirmItem.cost_xp).toLocaleString()} XP
                  </span>
                </div>
              </div>
            </div>
          )}

          <DialogFooter className="flex-row gap-2 sm:justify-end">
            <Button
              type="button"
              variant="outline"
              disabled={busyKey !== null}
              onClick={() => setConfirmItem(null)}
              className="flex-1 sm:flex-none rounded-xl text-xs font-bold"
            >
              Cancel
            </Button>
            <Button
              type="button"
              disabled={!confirmItem || busyKey !== null}
              onClick={() => confirmItem && void handleBuy(confirmItem)}
              className="flex-1 sm:flex-none rounded-xl text-xs font-bold"
            >
              {busyKey ? "Buying…" : "Confirm & Buy"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <CreateTradeDialog
        open={Boolean(tradeItemKey)}
        onOpenChange={(open) => {
          if (!open) setTradeItemKey(null);
        }}
        currentPoints={state.points}
        initialItemKey={tradeItemKey}
        onTradeCreated={() => {
          void load();
          void loadPendingTrades();
          onBalanceChanged?.();
          setShopView("trades");
        }}
      />
    </Card>
  );
}
