export type TradeStatus = "pending" | "accepted" | "declined" | "cancelled" | "expired";
export type TradeScope = "all" | "incoming" | "outgoing" | "history";
export type TradeAction = "accept" | "decline" | "cancel";

export interface TradableFriend {
  id: string;
  first_name: string | null;
  last_name: string | null;
  student_class: string | null;
  avatar_url: string | null;
}

export interface TradableItem {
  purchase_id: string;
  item_key: string;
  name: string;
  category: string;
  cosmetic_slot: string;
  rarity: string;
  cost_xp: number;
  seasonal_note?: string | null;
  equipped: boolean;
  in_pending_trade: boolean;
  already_owned_by_target: boolean;
}

export interface TradeItemSnapshot {
  purchase_id: string;
  item_key: string;
  name: string;
  category: string;
  cosmetic_slot: string;
  rarity: string;
  cost_xp: number;
}

export interface FriendTrade {
  id: string;
  initiator_id: string;
  recipient_id: string;
  initiator_name: string;
  initiator_class: string | null;
  initiator_avatar: string | null;
  recipient_name: string;
  recipient_class: string | null;
  recipient_avatar: string | null;
  direction: "incoming" | "outgoing";
  is_gift: boolean;
  status: TradeStatus;
  offered_xp: number;
  requested_xp: number;
  message: string | null;
  expires_at: string;
  responded_at: string | null;
  created_at: string;
  offered_items: TradeItemSnapshot[];
  requested_items: TradeItemSnapshot[];
}

export interface FriendTradeListResponse {
  trades: FriendTrade[];
  incoming_pending: number;
  daily_used: number;
  daily_limit: number;
  max_xp_per_side: number;
  max_items_per_side: number;
}

export interface TradeRpcResult {
  ok: boolean;
  error?: string;
  trade_id?: string;
  is_gift?: boolean;
  status?: TradeStatus;
}

export interface CreateTradePayload {
  recipientId: string;
  offeredXp: number;
  requestedXp: number;
  offeredPurchaseIds: string[];
  requestedPurchaseIds: string[];
  message?: string;
}
