import { useState, useEffect } from "react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Crown, Medal, Award, Trophy, Users } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { getAvatarUrl } from "@/lib/utils";
import { getCosmeticLabel, getFrameClass, getNameStyleClass, getTitleMeta } from "@/lib/cosmetics";
import { getCosmeticIcon, getCosmeticPalette, getXpShopIconSrc } from "@/lib/cosmeticIcons";

interface SchoolLeaderboardEntry {
  id: string;
  first_name: string;
  last_name: string;
  full_name: string;
  student_class: string;
  points: number;
  rank_points: number;
  rank: number;
  avatar_url?: string;
  active_frame?: string | null;
  active_title?: string | null;
  active_name_style?: string | null;
  active_cosmetics?: Record<string, string>;
}

interface SchoolLeaderboardProps {
  currentUserId?: string;
  onEntryClick?: (userId: string) => void;
  /** "monthly" = points earned this calendar month, "lifetime" = all-time total */
  period?: "monthly" | "lifetime";
  /** Restrict to a single class level (e.g. "8A"); omit for school-wide */
  classFilter?: string | null;
  /** Hide repeated class labels when the surrounding heading already names the class. */
  compactClassRows?: boolean;
}


const getRankIcon = (rank: number) => {
  switch (rank) {
    case 1: return <Crown className="h-5 w-5 text-yellow-500" />;
    case 2: return <Medal className="h-5 w-5 text-gray-400" />;
    case 3: return <Award className="h-5 w-5 text-amber-600" />;
    default: return <span className="text-sm font-bold text-muted-foreground">#{rank}</span>;
  }
};

const getRankBg = (rank: number) => {
  switch (rank) {
    case 1: return "from-yellow-50 to-amber-50 border-yellow-200 dark:from-yellow-950/20 dark:to-amber-950/20";
    case 2: return "from-gray-50 to-slate-50 border-gray-200 dark:from-gray-950/20 dark:to-slate-950/20";
    case 3: return "from-amber-50 to-orange-50 border-amber-200 dark:from-amber-950/20 dark:to-orange-950/20";
    default: return "";
  }
};

