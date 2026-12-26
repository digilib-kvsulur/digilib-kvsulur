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
import {
  getFrameClass,
  getCosmeticLabel,
  getNameStyleClass,
  getTitleMeta,
} from "@/lib/cosmetics";
import {
  Award,
  CheckCircle2,
  Lock,
  Palette,
  Search,
  Shield,
  ShoppingBag,
  Sparkles,
  Snowflake,
  Zap,
} from "lucide-react";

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
  { id: "avatar", label: "Avatars" },
  { id: "frame", label: "Rings" },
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

const SLOT_GLYPH: Record<string, string> = {
  avatar: "🧑‍🚀", frame: "✨", banner: "🌄", theme: "🎨", name_style: "Aa", title: "🏷️",
  card_background: "🗂️", entry_effect: "💫", companion: "🐾", bookmark: "🔖", highlighter: "🖍️",
  progress_bar: "📈", streak_icon: "🔥", bookshelf: "📚", stats_card: "📊", subject_icon: "🔬",
  showcase_slot: "🏅", perk: "🛡️", xp_boost: "⚡",
};

const rarityName = (value?: string) => value ? `${value[0].toUpperCase()}${value.slice(1)}` : "Common";

function itemGlyph(item: ShopItem, fallback: string) {
  const name = item.name.toLowerCase();
  const matches: Array<[RegExp, string]> = [
    [/owl|bird|sparrow|parrot|peacock|phoenix/, "🦉"], [/cat|kitten|tiger|leopard|panda|fox|deer|rabbit|turtle|koala|squirrel|puppy|elephant|frog|snail|butterfly|dragon/, "🐾"],
    [/astronaut|space|planet|galaxy|cosmic|comet|mars|rocket|orbit/, "🚀"], [/book|page|shelf|library|bookmark|paper|quill|reading|worm/, "📚"],
    [/science|atom|chemistry|biology|physics|lab|dna|flask|goggle/, "🔬"], [/math|formula|infinity|pi|protractor|grid/, "➗"],
    [/leaf|forest|banyan|nature|tree|garden|lotus/, "🌿"], [/sun|sunset|gold|golden|diya|lantern|ember|fire|flame/, "✨"],
    [/ocean|sea|wave|rain|monsoon|coral|river|water|bubble/, "🌊"], [/kite|freedom|tricolour|india|gopuram|sugarcane/, "🪁"],
    [/music|note/, "🎵"], [/code|terminal|robot|cyber/, "🤖"], [/map|globe|world|history|university/, "🗺️"],
    [/star|spark|aurora|lightning|neon|holographic|prism/, "🌟"], [/chalk|blackboard|whiteboard|school|class/, "✏️"],
  ];
  return matches.find(([pattern]) => pattern.test(name))?.[1] || fallback;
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
  const [filter, setFilter] = useState<CategoryFilter>("all");
  const [searchQuery, setSearchQuery] = useState("");
  const [sortBy, setSortBy] = useState<"featured" | "price-low" | "price-high" | "rarity-high" | "name">("featured");
  const [shopView, setShopView] = useState<"shop" | "inventory" | "mystery">("shop");
  const [confirmItem, setConfirmItem] = useState<ShopItem | null>(null);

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
        title: item.category === "xp_boost" ? "2× XP boost activated!" : `Unlocked: ${item.name}!`,
        description: item.category === "xp_boost"
          ? `Your boost is active through ${new Date(data.boost_ends_at).toLocaleString()}. Any active boost was extended.`
          : item.key === "streak_renew"
            ? "Your streak has been restored. You can renew once every 30 days."
          : `Spent ${Number(item.cost_xp).toLocaleString()} XP. Your earned-XP rank is unchanged.`,
      });
      if (item.category === "xp_boost") {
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

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3 space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <CardTitle className="flex items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
              <span className="grid h-7 w-7 place-items-center rounded-xl bg-amber-500/15 text-amber-600 dark:text-amber-400">
                <ShoppingBag className="h-4 w-4" />
              </span>
              <span>XP Perk Shop</span>
            </CardTitle>
              <p className="mt-1 max-w-2xl text-[11px] leading-relaxed text-muted-foreground">
              Rankings use XP earned. Shop purchases and cosmetics never change your rank; active 2× boosts double new XP earned.
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            {state.active_xp_2x_until && new Date(state.active_xp_2x_until).getTime() > Date.now() && (
              <Badge className="whitespace-nowrap border border-violet-500/30 bg-violet-500/15 text-[10px] font-black text-violet-700 dark:text-violet-300">
                <Zap className="mr-1 h-3 w-3" /> 2× XP active
              </Badge>
            )}
            <Badge variant="outline" className="text-[11px] font-bold gap-1">
              <Snowflake className="h-3 w-3 text-sky-500" />
              {state.streak_freezes}/2 Freezes
            </Badge>
            <Badge className="bg-amber-500/15 text-amber-700 dark:text-amber-300 border-amber-500/30 text-[11px] font-black tabular-nums">
              {Number(state.points).toLocaleString()} XP
            </Badge>
          </div>
        </div>

        <div role="group" aria-label="XP Shop views" className="grid grid-cols-3 gap-2 rounded-xl bg-muted/50 p-1">
          <button
            type="button"
            onClick={() => setShopView("shop")}
            aria-pressed={shopView === "shop"}
            className={`rounded-lg px-3 py-2 text-xs font-bold transition-colors ${shopView === "shop" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"}`}
          >
            Shop
          </button>
          <button
            type="button"
            onClick={() => setShopView("inventory")}
            aria-pressed={shopView === "inventory"}
            className={`rounded-lg px-3 py-2 text-xs font-bold transition-colors ${shopView === "inventory" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"}`}
          >
            My Inventory ({ownedItems.length})
          </button>
          <button
            type="button"
            onClick={() => setShopView("mystery")}
            aria-pressed={shopView === "mystery"}
            className={`rounded-lg px-2 py-2 text-xs font-bold transition-colors ${shopView === "mystery" ? "bg-background text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"}`}
          >
            Mystery Gift
          </button>
        </div>

        {shopView !== "mystery" && <div className="grid gap-2 sm:grid-cols-[minmax(0,1fr)_auto]">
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
        {shopView !== "mystery" && <div role="group" className="no-scrollbar flex gap-1.5 overflow-x-auto overscroll-x-contain pb-1" aria-label="Cosmetic categories">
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
        {shopView === "mystery" ? (
          <MysteryGiftSpin
            points={state.points}
            onReward={async () => {
              await load();
              onBalanceChanged?.();
            }}
          />
        ) : <>
        <div aria-live="polite" className="mb-2 text-[11px] text-muted-foreground">{visibleItems.length} {visibleItems.length === 1 ? "item" : "items"} {searchQuery ? `matching “${searchQuery}”` : shopView === "inventory" ? "in this view" : "available"}</div>
        <h3 className="mb-3 text-xs font-black uppercase tracking-wider text-muted-foreground">
          {shopView === "inventory" ? "Your Inventory" : "Available to Buy"}
        </h3>
        {visibleItems.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-border p-6 text-center text-sm text-muted-foreground">
            {shopView === "inventory" ? "Your inventory is empty. Buy an item from the Shop to see it here." : searchQuery ? `No items found for “${searchQuery}”. Try another search or category.` : "No items match this category."}
          </div>
        ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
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
          const Icon =
            item.category === "perk"
              ? Shield
              : item.category === "xp_boost"
              ? Zap
              : item.category === "frame"
              ? Sparkles
              : item.category === "name_style"
              ? Palette
              : Award;

          return (
            <article
              key={item.key}
              aria-labelledby={`xp-item-${item.key}`}
              aria-describedby={`xp-item-desc-${item.key}`}
              className={`flex flex-col justify-between gap-3 rounded-2xl border p-3.5 transition-all ${
                item.equipped ? "border-emerald-500/50 bg-emerald-500/5 shadow-sm" : `${rarity === "legendary" ? "border-amber-300/70 bg-amber-500/[0.035]" : "border-border/60 bg-muted/20"}`
              }`}
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <Badge variant="outline" aria-label={`${rarityName(rarity)} rarity`} className={`h-5 px-2 text-[9px] font-black uppercase tracking-wide ${rarityStyle}`}>
                    {rarityName(rarity)}
                  </Badge>
                  <span className="text-[9px] font-bold uppercase tracking-wide text-muted-foreground">{itemSlot.replaceAll("_", " ")}</span>
                </div>
                <div className="flex items-start gap-2.5">
                  <div
                    aria-hidden="true"
                    className={`grid h-12 w-12 shrink-0 place-items-center rounded-2xl bg-gradient-to-br from-background to-muted border border-border/60 text-xl shadow-inner ${frameClass}`}
                  >
                    {itemGlyph(item, SLOT_GLYPH[itemSlot] || "✨")}
                  </div>
                  <div className="min-w-0 flex-1">
                    <h3 id={`xp-item-${item.key}`} className={`text-sm font-bold leading-snug ${nameStyle || "text-foreground"}`}>
                      {item.name}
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
                    <span className="inline-flex max-w-full items-center gap-1 rounded-lg border border-border/60 bg-background/70 px-2 py-1 text-[10px] text-muted-foreground">
                      <span className="font-semibold">Profile style</span>
                      <span aria-hidden="true">·</span>
                      <span className="truncate font-bold text-foreground">{getCosmeticLabel(item.key)}</span>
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
                ) : item.owned ? (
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
    </Card>
  );
}
