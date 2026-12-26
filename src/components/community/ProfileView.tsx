import { useEffect, useState } from "react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Card, CardContent } from "@/components/ui/card";
import {
  UserPlus, Check, X, Clock, UserCheck, UserX, Trophy, Flame, BookOpen,
  Sparkles, Award, MessageCircle, Heart, FileText, Users as UsersIcon
} from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { getUserActivityStats } from "@/lib/userActivityStatsCache";
import { RotationalWinnerBadge } from "@/components/rewards/RotationalWinnerBadge";
import { UserConnectionsDialog } from "./UserConnectionsDialog";
import { getCosmeticLabel, getFrameClass, getNameStyleClass, getTitleMeta } from "@/lib/cosmetics";
import { getCosmeticIcon, getCosmeticPalette, getXpShopIconSrc } from "@/lib/cosmeticIcons";

function nameOf(p: any) {
  return p ? `${p.first_name || ""} ${p.last_name || ""}`.trim() || p.username || "User" : "User";
}
function initials(p: any) {
  return nameOf(p).split(" ").map((n: string) => n[0]).join("").slice(0, 2).toUpperCase();
}

interface Props {
  userId: string;
  currentUserId: string;
  friendship?: any;
  onSend: (id: string) => void;
  onRespond: (id: string, status: string) => void;
  onRemove: (id: string) => void;
  onSelectUser?: (id: string) => void;
}