const SchoolLeaderboard = ({ currentUserId, onEntryClick, period = "lifetime", classFilter = null, compactClassRows = false }: SchoolLeaderboardProps) => {
  const [entries, setEntries] = useState<SchoolLeaderboardEntry[]>([]);
  const [loading, setLoading] = useState(true);
  const [currentUserRank, setCurrentUserRank] = useState<number | null>(null);
  const [schoolStats, setSchoolStats] = useState({ totalStudents: 0, totalPoints: 0, averagePoints: 0 });
  const { toast } = useToast();

  useEffect(() => { loadLeaderboard(); }, [currentUserId, period, classFilter]);

  const loadLeaderboard = async () => {
    setLoading(true);
    try {
      const { data: students, error } = await supabase.rpc('get_leaderboard_v2', {
        p_period: period,
        p_class: classFilter,
      });
      if (error) throw error;

      const validStudents = (students || []).filter((s: any) => s.first_name);
      const ranked: SchoolLeaderboardEntry[] = [];
      let currentRank = 1;
      validStudents.forEach((student: any, index: number) => {
        const pts = Number(student.points) || 0;
        const rankPoints = Number(student.rank_points) || 0;
        if (index > 0 && rankPoints !== Number(validStudents[index - 1].rank_points || 0)) currentRank = index + 1;
        const fullName = `${student.first_name || ""} ${student.last_name || ""}`.trim() || student.first_name || "Student";
        ranked.push({ ...student, full_name: fullName, points: pts, rank_points: rankPoints, rank: currentRank });
      });

      // Fetch equipped XP Shop cosmetics (rings, title tags, name colors) in one batch RPC
      if (ranked.length > 0) {
        try {
          const { data: cosmetics } = await (supabase as any).rpc("get_profiles_cosmetics", {
            p_user_ids: ranked.map((r) => r.id),
          });
          if (Array.isArray(cosmetics) && cosmetics.length > 0) {
            const byId = new Map(cosmetics.map((c: any) => [c.id, c]));
            for (const entry of ranked) {
              const c: any = byId.get(entry.id);
              if (c) {
                entry.active_frame = c.active_frame;
                entry.active_title = c.active_title;
                entry.active_name_style = c.active_name_style;
                entry.active_cosmetics = c.active_cosmetics || {};
              }
            }
          }
        } catch {
          // Gracefully ignore if cosmetics RPC not yet available
        }
      }
      setEntries(ranked);

      const totalStudents = ranked.length;
      const totalPoints = ranked.reduce((sum, e) => sum + e.points, 0);

      const { data: statsData } = await supabase.rpc('get_leaderboard_stats_v2', {
        p_period: period,
        p_class: classFilter,
      });
      const stats: any = Array.isArray(statsData) ? statsData[0] : statsData;
      if (stats) {
        setSchoolStats({
          totalStudents: Number(stats.total_students) || 0,
          totalPoints: Number(stats.total_points) || 0,
          averagePoints: Math.round(Number(stats.average_points)) || 0
        });
      } else {
        setSchoolStats({ totalStudents, totalPoints, averagePoints: totalStudents > 0 ? Math.round(totalPoints / totalStudents) : 0 });
      }

      if (currentUserId) {
        const userEntry = ranked.find(e => e.id === currentUserId);
        setCurrentUserRank(userEntry?.rank || null);
      }
    } catch (error) {
      console.error('Error loading school leaderboard:', error);
      toast({ title: "Error", description: "Failed to load leaderboard", variant: "destructive" });
    } finally { setLoading(false); }

  };

  if (loading) return <div className="flex items-center justify-center p-8"><div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary" /></div>;

  const topThree = entries.slice(0, 3);
  const others = entries.slice(3);

  return (
    <div className="space-y-4">
      <p className="rounded-xl border border-primary/15 bg-primary/5 px-3 py-2 text-xs text-muted-foreground">
        Rankings are based on XP earned. Buying or equipping XP Shop items does not change your standing.
      </p>
      {/* Stats Summary Row */}
      <div className={`grid grid-cols-2 ${currentUserRank ? "md:grid-cols-4" : "md:grid-cols-3"} gap-4 mb-2`}>
        {currentUserRank && (
          <div className="relative col-span-2 flex flex-col justify-between overflow-hidden rounded-2xl border border-border/70 bg-muted/40 p-5 text-foreground shadow-sm md:col-span-1">
            <Trophy className="absolute -bottom-4 -right-4 h-24 w-24 rotate-12 text-primary/10" />
            <div className="relative z-10">
              <p className="mb-1 text-xs font-semibold uppercase tracking-wider text-muted-foreground">Your Rank</p>
              <h3 className="text-4xl font-extrabold tracking-tight text-foreground">#{currentUserRank}</h3>
            </div>
            <div className="relative z-10 mt-4 inline-flex self-start rounded-full border border-border bg-background/80 px-3 py-1 text-[11px] font-semibold text-muted-foreground shadow-sm">
              School Leaderboard
            </div>
          </div>
        )}
        
        <div className="rounded-2xl p-4 bg-card border border-border/60 shadow-sm flex flex-col justify-center items-center text-center transition-all hover:shadow-md hover:border-primary/20">
          <div className="w-10 h-10 rounded-full bg-blue-500/10 flex items-center justify-center mb-3">
            <Users className="h-5 w-5 text-blue-500" />
          </div>
          <h3 className="text-2xl font-bold text-foreground">{schoolStats.totalStudents.toLocaleString()}</h3>
          <p className="text-xs text-muted-foreground font-medium mt-1">Total Students</p>
        </div>
        
        <div className="rounded-2xl p-4 bg-card border border-border/60 shadow-sm flex flex-col justify-center items-center text-center transition-all hover:shadow-md hover:border-emerald-500/20">
          <div className="w-10 h-10 rounded-full bg-emerald-500/10 flex items-center justify-center mb-3">
            <Award className="h-5 w-5 text-emerald-500" />
          </div>
          <h3 className="text-2xl font-bold text-foreground">{schoolStats.totalPoints.toLocaleString()}</h3>
          <p className="text-xs text-muted-foreground font-medium mt-1">Total Points</p>
        </div>
        
        <div className="rounded-2xl p-4 bg-card border border-border/60 shadow-sm flex flex-col justify-center items-center text-center transition-all hover:shadow-md hover:border-amber-500/20">
          <div className="w-10 h-10 rounded-full bg-amber-500/10 flex items-center justify-center mb-3">
            <Medal className="h-5 w-5 text-amber-500" />
          </div>
          <h3 className="text-2xl font-bold text-foreground">{schoolStats.averagePoints.toLocaleString()}</h3>
          <p className="text-xs text-muted-foreground font-medium mt-1">Class Average</p>
        </div>
      </div>

      {/* Top 3 podium */}
      {topThree.length > 0 && (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          {topThree.map((entry) => {
            const titleMeta = getTitleMeta(entry.active_title);
            const nameStyle = getNameStyleClass(entry.active_name_style);
            const frameClass = getFrameClass(entry.active_frame);
            const frameCosmeticSrc = entry.active_frame ? getXpShopIconSrc(getCosmeticLabel(entry.active_frame), "frame") : null;
            const equippedAvatar = entry.active_cosmetics?.avatar;
            const equippedAvatarSrc = equippedAvatar ? getXpShopIconSrc(getCosmeticLabel(equippedAvatar), "avatar") : null;
            const companionKey = entry.active_cosmetics?.companion;
            const companionSrc = companionKey ? getXpShopIconSrc(getCosmeticLabel(companionKey), "companion") : null;
            return (
              <div
                key={entry.id}
                onClick={() => onEntryClick?.(entry.id)}
                className={`relative p-4 rounded-xl border bg-gradient-to-b transition-all hover:shadow-md ${getRankBg(entry.rank)} ${
                  entry.id === currentUserId ? 'ring-2 ring-primary' : ''
                } ${onEntryClick ? 'cursor-pointer' : ''}`}
              >
                <div className="text-center">
                  <div className="flex justify-center mb-2">{getRankIcon(entry.rank)}</div>
                  <div className="relative mx-auto mb-2 h-12 w-12">
                    <Avatar className={`h-12 w-12 ${frameClass}`}>
                      {(equippedAvatarSrc || entry.avatar_url) && <AvatarImage src={equippedAvatarSrc || getAvatarUrl(entry.avatar_url)} className="object-cover" />}
                      <AvatarFallback className="bg-primary/10 text-primary font-semibold text-sm">
                        {entry.first_name.charAt(0)}
                      </AvatarFallback>
                    </Avatar>
                    {frameCosmeticSrc && <img src={frameCosmeticSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute -inset-1 z-10 h-14 w-14 object-contain" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
                    {companionSrc && <span className="absolute -bottom-1 -right-3 z-10 grid h-7 w-7 place-items-center overflow-hidden rounded-full border-2 border-background bg-background shadow-sm" title={getCosmeticLabel(companionKey)}><img src={companionSrc} alt={`${getCosmeticLabel(companionKey)} companion`} loading="lazy" className="h-full w-full object-cover" /></span>}
                  </div>
                  <h4 className={`break-words text-sm font-semibold ${nameStyle || "text-foreground"}`}>{entry.full_name}</h4>
                  {titleMeta && (
                    <div className="mt-1 flex justify-center">
                      <span className={`inline-flex items-center rounded-full border px-2 py-0.5 text-[10px] font-bold ${titleMeta.className}`}>
                        {titleMeta.label}
                      </span>
                    </div>
                  )}
                  {entry.active_cosmetics && Object.entries(entry.active_cosmetics).filter(([slot]) => !["frame", "title", "name_style"].includes(slot)).length > 0 && (
                    <div className="mt-1.5 flex flex-wrap justify-center gap-1">
                      {Object.entries(entry.active_cosmetics).filter(([slot]) => !["frame", "title", "name_style"].includes(slot)).slice(0, 2).map(([slot, key]) => (
                        (() => {
                          const CosmeticIcon = getCosmeticIcon(key, slot);
                          const label = getCosmeticLabel(key);
                          const iconSrc = getXpShopIconSrc(label, slot);
                          const [iconColor, colorA, colorB] = getCosmeticPalette(key);
                          return (
                            <span key={slot} role="img" aria-label={label} title={label} style={{ color: iconColor, background: `linear-gradient(145deg, ${colorA}, ${colorB})`, borderColor: `${iconColor}75`, boxShadow: `0 4px 10px -7px ${iconColor}cc` }} className="relative inline-grid h-8 w-8 place-items-center rounded-xl border-2 shadow-sm transition-transform hover:-translate-y-0.5 hover:scale-105">
                              <CosmeticIcon aria-hidden="true" className="absolute h-[18px] w-[18px]" strokeWidth={2} />
                              {iconSrc && <img src={iconSrc} alt="" aria-hidden="true" loading="lazy" className="relative h-full w-full rounded-[inherit] object-cover" />}
                            </span>
                          );
                        })()
                      ))}
                    </div>
                  )}
                  {!compactClassRows && <p className="mt-1 text-xs text-muted-foreground">Class {entry.student_class}</p>}
                  <p className="text-xl font-bold text-primary mt-1.5 tabular-nums">{entry.points.toLocaleString()}</p>
                  <p className="text-[11px] text-muted-foreground">points</p>
                  {entry.id === currentUserId && <Badge variant="secondary" className="mt-2 text-[11px]">You</Badge>}
                </div>
              </div>
            );
          })}
        </div>
      )}

      {/* Others */}
      {others.length > 0 && (
        <div className="rounded-xl border border-border/50 overflow-hidden divide-y divide-border/30">
          {compactClassRows && <div className="px-4 pb-1 pt-3 text-right text-[10px] font-semibold uppercase tracking-wide text-muted-foreground">Points</div>}
          {others.map((entry) => {
            const titleMeta = getTitleMeta(entry.active_title);
            const nameStyle = getNameStyleClass(entry.active_name_style);
            const frameClass = getFrameClass(entry.active_frame);
            const frameCosmeticSrc = entry.active_frame ? getXpShopIconSrc(getCosmeticLabel(entry.active_frame), "frame") : null;
            const equippedAvatar = entry.active_cosmetics?.avatar;
            const equippedAvatarSrc = equippedAvatar ? getXpShopIconSrc(getCosmeticLabel(equippedAvatar), "avatar") : null;
            const companionKey = entry.active_cosmetics?.companion;
            const companionSrc = companionKey ? getXpShopIconSrc(getCosmeticLabel(companionKey), "companion") : null;
            return (
              <div
                key={entry.id}
                onClick={() => onEntryClick?.(entry.id)}
                className={`flex items-center gap-3 px-3 sm:px-4 py-3 transition-all hover:bg-muted/30 ${
                  entry.id === currentUserId ? 'bg-primary/5 border-l-2 border-l-primary' : ''
                } ${onEntryClick ? 'cursor-pointer' : ''}`}
              >
                <div className="w-7 flex items-center justify-center shrink-0">{getRankIcon(entry.rank)}</div>
                <div className="relative h-9 w-9 shrink-0">
                  <Avatar className={`h-9 w-9 ${frameClass}`}>
                    {(equippedAvatarSrc || entry.avatar_url) && <AvatarImage src={equippedAvatarSrc || getAvatarUrl(entry.avatar_url)} className="object-cover" />}
                    <AvatarFallback className="bg-muted text-muted-foreground text-xs">{entry.first_name.charAt(0)}</AvatarFallback>
                  </Avatar>
                  {frameCosmeticSrc && <img src={frameCosmeticSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute -inset-1 z-10 h-11 w-11 object-contain" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
                  {companionSrc && <span className="absolute -bottom-1 -right-2 z-10 grid h-5 w-5 place-items-center overflow-hidden rounded-full border border-background bg-background shadow-sm" title={getCosmeticLabel(companionKey)}><img src={companionSrc} alt={`${getCosmeticLabel(companionKey)} companion`} loading="lazy" className="h-full w-full object-cover" /></span>}
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex flex-wrap items-center gap-1.5">
                    <span className={`text-sm font-medium truncate ${nameStyle || "text-foreground"}`}>{entry.full_name}</span>
                    {titleMeta && (
                      <span className={`inline-flex items-center rounded-full border px-1.5 py-0 text-[9px] font-bold leading-4 ${titleMeta.className}`}>
                        {titleMeta.label}
                      </span>
                    )}
                    {entry.active_cosmetics && Object.entries(entry.active_cosmetics).filter(([slot]) => !["frame", "title", "name_style"].includes(slot)).slice(0, 1).map(([slot, key]) => (
                      (() => {
                        const CosmeticIcon = getCosmeticIcon(key, slot);
                        const label = getCosmeticLabel(key);
                        const iconSrc = getXpShopIconSrc(label, slot);
                        const [iconColor, colorA, colorB] = getCosmeticPalette(key);
                        return (
                          <span key={slot} role="img" aria-label={label} title={label} style={{ color: iconColor, background: `linear-gradient(145deg, ${colorA}, ${colorB})`, borderColor: `${iconColor}75` }} className="relative inline-grid h-7 w-7 shrink-0 place-items-center rounded-xl border-2 shadow-sm transition-transform hover:-translate-y-0.5 hover:scale-105">
                            <CosmeticIcon aria-hidden="true" className="absolute h-4 w-4" strokeWidth={2} />
                            {iconSrc && <img src={iconSrc} alt="" aria-hidden="true" loading="lazy" className="relative h-full w-full rounded-[inherit] object-cover" />}
                          </span>
                        );
                      })()
                    ))}
                    {entry.id === currentUserId && <Badge variant="secondary" className="text-[10px] px-1.5">You</Badge>}
                  </div>
                  {!compactClassRows && <p className="text-xs text-muted-foreground">Class {entry.student_class}</p>}
                </div>
                <div className="text-right shrink-0 tabular-nums">
                  <span className="text-sm font-bold text-primary">{entry.points.toLocaleString()}</span>
                  {!compactClassRows && <p className="text-[10px] text-muted-foreground">pts</p>}
                </div>
              </div>
            );
          })}
        </div>
      )}

      {entries.length === 0 && (
        <div className="text-center py-12">
          <Users className="h-12 w-12 text-muted-foreground/30 mx-auto mb-4" />
          <h3 className="text-base font-medium text-foreground mb-1">No students found</h3>
          <p className="text-sm text-muted-foreground">No approved students for the leaderboard yet.</p>
        </div>
      )}
    </div>
  );
};

export default SchoolLeaderboard;
