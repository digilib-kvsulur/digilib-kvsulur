// @ts-nocheck
import { useState, useEffect, useMemo, useCallback, useRef, lazy, Suspense } from "react";
import { LibraryLoader } from "@/components/global/LibraryLoader";
import { loadingManager } from "@/lib/loadingManager";
import { useNavigate, useLocation } from "react-router-dom";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { getAvatarUrl } from "@/lib/utils";
import {
  BookOpen, LogOut, Target, User, BookPlus, Home, Brain, Bot,
  Flame, Medal, Search, ChevronRight, ChevronDown, Star, Calendar, TrendingUp, Menu, X,
  StickyNote, Users, GraduationCap, FileText, Bookmark, BookmarkCheck, CalendarDays, Award, Crown,
  LifeBuoy, AlertTriangle, Newspaper, BookCheck, BookMarked, Timer, Gamepad2, Zap, MessageSquare, Compass, Sparkles, Bug, Palette, Sun, UserPlus, Copy,
  Shield, ShoppingBag, Swords, Map as MapIcon
} from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { clearStoredAuthSession } from "@/lib/authCleanup";
import { useToast } from "@/hooks/use-toast";
import { useLoginStreak } from "@/hooks/useLoginStreak";
import { usePushSubscription } from "@/hooks/usePushSubscription";
import { useSchoolSettings } from "@/hooks/useSchoolSettings";
import { Progress } from "@/components/ui/progress";

import Overview from "@/components/dashboard/Overview";
import LevelProgress from "@/components/dashboard/LevelProgress";
import QuizPage from "@/components/dashboard/QuizPage";
import LoginStreakCard from "@/components/dashboard/LoginStreakCard";
import ReadingChallenges from "@/components/rewards/ReadingChallenges";
import StudentProfile from "@/components/dashboard/StudentProfile";
import BookRequestForm from "@/components/BookRequestForm";
import ClassCompetitions from "@/components/student/ClassCompetitions";
import StudyPlan from "@/components/student/StudyPlan";
import StudyGuide from "@/components/student/StudyGuide";
import { LibraryBot } from "@/components/chat/LibraryBot";
import FriendsChat from "@/components/chat/FriendsChat";
import BugBountyManager from "@/components/admin/BugBountyManager";
import ReadingHistoryManager from "@/components/dashboard/ReadingHistoryManager";
import LevelUpBanner from "@/components/rewards/LevelUpBanner";
import { sendLevelUpEmail } from "@/lib/autoEmail";
import Rankings from "@/components/dashboard/Rankings";
import { StudentQuiz } from "@/components/quiz/StudentQuiz";
import { LiveQuizAlert } from "@/components/quiz/LiveQuizAlert";
import { UpcomingQuizLeagueCard } from "@/components/quiz/UpcomingQuizLeagueCard";
import { MultiplayerLobby } from "@/components/quiz/MultiplayerLobby";
import { LiveQuizRunner } from "@/components/quiz/LiveQuizRunner";
import MemoryCapsule from "@/components/rewards/MemoryCapsule";

import QuickBookmarks from "@/components/dashboard/QuickBookmarks";
import NotificationBell from "@/components/dashboard/NotificationBell";
import StudentNotes from "@/components/dashboard/StudentNotes";
import NCERTBooks from "@/components/dashboard/NCERTBooks";
import StudyMaterials from "@/components/dashboard/StudyMaterials";
import CBSEQuestionBankVault from "@/components/student/CBSEQuestionBankVault";
import TeacherCurriculumLists from "@/components/student/TeacherCurriculumLists";
import StudyTracker from "@/components/dashboard/StudyTracker";
import GamesCorner from "@/components/games/GamesCorner";
import Community from "@/components/community/Community";
import EventsList from "@/components/dashboard/EventsList";
import Recommendations from "@/components/dashboard/Recommendations";
import BadgeCabinet from "@/components/rewards/BadgeCabinet";
import NetworkTab from "@/components/dashboard/NetworkTab";
import ProfileCompletionDialog from "@/components/dashboard/ProfileCompletionDialog";
import { type StudyChapterTarget } from "@/components/student/StudyResumeCard";
import RotationalBadgeWinningPopup from "@/components/dashboard/RotationalBadgeWinningPopup";
import { RotationalWinnerBadge } from "@/components/rewards/RotationalWinnerBadge";
import SupportCenter from "@/components/support/SupportCenter";
import MonthlyGoalsWidget from "@/components/dashboard/MonthlyGoalsWidget";
import StudentCertificates from "@/components/dashboard/StudentCertificates";
import Periodicals from "@/components/dashboard/Periodicals";
import IssuedBooksHub from "@/components/dashboard/IssuedBooksHub";
import { fetchMonthlyReadingGoal } from "@/lib/librarySettings";
import { getUserActivityStats } from "@/lib/userActivityStatsCache";
import { getUserLevel } from "@/lib/userLevelCache";

import StudentPortfolio from "./StudentPortfolio";
import Feedback from "./Feedback";
import LibraryMapExplorer from "@/components/student/LibraryMapExplorer";
import MobileBottomNav from "@/components/dashboard/MobileBottomNav";
import StudentMobileNav from "@/components/dashboard/StudentMobileNav";
import { useBackHandler } from "@/hooks/useBackHandler";
import UIReformChallengeView from "@/components/community/UIReformChallengeView";
import { VacationOverviewBanner, VacationPromoStrip, VacationStudentPage, useActiveVacationCampaign } from "@/features/vacation";
import { InviteTab } from "@/features/invite";
import EventWinnerReleasePage, { EventWinnerReleaseBanner } from "@/components/dashboard/EventWinnerReleasePage";
import RotationalWinnerReleasePage, { RotationalWinnerReleaseBanner } from "@/components/dashboard/RotationalWinnerReleasePage";
import { FEATURE_FLAGS } from "@/config/featureFlags";
const StudyHub = lazy(() => import("@/features/learning/StudyHub"));
const SkillsLab = lazy(() => import("@/features/learning/SkillsLab"));
const CareerHub = lazy(() => import("@/features/learning/CareerHub"));
const StudyDoubtSolver = lazy(() => import("@/components/student/StudyDoubtSolver"));
const Catalog = lazy(() => import("@/pages/Catalog"));
const DailyMissionsCard = lazy(() => import("@/components/student/engagement/DailyMissionsCard"));
const GuessTheBookCard = lazy(() => import("@/components/student/engagement/GuessTheBookCard"));
const HouseWarsCard = lazy(() => import("@/components/student/engagement/HouseWarsCard"));
const ReadingDuelsCard = lazy(() => import("@/components/student/engagement/ReadingDuelsCard"));
const ReadingPassportCard = lazy(() => import("@/components/student/engagement/ReadingPassportCard"));
const XpShopCard = lazy(() => import("@/components/student/engagement/XpShopCard"));
import ChristmasSeasonCard from "@/components/student/engagement/ChristmasSeasonCard";

type Tab = "overview" | "catalog" | "books" | "issued" | "events" | "event-results" | "rotational-results" | "ncert" | "materials" | "study-resources" | "doubt-solver" | "study" | "study-guide" | "games" | "notes" | "community" | "chat" | "quizzes" | "challenges" | "quests" | "houses" | "passport" | "badges" | "certificates" | "rankings" | "network" | "support" | "profile" | "periodicals" | "portfolio" | "feedback" | "locator" | "bounty" | "ui-reform" | "vacation" | "invite" | "skills-lab" | "career-hub";