export const ProfileView = ({ userId: initialUserId, currentUserId, friendship: initialFriendship, onSend, onRespond, onRemove, onSelectUser }: Props) => {
  const [activeUserId, setActiveUserId] = useState(initialUserId);
  const [currentFriendship, setCurrentFriendship] = useState<any>(initialFriendship);
  const [connectionsDialogOpen, setConnectionsDialogOpen] = useState(false);
  const [connectionsTab, setConnectionsTab] = useState<"followers" | "following">("followers");
  const [profile, setProfile] = useState<any>(null);
  const [stats, setStats] = useState<any>(null);
  const [badges, setBadges] = useState<any[]>([]);
  const [posts, setPosts] = useState<any[]>([]);
  const [avatarUrl, setAvatarUrl] = useState<string | null>(null);
  const [cosmetics, setCosmetics] = useState<any>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    setActiveUserId(initialUserId);
    setCurrentFriendship(initialFriendship);
  }, [initialUserId, initialFriendship]);

  useEffect(() => {
    if (activeUserId !== initialUserId) {
      const checkFriendship = async () => {
        if (!currentUserId || !activeUserId || currentUserId === activeUserId) {
          setCurrentFriendship(null);
          return;
        }
        const { data } = await supabase
          .from("friendships")
          .select("*")
          .or(`and(requester_id.eq.${currentUserId},addressee_id.eq.${activeUserId}),and(requester_id.eq.${activeUserId},addressee_id.eq.${currentUserId})`)
          .maybeSingle();
        setCurrentFriendship(data || null);
      };
      checkFriendship();
    }
  }, [activeUserId, initialUserId, currentUserId]);

  const load = async () => {
    if (!activeUserId) return;
    setLoading(true);
    const [{ data: full }, { data: extraStats }, { data: allBadges }, { data: awards }, { data: userPosts }, actStats] = await Promise.all([
      supabase.rpc("get_public_profile_full", { _id: activeUserId }),
      supabase.rpc("get_public_profile_stats", { _id: activeUserId }),
      supabase.from("badges").select("id, name, icon_name, color, criteria_type, criteria_value, is_active").eq("is_active", true),
      supabase.from("badge_awards").select("badge_id").eq("user_id", activeUserId),
      supabase.rpc("get_public_posts_by_user", { _id: activeUserId, _limit: 20 }),
      getUserActivityStats(activeUserId),
    ]);
    const p: any = (full || [])[0] || null;
    const s: any = (extraStats || [])[0] || {};
    const act: any = actStats || {};
    setProfile(p);
    setStats({ ...p, ...s, ...act });
    try {
      const { data: cosmeticRows } = await (supabase as any).rpc("get_profiles_cosmetics", { p_user_ids: [activeUserId] });
      setCosmetics(Array.isArray(cosmeticRows) ? cosmeticRows[0] || null : null);
    } catch {
      setCosmetics(null);
    }
    
    const manualAwards = new Set((awards || []).map((a: any) => a.badge_id));
    const getStatValue = (type?: string) => {
      if (type === "points") return p?.points || 0;
      if (type === "books_read") return s?.books_read || 0;
      if (type === "quizzes_completed") return s?.quizzes || 0;
      if (type === "login_streak") return s?.current_streak || 0;
      if (type === "posts_count") return act?.posts_count || 0;
      if (type === "comments_count") return act?.comments_count || 0;
      if (type === "friends_count") return act?.friends_count || 0;
      if (type === "books_issued") return act?.books_issued || 0;
      if (type === "reviews_count") return act?.reviews_count || 0;
      return 0;
    };

    const unlockedBadges = (allBadges || []).filter((b: any) => {
      if (manualAwards.has(b.id)) return true;
      if (b.criteria_type === "manual" || !b.criteria_type) return false;
      return getStatValue(b.criteria_type) >= (b.criteria_value || 0);
    });

    setBadges(unlockedBadges);
    setPosts(userPosts || []);
    if (p?.avatar_url) {
      if (p.avatar_url.startsWith("http")) {
        setAvatarUrl(p.avatar_url);
      } else {
        const { data: pub } = supabase.storage.from("avatars").getPublicUrl(p.avatar_url);
        setAvatarUrl(pub?.publicUrl || null);
      }
    } else {
      setAvatarUrl(null);
    }
    setLoading(false);
  };

  useEffect(() => {
    load();
  }, [activeUserId]);

  if (loading || !profile) return <div className="p-10 text-center text-sm text-muted-foreground">Loading profile…</div>;

  const isSelf = activeUserId === currentUserId;
  const status = currentFriendship?.status;
  const iSent = currentFriendship?.requester_id === currentUserId;
  const activeCosmetics: Record<string, string> = cosmetics?.active_cosmetics || {};
  const frameClass = getFrameClass(cosmetics?.active_frame || activeCosmetics.frame);
  const nameStyleClass = getNameStyleClass(cosmetics?.active_name_style || activeCosmetics.name_style);
  const titleKey = cosmetics?.active_title || activeCosmetics.title;
  const titleMeta = getTitleMeta(titleKey);
  const displayedCosmetics = Object.entries(activeCosmetics).filter(([slot]) => !["frame", "title", "name_style"].includes(slot));

  return (
    <div className="max-h-[85vh] overflow-y-auto">
      {/* Profile Header – no overlapping banner */}
      <div className="px-6 pt-6 pb-4">
        <div className="flex items-center gap-4 mb-4">
          <Avatar className={`h-20 w-20 ring-4 ring-primary/20 shadow-lg shrink-0 ${frameClass}`}>
            {avatarUrl && <AvatarImage src={avatarUrl} />}
            <AvatarFallback className="gradient-primary text-primary-foreground font-bold text-2xl">{initials(profile)}</AvatarFallback>
          </Avatar>
          <div className="flex-1 grid grid-cols-3 gap-2 text-center">
            <StatBlock value={profile.posts_count} label="Posts" />
            <StatBlock
              value={profile.followers_count}
              label="Followers"
              clickable
              onClick={() => {
                setConnectionsTab("followers");
                setConnectionsDialogOpen(true);
              }}
            />
            <StatBlock
              value={profile.following_count}
              label="Following"
              clickable
              onClick={() => {
                setConnectionsTab("following");
                setConnectionsDialogOpen(true);
              }}
            />
          </div>
        </div>

        <DialogHeader className="text-left space-y-1 mb-3">
          <DialogTitle className="text-lg flex items-center gap-2 flex-wrap">
            <span className={nameStyleClass}>{nameOf(profile)}</span>
            <RotationalWinnerBadge userId={activeUserId} size="sm" />
            {titleMeta && <Badge variant="outline" className={`text-[10px] ${titleMeta.className}`}>{titleMeta.label}</Badge>}
          </DialogTitle>
          <div className="flex flex-wrap items-center gap-1.5">
            {profile.username && <span className="text-xs text-muted-foreground">@{profile.username}</span>}
            {profile.role && <Badge variant="secondary" className="capitalize text-[10px]">{profile.role}</Badge>}
            {profile.student_class && <Badge variant="outline" className="text-[10px]">Class {profile.student_class}</Badge>}
          </div>
          {profile.bio && <p className="text-sm text-foreground/80 pt-1">{profile.bio}</p>}
        </DialogHeader>

        {displayedCosmetics.length > 0 && (
          <div className="mb-4 rounded-xl border border-border/60 bg-muted/30 p-3">
            <p className="mb-2 text-[10px] font-bold uppercase tracking-wider text-muted-foreground">Equipped cosmetics</p>
            <div className="flex flex-wrap gap-2">
              {displayedCosmetics.map(([slot, key]) => {
                const label = getCosmeticLabel(key);
                const CosmeticIcon = getCosmeticIcon(key, slot);
                const iconSrc = getXpShopIconSrc(label, slot);
                const [iconColor, colorA, colorB] = getCosmeticPalette(key);
                return (
                  <span key={slot} role="img" aria-label={label} title={label} style={{ background: `linear-gradient(145deg, ${colorA}, ${colorB})`, borderColor: `${iconColor}75` }} className="inline-grid h-9 w-9 place-items-center overflow-hidden rounded-xl border-2 shadow-sm">
                    {iconSrc ? <img src={iconSrc} alt="" aria-hidden="true" loading="lazy" className="h-full w-full object-cover" /> : <CosmeticIcon aria-hidden="true" className="h-[18px] w-[18px]" style={{ color: iconColor }} strokeWidth={2} />}
                  </span>
                );
              })}
            </div>
          </div>
        )}

        {!isSelf && (
          <div className="mb-4">
            {(!currentFriendship || status === "rejected") && (
              <Button className="w-full" onClick={() => onSend(activeUserId)}>
                <UserPlus className="h-4 w-4 mr-2" />
                {status === "rejected" ? "Send Request Again" : "Follow / Add Friend"}
              </Button>
            )}
            {status === "pending" && iSent && <Button variant="outline" className="w-full" disabled><Clock className="h-4 w-4 mr-2" />Request Sent</Button>}
            {status === "pending" && !iSent && (
              <div className="flex gap-2">
                <Button className="flex-1" onClick={() => onRespond(activeUserId, "accepted")}><Check className="h-4 w-4 mr-2" />Accept</Button>
                <Button variant="outline" className="flex-1" onClick={() => onRespond(activeUserId, "rejected")}><X className="h-4 w-4 mr-2" />Decline</Button>
              </div>
            )}
            {status === "accepted" && (
              <div className="flex gap-2">
                <Badge className="flex-1 justify-center py-2 bg-green-600 text-sm"><UserCheck className="h-4 w-4 mr-2" />Following</Badge>
                <Button variant="outline" onClick={() => onRemove(activeUserId)}><UserX className="h-4 w-4" /></Button>
              </div>
            )}
          </div>
        )}

        <Tabs defaultValue="posts" className="space-y-3">
          <TabsList className="grid w-full grid-cols-3">
            <TabsTrigger value="posts" className="text-xs"><FileText className="h-3.5 w-3.5 mr-1" />Posts</TabsTrigger>
            <TabsTrigger value="stats" className="text-xs"><Trophy className="h-3.5 w-3.5 mr-1" />Stats</TabsTrigger>
            <TabsTrigger value="badges" className="text-xs"><Award className="h-3.5 w-3.5 mr-1" />Badges</TabsTrigger>
          </TabsList>

          <TabsContent value="posts" className="space-y-2">
            {posts.length === 0 ? (
              <p className="text-center py-10 text-sm text-muted-foreground">No posts yet.</p>
            ) : posts.map((p: any) => (
              <Card key={p.id} className="border-border/60">
                <CardContent className="p-3">
                  <p className="text-sm font-semibold">{p.title}</p>
                  <p className="text-xs text-foreground/80 mt-1 whitespace-pre-wrap line-clamp-4">{p.content}</p>
                  <div className="flex items-center gap-3 mt-2 text-xs text-muted-foreground">
                    <span className="flex items-center gap-1"><Heart className="h-3 w-3" />{p.likes_count}</span>
                    <span className="flex items-center gap-1"><MessageCircle className="h-3 w-3" />{p.comments_count}</span>
                    <span className="ml-auto">{new Date(p.created_at).toLocaleDateString()}</span>
                  </div>
                </CardContent>
              </Card>
            ))}
          </TabsContent>

          <TabsContent value="stats">
            <div className="grid grid-cols-4 gap-2">
              <BigStat icon={<Trophy className="h-4 w-4 text-yellow-500" />} value={profile.points || 0} label="Points" />
              <BigStat icon={<Flame className="h-4 w-4 text-orange-500" />} value={stats?.current_streak || 0} label="Streak" />
              <BigStat icon={<BookOpen className="h-4 w-4 text-blue-500" />} value={stats?.books_read || 0} label="Books" />
              <BigStat icon={<Sparkles className="h-4 w-4 text-purple-500" />} value={stats?.quizzes || 0} label="Quizzes" />
            </div>
            <div className="mt-3 rounded-md bg-muted/30 p-3 text-xs space-y-1">
              <p><span className="font-semibold">Longest streak:</span> {stats?.longest_streak || 0} days</p>
              <p><span className="font-semibold">Friends:</span> {profile.friends_count}</p>
            </div>
          </TabsContent>

          <TabsContent value="badges">
            {badges.length === 0 ? (
              <p className="text-center py-10 text-sm text-muted-foreground">No badges earned yet.</p>
            ) : (
              <div className="flex flex-wrap gap-1.5">
                {badges.map((b: any, i: number) => (
                  <Badge key={i} variant="secondary" className="text-xs"><Award className="h-3 w-3 mr-1" />{b.name}</Badge>
                ))}
              </div>
            )}
          </TabsContent>
        </Tabs>
      </div>

      <UserConnectionsDialog
        isOpen={connectionsDialogOpen}
        onClose={() => setConnectionsDialogOpen(false)}
        userId={activeUserId}
        userName={nameOf(profile)}
        initialTab={connectionsTab}
        currentUserId={currentUserId}
        onSelectUser={(newId) => {
          setActiveUserId(newId);
          onSelectUser?.(newId);
        }}
        onFollowChange={() => {
          load();
        }}
      />
    </div>
  );
};

