import { useState, useMemo, useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { useToast } from "@/hooks/use-toast";
import { FEATURE_FLAGS } from "@/config/featureFlags";
import { getAvatarUrl, formatCompactNumber } from "@/lib/utils";
import { fetchCatalogTitleCount } from "@/lib/libraryStats";
import LevelProgress from "./LevelProgress";
import LoginStreakCard from "./LoginStreakCard";
import Recommendations from "./Recommendations";
import ClassCompetitions from "@/components/student/ClassCompetitions";
import { UpcomingQuizLeagueCard } from "@/components/quiz/UpcomingQuizLeagueCard";
import { LiveQuizAlert } from "@/components/quiz/LiveQuizAlert";
import type { LearningTarget } from "@/features/learning/types";
import StudentReadingAssignments from "@/components/student/StudentReadingAssignments";
import StudyResumeCard, { type StudyChapterTarget } from "@/components/student/StudyResumeCard";
import { getCosmeticLabel, getFrameClass, getNameStyleClass, getTitleMeta } from "@/lib/cosmetics";
import { getCosmeticIcon, getCosmeticPalette, getCosmeticThemeColor, getXpShopIconSrc } from "@/lib/cosmeticIcons";
import {
  BookOpen, Brain, Target, Award, Zap, Trophy, TrendingUp, Sparkles,
  Calendar, CalendarDays, Gamepad2, Timer, FileText, BookCheck, Users,
  UserPlus, Copy, Bug, Palette, AlertTriangle, ChevronRight, Compass,
  CheckCircle2, Medal, Network, MessageSquare, Flame, ArrowUpRight,
  Sun, Moon, Check, MapPin, Share2, Shield, ShoppingBag
} from "lucide-react";

export interface OverviewProps {
  user: any;
  classRank: number | string;
  pendingFines?: number;
  streakData?: {
    loading?: boolean;
    currentStreak: number;
    longestStreak: number;
    totalLoginDays: number;
  };
  checkAuth?: () => void;
  currentBooksCount?: number;
  quizResultsCount?: number;
  monthlyBooksRead?: number;
  schoolReadingGoal?: number;
  badgesEarnedCount?: number;
  recentActivities?: any[];
  pendingFriendRequests?: any[];
  handleRespondFriendRequest?: (id: string, action: "accepted" | "rejected") => Promise<void>;
  bountyVisible?: boolean;
  activeBounty?: any;
  libraryMapVisible?: boolean;
  capsuleEnabled?: boolean;
  setShowMemoryCapsule?: (show: boolean) => void;
  handleJoinQuizLeague?: (session: any) => Promise<void>;
  setActiveTab: (tab: any) => void;
  onResumeChapter?: (target: StudyChapterTarget) => void;
  onOpenLearning?: (target: LearningTarget) => void;
}

export default function Overview({
  user,
  classRank = "N/A",
  pendingFines = 0,
  streakData,
  checkAuth,
  currentBooksCount = 0,
  quizResultsCount = 0,
  monthlyBooksRead = 0,
  schoolReadingGoal = 3,
  badgesEarnedCount = 0,
  recentActivities = [],
  pendingFriendRequests = [],
  handleRespondFriendRequest,
  bountyVisible = false,
  activeBounty = null,
  libraryMapVisible = false,
  capsuleEnabled = false,
  setShowMemoryCapsule,
  handleJoinQuizLeague,
  setActiveTab,
  onResumeChapter,
}: OverviewProps) {
  const navigate = useNavigate();
  const { toast } = useToast();
  const [copiedLink, setCopiedLink] = useState(false);
  const [catalogTitleCount, setCatalogTitleCount] = useState<number | null>(null);

  useEffect(() => {
    fetchCatalogTitleCount()
      .then((count) => {
        if (count) setCatalogTitleCount(count);
      })
      .catch(() => {});
  }, []);

  // Time-aware greeting & contextual icon
  const { greeting, timeIcon: TimeIcon } = useMemo(() => {
    const hour = new Date().getHours();
    if (hour < 12) return { greeting: "Good morning", timeIcon: Sun };
    if (hour < 17) return { greeting: "Good afternoon", timeIcon: Sun };
    return { greeting: "Good evening", timeIcon: Moon };
  }, []);

  // Student full display name: first_name + last_name
  const fullName = useMemo(() => {
    if (!user) return "Scholar";
    const firstName = (user.first_name || "").trim();
    const lastName = (user.last_name || "").trim();
    const name = `${firstName} ${lastName}`.trim();
    const displayName = name || user.name || "Scholar";
    return displayName === displayName.toLocaleUpperCase()
      ? displayName.toLocaleLowerCase().replace(/(^|\s)\p{L}/gu, (letter) => letter.toLocaleUpperCase())
      : displayName;
  }, [user?.first_name, user?.last_name, user?.name]);
  const activeCosmetics = Object.entries(user?.active_cosmetics || {})
    .filter(([slot, key]) => Boolean(key) && !["frame", "title", "name_style"].includes(slot));
  const cosmeticKey = (slot: string) => user?.active_cosmetics?.[slot] as string | undefined;
  const cosmeticArt = (slot: string) => cosmeticKey(slot) ? getXpShopIconSrc(cosmeticKey(slot)!, slot) : null;
  const avatarCosmeticSrc = cosmeticArt("avatar");
  const frameCosmeticSrc = cosmeticArt("frame") || (user?.active_frame ? getXpShopIconSrc(user.active_frame, "frame") : null);
  const companionCosmeticSrc = cosmeticArt("companion");
  const bannerCosmeticSrc = cosmeticArt("banner");
  const cardBackgroundSrc = cosmeticArt("card_background");
  const entryEffectSrc = cosmeticArt("entry_effect");
  const themeColor = getCosmeticThemeColor(cosmeticKey("theme"));

  // Format relative time helper
  const formatTimeAgo = (dateStr: string) => {
    if (!dateStr) return "Recently";
    const sec = Math.floor((Date.now() - new Date(dateStr).getTime()) / 1000);
    if (isNaN(sec) || sec < 60) return "Just now";
    if (sec < 3600) return `${Math.floor(sec / 60)}m ago`;
    if (sec < 86400) return `${Math.floor(sec / 3600)}h ago`;
    return `${Math.floor(sec / 86400)}d ago`;
  };

  // Referral link
  const inviteCodeOrAdm = user?.invite_code || user?.admission_number || "";
  const inviteLink = inviteCodeOrAdm
    ? `https://dlms.kvsulur.in/invite/${inviteCodeOrAdm}`
    : "https://dlms.kvsulur.in/invite";

  const handleCopyInvite = () => {
    navigator.clipboard.writeText(inviteLink);
    setCopiedLink(true);
    toast({
      title: "Invite Link Copied! 📋",
      description: "Share it with classmates to earn +250 XP.",
    });
    setTimeout(() => setCopiedLink(false), 2500);
  };

  const handleWhatsAppShare = () => {
    const msg = encodeURIComponent(
      `📚 Hey! Join DLMS (Digital Library PM SHRI KV AFS Sulur) with my link:\n${inviteLink}\n\nSign in with your student credentials to earn XP & badges! 🎉`
    );
    window.open(`https://wa.me/?text=${msg}`, "_blank", "noopener,noreferrer");
  };

  // Goal percentage
  const goalPercentage = Math.min(
    100,
    Math.round((monthlyBooksRead / (schoolReadingGoal || 1)) * 100)
  );

  // Activity styling helper
  const getActivityStyle = (type: string) => {
    switch (type) {
      case "book":
        return { icon: BookOpen, color: "text-blue-500", bg: "bg-blue-500/10" };
      case "quiz":
        return { icon: Brain, color: "text-purple-500", bg: "bg-purple-500/10" };
      case "reading":
        return { icon: Medal, color: "text-emerald-500", bg: "bg-emerald-500/10" };
      case "study":
        return { icon: Timer, color: "text-teal-500", bg: "bg-teal-500/10" };
      case "game":
        return { icon: Gamepad2, color: "text-indigo-500", bg: "bg-indigo-500/10" };
      default:
        return { icon: Sparkles, color: "text-amber-500", bg: "bg-amber-500/10" };
    }
  };

  // Curated Primary Launchpad Hubs
  const primaryHubs = [
    {
      id: "catalog",
      label: "Books Catalog",
      description: "Browse 5,000+ library titles",
      icon: Compass,
      badge: "BROWSE",
      color: "text-indigo-500",
      bg: "bg-indigo-500/10 hover:bg-indigo-500/15",
      border: "hover:border-indigo-500/30",
      action: () => setActiveTab("catalog"),
    },
    {
      id: "ncert",
      label: "Study by Subject",
      description: "NCERT books and chapter resources",
      icon: BookOpen,
      badge: "STUDY",
      color: "text-sky-500",
      bg: "bg-sky-500/10 hover:bg-sky-500/15",
      border: "hover:border-sky-500/30",
      action: () => setActiveTab("study-resources"),
    },
    {
      id: "quizzes",
      label: "Daily Quizzes",
      description: "Compete in live quiz leagues",
      icon: Brain,
      badge: "LIVE XP",
      color: "text-purple-500",
      bg: "bg-purple-500/10 hover:bg-purple-500/15",
      border: "hover:border-purple-500/30",
      action: () => setActiveTab("quizzes"),
    },
    {
      id: "portfolio",
      label: "My Portfolio",
      description: "Reading logs & achievements",
      icon: FileText,
      badge: null,
      color: "text-rose-500",
      bg: "bg-rose-500/10 hover:bg-rose-500/15",
      border: "hover:border-rose-500/30",
      action: () => setActiveTab("portfolio"),
    },
    {
      id: "study",
      label: "Study Tracker",
      description: "Focus timer & session notes",
      icon: Timer,
      badge: null,
      color: "text-emerald-500",
      bg: "bg-emerald-500/10 hover:bg-emerald-500/15",
      border: "hover:border-emerald-500/30",
      action: () => setActiveTab("study"),
    },
    {
      id: "games",
      label: "Games Corner",
      description: "Chess, wordle & library quests",
      icon: Gamepad2,
      badge: null,
      color: "text-amber-500",
      bg: "bg-amber-500/10 hover:bg-amber-500/15",
      border: "hover:border-amber-500/30",
      action: () => setActiveTab("games"),
    },
    {
      id: "events",
      label: "Library Events",
      description: "Workshops, fairs & meets",
      icon: CalendarDays,
      badge: null,
      color: "text-pink-500",
      bg: "bg-pink-500/10 hover:bg-pink-500/15",
      border: "hover:border-pink-500/30",
      action: () => setActiveTab("events"),
    },
    {
      id: "certificates",
      label: "Certificates Vault",
      description: "Official library merit honors",
      icon: Award,
      badge: null,
      color: "text-teal-500",
      bg: "bg-teal-500/10 hover:bg-teal-500/15",
      border: "hover:border-teal-500/30",
      action: () => setActiveTab("certificates"),
    },
  ];

  // Secondary Quick Navigation Chips
  const secondaryQuickChips = [
    { label: "Book Issued Hub", tab: "issued", icon: BookCheck },
    ...(FEATURE_FLAGS.communityAndFriendsChat ? [
      { label: "Community Forum", tab: "community", icon: Users },
      { label: "Classmates Network", tab: "network", icon: Network },
      { label: "Friends Chat", tab: "chat", icon: MessageSquare },
    ] : []),
    ...(libraryMapVisible ? [{ label: "Library Map", tab: "locator", icon: MapPin }] : []),
    { label: "Study", tab: "study-resources", icon: FileText },
  ];

  // Check if any secondary campaigns are active
  const hasWrapActive = Boolean(capsuleEnabled && setShowMemoryCapsule);
  const hasBountyActive = Boolean(
    bountyVisible &&
    activeBounty?.is_active &&
    activeBounty?.ends_at &&
    new Date(activeBounty.ends_at).getTime() > Date.now()
  );
  const hasSecondaryCampaigns = hasWrapActive || hasBountyActive;

  // Monthly Capsule Data
  const nowDate = new Date();
  const isWrapFirst7Days = nowDate.getDate() <= 7;
  const wrapPrevMonth = new Date(nowDate.getFullYear(), nowDate.getMonth() - 1, 1).toLocaleString("default", { month: "long" });
  const bannerMonth = isWrapFirst7Days ? wrapPrevMonth : nowDate.toLocaleString("default", { month: "long" });

  // Reusable Invite Component
  const InviteCard = () => (
    <div className="rounded-2xl sm:rounded-3xl border border-violet-500/20 bg-gradient-to-b from-violet-500/[0.04] via-card to-card p-4 sm:p-5 shadow-sm hover:border-violet-500/40 hover:shadow-md transition-all duration-200 space-y-3.5">
      {/* Top Header: Icon + Title + XP Badge */}
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-3 min-w-0">
          <div className="w-10 h-10 rounded-xl sm:rounded-2xl bg-violet-500/10 border border-violet-500/20 text-violet-600 dark:text-violet-400 flex items-center justify-center shrink-0">
            <UserPlus className="h-5 w-5" />
          </div>
          <div className="min-w-0">
            <h4 className="text-sm sm:text-base font-bold text-foreground">
              Invite Classmates
            </h4>
            <p className="text-xs text-muted-foreground">
              Invite friends to earn +250 XP
            </p>
          </div>
        </div>
        <span className="shrink-0 inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-black bg-amber-500/10 text-amber-700 dark:text-amber-400 border border-amber-500/20">
          <Sparkles className="h-3.5 w-3.5 text-amber-500" /> +250 XP
        </span>
      </div>

      {/* Action Buttons: 2 Equal-Width Prominent Buttons */}
      <div className="grid grid-cols-2 gap-2.5 pt-0.5">
        <Button
          onClick={handleCopyInvite}
          className="h-10.5 sm:h-11 rounded-xl text-xs sm:text-sm font-bold bg-violet-600 hover:bg-violet-700 text-white gap-2 shadow-xs active:scale-[0.98]"
        >
          {copiedLink ? <Check className="h-4 w-4" /> : <Copy className="h-4 w-4" />}
          <span>{copiedLink ? "Copied!" : "Copy Link"}</span>
        </Button>

        <Button
          variant="outline"
          onClick={handleWhatsAppShare}
          className="h-10.5 sm:h-11 rounded-xl text-xs sm:text-sm font-bold border-2 border-emerald-500/40 text-emerald-600 dark:text-emerald-400 hover:bg-emerald-500/10 gap-2 active:scale-[0.98]"
        >
          <Share2 className="h-4 w-4" />
          <span>WhatsApp</span>
        </Button>
      </div>
    </div>
  );

  const keyMetrics = (
    <div className="grid grid-cols-3 gap-2 sm:gap-3">
      {[
        {
          id: "quizzes",
          icon: Brain,
          tint: "bg-purple-500/10 text-purple-600 dark:text-purple-400",
          value: quizResultsCount,
          label: "Quizzes",
          onClick: () => setActiveTab("quizzes"),
        },
        {
          id: "badges",
          icon: Award,
          tint: "bg-amber-500/10 text-amber-600 dark:text-amber-400",
          value: badgesEarnedCount,
          label: "Badges",
          onClick: () => setActiveTab("badges"),
        },
        {
          id: "books",
          icon: BookOpen,
          tint: "bg-blue-500/10 text-blue-600 dark:text-blue-400",
          value: currentBooksCount,
          label: "Books",
          onClick: () => setActiveTab("issued"),
        },
      ].map((metric) => {
        const Icon = metric.icon;
        return (
          <button
            key={metric.id}
            type="button"
            onClick={metric.onClick}
            className="group flex min-w-0 items-center justify-between gap-2 rounded-xl border border-border/70 bg-card px-2 py-2 text-left shadow-xs transition-all duration-150 hover:border-border hover:shadow-sm active:scale-[0.98] sm:px-3"
          >
            <span className="flex min-w-0 items-center gap-2">
              <span className={`grid h-7 w-7 shrink-0 place-items-center rounded-lg ${metric.tint}`}>
                <Icon className="h-3.5 w-3.5" />
              </span>
              <span className="min-w-0">
                <span className="block text-lg sm:text-xl font-black leading-none tracking-tight text-foreground tabular-nums">{metric.value}</span>
                <span className="mt-0.5 block text-[11px] font-semibold text-muted-foreground">{metric.label}</span>
              </span>
            </span>
            <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground/50 transition-transform duration-150 group-hover:translate-x-0.5" />
          </button>
        );
      })}
    </div>
  );

  return (
    <div className="space-y-4 sm:space-y-6 w-full min-w-0 max-w-full pb-6">
      {/* 1. URGENT NOTIFICATIONS BAR (Fines) */}
      {pendingFines > 0 && (
        <div
          onClick={() => setActiveTab("issued")}
          className="flex items-center justify-between gap-3 rounded-2xl border border-rose-200 border-l-4 border-l-rose-600 bg-card p-3.5 sm:px-4 sm:py-3 shadow-xs transition-colors hover:bg-muted/40 cursor-pointer dark:border-rose-900 dark:border-l-rose-500"
        >
          <div className="flex items-center gap-3 min-w-0">
            <div className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-rose-600 text-white">
              <AlertTriangle className="h-4 w-4" />
            </div>
            <div className="min-w-0">
              <p className="text-xs sm:text-sm font-bold text-foreground truncate">
                {pendingFines} overdue book fine{pendingFines > 1 ? "s" : ""}
              </p>
              <p className="text-xs text-muted-foreground truncate">
                View issued books & clear dues
              </p>
            </div>
          </div>
          <Button
            size="sm"
            variant="destructive"
            className="shrink-0 h-8 px-3 text-xs rounded-lg font-semibold"
          >
            <span>Resolve</span>
            <ChevronRight className="h-3.5 w-3.5 ml-1" />
          </Button>
        </div>
      )}

      {/* 2. CLEAN SOLID HERO CARD */}
      <div className="relative isolate overflow-hidden rounded-2xl border border-slate-700 bg-slate-900 p-3.5 text-white shadow-sm sm:p-5" style={{ borderColor: themeColor ? `${themeColor}88` : undefined }}>
        {bannerCosmeticSrc && <img src={bannerCosmeticSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-20" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
        {cardBackgroundSrc && <img src={cardBackgroundSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-[0.07]" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
        {themeColor && <span aria-hidden="true" className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ background: `linear-gradient(90deg, ${themeColor}, transparent)` }} />}
        {entryEffectSrc && <img src={entryEffectSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute right-3 top-2 z-10 h-12 w-12 object-contain xp-profile-entry-art" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
        <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4 sm:gap-5">
          {/* Left: Avatar + Identity + Status */}
          <div className="flex items-center gap-3.5 sm:gap-4 min-w-0">
            {/* Student Avatar */}
            <div className="relative shrink-0">
              <Avatar className={`h-14 w-14 rounded-xl bg-slate-800 sm:h-16 sm:w-16 ${frameCosmeticSrc ? "" : (getFrameClass(user?.active_frame) || "ring-2 ring-slate-700")}`}>
                {(user?.avatar_url || avatarCosmeticSrc) && <AvatarImage src={user?.avatar_url ? getAvatarUrl(user.avatar_url) : avatarCosmeticSrc || undefined} alt="Profile" className="h-full w-full object-cover" />}
                <AvatarFallback className="rounded-xl bg-slate-800 text-xl font-black text-slate-200">
                  {fullName[0] || "S"}
                </AvatarFallback>
              </Avatar>
              {frameCosmeticSrc && <img src={frameCosmeticSrc} alt="" aria-hidden="true" loading="lazy" className="pointer-events-none absolute -inset-1 z-10 h-[4.5rem] w-[4.5rem] object-contain sm:h-[5rem] sm:w-[5rem]" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
              {user?.avatar_url && avatarCosmeticSrc && <span className="absolute -right-1 -top-1 z-20 grid h-5 w-5 place-items-center overflow-hidden rounded-full bg-slate-900/90 p-0.5 shadow-md" title={getCosmeticLabel(cosmeticKey("avatar"))}><img src={avatarCosmeticSrc} alt={`${getCosmeticLabel(cosmeticKey("avatar"))} avatar cosmetic`} loading="lazy" className="h-full w-full object-contain" onError={(event) => { event.currentTarget.style.display = "none"; }} /></span>}
              {companionCosmeticSrc && <img src={companionCosmeticSrc} alt={`${getCosmeticLabel(cosmeticKey("companion"))} companion`} title={getCosmeticLabel(cosmeticKey("companion"))} loading="lazy" className="absolute -bottom-2 -right-3 z-20 h-7 w-7 object-contain drop-shadow-md" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
              <span className="absolute -bottom-0.5 -right-0.5 h-3.5 w-3.5 rounded-full bg-emerald-500 border-2 border-slate-900" />
            </div>

            {/* Greetings & Info */}
            <div className="min-w-0 space-y-1">
              <div className="flex items-center gap-1.5 text-slate-400 text-[11px] font-medium">
                <TimeIcon className="h-3.5 w-3.5" />
                <span>{greeting}</span>
              </div>
              <h2 className={`font-extrabold tracking-tight leading-tight break-words text-lg sm:text-2xl ${getNameStyleClass(user?.active_name_style) || "text-white"}`}>
                {fullName}
              </h2>
              <div className="flex items-center gap-1.5 flex-wrap pt-0.5">
                {user?.student_class && (
                  <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[11px] font-semibold bg-slate-800 text-slate-100 border border-slate-700">
                    Class {user.student_class}
                  </span>
                )}
                {user?.admission_number && (
                  <span className="inline-flex items-center px-2 py-0.5 rounded-md text-[11px] font-mono font-medium bg-slate-800/70 text-slate-300 border border-slate-700/80">
                    ADM #{user.admission_number}
                  </span>
                )}
                {(() => {
                  const titleMeta = getTitleMeta(user?.active_title);
                  return titleMeta ? (
                    <span className="inline-flex items-center rounded-md border border-white/25 bg-white/15 px-2 py-0.5 text-[10px] font-bold text-white">
                      {titleMeta.label}
                    </span>
                  ) : null;
                })()}
              </div>
              {activeCosmetics.length > 0 && <div className="flex max-w-[min(74vw,34rem)] flex-wrap items-center gap-1 pt-1" aria-label="Equipped cosmetic artwork">
                {activeCosmetics.filter(([slot]) => !["avatar", "frame", "companion", "theme", "banner"].includes(slot)).map(([slot, key]) => {
                  const src = getXpShopIconSrc(key, slot);
                  const Icon = getCosmeticIcon(key, slot);
                  const [iconColor, colorA, colorB] = getCosmeticPalette(key);
                  return <span key={slot} role="img" aria-label={getCosmeticLabel(key)} title={`${slot.replace(/_/g, " ")}: ${getCosmeticLabel(key)}`} className="relative inline-grid h-7 w-7 place-items-center rounded-lg" style={{ color: iconColor, background: `linear-gradient(145deg, ${colorA}33, ${colorB}55)` }}>
                    <Icon aria-hidden="true" className="absolute h-5 w-5" />
                    {src && <img src={src} alt="" aria-hidden="true" loading="lazy" className="relative h-6 w-6 object-contain" onError={(event) => { event.currentTarget.style.display = "none"; }} />}
                  </span>;
                })}
              </div>}
            </div>
          </div>

          {/* Right: Gamified HUD Stats (Total XP, Class Rank, Catalog Shortcut) */}
          <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2.5 sm:gap-3">
            {/* XP & Rank Duo: Guaranteed Equal Height Side-by-Side */}
            <div className="grid grid-cols-2 gap-2.5 sm:gap-3 items-stretch sm:flex sm:items-center">
              {/* Total XP Button */}
              <button
                type="button"
                onClick={() => navigate("/points-history")}
                className="min-h-[48px] sm:h-[60px] flex items-center gap-2 sm:gap-3 px-2.5 sm:px-4 rounded-2xl bg-white/10 hover:bg-white/15 border border-white/15 backdrop-blur-md transition-all active:scale-95 shadow-xs group min-w-0"
                title={`${(user?.points || 0).toLocaleString()} Total XP — View Points Ledger`}
                aria-label={`${(user?.points || 0).toLocaleString()} Total XP`}
              >
                <div className="w-7 h-7 sm:w-8 sm:h-8 rounded-xl bg-amber-400/20 flex items-center justify-center text-amber-300 shrink-0 group-hover:scale-110 transition-transform">
                  <Zap className="h-4 w-4 fill-amber-300" />
                </div>
                <div className="text-left min-w-0">
                  <p className="text-base sm:text-lg font-black leading-tight text-white tabular-nums">
                    {formatCompactNumber(user?.points || 0)}
                  </p>
                  <p className="text-[10px] font-bold uppercase tracking-wide text-white/75 whitespace-nowrap">
                    Total XP
                  </p>
                </div>
              </button>

              {/* Class Rank Button */}
              <button
                type="button"
                onClick={() => setActiveTab("rankings")}
                className="min-h-[48px] sm:h-[60px] flex items-center gap-2 sm:gap-3 px-2.5 sm:px-4 rounded-2xl bg-white/10 hover:bg-white/15 border border-white/15 backdrop-blur-md transition-all active:scale-95 shadow-xs group min-w-0"
                title="View Class Leaderboard"
                aria-label={`Class Rank #${classRank}`}
              >
                <div className="w-7 h-7 sm:w-8 sm:h-8 rounded-xl bg-indigo-400/20 flex items-center justify-center text-indigo-300 shrink-0 group-hover:scale-110 transition-transform">
                  <Trophy className="h-4 w-4" />
                </div>
                <div className="text-left min-w-0">
                  <p className="text-base sm:text-lg font-black leading-tight text-indigo-200 tabular-nums">
                    #{classRank}
                  </p>
                  <p className="text-[10px] font-bold uppercase tracking-wide text-white/75 whitespace-nowrap">
                    Class Rank
                  </p>
                </div>
              </button>
            </div>

            {/* Quick Browse Catalog Button */}
            <Button
              onClick={() => setActiveTab("catalog")}
              className="w-full sm:w-auto h-10 sm:h-[60px] px-4 sm:px-5 rounded-xl sm:rounded-2xl font-bold bg-white text-slate-900 hover:bg-slate-100 gap-2 transition-colors"
            >
              <Compass className="h-5 w-5 text-indigo-600 shrink-0" />
              <span className="text-sm font-bold text-slate-900">Explore Books</span>
              <ArrowUpRight className="h-4 w-4 text-slate-500 shrink-0" />
            </Button>
          </div>
        </div>
      </div>

      {/* Temporary XP Shop Launch Banner (flat emerald/blue accent, auto-hides after 2027-01-06) */}
      {Date.now() < new Date("2027-01-07T00:00:00+05:30").getTime() && (
        <div
          onClick={() => setActiveTab("xp-shop")}
          className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 rounded-2xl border border-emerald-200 border-l-4 border-l-emerald-600 bg-card p-3.5 sm:px-4 sm:py-3 shadow-xs transition-colors hover:bg-muted/40 cursor-pointer dark:border-emerald-900 dark:border-l-emerald-500"
        >
          <div className="flex items-center gap-3 min-w-0">
            <div className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-emerald-600 text-white">
              <ShoppingBag className="h-4 w-4" />
            </div>
            <div className="min-w-0">
              <div className="flex flex-wrap items-center gap-2">
                <p className="text-sm font-bold text-foreground">XP Perk Shop is Live</p>
                <span className="inline-flex items-center rounded-md bg-emerald-50 border border-emerald-200 px-1.5 py-0.5 text-[10px] font-semibold text-emerald-700 dark:bg-emerald-950/60 dark:border-emerald-800 dark:text-emerald-300">
                  New
                </span>
              </div>
              <p className="text-xs text-muted-foreground mt-0.5 leading-snug">
                Redeem XP for Streak Freezes, avatar rings, title tags & colored leaderboard names.
              </p>
            </div>
          </div>
          <Button
            type="button"
            size="sm"
            onClick={(e) => {
              e.stopPropagation();
              setActiveTab("xp-shop");
            }}
            className="h-8 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white font-semibold text-xs px-3.5 shrink-0 self-start sm:self-center"
          >
            Shop with XP <ChevronRight className="ml-1 h-3.5 w-3.5" />
          </Button>
        </div>
      )}

      {/* 3. MOBILE HERO COMPANION (FULL-WIDTH COMPACT STREAK + LEVEL) */}
      <div className="block lg:hidden">
        <div className="grid grid-cols-1 overflow-hidden rounded-2xl border border-border/70 bg-card divide-y divide-border/60 [&>div]:rounded-none [&>div]:border-0 [&>div]:shadow-none">
          {streakData && !streakData.loading ? (
            <LoginStreakCard
              currentStreak={streakData.currentStreak}
              longestStreak={streakData.longestStreak}
              totalLoginDays={streakData.totalLoginDays}
              onPointsClaimed={checkAuth}
            />
          ) : null}

          <LevelProgress userPoints={user?.points || 0} />
        </div>
      </div>

      {/* Key metrics sit right after the streak/level pair on mobile */}
      {keyMetrics}

      {user?.id && (
        <StudentReadingAssignments userId={user.id} studentClass={user.student_class} />
      )}

      {/* 4. LIVE QUIZ LEAGUE NOTICES (if available) */}
      {handleJoinQuizLeague && (
        <div className="space-y-3">
          <UpcomingQuizLeagueCard
            userId={user?.id}
            userClass={user?.student_class}
            onJoinLeague={handleJoinQuizLeague}
          />
          <LiveQuizAlert onJoinLeague={handleJoinQuizLeague} />
        </div>
      )}

      {/* 6. SECONDARY QUESTS & SPECIAL EVENTS (Wrap, Bug Bounty) */}
      {hasSecondaryCampaigns && (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
          {/* Monthly Wrap Card */}
          {hasWrapActive && (
            <Card
              className="overflow-hidden border border-purple-500/30 bg-gradient-to-br from-slate-900 via-purple-950/70 to-indigo-950 text-white shadow-xs hover:shadow-md transition-all cursor-pointer group rounded-2xl"
              onClick={() => setShowMemoryCapsule?.(true)}
            >
              <CardContent className="p-3.5 sm:p-4 flex items-center justify-between gap-3">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-10 h-10 rounded-xl bg-gradient-to-tr from-amber-400 via-pink-500 to-indigo-500 p-0.5 shadow-xs shrink-0 group-hover:scale-105 transition-transform">
                    <div className="w-full h-full bg-slate-950 rounded-[10px] flex items-center justify-center">
                      <Sparkles className="h-5 w-5 text-amber-300 animate-pulse" />
                    </div>
                  </div>
                  <div className="min-w-0">
                    <div className="flex items-center gap-1.5 flex-wrap">
                      <Badge className="bg-gradient-to-r from-pink-500 to-purple-600 text-white border-0 text-[9px] font-black px-1.5 py-0.5">
                        {isWrapFirst7Days ? `${bannerMonth.toUpperCase()} WRAP` : "CAPSULE"}
                      </Badge>
                      <span className="text-[10px] font-bold text-emerald-400">READY</span>
                    </div>
                    <p className="text-xs sm:text-sm font-bold text-white truncate mt-0.5">
                      {isWrapFirst7Days ? `${bannerMonth} Reading Wrap 🚀` : "Memory Capsule ✨"}
                    </p>
                  </div>
                </div>
                <Button size="sm" className="gradient-primary text-white border-0 font-bold rounded-xl shrink-0 h-8 text-xs px-3 shadow-xs">
                  <span>Open →</span>
                </Button>
              </CardContent>
            </Card>
          )}

          {/* Bug Bounty Quest Card */}
          {hasBountyActive && (
            <Card
              className="rounded-2xl border border-amber-500/30 bg-gradient-to-br from-amber-500/10 via-card to-card shadow-xs hover:shadow-md transition-all cursor-pointer group"
              onClick={() => setActiveTab("bounty")}
            >
              <CardContent className="p-3.5 sm:p-4 flex items-center justify-between gap-3">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-9 h-9 rounded-xl bg-amber-600 text-white flex items-center justify-center shrink-0 shadow-xs group-hover:scale-105 transition-transform">
                    <Bug className="h-4 w-4" />
                  </div>
                  <div className="min-w-0">
                    <div className="flex items-center gap-1.5">
                      <span className="text-xs font-bold text-foreground truncate">Bug Hunter Quest</span>
                      <Badge variant="outline" className="text-[9px] font-bold border-amber-500/40 text-amber-600 bg-amber-500/10 px-1.5 py-0.2">
                        +100 XP
                      </Badge>
                    </div>
                    <p className="text-[11px] text-muted-foreground truncate">Report bugs to earn library XP</p>
                  </div>
                </div>
                <Button size="sm" className="h-8 px-3 text-xs rounded-xl font-bold bg-amber-600 hover:bg-amber-700 text-white shrink-0">
                  <span>Report →</span>
                </Button>
              </CardContent>
            </Card>
          )}

        </div>
      )}

      {/* 8. BALANCED 2-COLUMN DESKTOP LAYOUT (AND POLISHED LOWER MOBILE FLOW) */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-4 lg:gap-6 items-start">
        {/* MAIN COLUMN (8 cols on desktop) */}
        <div className="lg:col-span-8 space-y-4 sm:space-y-6 min-w-0">
          {/* Redirects to the engagement pages */}
          {user?.id && (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <button
                type="button"
                onClick={() => setActiveTab("quests")}
                className="group flex items-center justify-between gap-3 rounded-2xl border border-border bg-card p-3.5 text-left shadow-xs transition-colors hover:bg-muted/40 active:scale-[0.99]"
              >
                <span className="flex items-center gap-3 min-w-0">
                  <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-amber-500/15 text-amber-700 dark:text-amber-300"><Target className="h-4 w-4" /></span>
                  <span className="min-w-0"><span className="block text-sm font-bold text-foreground truncate">Daily Missions</span><span className="block text-[11px] text-muted-foreground truncate">Open daily quests</span></span>
                </span>
                <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground group-hover:translate-x-0.5 transition-transform" />
              </button>
              <button
                type="button"
                onClick={() => setActiveTab("quests")}
                className="group flex items-center justify-between gap-3 rounded-2xl border border-border bg-card p-3.5 text-left shadow-xs transition-colors hover:bg-muted/40 active:scale-[0.99]"
              >
                <span className="flex items-center gap-3 min-w-0">
                  <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-sky-500/15 text-sky-700 dark:text-sky-300"><BookOpen className="h-4 w-4" /></span>
                  <span className="min-w-0"><span className="block text-sm font-bold text-foreground truncate">Guess the Book</span><span className="block text-[11px] text-muted-foreground truncate">Try today’s book clue</span></span>
                </span>
                <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground group-hover:translate-x-0.5 transition-transform" />
              </button>
            </div>
          )}

          {/* Neat Flat Shortcuts to Dedicated Engagement Hubs */}
          {user?.id && (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <button
                type="button"
                onClick={() => setActiveTab("quests")}
                className="group flex items-center justify-between gap-3 rounded-2xl border border-border bg-card p-3.5 text-left shadow-xs transition-colors hover:bg-muted/40 active:scale-[0.99]"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-slate-900 text-white dark:bg-slate-100 dark:text-slate-900">
                    <Shield className="h-4 w-4" />
                  </span>
                  <div className="min-w-0">
                    <p className="text-sm font-bold text-foreground truncate">Rewards & Engagement</p>
                    <p className="text-[11px] text-muted-foreground truncate">Quests, House Wars & Passport</p>
                  </div>
                </div>
                <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground group-hover:translate-x-0.5 transition-transform" />
              </button>

              <button
                type="button"
                onClick={() => setActiveTab("xp-shop")}
                className="group flex items-center justify-between gap-3 rounded-2xl border border-border bg-card p-3.5 text-left shadow-xs transition-colors hover:bg-muted/40 active:scale-[0.99]"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-emerald-600 text-white">
                    <ShoppingBag className="h-4 w-4" />
                  </span>
                  <div className="min-w-0">
                    <p className="text-sm font-bold text-foreground truncate">XP Shop</p>
                    <p className="text-[11px] text-muted-foreground truncate">Spend XP on perks and cosmetics</p>
                  </div>
                </div>
                <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground group-hover:translate-x-0.5 transition-transform" />
              </button>
            </div>
          )}

          {/* Class Competitions (if enrolled) */}
          {user?.student_class && <ClassCompetitions userClass={user.student_class} />}

          {/* Personalized Book Recommendations */}
          {user?.id && (
            <div className="pt-1">
              <Recommendations userId={user.id} studentClass={user.student_class} />
            </div>
          )}
          {/* Invite Classmates Box (mobile) */}
          {FEATURE_FLAGS.communityAndFriendsChat && (
            <div className="block lg:hidden">
              <InviteCard />
            </div>
          )}

        </div>

        {/* SIDEBAR COLUMN (4 cols on desktop; on desktop it sits right next to the hero & main content) */}
        <div className="flex min-w-0 flex-col gap-5 lg:col-span-4 lg:gap-6">
          {/* Daily Login Streak (Desktop) */}
          <div className="hidden lg:block">
            {streakData && !streakData.loading ? (
              <LoginStreakCard
                currentStreak={streakData.currentStreak}
                longestStreak={streakData.longestStreak}
                totalLoginDays={streakData.totalLoginDays}
                onPointsClaimed={checkAuth}
              />
            ) : null}
          </div>

          {/* Level Progress (Desktop) */}
          <div className="hidden lg:block">
            <LevelProgress userPoints={user?.points || 0} />
          </div>

          {/* Invite Classmates Box (Desktop) */}
          {FEATURE_FLAGS.communityAndFriendsChat && <div className="hidden lg:block"><InviteCard /></div>}

          {/* Pending Friend Requests (if any - Visible on both mobile and desktop) */}
          {FEATURE_FLAGS.communityAndFriendsChat && pendingFriendRequests && pendingFriendRequests.length > 0 && handleRespondFriendRequest && (
            <Card className="rounded-3xl border border-indigo-200 dark:border-indigo-900/50 bg-gradient-to-r from-indigo-50/40 via-purple-50/20 to-card dark:from-indigo-950/20 dark:via-card dark:to-card shadow-sm hover:shadow-md transition-shadow p-4 sm:p-5">
              <div className="flex items-center justify-between gap-3 mb-3">
                <div className="flex items-center gap-2">
                  <div className="w-8 h-8 rounded-xl bg-indigo-600 text-white flex items-center justify-center shrink-0 shadow-xs">
                    <Users className="h-4 w-4" />
                  </div>
                  <div>
                    <h4 className="text-xs sm:text-sm font-bold text-foreground">
                      Friend Requests ({pendingFriendRequests.length})
                    </h4>
                  </div>
                </div>
                <Button
                  variant="ghost"
                  size="sm"
                  onClick={() => setActiveTab("network")}
                  className="text-xs font-semibold text-indigo-600 dark:text-indigo-400 hover:text-indigo-700 h-7 px-2"
                >
                  View All →
                </Button>
              </div>
              <div className="space-y-2">
                {pendingFriendRequests.slice(0, 2).map((req) => (
                  <div
                    key={req.id}
                    className="p-3 rounded-2xl bg-card border border-border/60 shadow-xs flex items-center justify-between gap-2"
                  >
                    <div className="flex items-center gap-2.5 min-w-0">
                      <Avatar className="h-8 w-8 border border-border shrink-0">
                        <AvatarImage src={req.avatar_url} />
                        <AvatarFallback className="text-[10px] font-bold bg-indigo-100 text-indigo-700">
                          {req.name?.slice(0, 2).toUpperCase() || "FR"}
                        </AvatarFallback>
                      </Avatar>
                      <div className="min-w-0">
                        <p className="text-xs font-bold text-foreground truncate">{req.name}</p>
                        {req.student_class && (
                          <p className="text-[10px] text-muted-foreground">Class {req.student_class}</p>
                        )}
                      </div>
                    </div>
                    <div className="flex items-center gap-1.5 shrink-0">
                      <Button
                        size="sm"
                        onClick={() => handleRespondFriendRequest(req.id, "accepted")}
                        className="h-7 px-2.5 text-[10px] bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg font-bold"
                      >
                        Accept
                      </Button>
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => handleRespondFriendRequest(req.id, "rejected")}
                        className="h-7 px-2 text-[10px] rounded-lg font-medium text-muted-foreground"
                      >
                        Decline
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            </Card>
          )}

          {/* Recent Activity Timeline */}
          <Card className="border border-border/80 rounded-3xl overflow-hidden shadow-sm hover:shadow-md bg-card transition-shadow">
            <CardHeader className="p-4 sm:p-5 pb-3">
              <div className="flex items-center justify-between gap-2">
                <CardTitle className="text-xs sm:text-sm font-extrabold flex items-center gap-2 text-foreground">
                  <TrendingUp className="h-4 w-4 text-primary" />
                  <span>Recent Activity</span>
                </CardTitle>
                <button
                  onClick={() => navigate("/points-history")}
                  className="inline-flex items-center gap-1 self-center text-xs font-bold text-primary hover:underline"
                >
                  <Zap className="h-3 w-3" /> Ledger
                </button>
              </div>
            </CardHeader>
            <CardContent className="p-4 sm:p-5 pt-0">
              {recentActivities && recentActivities.length > 0 ? (
                <div className="space-y-2">
                  {recentActivities.slice(0, 5).map((item, i) => {
                    const style = getActivityStyle(item.type);
                    const Icon = style.icon;
                    return (
                      <div
                        key={i}
                        className="flex items-center gap-2.5 p-2.5 rounded-xl bg-muted/30 hover:bg-muted/50 transition-all border border-border/30"
                      >
                        <div className={`w-8 h-8 rounded-lg ${style.bg} ${style.color} flex items-center justify-center shrink-0`}>
                          <Icon className="h-4 w-4" />
                        </div>
                        <div className="flex-1 min-w-0">
                          <p className="line-clamp-2 break-words text-xs font-semibold text-foreground" title={item.title}>{item.title}</p>
                          <div className="flex items-center gap-2 flex-wrap mt-0.5">
                            {item.score !== undefined && item.score !== null && (
                              <span className="text-[10px] text-emerald-600 dark:text-emerald-400 font-bold">
                                Score: {item.score}%
                              </span>
                            )}
                            {item.points && (
                              <span className="text-[10px] text-amber-600 dark:text-amber-400 font-bold">
                                +{item.points} XP
                              </span>
                            )}
                          </div>
                        </div>
                        <span className="text-[10px] text-muted-foreground shrink-0 font-medium tabular-nums whitespace-nowrap">
                          {formatTimeAgo(item.time)}
                        </span>
                      </div>
                    );
                  })}
                </div>
              ) : (
                <div className="text-center py-7 text-muted-foreground space-y-1.5">
                  <Calendar className="h-8 w-8 mx-auto opacity-30 text-muted-foreground" />
                  <p className="text-xs font-semibold text-foreground">No recent activity</p>
                  <p className="text-[11px] text-muted-foreground">
                    Borrow books or complete daily quizzes to see your journey!
                  </p>
                </div>
              )}
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  );
}