const StudentDashboard = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const { toast } = useToast();
  const [user, setUser] = useState<any>(() => {
    try {
      const hasToken = typeof window !== "undefined" && Object.keys(window.localStorage || {}).some(
        (k) => k.startsWith("sb-") && k.endsWith("-auth-token")
      );
      if (!hasToken) return null;
      const stored = localStorage.getItem("dlms_user_profile");
      if (stored) {
        const parsed = JSON.parse(stored);
        if (parsed?.id && parsed?.is_approved !== false) return parsed;
      }
    } catch {}
    return null;
  });
  const [loading, setLoading] = useState(() => {
    try {
      const hasToken = typeof window !== "undefined" && Object.keys(window.localStorage || {}).some(
        (k) => k.startsWith("sb-") && k.endsWith("-auth-token")
      );
      const stored = localStorage.getItem("dlms_user_profile");
      if (hasToken && stored) {
        const parsed = JSON.parse(stored);
        if (parsed?.id && parsed?.is_approved !== false) return false;
      }
    } catch {}
    return true;
  });
  const [activeTab, setActiveTab] = useState<Tab>("overview");
  const [studyResumeTarget, setStudyResumeTarget] = useState<StudyChapterTarget | null>(null);
  const [studyTool, setStudyTool] = useState<string | null>(null);
  const [hasEventWinnerRelease, setHasEventWinnerRelease] = useState(false);
  const [hasRotationalRelease, setHasRotationalRelease] = useState(false);
  const loadedStudentTabData = useRef(new Set<string>());
  const [tabHistory, setTabHistory] = useState<Tab[]>(["overview"]);
  const [showBookRequest, setShowBookRequest] = useState(false);
  const [classRank, setClassRank] = useState<number | string>("N/A");
  const [currentBooksCount, setCurrentBooksCount] = useState(0);
  const [quizResultsCount, setQuizResultsCount] = useState(0);
  const [selectedQuiz, setSelectedQuiz] = useState<any>(null);
  const [currentBooks, setCurrentBooks] = useState<any[]>([]);
  const [availableQuizzes, setAvailableQuizzes] = useState<any[]>([]);
  const [availableQuizzesLoaded, setAvailableQuizzesLoaded] = useState(false);
  const [quizResults, setQuizResults] = useState<any[]>([]);
  const [challenges, setChallenges] = useState<any[]>([]);
  const [previousLevel, setPreviousLevel] = useState<number | null>(null);
  const [levelUpBanner, setLevelUpBanner] = useState<any>(null);
  const [recentActivities, setRecentActivities] = useState<any[]>([]);
  const [monthlyBooksRead, setMonthlyBooksRead] = useState(0);
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [mobileNavOrigin, setMobileNavOrigin] = useState<"top" | "bottom">("top");
  const mainScrollRef = useRef<HTMLElement | null>(null);
  const [showMemoryCapsule, setShowMemoryCapsule] = useState(false);
  const [capsuleMonth, setCapsuleMonth] = useState<string | undefined>(undefined);
  const [collapsedGroups, setCollapsedGroups] = useState<Record<string, boolean>>({
    Home: false,
    Study: false,
    Library: false,
    Rewards: true,
    Profile: false,
  });

  // Track tab history stack
  useEffect(() => {
    setTabHistory((prev) => {
      if (prev[prev.length - 1] === activeTab) return prev;
      return [...prev, activeTab];
    });
  }, [activeTab]);

  // Back handler 1: Close mobile drawer
  useBackHandler({
    enabled: mobileNavOpen,
    priority: 85,
    stateName: "student_mobile_drawer",
    onBack: () => {
      setMobileNavOpen(false);
      return true;
    },
  });

  // Back handler 2: Close Memory Capsule
  useBackHandler({
    enabled: showMemoryCapsule,
    priority: 80,
    stateName: "student_memory_capsule",
    onBack: () => {
      setShowMemoryCapsule(false);
      return true;
    },
  });

  // Back handler 3: Close Book Request Modal
  useBackHandler({
    enabled: showBookRequest,
    priority: 75,
    stateName: "student_book_request",
    onBack: () => {
      setShowBookRequest(false);
      return true;
    },
  });

  // Back handler 4: Tab navigation history within dashboard
  useBackHandler({
    enabled: activeTab !== "overview" && !mobileNavOpen && !showMemoryCapsule && !showBookRequest,
    priority: 50,
    stateName: `student_tab_${activeTab}`,
    pushHistoryState: false, // Tab changes are not overlays; no sentinel needed
    onBack: () => {
      setTabHistory((prev) => {
        if (prev.length > 1) {
          const next = [...prev];
          next.pop(); // remove current
          const target = next[next.length - 1] || "overview";
          setActiveTab(target);
          return next;
        } else {
          setActiveTab("overview");
          return ["overview"];
        }
      });
      return true;
    },
  });

  // Auto-close mobile navigation on page/tab/route change
  useEffect(() => {
    setMobileNavOpen(false);
  }, [activeTab, location.pathname, location.search]);

  // The dashboard uses its own scroll container. Without resetting it, a newly
  // selected tab inherits the previous tab's scroll position and can open
  // halfway down the page (or past the end of short content).
  useEffect(() => {
    const scroller = mainScrollRef.current;
    if (!scroller) return;
    scroller.scrollTo({ top: 0, left: 0, behavior: "auto" });
  }, [activeTab, location.pathname]);

  const [capsuleEnabled, setCapsuleEnabled] = useState(false);

  useEffect(() => {
    if (!user?.id) return;
    supabase
      .from("system_settings")
      .select("value")
      .eq("key", "memory_capsule_enabled")
      .maybeSingle()
      .then(({ data }) => {
        const isEnabled = data?.value === "true" || data?.value === true;
        setCapsuleEnabled(isEnabled);

        if (isEnabled) {
          const now = new Date();
          const isFirst7Days = now.getDate() <= 7;
          if (!isFirst7Days) return;
          const prevMonth = new Date(now.getFullYear(), now.getMonth() - 1, 1);
          const monthKey = `${prevMonth.getFullYear()}-${String(prevMonth.getMonth() + 1).padStart(2, "0")}`;
          const storageKey = `kv_wrap_seen_${user.id}_${monthKey}`;
          if (!localStorage.getItem(storageKey)) {
            localStorage.setItem(storageKey, "1");
            setShowMemoryCapsule(true);
          }
        }
      });
  }, [user?.id]);

  // Once the student completes profile setup, this permanently hides the dialog
  // regardless of stale auth metadata (avoids the re-open loop).
  const [profileSetupComplete, setProfileSetupComplete] = useState(false);

  const [badgesEarnedCount, setBadgesEarnedCount] = useState(0);
  const [schoolReadingGoal, setSchoolReadingGoal] = useState(3);
  const [pendingFines, setPendingFines] = useState(0);
  const [periodicalsVisible, setPeriodicalsVisible] = useState(false);
  const [issueHistory, setIssueHistory] = useState<any[]>([]);
  const [hasCertificates, setHasCertificates] = useState(false);
  const [activeLeagueSession, setActiveLeagueSession] = useState<any | null>(null);
  const [inLeagueRunner, setInLeagueRunner] = useState(false);
  const [loadingLeagueQuiz, setLoadingLeagueQuiz] = useState(false);

  const streakData = useLoginStreak(user?.id);
  usePushSubscription(user?.id);
  const { settings } = useSchoolSettings();

  const handleJoinQuizLeague = async (session: any) => {
    if (!session?.id || !session?.quiz_id) {
      toast({ title: "Quiz unavailable", description: "This league is missing its quiz link.", variant: "destructive" });
      return;
    }

    setLoadingLeagueQuiz(true);
    try {
      const { data: quiz, error } = await supabase
        .from("quizzes")
        // The live runner only needs the title and question payload. Avoid
        // transferring unrelated quiz metadata during a synchronized join.
        .select("id, title, questions")
        .eq("id", session.quiz_id)
        .maybeSingle();

      if (error) throw error;
      if (!quiz || !Array.isArray(quiz.questions) || quiz.questions.length === 0) {
        toast({
          title: "Quiz questions unavailable",
          description: "The league has started, but its quiz has no questions. Please ask the administrator to check this quiz.",
          variant: "destructive",
        });
        return;
      }

      const hasValidQuestions = quiz.questions.every((question: any) =>
        question && typeof question.question === "string" && Array.isArray(question.options) && question.options.length > 0
      );
      if (!hasValidQuestions) {
        toast({
          title: "Quiz content needs attention",
          description: "Some questions are incomplete. Please ask the administrator to review this quiz.",
          variant: "destructive",
        });
        return;
      }

      setActiveLeagueSession({ ...session, quizzes: quiz });
      setInLeagueRunner(session.status === "active");
    } catch (error: any) {
      console.error("Could not load quiz for league:", error);
      toast({
        title: "Could not open league",
        description: "The quiz could not be loaded. Please try again when the database is available.",
        variant: "destructive",
      });
    } finally {
      setLoadingLeagueQuiz(false);
    }
  };

  const [activeBounty, setActiveBounty] = useState<any>(null);
  const [activeReformCampaign, setActiveReformCampaign] = useState<any>(null);
  const [activeLoan, setActiveLoan] = useState<any>(null);
  const [bountyVisible, setBountyVisible] = useState(true);
  const [uiReformVisible, setUiReformVisible] = useState(true);
  const { campaign: vacationCampaign } = useActiveVacationCampaign();

  useEffect(() => {
    supabase
      .from("system_settings")
      .select("key, value")
      .in("key", ["bug_bounty_visible_to_students", "ui_reform_visible_to_students"])
      .then(({ data }) => {
        if (data) {
          data.forEach((row) => {
            if (row.key === "bug_bounty_visible_to_students") {
              setBountyVisible(row.value !== "false" && row.value !== false);
            }
            if (row.key === "ui_reform_visible_to_students") {
              setUiReformVisible(row.value !== "false" && row.value !== false);
            }
          });
        }
      });

    if (user?.id) {
      supabase.from("bug_bounty_campaigns")
        .select("*")
        .eq("is_active", true)
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle()
        .then(({ data }) => setActiveBounty(data));

      supabase.from("ui_reform_campaigns" as any)
        .select("*")
        .order("created_at", { ascending: false })
        .limit(1)
        .then(({ data }) => {
          if (data && data.length > 0) setActiveReformCampaign(data[0]);
        });
    }
  }, [user?.id]);

  const fetchActiveLoan = async (userId: string) => {
    try {
      const { data } = await supabase
        .from("book_issues")
        .select("id, issue_date, due_date, accession_number, books(id, title, author, cover_url)")
        .eq("user_id", userId)
        .eq("status", "issued")
        .order("issue_date", { ascending: false })
        .limit(1)
        .maybeSingle();

      setActiveLoan(data || null);
    } catch (e) {
      console.warn("fetchActiveLoan error:", e);
    }
  };

  const [pendingFriendRequests, setPendingFriendRequests] = useState<any[]>([]);

  const fetchPendingFriendRequests = async () => {
    if (!user?.id) return;
    try {
      const { data: friendships } = await supabase
        .from("friendships")
        .select("id, requester_id, created_at")
        .eq("addressee_id", user.id)
        .eq("status", "pending");

      if (friendships && friendships.length > 0) {
        const requesterIds = friendships.map((f: any) => f.requester_id);
        const { data: profs } = await supabase.rpc("get_public_profiles", { _ids: requesterIds });
        const profMap = new Map((profs || []).map((p: any) => [p.id, p]));

        const enriched = friendships.map((f: any) => {
          const prof: any = profMap.get(f.requester_id) || {};
          let avatarUrl = prof.avatar_url || null;
          if (avatarUrl && !avatarUrl.startsWith("http")) {
            const { data: pub } = supabase.storage.from("avatars").getPublicUrl(avatarUrl);
            avatarUrl = pub?.publicUrl || null;
          }
          return {
            id: f.id,
            requester_id: f.requester_id,
            name: `${prof.first_name || ""} ${prof.last_name || ""}`.trim() || prof.username || "A student",
            student_class: prof.student_class,
            avatar_url: avatarUrl,
          };
        });
        setPendingFriendRequests(enriched);
      } else {
        setPendingFriendRequests([]);
      }
    } catch (e) {
      console.warn("Could not fetch pending friend requests:", e);
    }
  };

  const handleRespondFriendRequest = async (requestId: string, status: "accepted" | "rejected") => {
    try {
      const { error } = await supabase
        .from("friendships")
        .update({ status })
        .eq("id", requestId);
      if (error) throw error;
      toast({
        title: status === "accepted" ? "Friend request accepted! 🎉" : "Request declined",
      });
      setPendingFriendRequests((prev) => prev.filter((r) => r.id !== requestId));
    } catch (e: any) {
      toast({ title: "Action failed", description: e.message, variant: "destructive" });
    }
  };

  const navSections = useMemo(() => [
    {
      title: "Home",
      items: [
        { id: "overview" as Tab, label: "Overview", icon: Home },
        { id: "portfolio" as Tab, label: "My Portfolio", icon: FileText },
      ],
    },
    {
      title: "Study",
      items: [
        { id: "study-resources" as Tab, label: "Study (NCERT & Notes)", icon: BookMarked },
        { id: "skills-lab" as Tab, label: "Skills Lab", icon: Sparkles },
        { id: "career-hub" as Tab, label: "Career Hub", icon: GraduationCap },
        { id: "doubt-solver" as Tab, label: "AI Doubt Solver", icon: Bot },
        { id: "notes" as Tab, label: "My Notes", icon: StickyNote },
      ],
    },
    {
      title: "Library",
      items: [
        { id: "issued" as Tab, label: "My Books & Issues", icon: BookCheck },
        { id: "catalog" as Tab, label: "Books Catalog", icon: BookOpen },
        { id: "locator" as Tab, label: "Library Map", icon: Compass },
        ...(periodicalsVisible ? [{ id: "periodicals" as Tab, label: "Periodicals", icon: Newspaper }] : []),
      ],
    },
    {
      title: "Rewards",
      items: [
        { id: "quests" as Tab, label: "Daily Quests", icon: Target },
        { id: "houses" as Tab, label: "House Wars & Duels", icon: Shield },
        { id: "passport" as Tab, label: "Passport & XP Shop", icon: ShoppingBag },
        { id: "quizzes" as Tab, label: "Quizzes", icon: Brain },
        ...(hasEventWinnerRelease ? [{ id: "event-results" as Tab, label: "Event Awards", icon: Award }] : []),
        ...(hasRotationalRelease ? [{ id: "rotational-results" as Tab, label: "Monthly Honours", icon: Crown }] : []),
        { id: "badges" as Tab, label: "Badge Cabinet", icon: Award },
        ...(hasCertificates ? [{ id: "certificates" as Tab, label: "Certificates", icon: Award }] : []),
        { id: "rankings" as Tab, label: "Rankings", icon: Medal },
        { id: "games" as Tab, label: "Games Corner", icon: Gamepad2 },
        ...(FEATURE_FLAGS.communityAndFriendsChat ? [
          { id: "invite" as Tab, label: "Invite Friends (+250 XP)", icon: UserPlus },
        ] : []),
        { id: "vacation" as Tab, label: "Vacation Campaign", icon: Sun },
        ...(bountyVisible ? [{ id: "bounty" as Tab, label: "Bug Bounty", icon: Bug }] : []),
        ...(uiReformVisible ? [{ id: "ui-reform" as Tab, label: "UI Reform Challenge", icon: Palette }] : []),
        { id: "events" as Tab, label: "Events", icon: CalendarDays },
      ],
    },
    {
      title: "Profile",
      items: [
        { id: "support" as Tab, label: "Help & Support", icon: LifeBuoy },
        { id: "network" as Tab, label: "Network · Friends", icon: Users },
        { id: "feedback" as Tab, label: "Feedback", icon: MessageSquare },
        { id: "profile" as Tab, label: "My Profile", icon: User },
      ],
    },
  ], [periodicalsVisible, hasCertificates, bountyVisible, uiReformVisible, hasEventWinnerRelease, hasRotationalRelease]);

  const navItems = useMemo(() => {
    return navSections.flatMap((s) => s.items);
  }, [navSections]);

  useEffect(() => {
    if (activeTab !== "study-resources") setStudyTool(null);
  }, [activeTab]);

  const openLearning = (target: { tool?: string; classNumber?: string; subject?: string; chapterTitle?: string }) => {
    if (target.tool === "skills") { setActiveTab("skills-lab"); return; }
    if (target.tool === "careers") { setActiveTab("career-hub"); return; }
    if (target.tool) {
      setStudyTool(target.tool);
      setStudyResumeTarget(null);
      setActiveTab("study-resources");
      return;
    }
    if (target.subject || target.chapterTitle) {
      const extracted = Number(String(user?.student_class || "").match(/\d+/)?.[0] || 10);
      const classNumber = target.classNumber || String(Math.min(12, Math.max(6, extracted)));
      setStudyResumeTarget({ classNumber, subject: target.subject || "", chapterTitle: target.chapterTitle || "" });
      setStudyTool(null);
      setActiveTab("study-resources");
      return;
    }
    setActiveTab("study-resources");
  };

  useEffect(() => {
    checkAuth();
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, newSession) => {
      if (event === "SIGNED_OUT") {
        clearStoredAuthSession();
        navigate('/login', { replace: true });
      }
    });
    return () => {
      subscription.unsubscribe();
    };
  }, []);

  // Handle URL query parameters (e.g. ?tab=rotational-results or ?room=UXE6P0)
  useEffect(() => {
    const params = new URLSearchParams(location.search);
    const roomParam = params.get("room");
    const tabParam = params.get("tab") as Tab | null;

    if (tabParam && !FEATURE_FLAGS.communityAndFriendsChat && ["community", "chat", "invite"].includes(tabParam)) return;
    const legacyLearningTabs: Tab[] = ["materials", "ncert", "study-guide", "study", "books"];
    if (tabParam && (navItems.some(n => n.id === tabParam) || legacyLearningTabs.includes(tabParam) || tabParam === "rotational-results" || tabParam === "event-results")) {
      if (tabParam === "books") {
        setActiveTab("issued");
      } else if (tabParam === "study") {
        setActiveTab("study-resources");
      } else {
        setActiveTab(tabParam);
      }
    }

    if (roomParam) {
      const fetchRoomSession = async () => {
        try {
          const { data } = await supabase
            .from("quiz_sessions")
            .select("*, quizzes(title)")
            .eq("room_code", roomParam.toUpperCase().trim())
            .in("status", ["waiting", "active", "scheduled"])
            .maybeSingle();

          if (data) {
            await handleJoinQuizLeague(data);
          }
        } catch (e) {
          console.warn("Could not lookup league room from URL:", e);
        }
      };
      fetchRoomSession();
    }
  }, [location.search, navItems]);

  useEffect(() => {
    const activeSec = navSections.find((s) => s.items.some((i) => i.id === activeTab));
    if (activeSec && collapsedGroups[activeSec.title]) {
      setCollapsedGroups((prev) => ({ ...prev, [activeSec.title]: false }));
    }
  }, [activeTab, navSections]);

  const checkAuth = async () => {
    try {
      let session: any = null;
      try {
        const { data } = await supabase.auth.getSession();
        session = data?.session || null;
      } catch (e) {
        console.warn("getSession error:", e);
      }

      if (!session) {
        try {
          const { data: refreshData } = await supabase.auth.refreshSession();
          session = refreshData?.session || null;
        } catch (refreshErr) {
          console.warn("refreshSession error:", refreshErr);
        }
      }

      const isOffline = typeof navigator !== "undefined" && !navigator.onLine;

      // Check cached profile if available
      let cachedProfile: any = null;
      try {
        const stored = localStorage.getItem("dlms_user_profile");
        if (stored) cachedProfile = JSON.parse(stored);
      } catch {}

      if (!session && !isOffline) {
        clearStoredAuthSession();
        navigate('/login', { replace: true });
        return;
      }

      if (!session && isOffline && !cachedProfile) {
        navigate('/login', { replace: true });
        return;
      }

      const userId = session?.user?.id || cachedProfile?.id;
      let profile = cachedProfile;

      if (userId) {
        try {
          const { data, error } = await supabase.from('profiles').select('*').eq('id', userId).single();
          if (!error && data) {
            profile = data;
            try {
              localStorage.setItem("dlms_user_profile", JSON.stringify(data));
            } catch {}
          }
        } catch (netErr) {
          console.warn("Network error fetching profile, using cached profile:", netErr);
        }
      }

      if (!profile) {
        navigate('/login', { replace: true });
        return;
      }

      if (profile.is_approved === false) {
        toast({ title: "Account Pending", description: "Your account is pending admin approval.", variant: "destructive" });
        navigate('/login');
        return;
      }

      // Read needs_profile_update from auth metadata or profile column
      const metaNeedsUpdate = session?.user?.user_metadata?.needs_profile_update === true;
      const profileNeedsUpdate = (profile as any).needs_profile_update === true;
      const mergedUser = {
        ...profile,
        needs_profile_update: metaNeedsUpdate || profileNeedsUpdate,
        // Pre-fill from auth metadata if profile fields are empty
        first_name: profile.first_name || session?.user?.user_metadata?.first_name || "",
        last_name: profile.last_name || session?.user?.user_metadata?.last_name || "",
        student_class: profile.student_class || session?.user?.user_metadata?.student_class || "",
      };

      if (profile.points !== null && profile.points !== undefined) {
        try {
          const levelInfo = await getUserLevel(profile.points);
          if (levelInfo) setPreviousLevel(levelInfo.level_number);
        } catch (e) { console.error(e); }
      }
      setUser(mergedUser);
      if (userId) fetchActiveLoan(userId);
      if (mergedUser.student_class && profile.points !== null && profile.points !== undefined) {
        try {
          const { data: rankData, error: rankError } = await supabase.rpc('get_user_class_rank', { user_class: mergedUser.student_class, user_points: profile.points || 0 });
          if (!rankError && rankData !== null) setClassRank(rankData);
        } catch (e) { console.error(e); }
      }
    } catch (e) {
      console.warn("checkAuth unexpected error:", e);
    } finally {
      setLoading(false);
      loadingManager.hide();
    }
  };

  const checkLevelUp = async (newPoints: number) => {
    if (!user?.id || previousLevel === null) return;
    try {
      const newLevelData = await getUserLevel(newPoints);
      if (newLevelData) {
        const newLevel = newLevelData.level_number;
        if (newLevel > previousLevel) {
          setLevelUpBanner({ level_number: newLevel, name: newLevelData.name, icon_name: newLevelData.icon_name, color: newLevelData.color });
          sendLevelUpEmail(user.id, `Level ${newLevel}: ${newLevelData[0].name}`, newPoints);
        }
        setPreviousLevel(newLevel);
      }
    } catch (e) { console.error(e); }
  };

  useEffect(() => { if (user?.points && previousLevel !== null) checkLevelUp(user.points); }, [user?.points, previousLevel]);

  const handleLogout = async () => { await supabase.auth.signOut(); navigate('/login'); };
  const handleProfileUpdate = () => {
    // Permanently dismiss the dialog on the client side first.
    // This prevents checkAuth() from re-opening it even if auth metadata is stale.
    setProfileSetupComplete(true);
    setUser((prev: any) => prev ? { ...prev, needs_profile_update: false } : prev);
    // Refresh data in background (non-blocking)
    checkAuth();
  };

  const handleQuizComplete = async (result: { score: number; pointsEarned: number; totalPointsAwarded?: number; completionBonus?: number }) => {
    await Promise.all([checkAuth(), fetchQuizResults(), fetchChallenges(), fetchBadgesCount()]);
    const total = result.totalPointsAwarded ?? result.pointsEarned;
    toast({ title: "Quiz Completed! 🎉", description: `Score: ${result.score}% · Earned ${total} points!` });
    setSelectedQuiz(null);
  };

  const fetchCurrentBooks = async () => {
    if (!user?.id) return;
    const { data } = await supabase.from('book_issues').select('*, books (title, author, isbn, category, description, cover_url)').eq('user_id', user.id).eq('status', 'issued');
    setCurrentBooks(data || []); setCurrentBooksCount(data?.length || 0);
  };

  const fetchCurrentBooksCount = async () => {
    if (!user?.id) return;
    const { count } = await supabase.from("book_issues")
      .select("id", { count: "exact", head: true })
      .eq("user_id", user.id)
      .eq("status", "issued");
    setCurrentBooksCount(count || 0);
  };

  const fetchQuizResults = async () => {
    if (!user?.id) return;
    const { data } = await supabase.from('quiz_results').select('id, quiz_id, score, points_earned, answers, completed_at, quizzes(title)').eq('user_id', user.id).order('completed_at', { ascending: false }).limit(50);
    const results = (data || []).map((row: any) => ({
      id: row.id,
      quizId: row.quiz_id,
      quizTitle: row.quizzes?.title || "Quiz",
      score: row.score || 0,
      pointsEarned: row.points_earned || 0,
      completedAt: row.completed_at,
      answers: Array.isArray(row.answers) ? row.answers : [],
      totalQuestions: Array.isArray(row.answers) ? row.answers.length : 0,
      correctAnswers: Math.round((row.score || 0) / 100 * (Array.isArray(row.answers) ? row.answers.length : 0)),
      completionBonus: 0,
      totalPointsAwarded: row.points_earned || 0,
      timeSpent: 0,
    }));
    setQuizResults(results); setQuizResultsCount(results.length);
  };

  const fetchQuizResultsCount = async () => {
    if (!user?.id) return;
    const { count } = await supabase.from("quiz_results")
      .select("id", { count: "exact", head: true })
      .eq("user_id", user.id);
    setQuizResultsCount(count || 0);
  };

  const fetchAvailableQuizzes = useCallback(async () => {
    const { data } = await supabase.from('quizzes')
      .select('id, title, description, difficulty, time_limit, points_reward, questions, is_active, created_at, created_by')
      .eq('is_active', true).order('created_at', { ascending: false });
    setAvailableQuizzes(data?.map(q => ({ 
      id: q.id, 
      title: q.title, 
      description: q.description || '', 
      difficulty: q.difficulty, 
      timeLimit: q.time_limit, 
      pointsReward: q.points_reward, 
      completionBonus: (q as any).completion_bonus ?? 10, 
      questions: Array.isArray(q.questions) ? q.questions : [], 
      isActive: q.is_active, 
      createdAt: q.created_at, 
      createdBy: q.created_by 
    })) || []);
    setAvailableQuizzesLoaded(true);
  }, []);

  const fetchChallenges = async () => {
    const { data: challengeData } = await supabase.from('challenges')
      .select('id, title, description, target_value, type, reward_points, deadline, is_active')
      .eq('is_active', true).order('created_at', { ascending: false });
    if (!challengeData?.length) { setChallenges([]); return; }
    const { data: progressData } = await supabase.from('challenge_progress')
      .select('challenge_id, current_progress, is_completed, completed_at, is_claimed')
      .eq('user_id', user?.id).in('challenge_id', challengeData.map(c => c.id));
    setChallenges(challengeData.map(c => {
      const p = progressData?.find(pr => pr.challenge_id === c.id);
      return { id: c.id, title: c.title, description: c.description, targetValue: c.target_value, currentProgress: p?.current_progress || 0, type: c.type, reward: { points: c.reward_points }, deadline: c.deadline, isCompleted: p?.is_completed || false, completedAt: p?.completed_at, isClaimed: p?.is_claimed || false };
    }));
  };

  const fetchRecentActivities = async () => {
    if (!user?.id) return;
    const activities: any[] = [];
    
    // Fetch all activity types in parallel to eliminate sequential waterfall
    const [
      { data: bookIssues },
      { data: qr },
      { data: rh },
      { data: reqs },
      { data: ss },
      { data: gp }
    ] = await Promise.all([
      supabase.from('book_issues').select('created_at, books (title)').eq('user_id', user.id).order('created_at', { ascending: false }).limit(5),
      supabase.from('quiz_results').select('completed_at, score, points_earned, quizzes (title)').eq('user_id', user.id).order('completed_at', { ascending: false }).limit(5),
      supabase.from('reading_history').select('book_title, completed_date, points_earned').eq('user_id', user.id).order('completed_date', { ascending: false }).limit(5),
      supabase.from('book_requests').select('status, created_at, books (title)').eq('user_id', user.id).order('created_at', { ascending: false }).limit(3),
      supabase.from('study_sessions').select('material_title, ended_at, points_earned').eq('user_id', user.id).not('ended_at', 'is', null).order('ended_at', { ascending: false }).limit(5),
      supabase.from('game_plays').select('game_key, played_at, points_earned, is_win').eq('user_id', user.id).order('played_at', { ascending: false }).limit(5)
    ]);

    const isJunkEntry = (title: string) => {
      const cleaned = title.replace(/['"]/g, "").trim().toLowerCase();
      if (!cleaned) return true;
      return /\b(test\s*book|dummy|ojlk|asdf|qwerty|sample\s*book)\b/i.test(cleaned);
    };

    bookIssues?.forEach(i => {
      const bookTitle = (i.books as any)?.title || "";
      if (!isJunkEntry(bookTitle)) activities.push({ type: 'book', title: `Started reading '${bookTitle}'`, time: i.created_at });
    });
    qr?.forEach(r => {
      const qTitle = (r.quizzes as any)?.title || "Quiz";
      if (!isJunkEntry(qTitle)) activities.push({ type: 'quiz', title: `Completed quiz: ${qTitle}`, time: r.completed_at, score: r.score, points: r.points_earned });
    });
    rh?.forEach(e => {
      if (!isJunkEntry(e.book_title || "")) activities.push({ type: 'reading', title: `Finished reading '${e.book_title}'`, time: e.completed_date, points: e.points_earned });
    });
    reqs?.forEach(r => {
      const reqTitle = (r.books as any)?.title || "";
      if (!isJunkEntry(reqTitle)) activities.push({ type: 'request', title: `Requested book '${reqTitle}'`, time: r.created_at, status: r.status });
    });
    ss?.forEach(s => {
      const matTitle = s.material_title || "General study";
      if (!isJunkEntry(matTitle)) activities.push({ type: 'study', title: `Study session: ${matTitle}`, time: s.ended_at, points: s.points_earned });
    });
    gp?.forEach(g => { const name = g.game_key.replace(/-/g,' ').replace(/\b\w/g,(c:string)=>c.toUpperCase()); activities.push({ type: 'game', title: `Played: ${name}`, time: g.played_at, points: g.points_earned }); });

    // Date-only strings (e.g. "2026-08-08" from reading_history.completed_date) parse to
    // midnight UTC which in IST (+5:30) = 5:30 AM, pushing them above same-day activities.
    // Treat date-only strings as noon local time so they sort naturally in the timeline.
    const toMs = (t: string) => {
      if (!t) return 0;
      // ISO timestamp already has a 'T' — use as-is
      if (t.includes('T') || t.includes(' ')) return new Date(t).getTime();
      // Date-only string: append noon local time to avoid UTC midnight artifact
      return new Date(`${t}T12:00:00`).getTime();
    };
    activities.sort((a, b) => toMs(b.time) - toMs(a.time));
    setRecentActivities(activities.slice(0, 15));
  };

  const fetchMonthlyBooksRead = async () => {
    if (!user?.id) return;
    const start = new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString().split('T')[0];
    // Use count-only query — sends zero row data, just a header count
    const [{ count }, goal] = await Promise.all([
      supabase.from('reading_history')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', user.id).eq('status', 'approved').gte('completed_date', start),
      fetchMonthlyReadingGoal(),
    ]);
    setMonthlyBooksRead(count || 0);
    setSchoolReadingGoal(goal);
  };

  const fetchBadgesCount = async () => {
    if (!user?.id) return;
    try {
      // Automatic awards are maintained by database triggers on profile and activity updates.
      const [{ data: allBadges }, { data: awards }, { count: books }, { count: quizzes }, { data: streak }, actStats] = await Promise.all([
        supabase.from("badges").select("*").eq("is_active", true),
        supabase.from("badge_awards").select("badge_id").eq("user_id", user.id),
        supabase.from("reading_history").select("id", { count: "exact", head: true }).eq("user_id", user.id).eq("status", "approved"),
        supabase.from("quiz_results").select("id", { count: "exact", head: true }).eq("user_id", user.id),
        supabase.from("login_streaks").select("current_streak").eq("user_id", user.id).maybeSingle(),
        getUserActivityStats(user.id),
      ]);
      
      const manualAwards = new Set((awards || []).map((a: any) => a.badge_id));
      const act: any = actStats || {};
      const stats = {
        points: user.points || 0,
        booksRead: books || 0,
        quizzes: quizzes || 0,
        streak: streak?.current_streak || 0,
        postsCount: act.posts_count || 0,
        commentsCount: act.comments_count || 0,
        friendsCount: act.friends_count || 0,
        booksIssued: act.books_issued || 0,
        reviewsCount: act.reviews_count || 0,
      };
      
      const getStatValue = (type?: string) => {
        if (type === "points") return stats.points;
        if (type === "books_read") return stats.booksRead;
        if (type === "quizzes_completed") return stats.quizzes;
        if (type === "login_streak") return stats.streak;
        if (type === "posts_count") return stats.postsCount;
        if (type === "comments_count") return stats.commentsCount;
        if (type === "friends_count") return stats.friendsCount;
        if (type === "books_issued") return stats.booksIssued;
        if (type === "reviews_count") return stats.reviewsCount;
        return 0;
      };
      
      const unlockedCount = (allBadges || []).filter((b: any) => {
        if (manualAwards.has(b.id)) return true;
        if (b.criteria_type === "manual" || !b.criteria_type) return false;
        const target = b.criteria_value ?? 0;
        if (target <= 0) return false;
        return getStatValue(b.criteria_type) >= target;
      }).length;
      
      setBadgesEarnedCount(unlockedCount);
    } catch (e) {
      console.error("Error fetching badges count:", e);
    }
  };

  const handleJoinChallenge = (id: string) => console.log("Joining:", id);
  const handleClaimReward = async (id: string) => {
    await supabase.from('challenge_progress').update({ is_claimed: true }).eq('challenge_id', id).eq('user_id', user?.id);
    toast({ title: "Reward Claimed!" }); await Promise.all([checkAuth(), fetchChallenges()]);
  };

  useEffect(() => {
    if (!user?.id) return;
    const loadKey = `${user.id}:${activeTab}`;
    if (loadedStudentTabData.current.has(loadKey)) return;
    loadedStudentTabData.current.add(loadKey);

    if (activeTab === "overview") {
      void Promise.all([
        fetchCurrentBooksCount(),
        fetchQuizResultsCount(),
        fetchRecentActivities(),
        fetchMonthlyBooksRead(),
        fetchBadgesCount(),
        ...(FEATURE_FLAGS.communityAndFriendsChat ? [fetchPendingFriendRequests()] : []),
        supabase.from("library_fines").select("id", { count: "exact", head: true })
          .eq("user_id", user.id).eq("status", "pending")
          .then(({ count }) => setPendingFines(count || 0)),
        supabase.from("system_settings").select("value")
          .eq("key", "periodicals_visible_to_students").maybeSingle()
          .then(({ data }) => {
            const value = data?.value;
            setPeriodicalsVisible(value === true || value === "true" || (typeof value === "string" && value.replace(/"/g, "") === "true"));
          }),
        supabase.from("issued_certificates").select("id", { count: "exact", head: true })
          .eq("user_id", user.id)
          .then(({ count }) => setHasCertificates((count || 0) > 0)),
      ]);
    } else if (activeTab === "issued") {
      void Promise.all([
        fetchCurrentBooks(),
        supabase.from("book_issues")
          .select("id, status, issue_date, due_date, return_date, accession_number, books(title, author)")
          .eq("user_id", user.id)
          .order("issue_date", { ascending: false })
          .then(({ data }) => setIssueHistory(data || [])),
      ]);
    } else if (activeTab === "quizzes") {
      void fetchQuizResults();
    } else if (activeTab === "challenges") {
      void fetchChallenges();
    }
  }, [user?.id, activeTab]);

  useEffect(() => {
    if (user?.id && activeTab === "quizzes" && !availableQuizzesLoaded) {
      void fetchAvailableQuizzes();
    }
  }, [activeTab, availableQuizzesLoaded, user?.id, fetchAvailableQuizzes]);

  if (loading) {
    loadingManager.update("Loading your library dashboard...");
    return null;
  }
  if (!user) {
    loadingManager.update("Connecting to library services...");
    return null;
  }
  if (loadingLeagueQuiz) {
    return (
      <div className="fixed inset-0 z-[110] flex items-center justify-center bg-background p-6 text-center">
        <div>
          <div className="mx-auto mb-3 h-8 w-8 animate-spin rounded-full border-2 border-primary border-t-transparent" />
          <p className="text-sm font-medium">Loading quiz league…</p>
        </div>
      </div>
    );
  }
  if (selectedQuiz) return <StudentQuiz quiz={selectedQuiz} onComplete={handleQuizComplete} onBack={() => setSelectedQuiz(null)} />;

  if (activeLeagueSession) {
    return (
      <div className="fixed inset-0 z-[100] bg-background text-foreground flex flex-col h-dvh w-screen overflow-hidden select-none">
        {inLeagueRunner ? (
          <LiveQuizRunner
            quiz={activeLeagueSession.quizzes}
            sessionId={activeLeagueSession.id}
            isHost={false}
            initialSessionData={activeLeagueSession}
            currentUserProfile={user}
            onFinish={() => {
              setActiveLeagueSession(null);
              setInLeagueRunner(false);
              checkAuth();
            }}
          />
        ) : (
          <MultiplayerLobby
            quizId={activeLeagueSession.quiz_id}
            quizTitle={activeLeagueSession.league_name || activeLeagueSession.quizzes?.title || "Live Quiz League"}
            isHost={false}
            existingSessionId={activeLeagueSession.id}
            currentUserProfile={user}
            onStart={(_sessionId, sessionData) => {
              if (sessionData) setActiveLeagueSession((current: any) => ({ ...current, ...sessionData }));
              setInLeagueRunner(true);
            }}
            onCancel={() => setActiveLeagueSession(null)}
          />
        )}
      </div>
    );
  }

  const getTimeAgo = (d: string) => {
    const s = Math.floor((Date.now() - new Date(d).getTime()) / 1000);
    if (s < 60) return 'Just now'; if (s < 3600) return `${Math.floor(s/60)}m ago`;
    if (s < 86400) return `${Math.floor(s/3600)}h ago`; return `${Math.floor(s/86400)}d ago`;
  };

  return (
    <div className="h-dvh overflow-hidden bg-background flex">
      {/* Sidebar - Desktop */}
      <aside className="hidden lg:flex w-64 bg-card border-r border-border flex-col fixed h-dvh min-h-0 z-[var(--z-sticky)]">
        <div className="p-5 border-b border-border">
          <div className="flex items-center gap-3">
            <div className="flex items-center -space-x-2 shrink-0">
              <div className="w-10 h-10 rounded-full bg-slate-50 border border-slate-200 flex items-center justify-center overflow-hidden shadow-sm z-10" title="PM SHRI Logo">
                <img src="/logos/pm-shri.png" alt="PM SHRI" className="w-full h-full object-contain p-1" />
              </div>
              <div className="w-10 h-10 rounded-full bg-slate-50 border border-slate-200 flex items-center justify-center overflow-hidden shadow-sm z-20" title="School Logo">
                <img
                  src="/logos/kv-square.png"
                  alt="Kendriya Vidyalaya Sangathan logo"
                  className="w-full h-full object-contain p-1"
                  onError={(e) => {
                    const img = e.currentTarget as HTMLImageElement;
                    if (img.src !== window.location.origin + "/logos/kv-square.png" && !img.src.endsWith("/logos/kv-square.png")) {
                      img.src = "/logos/kv-square.png";
                    }
                  }}
                />
              </div>
            </div>
            <div className="min-w-0">
              <h1 className="truncate text-sm font-black tracking-tight text-foreground">
                KV SULUR <span className="text-primary">DLMS</span>
              </h1>
            </div>
          </div>
        </div>

        <nav aria-label="Student dashboard" className="flex-1 min-h-0 p-3 space-y-4 overflow-y-auto overscroll-contain">
          {navSections.map(sec => {
            const isCollapsed = Boolean(collapsedGroups[sec.title]);
            const hasActive = sec.items.some(i => i.id === activeTab);
            return (
              <div key={sec.title} className="space-y-1">
                {sec.title === "Home" ? (
                  <p className="px-3 py-1.5 text-[10px] font-bold uppercase tracking-wider text-muted-foreground/70">Home</p>
                ) : <button
                  type="button"
                  onClick={() => setCollapsedGroups(prev => ({ ...prev, [sec.title]: !prev[sec.title] }))}
                  className="w-full flex items-center justify-between text-[10px] font-bold text-muted-foreground/70 uppercase tracking-wider px-3 py-1.5 hover:text-foreground transition-colors group"
                  aria-expanded={!isCollapsed}
                >
                  <span className={hasActive ? "text-primary font-black" : ""}>{sec.title}</span>
                  <ChevronDown className={`h-3.5 w-3.5 text-muted-foreground transition-transform duration-200 ${isCollapsed ? "-rotate-90" : "rotate-0"}`} />
                </button>}
                {!isCollapsed && (
                  <div className="space-y-0.5 animate-in fade-in-50 duration-150">
                    {sec.items.map(item => (
                      <button
                        key={item.id}
                        title={item.label}
                        aria-label={item.label}
                        onClick={() => setActiveTab(item.id)}
                        className={`w-full min-h-11 flex items-center gap-2.5 px-3 py-2 rounded-xl text-xs font-semibold transition-all ${
                          activeTab === item.id
                            ? 'gradient-primary text-primary-foreground shadow-sm shadow-primary/25 font-bold'
                            : 'text-muted-foreground hover:bg-muted/70 hover:text-foreground'
                        }`}
                      >
                        <item.icon className={`h-4 w-4 shrink-0 ${activeTab === item.id ? 'text-white' : 'text-muted-foreground'}`} />
                        <span className="truncate">{item.label}</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            );
          })}
        </nav>

        <div className="shrink-0 p-4 border-t border-border space-y-3">
          <div className="flex items-center gap-3">
            <Avatar className="h-9 w-9 border border-border">
              {user?.avatar_url && <AvatarImage src={getAvatarUrl(user.avatar_url)} className="object-cover" />}
              <AvatarFallback className="gradient-primary text-primary-foreground font-bold text-sm">
                {user?.first_name?.[0]}{user?.last_name?.[0]}
              </AvatarFallback>
            </Avatar>
            <div className="min-w-0 flex-1">
              <p className="text-sm font-medium text-foreground truncate flex items-center gap-1.5">
                <span>{user?.first_name} {user?.last_name}</span>
                <RotationalWinnerBadge userId={user?.id} size="xs" />
              </p>
              <p className="text-xs text-muted-foreground">Class {user?.student_class}</p>
            </div>
            <NotificationBell />
          </div>
          <Button variant="outline" size="sm" className="w-full" onClick={handleLogout}>
            <LogOut className="h-4 w-4 mr-2" /> Logout
          </Button>
        </div>
      </aside>

      <div className="flex min-h-0 min-w-0 flex-1 flex-col lg:ml-64">
        {/* Mobile Header — in flow above the scroller, fully opaque */}
        <header className="app-header relative z-[var(--z-nav)] flex items-center justify-between gap-2 px-2.5 lg:hidden">
          <div className="flex min-w-0 items-center gap-1.5">
            <button
              aria-label={mobileNavOpen ? "Close menu" : "Open menu"}
              aria-expanded={mobileNavOpen}
              onClick={() => {
                setMobileNavOrigin("top");
                setMobileNavOpen(!mobileNavOpen);
              }}
              className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl text-foreground transition-colors hover:bg-muted"
            >
              {mobileNavOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
            </button>
            <div className="flex min-w-0 items-center gap-2">
              <span className="grid h-8 w-8 shrink-0 place-items-center overflow-hidden rounded-full border border-border bg-white shadow-xs">
                <img src="/logos/kv-square.png" alt="KV Sulur" className="h-full w-full object-contain p-0.5" />
              </span>
              <p className="truncate text-sm font-black leading-none tracking-tight text-foreground">
                KV SULUR <span className="text-primary">DLMS</span>
              </p>
            </div>
          </div>
          <div className="flex shrink-0 items-center gap-0.5">
            <NotificationBell />
            <Button aria-label="Search library catalog" variant="ghost" size="icon" className="h-11 w-11 rounded-xl" onClick={() => setActiveTab("catalog")}><Search className="h-4 w-4" /></Button>
          </div>
          <StudentMobileNav
            open={mobileNavOpen}
            onOpenChange={setMobileNavOpen}
            origin={mobileNavOrigin}
            activeTab={activeTab}
            sections={navSections}
            onSelect={(id) => setActiveTab(id as Tab)}
            onLogout={handleLogout}
            user={user}
            schoolName={settings.school_name}
            schoolTagline={settings.school_tagline}
          />
        </header>

        {/* Main Content */}
        <main
          ref={mainScrollRef}
          data-dashboard-scroll
          className="app-main-scroll min-h-0 flex-1 overflow-y-auto overflow-x-hidden overscroll-y-contain"
        >
        <div key={activeTab} className="mx-auto w-full min-w-0 max-w-6xl p-4 sm:p-5 lg:p-6 lg:pt-3 animate-in fade-in slide-in-from-bottom-2 duration-300">
          {levelUpBanner && <LevelUpBanner newLevel={levelUpBanner} onClose={() => setLevelUpBanner(null)} />}
          <EventWinnerReleaseBanner onAvailabilityChange={setHasEventWinnerRelease} onOpen={() => { setActiveTab("event-results"); navigate("?tab=event-results", { replace: true }); }} />
          <RotationalWinnerReleaseBanner onAvailabilityChange={setHasRotationalRelease} onOpen={() => { setActiveTab("rotational-results"); navigate("?tab=rotational-results", { replace: true }); }} />
          {activeTab !== "vacation" && activeTab !== "overview" && (
            <VacationPromoStrip onOpen={() => setActiveTab("vacation")} />
          )}

          {/* Overview Tab */}
          {activeTab === "overview" && (
            <Overview
              user={user}
              classRank={classRank}
              pendingFines={pendingFines}
              streakData={streakData}
              checkAuth={checkAuth}
              currentBooksCount={currentBooksCount}
              quizResultsCount={quizResultsCount}
              monthlyBooksRead={monthlyBooksRead}
              schoolReadingGoal={schoolReadingGoal}
              badgesEarnedCount={badgesEarnedCount}
              recentActivities={recentActivities}
              pendingFriendRequests={FEATURE_FLAGS.communityAndFriendsChat ? pendingFriendRequests : []}
              handleRespondFriendRequest={FEATURE_FLAGS.communityAndFriendsChat ? handleRespondFriendRequest : undefined}
              bountyVisible={bountyVisible}
              activeBounty={activeBounty}
              uiReformVisible={uiReformVisible}
              activeReformCampaign={activeReformCampaign}
              capsuleEnabled={capsuleEnabled}
              setShowMemoryCapsule={setShowMemoryCapsule}
              handleJoinQuizLeague={handleJoinQuizLeague}
              setActiveTab={setActiveTab}
              onResumeChapter={(target) => { setStudyResumeTarget(target); setActiveTab("study-resources"); }}
              onOpenLearning={openLearning}
            />
          )}

          {activeTab === "events" && user?.id && <EventsList userId={user.id} />}
          {activeTab === "event-results" && <EventWinnerReleasePage />}
          {activeTab === "rotational-results" && <RotationalWinnerReleasePage />}

          {/* Books Tab — reading history + issue history */}
          {activeTab === "books" && (
            <div className="space-y-6">
              <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
                <div>
                  <h2 className="text-xl font-bold text-foreground">My Books</h2>
                  <p className="text-sm text-muted-foreground">Your personal reading log and borrow history</p>
                </div>
                <div className="flex flex-wrap gap-2 w-full sm:w-auto">
                  <Button variant="outline" size="sm" className="flex-1 sm:flex-none border-indigo-200 text-indigo-700 hover:bg-indigo-50 font-bold h-9" onClick={() => navigate('/catalog')}>
                    <Search className="h-4 w-4 mr-2" /> Browse Catalog
                  </Button>
                  <Button size="sm" variant="secondary" className="flex-1 sm:flex-none h-9" onClick={() => setActiveTab("issued")}>
                    <BookCheck className="h-4 w-4 mr-2" /> Book Issued hub
                  </Button>
                </div>
              </div>

              <Card className="border-border/50">
                <CardHeader>
                  <CardTitle className="text-lg">Reading History</CardTitle>
                  <CardDescription>Books you logged as read (for points & goals)</CardDescription>
                </CardHeader>
                <CardContent><ReadingHistoryManager /></CardContent>
              </Card>

              <Card className="border-border/50">
                <CardHeader>
                  <CardTitle className="text-lg">Issued book history</CardTitle>
                  <CardDescription>Every book the library has issued to you</CardDescription>
                </CardHeader>
                <CardContent className="space-y-2">
                  {issueHistory.length === 0 && (
                    <p className="text-sm text-muted-foreground text-center py-8">No issued books yet.</p>
                  )}
                  {issueHistory.map((i) => {
                    const overdue = i.status === "issued" && i.due_date && new Date(i.due_date) < new Date();
                    return (
                      <div key={i.id} className="flex flex-wrap items-center justify-between gap-2 p-3 rounded-lg border text-sm">
                        <div className="min-w-0">
                          <p className="font-medium truncate">{i.books?.title || "Book"}</p>
                          <p className="text-xs text-muted-foreground">
                            {i.books?.author || "—"}
                            {i.issue_date ? ` · Issued ${new Date(i.issue_date).toLocaleDateString()}` : ""}
                            {i.return_date ? ` · Returned ${new Date(i.return_date).toLocaleDateString()}` : i.due_date ? ` · Due ${new Date(i.due_date).toLocaleDateString()}` : ""}
                          </p>
                        </div>
                        <Badge variant={overdue ? "destructive" : i.status === "returned" ? "secondary" : "default"}>
                          {overdue ? "Overdue" : i.status}
                        </Badge>
                      </div>
                    );
                  })}
                </CardContent>
              </Card>
            </div>
          )}

          {activeTab === "issued" && user?.id && (
            <IssuedBooksHub userId={user.id} currentBooks={currentBooks} />
          )}

          {/* Embedded Library Catalog */}
          {activeTab === "catalog" && (
            <Suspense fallback={<div className="py-8 text-center text-sm text-muted-foreground">Loading catalog…</div>}>
              <Catalog embedded />
            </Suspense>
          )}

          {/* Notes */}
          {activeTab === "notes" && user?.id && <StudentNotes userId={user.id} />}

          {/* Study Materials */}
          {activeTab === "materials" && <StudyMaterials studentClass={user?.student_class} />}
          {activeTab === "study-resources" && <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading Study…</div>}><StudyHub studentClass={user?.student_class} subjectStream={user?.subject_stream} userId={user?.id} studentName={`${user?.first_name || ""} ${user?.last_name || ""}`.trim()} initialChapter={studyResumeTarget} initialTool={studyTool as any} onInitialChapterOpened={() => setStudyResumeTarget(null)} onOpenDoubt={() => setActiveTab("doubt-solver")} /></Suspense>}
          {activeTab === "skills-lab" && <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading Skills Lab…</div>}><SkillsLab studentClass={user?.student_class} userId={user?.id} /></Suspense>}
          {activeTab === "career-hub" && <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading Career Hub…</div>}><CareerHub studentClass={user?.student_class} userId={user?.id} /></Suspense>}
          {activeTab === "doubt-solver" && user?.id && <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading doubt solver…</div>}><StudyDoubtSolver userId={user.id} studentClass={user?.student_class} onOpenResources={() => setActiveTab("study-resources")} /></Suspense>}

          {/* NCERT Books */}
          {activeTab === "ncert" && <NCERTBooks studentClass={user?.student_class} />}

          {/* CBSE Question Bank & Past Papers Vault */}
          {activeTab === "cbse-vault" && <CBSEQuestionBankVault studentClass={user?.student_class} />}

          {/* Teacher Curriculum Companions */}
          {activeTab === "curriculum" && <TeacherCurriculumLists studentClass={user?.student_class} />}

          {/* Games Corner */}
          {activeTab === "games" && user?.id && <div className="space-y-5"><ChristmasSeasonCard onNavigateTab={(t) => setActiveTab(t as Tab)} /><GamesCorner userId={user.id} onPointsEarned={checkAuth} /></div>}

          {/* Study Tracker */}
          {activeTab === "study" && user?.id && (
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
               <div className="lg:col-span-3">
                 <StudyTracker userId={user.id} studentClass={user?.student_class} />
               </div>
            </div>
          )}

          {/* Chapter Study */}
          {activeTab === "study-guide" && user?.id && (
            <StudyGuide userId={user.id} studentClass={user?.student_class} />
          )}

          {/* Community (includes Book Clubs tab) */}
          {FEATURE_FLAGS.communityAndFriendsChat && activeTab === "community" && user?.id && <Community currentUserId={user.id} isAdmin={false} onOpenChat={() => setActiveTab("chat")} />}
          {FEATURE_FLAGS.communityAndFriendsChat && activeTab === "chat" && user?.id && <FriendsChat userId={user.id} />}

          {/* Quizzes Tab */}
          {activeTab === "quizzes" && (
            <div className="space-y-6">
              <UpcomingQuizLeagueCard
                userId={user?.id}
                userClass={user?.student_class}
                onJoinLeague={handleJoinQuizLeague}
              />
              <QuizPage quizzes={availableQuizzes} results={quizResults} onSelectQuiz={setSelectedQuiz} loading={!availableQuizzesLoaded} />
            </div>
          )}

          {/* Daily Quests Tab */}
          {activeTab === "quests" && user?.id && (
            <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading Daily Quests…</div>}>
              <div className="space-y-5">
                <ChristmasSeasonCard onNavigateTab={(t) => setActiveTab(t as Tab)} />
                <div className="rounded-2xl border border-border bg-card p-4 sm:p-5 shadow-xs">
                  <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    <Target className="h-4 w-4 text-foreground" /> Daily Habits
                  </div>
                  <h2 className="mt-1 text-xl sm:text-2xl font-black tracking-tight text-foreground">Daily Quests</h2>
                  <p className="mt-0.5 text-xs sm:text-sm text-muted-foreground">
                    Complete verified library actions and solve today's book clue to earn bonus XP every day.
                  </p>
                </div>
                <div className="grid grid-cols-1 xl:grid-cols-2 gap-4 items-stretch">
                  <DailyMissionsCard
                    userId={user.id}
                    onPointsClaimed={checkAuth}
                    onNavigateTab={(t) => setActiveTab(t as Tab)}
                  />
                  <GuessTheBookCard userId={user.id} onPointsClaimed={checkAuth} />
                </div>
              </div>
            </Suspense>
          )}

          {/* House Wars & Duels Tab */}
          {activeTab === "houses" && user?.id && (
            <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading House Wars…</div>}>
              <div className="space-y-5">
                <ChristmasSeasonCard onNavigateTab={(t) => setActiveTab(t as Tab)} />
                <div className="rounded-2xl border border-border bg-card p-4 sm:p-5 shadow-xs">
                  <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    <Shield className="h-4 w-4 text-foreground" /> Friendly Competition
                  </div>
                  <h2 className="mt-1 text-xl sm:text-2xl font-black tracking-tight text-foreground">House Wars & Reading Duels</h2>
                  <p className="mt-0.5 text-xs sm:text-sm text-muted-foreground">
                    Classes 6–10 compete by section (Layam, Ragam, Thalam, Bhavam, Swaram) — or challenge a classmate to a verified 7-day duel.
                  </p>
                </div>
                <div className="grid grid-cols-1 xl:grid-cols-2 gap-4 items-start">
                  <HouseWarsCard userId={user.id} />
                  <ReadingDuelsCard userId={user.id} />
                </div>
              </div>
            </Suspense>
          )}

          {/* Monthly Reading Passport & XP Perk Shop Tab */}
          {activeTab === "passport" && user?.id && (
            <Suspense fallback={<div className="py-10 text-center text-sm text-muted-foreground">Loading Passport & XP Shop…</div>}>
              <div className="space-y-5">
                <div className="rounded-2xl border border-border bg-card p-4 sm:p-5 shadow-xs">
                  <div className="flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-muted-foreground">
                    <MapIcon className="h-4 w-4 text-foreground" /> Seasons & Perks
                  </div>
                  <h2 className="mt-1 text-xl sm:text-2xl font-black tracking-tight text-foreground">Reading Passport & XP Shop</h2>
                  <p className="mt-0.5 text-xs sm:text-sm text-muted-foreground">
                    Collect monthly stamps for bonus XP, then spend your XP on Streak Freezes, avatar frames, and profile titles.
                  </p>
                </div>
                <ReadingPassportCard userId={user.id} onPointsClaimed={checkAuth} />
                <XpShopCard userId={user.id} onBalanceChanged={checkAuth} />
              </div>
            </Suspense>
          )}

          {/* Challenges Tab */}
          {activeTab === "challenges" && (
            <Card className="border-border/50">
              <CardHeader>
                <CardTitle className="flex items-center gap-2"><Target className="h-5 w-5 text-accent" /> Reading Challenges & Rewards</CardTitle>
                <CardDescription>Join challenges to earn extra points and rewards</CardDescription>
              </CardHeader>
              <CardContent>
                <ReadingChallenges challenges={challenges} onJoinChallenge={handleJoinChallenge} onClaimReward={handleClaimReward} />
              </CardContent>
            </Card>
          )}

          {/* Badges Tab */}
          {activeTab === "badges" && user?.id && <BadgeCabinet userId={user.id} />}

          {/* Certificates Tab */}
          {activeTab === "certificates" && user?.id && hasCertificates && (
            <StudentCertificates
              userId={user.id}
              userName={`${user.first_name || ""} ${user.last_name || ""}`.trim()}
            />
          )}

          {activeTab === "periodicals" && periodicalsVisible && <Periodicals />}

          {/* Rankings Tab */}
          {activeTab === "rankings" && <Rankings user={user} />}

          {/* Network Tab */}
          {activeTab === "network" && user?.id && <NetworkTab user={user} />}

          {activeTab === "support" && user?.id && <SupportCenter user={user} />}

          {activeTab === "locator" && <LibraryMapExplorer />}

          {/* Portfolio Tab */}
          {activeTab === "portfolio" && user?.id && <StudentPortfolio userId={user.id} embedded />}

          {/* Feedback Tab */}
          {activeTab === "feedback" && <Feedback isEmbedded={true} />}
          {activeTab === "bounty" && <BugBountyManager />}
          {activeTab === "ui-reform" && <UIReformChallengeView userId={user?.id} onOpenCatalog={() => navigate("/catalog")} />}
          {activeTab === "vacation" && (
            <VacationStudentPage
              userId={user?.id}
              userClass={user?.student_class}
              userName={user?.first_name ? `${user.first_name} ${user.last_name || ""}`.trim() : undefined}
              onJoinQuizLeague={(session) => {
                setActiveLeagueSession(session);
                if (session.status === "active") {
                  setInLeagueRunner(true);
                }
              }}
              onNavigateToQuizzes={() => setActiveTab("quizzes")}
            />
          )}

          {/* Invite Tab */}
          {activeTab === "invite" && user?.id && (
            <InviteTab
              userId={user.id}
              userName={user?.first_name ? `${user.first_name} ${user.last_name || ""}`.trim() : undefined}
              admissionNumber={user?.admission_number}
              inviteCode={user?.invite_code}
              userPoints={user?.points}
            />
          )}

          {/* Profile Tab */}
          {activeTab === "profile" && <StudentProfile user={user} onProfileUpdate={handleProfileUpdate} />}
        </div>
        </main>
      </div>

      {!profileSetupComplete && user?.needs_profile_update && (
        <ProfileCompletionDialog
          open={true}
          user={user}
          onComplete={handleProfileUpdate}
        />
      )}

      {/* Book Request Dialog */}
      <BookRequestForm open={showBookRequest} onOpenChange={setShowBookRequest} onSuccess={() => setShowBookRequest(false)} />
      
      {/* Monthly Memory Capsule (Spotify Wrapped Style) */}
      <MemoryCapsule
        isOpen={showMemoryCapsule}
        onClose={() => setShowMemoryCapsule(false)}
        userId={user?.id}
        userName={user?.first_name ? `${user.first_name} ${user.last_name || ""}` : "Student"}
        studentClass={user?.student_class ? `Class ${user.student_class}` : "Student"}
        selectedMonth={capsuleMonth}
      />

      {/* Celebratory Winner Popup (Rotational Badges & Event Winners) */}
      {user?.id && <RotationalBadgeWinningPopup userId={user.id} />}

      {/* Keep the assistant out of social chat and dedicated doubt solver screens. */}
      {activeTab !== "community" && activeTab !== "chat" && activeTab !== "doubt-solver" && !mobileNavOpen && <LibraryBot />}

      <MobileBottomNav
        activeTab={activeTab}
        onTabChange={(tab) => setActiveTab(tab as Tab)}
        onOpenMenu={() => {
          setMobileNavOrigin("bottom");
          setMobileNavOpen(true);
        }}
        showVacationCenter={Boolean(vacationCampaign && ["active", "paused"].includes(vacationCampaign.status))}
      />
    </div>
  );
};

export default StudentDashboard;