function StatBlock({
  value,
  label,
  clickable,
  onClick,
}: {
  value: any;
  label: string;
  clickable?: boolean;
  onClick?: () => void;
}) {
  return (
    <div
      onClick={clickable ? onClick : undefined}
      className={`rounded-lg py-1.5 transition-all select-none ${
        clickable
          ? "cursor-pointer hover:bg-muted/70 active:scale-95 group hover:ring-1 hover:ring-indigo-500/20"
          : ""
      }`}
      role={clickable ? "button" : undefined}
      tabIndex={clickable ? 0 : undefined}
      onKeyDown={clickable ? (e) => e.key === "Enter" && onClick?.() : undefined}
      title={clickable ? `Click to see ${label.toLowerCase()}` : undefined}
    >
      <p className={`text-lg font-bold leading-none ${clickable ? "group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition-colors" : ""}`}>
        {value ?? 0}
      </p>
      <p className={`text-[10px] text-muted-foreground mt-1 ${clickable ? "group-hover:text-foreground font-semibold underline underline-offset-2 decoration-muted-foreground/30" : ""}`}>
        {label}
      </p>
    </div>
  );
}

function BigStat({ icon, value, label }: any) {
  return (
    <div className="rounded-lg bg-muted/40 p-2 text-center">
      <div className="flex justify-center mb-1">{icon}</div>
      <p className="text-lg font-bold leading-none">{value}</p>
      <p className="text-[9px] text-muted-foreground mt-1">{label}</p>
    </div>
  );
}
