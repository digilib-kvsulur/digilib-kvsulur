import { supabase } from "@/integrations/supabase/client";
import type {
  CreateTradePayload,
  FriendTradeListResponse,
  TradableFriend,
  TradableItem,
  TradeAction,
  TradeRpcResult,
  TradeScope,
} from "./types";

const rpc = (supabase as any).rpc.bind(supabase) as (
  fn: string,
  args?: Record<string, unknown>
) => Promise<{ data: any; error: any }>;

export function formatFriendName(friend: Pick<TradableFriend, "first_name" | "last_name">): string {
  return [friend.first_name, friend.last_name].filter(Boolean).join(" ").trim() || "Friend";
}

export function friendlyTradeError(err: unknown): string {
  const message =
    typeof err === "string"
      ? err
      : err && typeof err === "object" && "message" in err
        ? String((err as { message: unknown }).message)
        : "";
  if (!message) return "Something went wrong. Please try again.";
  if (/does not exist|schema cache/i.test(message)) {
    return "Friend trading is not enabled on this database yet. Apply the friend trading migration first.";
  }
  return message;
}

export async function listTradableFriends(): Promise<TradableFriend[]> {
  const { data, error } = await rpc("friend_trade_list_friends");
  if (error) throw new Error(friendlyTradeError(error));
  return Array.isArray(data) ? (data as TradableFriend[]) : [];
}

export async function getTradableItems(
  ownerId?: string | null,
  counterpartyId?: string | null
): Promise<TradableItem[]> {
  const { data, error } = await rpc("friend_trade_get_tradable_items", {
    p_owner_id: ownerId ?? null,
    p_counterparty_id: counterpartyId ?? null,
  });
  if (error) throw new Error(friendlyTradeError(error));
  return Array.isArray(data) ? (data as TradableItem[]) : [];
}

export async function listFriendTrades(
  scope: TradeScope = "all",
  limit = 40
): Promise<FriendTradeListResponse> {
  const { data, error } = await rpc("friend_trade_list", {
    p_scope: scope,
    p_limit: limit,
  });
  if (error) throw new Error(friendlyTradeError(error));
  return (data || {
    trades: [],
    incoming_pending: 0,
    daily_used: 0,
    daily_limit: 5,
    max_xp_per_side: 1000,
    max_items_per_side: 3,
  }) as FriendTradeListResponse;
}

export async function createFriendTrade(payload: CreateTradePayload): Promise<TradeRpcResult> {
  const { data, error } = await rpc("friend_trade_create", {
    p_recipient_id: payload.recipientId,
    p_offered_xp: payload.offeredXp,
    p_requested_xp: payload.requestedXp,
    p_offered_purchase_ids: payload.offeredPurchaseIds,
    p_requested_purchase_ids: payload.requestedPurchaseIds,
    p_message: payload.message?.trim() || null,
  });
  if (error) throw new Error(friendlyTradeError(error));
  return data as TradeRpcResult;
}

export async function respondFriendTrade(
  tradeId: string,
  action: TradeAction
): Promise<TradeRpcResult> {
  const { data, error } = await rpc("friend_trade_respond", {
    p_trade_id: tradeId,
    p_action: action,
  });
  if (error) throw new Error(friendlyTradeError(error));
  return data as TradeRpcResult;
}

export const RARITY_BADGE_CLASS: Record<string, string> = {
  common: "border-slate-300 bg-slate-100 text-slate-700 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200",
  rare: "border-sky-300 bg-sky-50 text-sky-800 dark:border-sky-800 dark:bg-sky-950/50 dark:text-sky-200",
  epic: "border-violet-300 bg-violet-50 text-violet-800 dark:border-violet-800 dark:bg-violet-950/50 dark:text-violet-200",
  legendary: "border-amber-300 bg-amber-100 text-amber-900 dark:border-amber-700 dark:bg-amber-950/50 dark:text-amber-200",
  legacy: "border-zinc-300 bg-zinc-100 text-zinc-600 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-300",
};
