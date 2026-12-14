// @ts-nocheck
import { useState, useEffect } from "react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter } from "@/components/ui/dialog";
import { Switch } from "@/components/ui/switch";
import { Label } from "@/components/ui/label";
import { Input } from "@/components/ui/input";
import { Plus, Edit, Edit3, Trash2, Play, Pause, Trophy, Award, FileText, Upload, Users, Calendar, Clock, Zap, Flame, Sparkles, Download, Share2, Copy, ShieldCheck } from "lucide-react";
import { Quiz } from "@/types/quiz";
import { QuizForm } from "./QuizForm";
import BulkImportQuiz from "./BulkImportQuiz";
import { MultiplayerLobby } from "./MultiplayerLobby";
import { LiveQuizRunner } from "./LiveQuizRunner";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { toast as sonnerToast } from "sonner";
import { triggerWinnerConfetti } from "@/lib/confetti";

interface QuizResult {
  id: string;
  score: number;
  points_earned: number;
  completed_at: string;
  answers: any;
  quiz_id: string;
  user_id: string;
  quizzes?: {
    title: string;
    subject: string;
    questions?: any[];
  };
  profiles?: {
    first_name: string;
    last_name: string;
    admission_number: string;
    student_class: string;
  };
}

interface LeagueSession {
  id: string;
  quiz_id: string;
  room_code: string;
  league_name?: string;
  scheduled_start_at?: string;
  target_class?: string;
  time_per_question?: number;
  speed_bonus?: boolean;
  streak_bonus?: boolean;
  auto_start?: boolean;
  max_participants?: number;
  status: string;
  created_at: string;
  quizzes?: {
    title: string;
    subject: string;
    questions?: any[];
  };
  registrations_count?: number;
}

interface LeagueStanding {
  rank_position: number;
  user_id: string;
  display_name: string;
  score: number;
  strikes: number;
  disqualified: boolean;
  prize_points: number;
  completed_at: string;
}

const QuizManager = () => {
  const LEAGUE_PAGE_SIZE = 30;
  const [quizzes, setQuizzes] = useState<Quiz[]>([]);
  const [quizResults, setQuizResults] = useState<QuizResult[]>([]);
  const [leagueSessions, setLeagueSessions] = useState<LeagueSession[]>([]);
  const [activeTab, setActiveTab] = useState("leagues");
  const [showQuizForm, setShowQuizForm] = useState(false);
  const [editingQuiz, setEditingQuiz] = useState<Quiz | null>(null);
  const [loading, setLoading] = useState(false);
  const [resultsLoading, setResultsLoading] = useState(true);
  const [leaguesLoading, setLeaguesLoading] = useState(true);
  const [leagueLoadError, setLeagueLoadError] = useState(false);
  const [loadingMoreLeagues, setLoadingMoreLeagues] = useState(false);
  const [hasMoreLeagues, setHasMoreLeagues] = useState(false);
  const [quizzesLoaded, setQuizzesLoaded] = useState(false);
  const [resultsLoaded, setResultsLoaded] = useState(false);
  const [hostingQuiz, setHostingQuiz] = useState<Quiz | null>(null);
  const [liveSessionId, setLiveSessionId] = useState<string | null>(null);
  const [hostingLeagueSessionId, setHostingLeagueSessionId] = useState<string | null>(null);
  const { toast } = useToast();

  // Schedule League Dialog State
  const [showScheduleDialog, setShowScheduleDialog] = useState(false);
  const [selectedQuizId, setSelectedQuizId] = useState<string>("");
  const [leagueName, setLeagueName] = useState("");
  const [scheduledDateTime, setScheduledDateTime] = useState("");
  const [targetClass, setTargetClass] = useState("all");
  const [timePerQuestion, setTimePerQuestion] = useState(30);
  const [speedBonus, setSpeedBonus] = useState(true);
  const [streakBonus, setStreakBonus] = useState(true);
  const [autoStart, setAutoStart] = useState(true);
  const [isScheduling, setIsScheduling] = useState(false);

  // Edit League Dialog State
  const [editingLeagueSession, setEditingLeagueSession] = useState<LeagueSession | null>(null);
  const [editLeagueName, setEditLeagueName] = useState("");
  const [editScheduledTime, setEditScheduledTime] = useState("");
  const [editTimePerQuestion, setEditTimePerQuestion] = useState(30);
  const [editTargetClass, setEditTargetClass] = useState("all");
  const [editMaxParticipants, setEditMaxParticipants] = useState<string>("");
  const [isSavingLeagueEdit, setIsSavingLeagueEdit] = useState(false);
  const [isGrantingPoints, setIsGrantingPoints] = useState<string | null>(null);
  const [viewingLeagueResults, setViewingLeagueResults] = useState<LeagueSession | null>(null);
  const [leagueStandings, setLeagueStandings] = useState<LeagueStanding[]>([]);
  const [leagueStandingsLoading, setLeagueStandingsLoading] = useState(false);
  const [repairingQuizDuplicates, setRepairingQuizDuplicates] = useState(false);
  const [analysisQuizId, setAnalysisQuizId] = useState("all");

  useEffect(() => {
    loadLeagueSessions();
  }, []);

  useEffect(() => {
    if (activeTab === "quizzes" && !quizzesLoaded) void loadQuizzes();
    if (activeTab === "results" && !resultsLoaded) {
      void loadQuizResults();
      if (!quizzesLoaded) void loadQuizzes();
    }
  }, [activeTab, quizzesLoaded, resultsLoaded]);

  const loadQuizzes = async () => {
    try {
      setLoading(true);
      const { data, error } = await supabase
        .from('quizzes')
        .select('*')
        .order('created_at', { ascending: false });

      if (error) {
        console.error('Error loading quizzes:', error);
        toast({
          title: "Error",
          description: "Failed to load quizzes",
          variant: "destructive",
        });
        return [];
      }

      // Transform data to match Quiz interface
      const transformedQuizzes: Quiz[] = (data || []).map(quiz => ({
        id: quiz.id,
        title: quiz.title,
        description: quiz.description || '',
        subject: quiz.subject,
        difficulty: quiz.difficulty as 'easy' | 'medium' | 'hard',
        questions: quiz.questions as any[],
        timeLimit: quiz.time_limit,
        pointsReward: quiz.points_reward,
        isActive: quiz.is_active || false,
        createdAt: quiz.created_at || new Date().toISOString(),
        createdBy: quiz.created_by
      }));

      setQuizzes(transformedQuizzes);
      setQuizzesLoaded(true);
      return transformedQuizzes;
    } catch (error) {
      console.error('Error loading quizzes:', error);
      return [];
    } finally {
      setLoading(false);
    }
  };

  const loadQuizResults = async () => {
    try {
      const { data, error } = await supabase
        .from('quiz_results')
        .select("id, score, points_earned, completed_at, answers, quiz_id, user_id, quizzes(title, subject, questions)")
        .order('completed_at', { ascending: false });

      if (error) {
        console.error('Error loading quiz results:', error);
        toast({
          title: "Error",
          description: "Failed to load quiz results",
          variant: "destructive",
        });
        return;
      }

      const results = data || [];
      const userIds = [...new Set(results.map((result) => result.user_id).filter(Boolean))];
      const profileChunks = Array.from({ length: Math.ceil(userIds.length / 200) }, (_, index) => userIds.slice(index * 200, (index + 1) * 200));
      const profileResponses = await Promise.all(profileChunks.map((ids) =>
        supabase.from("profiles")
          .select("id, first_name, last_name, admission_number, student_class")
          .in("id", ids)
      ));
      const profileById = new Map(profileResponses.flatMap(({ data: profiles }) =>
        (profiles || []).map((profile) => [profile.id, profile] as const)
      ));
      const resultsWithProfiles = results.map((result) => {
        const profile = profileById.get(result.user_id);
        return {
          ...result,
          profiles: profile ? {
            first_name: profile.first_name || "",
            last_name: profile.last_name || "",
            admission_number: profile.admission_number || "",
            student_class: profile.student_class || "",
          } : undefined,
        };
      });

      setQuizResults(resultsWithProfiles);
      setResultsLoaded(true);
    } catch (error) {
      console.error('Error loading quiz results:', error);
    } finally {
      setResultsLoading(false);
    }
  };

  const repairDuplicateQuizAttempts = async (silentIfClean = false) => {
    setRepairingQuizDuplicates(true);
    try {
      const { data, error } = await (supabase as any).rpc("admin_repair_duplicate_quiz_attempts");
      if (error) throw error;
      const summary = data as { removed_attempts?: number; students_notified?: number; points_reversed?: number } | null;
      const removed = Number(summary?.removed_attempts) || 0;
      if (removed || !silentIfClean) {
        toast({
          title: removed ? "Duplicate attempts cleaned up" : "No duplicate attempts found",
          description: removed
            ? `Removed ${removed} extra result(s), reversed ${Number(summary?.points_reversed) || 0} XP, and notified ${Number(summary?.students_notified) || 0} student(s).`
            : "All student quiz results are already limited to one attempt per quiz.",
        });
      }
      await loadQuizResults();
    } catch (error: any) {
      toast({ title: "Could not check quiz attempts", description: error?.message || "Please try again.", variant: "destructive" });
    } finally {
      setRepairingQuizDuplicates(false);
    }
  };

  useEffect(() => {
    void repairDuplicateQuizAttempts(true);
    // Run an automatic integrity check when an admin opens Quiz Manager.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const loadLeagueSessions = async (append = false) => {
    try {
      if (append) setLoadingMoreLeagues(true);
      else setLeaguesLoading(true);
      if (!append) setLeagueLoadError(false);
      const offset = append ? leagueSessions.length : 0;
      const { data, error } = await supabase
        .from("quiz_sessions")
        .select("id, quiz_id, host_id, room_code, league_name, scheduled_start_at, target_class, time_per_question, speed_bonus, streak_bonus, auto_start, max_participants, status, created_at, quizzes(title, subject)")
        .eq("is_league", true)
        .order("created_at", { ascending: false })
        .range(offset, offset + LEAGUE_PAGE_SIZE - 1);

      if (error) {
        console.warn("Could not load league sessions:", error);
        setLeagueLoadError(true);
        return;
      }

      const sessions = data || [];
      setHasMoreLeagues(sessions.length === LEAGUE_PAGE_SIZE);
      const sessionIds = sessions.map((session: any) => session.id);
      const { data: registrations } = sessionIds.length
        ? await supabase.from("quiz_league_registrations" as any)
          .select("session_id")
          .in("session_id", sessionIds)
        : { data: [] };
      const registrationCounts = new Map<string, number>();
      (registrations || []).forEach((registration: any) => {
        registrationCounts.set(registration.session_id, (registrationCounts.get(registration.session_id) || 0) + 1);
      });
      const leaguesWithCounts = sessions.map((session: any) => ({
        ...session,
        registrations_count: registrationCounts.get(session.id) || 0,
      }));

      setLeagueSessions((current) => append ? [...current, ...leaguesWithCounts] : leaguesWithCounts);
    } catch (err) {
      console.warn("Error fetching leagues:", err);
      setLeagueLoadError(true);
    } finally {
      setLeaguesLoading(false);
      setLoadingMoreLeagues(false);
    }
  };

  const handleOpenScheduleModal = async (quiz?: Quiz) => {
    const availableQuizzes = quizzesLoaded ? quizzes : await loadQuizzes();
    if (quiz) {
      setSelectedQuizId(quiz.id);
      setLeagueName(`${quiz.title} - Live Championship`);
    } else if (availableQuizzes?.length) {
      setSelectedQuizId(availableQuizzes[0].id);
      setLeagueName(`${availableQuizzes[0].title} - Live Championship`);
    }
    const tomorrow = new Date();
    tomorrow.setDate(tomorrow.getDate() + 1);
    tomorrow.setHours(10, 0, 0, 0);
    const tzOffset = tomorrow.getTimezoneOffset() * 60000;
    const localISOTime = new Date(tomorrow.getTime() - tzOffset).toISOString().slice(0, 16);
    setScheduledDateTime(localISOTime);

    setShowScheduleDialog(true);
  };

  const handleCreateLeagueSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedQuizId) {
      sonnerToast.error("Please choose a quiz for the league.");
      return;
    }

    try {
      setIsScheduling(true);
      const {
        data: { user },
      } = await supabase.auth.getUser();
      if (!user) throw new Error("Not authenticated");

      const roomCode = Math.random().toString(36).substring(2, 8).toUpperCase();
      const isoScheduled = new Date(scheduledDateTime).toISOString();

      // Use status: "waiting" which is permitted by all check constraints ('waiting', 'in_progress', 'completed')
      // and differentiates scheduled leagues via scheduled_start_at and is_league.
      const payload: any = {
        quiz_id: selectedQuizId,
        host_id: user.id,
        status: "waiting",
        room_code: roomCode,
        league_name: leagueName || "Live Quiz League",
        scheduled_start_at: isoScheduled,
        target_class: targetClass,
        time_per_question: timePerQuestion,
        speed_bonus: speedBonus,
        streak_bonus: streakBonus,
        auto_start: autoStart,
        is_league: true,
      };

      let { error } = await supabase.from("quiz_sessions").insert(payload);

      // If newer columns aren't yet migrated in remote Supabase, fallback gracefully to core columns
      if (error && (error.message?.includes("column") || error.message?.includes("does not exist"))) {
        const fallbackPayload = {
          quiz_id: selectedQuizId,
          host_id: user.id,
          status: "waiting",
          room_code: roomCode,
        };
        const res = await supabase.from("quiz_sessions").insert(fallbackPayload);
        error = res.error;
      }

      if (error) throw error;

      sonnerToast.success("🎉 Live Quiz League Scheduled Successfully!", {
        description: `Room Code: ${roomCode} | Starts at ${new Date(isoScheduled).toLocaleString()}`,
      });

      setShowScheduleDialog(false);
      loadLeagueSessions();
    } catch (err: any) {
      console.error(err);
      sonnerToast.error(err.message || "Failed to schedule live league");
    } finally {
      setIsScheduling(false);
    }
  };

  const handleDeleteLeague = async (sessionId: string) => {
    try {
      const { error } = await supabase.from("quiz_sessions").delete().eq("id", sessionId);
      if (error) throw error;
      sonnerToast.success("League session cancelled and deleted.");
      loadLeagueSessions();
    } catch (err: any) {
      sonnerToast.error("Failed to delete league: " + err.message);
    }
  };

  const handleHostScheduledLeague = async (session: LeagueSession) => {
    const availableQuizzes = quizzesLoaded ? quizzes : await loadQuizzes();
    const quizMatch = availableQuizzes?.find((q) => q.id === session.quiz_id);
    if (!quizMatch) {
      sonnerToast.error("The quiz for this league could not be loaded.");
      return;
    }
    setHostingQuiz(quizMatch);
    setHostingLeagueSessionId(session.id);
  };

  const exportLeagueResultsCSV = async (session: LeagueSession) => {
    try {
      sonnerToast.info("Preparing League Results CSV...");
      const { data, error } = await (supabase.rpc as any)(
        "get_quiz_league_final_standings",
        { p_session_id: session.id }
      );

      if (error) throw error;

      if (!data || data.length === 0) {
        sonnerToast.warning("No contestant results found for this quiz/league yet.");
        return;
      }

      const headers = [
        "Rank",
        "Student Name",
        "League Name",
        "Room Code",
        "Score",
        "Prize Points",
        "Tab Switch Strikes",
        "Submission Timestamp",
      ];

      const rows = data.map((r: LeagueStanding) => {
        const name = `"${String(r.display_name || "Student").replace(/"/g, '""')}"`;
        const leagueTitle = `"${session.league_name || session.quizzes?.title || "Quiz League"}"`;
        const room = `"${session.room_code}"`;
        const date = `"${new Date(r.completed_at).toLocaleString()}"`;

        return [r.rank_position, name, leagueTitle, room, r.score, r.prize_points, r.strikes, date].join(",");
      });

      const csvContent = "data:text/csv;charset=utf-8," + [headers.join(","), ...rows].join("\n");
      const encodedUri = encodeURI(csvContent);
      const link = document.createElement("a");
      const safeTitle = (session.league_name || "league_results").replace(/[^a-zA-Z0-9_-]/g, "_");
      link.setAttribute("href", encodedUri);
      link.setAttribute("download", `${safeTitle}_results.csv`);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      sonnerToast.success("✅ League results CSV downloaded successfully!");
    } catch (err: any) {
      sonnerToast.error("Failed to export CSV: " + (err.message || "Unknown error"));
    }
  };

  const handleShareLeague = async (session: LeagueSession) => {
    const shareUrl = `${window.location.origin}/student-dashboard?tab=quizzes&room=${session.room_code}`;
    const quizTitle = session.league_name || session.quizzes?.title || "Live Quiz League";
    const scheduledText = session.scheduled_start_at
      ? `\nScheduled For: ${new Date(session.scheduled_start_at).toLocaleString([], { dateStyle: "medium", timeStyle: "short" })}`
      : "";
    const shareText = `🏆 Join the PM SHRI KV Sulur Live Quiz League!\nQuiz: ${quizTitle}${scheduledText}\nRoom Code: ${session.room_code}\nLink: ${shareUrl}`;

    if (navigator.share) {
      try {
        await navigator.share({
          title: `Join Quiz League: ${quizTitle}`,
          text: shareText,
          url: shareUrl,
        });
        return;
      } catch (e: any) {
        if (e.name !== "AbortError") {
          navigator.clipboard.writeText(shareText);
          sonnerToast.success("📋 League invite link copied to clipboard!");
        }
      }
    } else {
      navigator.clipboard.writeText(shareText);
      sonnerToast.success("📋 League invite link copied to clipboard!");
    }
  };

  const handleOpenEditLeague = (session: LeagueSession) => {
    setEditingLeagueSession(session);
    setEditLeagueName(session.league_name || session.quizzes?.title || "");
    if (session.scheduled_start_at) {
      const d = new Date(session.scheduled_start_at);
      const tzOffset = d.getTimezoneOffset() * 60000;
      const localISOTime = new Date(d.getTime() - tzOffset).toISOString().slice(0, 16);
      setEditScheduledTime(localISOTime);
    } else {
      setEditScheduledTime("");
    }
    setEditTimePerQuestion(session.time_per_question || 30);
    setEditTargetClass(session.target_class || "all");
    setEditMaxParticipants(session.max_participants ? String(session.max_participants) : "");
  };

  const handleSaveLeagueEdit = async () => {
    if (!editingLeagueSession) return;
    try {
      setIsSavingLeagueEdit(true);
      const updatePayload: any = {
        league_name: editLeagueName || "Live Quiz League",
        scheduled_start_at: editScheduledTime ? new Date(editScheduledTime).toISOString() : null,
        time_per_question: editTimePerQuestion,
        target_class: editTargetClass,
      };
      if (editMaxParticipants.trim()) {
        updatePayload.max_participants = parseInt(editMaxParticipants, 10);
      } else {
        updatePayload.max_participants = null;
      }

      let { error } = await supabase
        .from("quiz_sessions")
        .update(updatePayload)
        .eq("id", editingLeagueSession.id);

      if (error && error.message?.includes("max_participants")) {
        delete updatePayload.max_participants;
        const res = await supabase
          .from("quiz_sessions")
          .update(updatePayload)
          .eq("id", editingLeagueSession.id);
        error = res.error;
      }

      if (error) throw error;

      setLeagueSessions((prev) =>
        prev.map((s) => (s.id === editingLeagueSession.id ? { ...s, ...updatePayload } : s))
      );
      sonnerToast.success("✅ League details updated successfully!");
      setEditingLeagueSession(null);
    } catch (err: any) {
      sonnerToast.error("Failed to update league: " + (err.message || "Unknown error"));
    } finally {
      setIsSavingLeagueEdit(false);
    }
  };

  const handleGrantLeaguePoints = async (session: LeagueSession) => {
    try {
      setIsGrantingPoints(session.id);
      sonnerToast.info("Calculating contestant ranks and awarding points...");

      const { data, error } = await (supabase.rpc as any)(
        "get_quiz_league_final_standings",
        { p_session_id: session.id }
      );

      if (error) throw error;

      if (!data || data.length === 0) {
        sonnerToast.warning("No contestant results found to grant points.");
        return;
      }

      const contestants = data as LeagueStanding[];

      let awardedCount = 0;
      for (let i = 0; i < contestants.length; i++) {
        const c = contestants[i];
        if (c.disqualified) continue;

        const prize = c.prize_points;

        if (prize > 0) {
          const { data: profile } = await supabase
            .from("profiles")
            .select("points")
            .eq("id", c.user_id)
            .maybeSingle();

          if (profile) {
            await supabase
              .from("profiles")
              .update({ points: (profile.points || 0) + prize })
              .eq("id", c.user_id);
            awardedCount++;
          }
        }
      }

      triggerWinnerConfetti(1);
      sonnerToast.success(`🏆 Awarded prize points to ${awardedCount} contestants!`, {
        description: "1st: 2000 pts, 2nd: 1500 pts, 3rd: 1000 pts, 4-10th: 750 pts, others: 500 pts.",
      });
    } catch (err: any) {
      sonnerToast.error("Failed to grant points: " + (err.message || "Unknown error"));
    } finally {
      setIsGrantingPoints(null);
    }
  };

  const handleViewLeagueResults = async (session: LeagueSession) => {
    setViewingLeagueResults(session);
    setLeagueStandings([]);
    setLeagueStandingsLoading(true);
    try {
      const { data, error } = await (supabase.rpc as any)(
        "get_quiz_league_final_standings",
        { p_session_id: session.id }
      );
      if (error) throw error;
      setLeagueStandings((data || []) as LeagueStanding[]);
    } catch (error: any) {
      sonnerToast.error(error?.message || "Could not load the saved league standings.");
    } finally {
      setLeagueStandingsLoading(false);
    }
  };

  const exportAllQuizResultsCSV = () => {
    if (!quizResults || quizResults.length === 0) {
      sonnerToast.warning("No quiz results available to export.");
      return;
    }

    try {
      const headers = [
        "Student Name",
        "Admission Number",
        "Class",
        "Quiz Title",
        "Subject",
        "Score (%)",
        "Points Earned",
        "Tab Switch Strikes",
        "Completed Date",
      ];

      const rows = quizResults.map((r) => {
        const name = `"${((r.profiles?.first_name || "") + " " + (r.profiles?.last_name || "")).trim() || "Student"}"`;
        const adm = `"${r.profiles?.admission_number || "N/A"}"`;
        const cls = `"${r.profiles?.student_class || "N/A"}"`;
        const title = `"${r.quizzes?.title || "Quiz"}"`;
        const subj = `"${r.quizzes?.subject || "General"}"`;
        const scoreVal = r.score;
        const pts = r.points_earned;
        const strikes = r.answers?.strikes ?? 0;
        const date = `"${new Date(r.completed_at).toLocaleString()}"`;

        return [name, adm, cls, title, subj, scoreVal, pts, strikes, date].join(",");
      });

      const csvContent = "data:text/csv;charset=utf-8," + [headers.join(","), ...rows].join("\n");
      const encodedUri = encodeURI(csvContent);
      const link = document.createElement("a");
      link.setAttribute("href", encodedUri);
      link.setAttribute("download", `all_quiz_results_${new Date().toISOString().slice(0, 10)}.csv`);
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      sonnerToast.success("✅ All Quiz Results CSV downloaded!");
    } catch (err: any) {
      sonnerToast.error("Failed to export results: " + err.message);
    }
  };

  const analysisQuiz = quizzes.find((quiz) => quiz.id === analysisQuizId);
  const analysisResults = analysisQuizId === "all"
    ? quizResults
    : quizResults.filter((result) => result.quiz_id === analysisQuizId);
  const questionAnalysis = (analysisQuiz?.questions || []).map((question, index) => {
    const answered = analysisResults.filter((result) => Array.isArray(result.answers) && result.answers[index] !== undefined && result.answers[index] !== -1);
    const correct = answered.filter((result) => result.answers[index] === question.correctAnswer).length;
    return { question, index, answered: answered.length, correct, accuracy: answered.length ? Math.round((correct / answered.length) * 100) : 0 };
  });
  const exportSelectedQuizCSV = () => {
    if (!analysisQuiz || analysisResults.length === 0) {
      sonnerToast.warning("Select a quiz with results before exporting.");
      return;
    }
    const escapeCsv = (value: unknown) => `"${String(value ?? "").replace(/"/g, '""')}"`;
    const questionHeaders = (analysisQuiz.questions || []).map((_, index) => `Q${index + 1} Answer`);
    const headers = ["Student Name", "Admission Number", "Class", "Quiz Title", "Subject", "Score (%)", "Points Earned", "Completed Date", ...questionHeaders];
    const rows = analysisResults.map((result) => {
      const answers = Array.isArray(result.answers) ? result.answers : [];
      return [
        `${result.profiles?.first_name || ""} ${result.profiles?.last_name || ""}`.trim() || "Student",
        result.profiles?.admission_number || "", result.profiles?.student_class || "", analysisQuiz.title,
        analysisQuiz.subject, result.score, result.points_earned, new Date(result.completed_at).toLocaleString(),
        ...(analysisQuiz.questions || []).map((question, index) => {
          const answerIndex = answers[index];
          return answerIndex === undefined || answerIndex === -1 ? "Not answered" : `${String.fromCharCode(65 + answerIndex)}${answerIndex === question.correctAnswer ? " (Correct)" : " (Incorrect)"}`;
        }),
      ].map(escapeCsv).join(",");
    });
    const csv = [headers.map(escapeCsv).join(","), ...rows].join("\r\n");
    const url = URL.createObjectURL(new Blob(["\uFEFF", csv], { type: "text/csv;charset=utf-8;" }));
    const link = document.createElement("a");
    link.href = url;
    link.download = `${analysisQuiz.title.replace(/[^a-z0-9-_]+/gi, "_")}_results_${new Date().toISOString().slice(0, 10)}.csv`;
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
    sonnerToast.success("Quiz results CSV downloaded.");
  };

  const handleCreateQuiz = () => {
    setEditingQuiz(null);
    setShowQuizForm(true);
  };

  const handleEditQuiz = (quiz: Quiz) => {
    setEditingQuiz(quiz);
    setShowQuizForm(true);
  };

  const handleDeleteQuiz = async (quizId: string) => {
    try {
      const { error } = await supabase
        .from('quizzes')
        .delete()
        .eq('id', quizId);

      if (error) throw error;

      toast({
        title: "Success",
        description: "Quiz deleted successfully",
      });

      loadQuizzes();
    } catch (error) {
      console.error('Error deleting quiz:', error);
      toast({
        title: "Error",
        description: "Failed to delete quiz",
        variant: "destructive",
      });
    }
  };

  const handleToggleQuizStatus = async (quizId: string) => {
    try {
      const quiz = quizzes.find(q => q.id === quizId);
      if (!quiz) return;

      const { error } = await supabase
        .from('quizzes')
        .update({ is_active: !quiz.isActive })
        .eq('id', quizId);

      if (error) throw error;

      toast({
        title: "Success",
        description: `Quiz ${!quiz.isActive ? 'activated' : 'deactivated'}`,
      });

      loadQuizzes();
    } catch (error) {
      console.error('Error toggling quiz status:', error);
      toast({
        title: "Error",
        description: "Failed to update quiz status",
        variant: "destructive",
      });
    }
  };

  const handleQuizSaved = async (quiz: Quiz) => {
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const quizData = {
        title: quiz.title,
        description: quiz.description,
        subject: quiz.subject,
        difficulty: quiz.difficulty,
        time_limit: quiz.timeLimit,
        points_reward: quiz.pointsReward,
        questions: quiz.questions as any, // Cast to Json type
        is_active: quiz.isActive,
        created_by: user.id
      };

      if (editingQuiz) {
        const { error } = await supabase
          .from('quizzes')
          .update(quizData)
          .eq('id', editingQuiz.id);

        if (error) throw error;

        toast({
          title: "Success",
          description: "Quiz updated successfully",
        });
      } else {
        const { error } = await supabase
          .from('quizzes')
          .insert(quizData);

        if (error) throw error;

        toast({
          title: "Success",
          description: "Quiz created successfully",
        });
      }

      setShowQuizForm(false);
      setEditingQuiz(null);
      loadQuizzes();
    } catch (error) {
      console.error('Error saving quiz:', error);
      toast({
        title: "Error",
        description: "Failed to save quiz",
        variant: "destructive",
      });
    }
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center p-8">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
      </div>
    );
  }

  if (hostingQuiz) {
    if (liveSessionId) {
      return (
        <div className="space-y-6">
          <Button
            variant="ghost"
            onClick={() => {
              setHostingQuiz(null);
              setLiveSessionId(null);
              setHostingLeagueSessionId(null);
              loadLeagueSessions();
            }}
            className="mb-4"
          >
            ← Exit Host Arena
          </Button>
          <LiveQuizRunner
            quiz={hostingQuiz}
            sessionId={liveSessionId}
            isHost={true}
            onFinish={() => {
              setHostingQuiz(null);
              setLiveSessionId(null);
              setHostingLeagueSessionId(null);
              loadLeagueSessions();
              sonnerToast.success("Quiz Session Concluded");
            }}
          />
        </div>
      );
    }
    return (
      <MultiplayerLobby
        quizId={hostingQuiz.id}
        quizTitle={hostingQuiz.title}
        isHost={true}
        existingSessionId={hostingLeagueSessionId || undefined}
        onStart={(id) => setLiveSessionId(id)}
        onCancel={() => {
          setHostingQuiz(null);
          setHostingLeagueSessionId(null);
          loadLeagueSessions();
        }}
      />
    );
  }

  if (showQuizForm) {
    return (
      <QuizForm
        quiz={editingQuiz}
        onSave={handleQuizSaved}
        onCancel={() => {
          setShowQuizForm(false);
          setEditingQuiz(null);
        }}
      />
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h2 className="text-2xl font-bold flex items-center gap-2">
            <Trophy className="h-6 w-6 text-amber-500" />
            Quiz & Live League Management
          </h2>
          <p className="text-sm text-muted-foreground">
            Schedule synchronized Kahoot/Quizizz-style live leagues or manage classic quizzes.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Button
            onClick={() => handleOpenScheduleModal()}
            className="bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 text-white font-bold shadow-md shadow-indigo-600/20"
          >
            <Calendar className="h-4 w-4 mr-2" />
            Schedule Live League
          </Button>

          <Button
            variant="outline"
            onClick={() => setActiveTab("bulk-import")}
            className="border-indigo-500/30 hover:bg-indigo-500/10 font-bold"
          >
            <Upload className="h-4 w-4 mr-2 text-indigo-600 dark:text-indigo-400" />
            Bulk Import Quizzes
          </Button>

          <Button onClick={handleCreateQuiz} className="bg-blue-600 hover:bg-blue-700 font-bold">
            <Plus className="h-4 w-4 mr-2" />
            Create Quiz
          </Button>
        </div>
      </div>

      <Tabs value={activeTab} onValueChange={setActiveTab} className="space-y-4">
        <div className="-mx-1 overflow-x-auto px-1 pb-1 no-scrollbar">
          <TabsList className="w-max min-w-full justify-start bg-muted/60 p-1">
            <TabsTrigger value="leagues" className="flex shrink-0 items-center gap-2 font-bold">
              <Flame className="h-4 w-4 text-amber-500" />
              Live Quiz Leagues
              {leagueSessions.filter((s) => s.status === "scheduled" || s.status === "waiting").length > 0 && (
                <Badge className="ml-1 px-1.5 py-0 text-[10px] bg-amber-500 text-slate-950 font-black">
                  {leagueSessions.filter((s) => s.status === "scheduled" || s.status === "waiting").length}
                </Badge>
              )}
            </TabsTrigger>
            <TabsTrigger value="quizzes" className="flex shrink-0 items-center gap-2 font-bold">
              <FileText className="h-4 w-4" />
              Quizzes ({quizzes.length})
            </TabsTrigger>
            <TabsTrigger value="results" className="flex shrink-0 items-center gap-2 font-bold">
              <Trophy className="h-4 w-4 text-primary" />
              Student Results
            </TabsTrigger>
            <TabsTrigger value="bulk-import" className="flex shrink-0 items-center gap-2 font-bold">
              <Upload className="h-4 w-4 text-indigo-500" />
              Bulk Import
            </TabsTrigger>
          </TabsList>
        </div>

        <TabsContent value="leagues" className="space-y-4">
          <Card className="border-indigo-500/20">
            <CardHeader className="pb-3">
              <div className="flex items-center justify-between">
                <div>
                  <CardTitle className="text-xl flex items-center gap-2">
                    <Sparkles className="h-5 w-5 text-indigo-500" />
                    Scheduled & Live Quiz Leagues
                  </CardTitle>
                  <CardDescription>
                    Real-time multiplayer leagues scheduled for a specific time with speed multipliers and live podium.
                  </CardDescription>
                </div>
                <Button
                  size="sm"
                  onClick={() => handleOpenScheduleModal()}
                  className="bg-indigo-600 hover:bg-indigo-700 text-white font-bold"
                >
                  <Plus className="h-4 w-4 mr-1" /> New League
                </Button>
              </div>
            </CardHeader>
            <CardContent>
              {leaguesLoading ? (
                <div className="flex items-center justify-center p-8">
                  <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-indigo-600"></div>
                </div>
              ) : leagueLoadError ? (
                <div className="rounded-xl border border-destructive/20 bg-destructive/5 p-6 text-center">
                  <p className="text-sm font-medium text-foreground">Quiz leagues could not be loaded from Supabase.</p>
                  <p className="mt-1 text-xs text-muted-foreground">The database API returned an error. Your quiz data has not been changed.</p>
                  <Button className="mt-4" variant="outline" onClick={() => void loadLeagueSessions()}>Retry</Button>
                </div>
              ) : leagueSessions.length === 0 ? (
                <div className="text-center py-12 border-2 border-dashed rounded-2xl bg-muted/20">
                  <Flame className="h-12 w-12 text-muted-foreground/40 mx-auto mb-3" />
                  <h3 className="text-base font-bold text-foreground">No Live Quiz Leagues Scheduled</h3>
                  <p className="text-xs text-muted-foreground max-w-sm mx-auto mt-1 mb-4">
                    Schedule a real-time multiplayer competition for tomorrow or this weekend. Students will receive reminders!
                  </p>
                  <Button onClick={() => handleOpenScheduleModal()} className="bg-indigo-600 hover:bg-indigo-700 text-white">
                    <Calendar className="h-4 w-4 mr-2" /> Schedule Your First League
                  </Button>
                </div>
              ) : (
                <div className="grid gap-4">
                  {leagueSessions.map((session) => {
                    const isUpcoming = session.status === "scheduled" || session.status === "waiting";

                    return (
                      <div
                        key={session.id}
                        className={`p-4 rounded-2xl border-2 transition-all flex flex-col md:flex-row md:items-center justify-between gap-4 ${
                          session.status === "waiting"
                            ? "border-emerald-500/50 bg-emerald-500/5"
                            : isUpcoming
                            ? "border-indigo-500/30 bg-card hover:border-indigo-500/60 shadow-sm"
                            : "border-border/40 bg-muted/20 opacity-80"
                        }`}
                      >
                        <div className="space-y-1.5 min-w-0 flex-1">
                          <div className="flex flex-wrap items-center gap-2">
                            {session.status === "waiting" && session.scheduled_start_at && new Date(session.scheduled_start_at).getTime() > Date.now() ? (
                              <Badge className="bg-indigo-600 text-white font-bold px-2 py-0.5 gap-1">
                                <Clock className="h-3 w-3 text-amber-300" />
                                ⏳ Scheduled
                              </Badge>
                            ) : session.status === "waiting" ? (
                              <Badge className="bg-emerald-500 text-white font-black animate-pulse px-2 py-0.5">
                                🔴 LOBBY OPEN NOW
                              </Badge>
                            ) : (
                              <Badge variant="outline" className="text-muted-foreground">
                                ✓ Completed
                              </Badge>
                            )}

                            <span className="font-mono font-bold text-xs bg-muted px-2 py-0.5 rounded-md border">
                              ROOM: <strong className="text-primary">{session.room_code}</strong>
                            </span>

                            <Badge variant="secondary" className="text-[11px]">
                              {session.target_class === "all" ? "All Classes" : `Class ${session.target_class}`}
                            </Badge>

                            {session.speed_bonus && (
                              <Badge variant="outline" className="text-[11px] text-amber-600 border-amber-400 gap-1">
                                <Zap className="h-3 w-3" /> Speed Bonus
                              </Badge>
                            )}

                            {session.streak_bonus && (
                              <Badge variant="outline" className="text-[11px] text-orange-600 border-orange-400 gap-1">
                                <Flame className="h-3 w-3" /> Streak Multiplier
                              </Badge>
                            )}
                          </div>

                          <h3 className="text-base font-bold text-foreground truncate">
                            {session.league_name || session.quizzes?.title || "Live Quiz League"}
                          </h3>

                          <div className="flex flex-wrap items-center gap-3 text-xs text-muted-foreground font-medium">
                            <span className="flex items-center gap-1">
                              <Calendar className="h-3.5 w-3.5 text-indigo-500" />
                              {session.scheduled_start_at
                                ? new Date(session.scheduled_start_at).toLocaleString([], {
                                    dateStyle: "medium",
                                    timeStyle: "short",
                                  })
                                : "Immediate"}
                            </span>
                            <span>•</span>
                            <span className="flex items-center gap-1">
                              <Clock className="h-3.5 w-3.5" />
                              {session.time_per_question || 30}s / question
                            </span>
                            <span>•</span>
                            <span className="flex items-center gap-1 text-emerald-600 font-bold">
                              <Users className="h-3.5 w-3.5" />
                              {session.registrations_count || 0} Registered Students
                            </span>
                          </div>
                        </div>

                        {/* Action Controls */}
                        <div className="flex flex-wrap items-center gap-2 shrink-0">
                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => handleOpenEditLeague(session)}
                            className="font-bold text-xs hover:bg-amber-50 hover:text-amber-700 border-amber-200 text-amber-800"
                            title="Edit league details (name, scheduled time, max participants)"
                          >
                            <Edit3 className="h-3.5 w-3.5 mr-1 text-amber-600" />
                            Edit
                          </Button>

                          <Button
                            variant="outline"
                            size="sm"
                            disabled={isGrantingPoints === session.id || !["finished", "completed"].includes(session.status)}
                            onClick={() => handleGrantLeaguePoints(session)}
                            className="font-bold text-xs bg-amber-500/10 hover:bg-amber-500/20 text-amber-700 border-amber-300"
                            title="Award prize points to winners (1st: 2000, 2nd: 1500, 3rd: 1000...)"
                          >
                            <Award className="h-3.5 w-3.5 mr-1 text-amber-600" />
                            {isGrantingPoints === session.id ? "Granting..." : "Grant Points"}
                          </Button>

                          {["finished", "completed"].includes(session.status) && (
                            <Button
                              variant="outline"
                              size="sm"
                              onClick={() => void handleViewLeagueResults(session)}
                              className="font-bold text-xs border-emerald-300 text-emerald-700 hover:bg-emerald-50"
                            >
                              <Trophy className="h-3.5 w-3.5 mr-1" /> View Results
                            </Button>
                          )}

                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => handleShareLeague(session)}
                            className="font-bold text-xs hover:bg-indigo-50 hover:text-indigo-600 border-indigo-200 text-indigo-700"
                            title="Share league invite link & room code"
                          >
                            <Share2 className="h-3.5 w-3.5 mr-1" />
                            Share Link
                          </Button>

                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => exportLeagueResultsCSV(session)}
                            className="font-bold text-xs hover:bg-muted"
                            title="Export session contestant results as CSV"
                          >
                            <Download className="h-3.5 w-3.5 mr-1 text-primary" />
                            Export CSV
                          </Button>

                          {isUpcoming && (
                            <Button
                              onClick={() => handleHostScheduledLeague(session)}
                              className="bg-emerald-600 hover:bg-emerald-700 text-white font-black shadow-md shadow-emerald-600/20"
                            >
                              <Play className="h-4 w-4 mr-1.5 fill-current" />
                              {session.status === "waiting" ? "Resume Arena" : "Open Host Lobby"}
                            </Button>
                          )}

                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => handleDeleteLeague(session.id)}
                            className="text-rose-600 hover:text-rose-700 hover:bg-rose-50 border-rose-200"
                          >
                            <Trash2 className="h-4 w-4" />
                          </Button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
              {!leaguesLoading && hasMoreLeagues && (
                <div className="flex justify-center pt-5">
                  <Button
                    variant="outline"
                    onClick={() => void loadLeagueSessions(true)}
                    disabled={loadingMoreLeagues}
                  >
                    {loadingMoreLeagues ? "Loading…" : "Load older leagues"}
                  </Button>
                </div>
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="quizzes" className="space-y-4">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 bg-card p-3 rounded-xl border border-border/60">
            <div>
              <h3 className="text-base font-bold text-foreground">Available Quizzes</h3>
              <p className="text-xs text-muted-foreground">Showing {quizzes.length} total quizzes</p>
            </div>
            <div className="flex items-center gap-2">
              <Button
                variant="outline"
                size="sm"
                onClick={() => setActiveTab("bulk-import")}
                className="font-bold border-indigo-500/30 hover:bg-indigo-500/10"
              >
                <Upload className="h-3.5 w-3.5 mr-1.5 text-indigo-600 dark:text-indigo-400" />
                Bulk Import
              </Button>
              <Button size="sm" onClick={handleCreateQuiz} className="bg-blue-600 hover:bg-blue-700 font-bold">
                <Plus className="h-3.5 w-3.5 mr-1.5" /> Create Quiz
              </Button>
            </div>
          </div>

          <div className="grid gap-6">
            {quizzes.map((quiz) => (
              <Card key={quiz.id}>
                <CardHeader>
                  <div className="flex items-center justify-between">
                    <div>
                      <CardTitle className="flex items-center gap-2">
                        {quiz.title}
                        <Badge variant={quiz.isActive ? "default" : "secondary"}>
                          {quiz.isActive ? "Active" : "Inactive"}
                        </Badge>
                        <Badge variant="outline" className={
                          quiz.difficulty === 'easy' ? 'border-green-500 text-green-700' :
                          quiz.difficulty === 'medium' ? 'border-yellow-500 text-yellow-700' :
                          'border-red-500 text-red-700'
                        }>
                          {quiz.difficulty}
                        </Badge>
                      </CardTitle>
                      <CardDescription>{quiz.description}</CardDescription>
                    </div>
                    <div className="flex items-center gap-2">
                      <Button
                        variant="default"
                        size="sm"
                        className="bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 text-white font-bold"
                        onClick={() => handleOpenScheduleModal(quiz)}
                      >
                        <Calendar className="h-4 w-4 mr-1.5" /> Schedule League
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        className="border-primary/40 hover:bg-primary/10"
                        onClick={() => {
                          setHostingLeagueSessionId(null);
                          setHostingQuiz(quiz);
                        }}
                      >
                        <Users className="h-4 w-4 mr-1.5" /> Instant Host
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleToggleQuizStatus(quiz.id)}
                      >
                        {quiz.isActive ? <Pause className="h-4 w-4" /> : <Play className="h-4 w-4" />}
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleEditQuiz(quiz)}
                      >
                        <Edit className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => handleDeleteQuiz(quiz.id)}
                        className="text-red-600 hover:text-red-700"
                      >
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    </div>
                  </div>
                </CardHeader>
                <CardContent>
                  <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
                    <div>
                      <span className="font-medium">Subject:</span> {quiz.subject}
                    </div>
                    <div>
                      <span className="font-medium">Time Limit:</span> {quiz.timeLimit} min
                    </div>
                    <div>
                      <span className="font-medium">Points:</span> {quiz.pointsReward}
                    </div>
                    <div>
                      <span className="font-medium">Questions:</span> {quiz.questions.length}
                    </div>
                  </div>
                </CardContent>
              </Card>
            ))}

            {quizzes.length === 0 && (
              <Card>
                <CardContent className="text-center py-12 space-y-3">
                  <div className="h-12 w-12 rounded-xl bg-blue-500/10 text-blue-600 flex items-center justify-center mx-auto mb-2">
                    <FileText className="h-6 w-6" />
                  </div>
                  <h3 className="text-base font-bold text-foreground">No quizzes created yet</h3>
                  <p className="text-xs text-muted-foreground max-w-sm mx-auto">Create a quiz manually or use bulk import to add multiple quizzes from a CSV/JSON file.</p>
                  <div className="flex flex-wrap justify-center gap-2 pt-2">
                    <Button onClick={() => setActiveTab("bulk-import")} variant="outline" className="font-bold">
                      <Upload className="h-4 w-4 mr-2 text-indigo-600" />
                      Bulk Import Quizzes
                    </Button>
                    <Button onClick={handleCreateQuiz} className="bg-blue-600 hover:bg-blue-700 font-bold">
                      <Plus className="h-4 w-4 mr-2" />
                      Create Quiz
                    </Button>
                  </div>
                </CardContent>
              </Card>
            )}
          </div>
        </TabsContent>

        <TabsContent value="results">
          <Card>
            <CardHeader className="flex flex-row items-center justify-between">
              <div>
                <CardTitle className="flex items-center gap-2">
                  <Trophy className="h-5 w-5" />
                  Quiz Results
                </CardTitle>
                <CardDescription>Review performance by quiz, inspect question accuracy, and export one quiz’s results.</CardDescription>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <select value={analysisQuizId} onChange={(event) => setAnalysisQuizId(event.target.value)} className="h-9 rounded-md border border-input bg-background px-3 text-sm" aria-label="Select quiz for analysis">
                  <option value="all">All quizzes</option>
                  {quizzes.map((quiz) => <option key={quiz.id} value={quiz.id}>{quiz.title}</option>)}
                </select>
                <Button variant="outline" size="sm" onClick={exportSelectedQuizCSV} disabled={!analysisQuiz || analysisResults.length === 0}>
                  <Download className="h-4 w-4 mr-1" /> Export Selected Quiz CSV
                </Button>
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() => void repairDuplicateQuizAttempts()}
                  className="font-bold text-xs gap-1.5"
                  disabled={repairingQuizDuplicates}
                >
                  <ShieldCheck className="h-4 w-4 text-primary" />
                  {repairingQuizDuplicates ? "Checking…" : "Check & fix duplicates"}
                </Button>
                <Button
                  variant="outline"
                  size="sm"
                  onClick={exportAllQuizResultsCSV}
                  className="font-bold text-xs gap-1.5"
                  disabled={quizResults.length === 0}
                >
                  <Download className="h-4 w-4 text-primary" />
                  Export All (CSV)
                </Button>
              </div>
            </CardHeader>
            <CardContent>
              {resultsLoading ? (
                <div className="flex items-center justify-center p-8">
                  <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
                </div>
              ) : (
                <div className="space-y-6">
                {analysisQuizId !== "all" && <>
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <Card><CardContent className="pt-4"><p className="text-xs text-muted-foreground">Attempts</p><p className="text-2xl font-bold">{analysisResults.length}</p></CardContent></Card>
                    <Card><CardContent className="pt-4"><p className="text-xs text-muted-foreground">Average score</p><p className="text-2xl font-bold">{analysisResults.length ? Math.round(analysisResults.reduce((sum, result) => sum + result.score, 0) / analysisResults.length) : 0}%</p></CardContent></Card>
                    <Card><CardContent className="pt-4"><p className="text-xs text-muted-foreground">Unique students</p><p className="text-2xl font-bold">{new Set(analysisResults.map((result) => result.user_id)).size}</p></CardContent></Card>
                  </div>
                  <div>
                    <h3 className="font-semibold mb-2">Question-wise analysis</h3>
                    {questionAnalysis.length ? <Table>
                      <TableHeader><TableRow><TableHead>Question</TableHead><TableHead>Answered</TableHead><TableHead>Correct</TableHead><TableHead>Accuracy</TableHead></TableRow></TableHeader>
                      <TableBody>{questionAnalysis.map(({ question, index, answered, correct, accuracy }) => <TableRow key={index}><TableCell className="max-w-xl">{index + 1}. {question.question}</TableCell><TableCell>{answered}</TableCell><TableCell>{correct}</TableCell><TableCell>{accuracy}%</TableCell></TableRow>)}</TableBody>
                    </Table> : <p className="text-sm text-muted-foreground">This quiz has no saved question data to analyze.</p>}
                  </div>
                </>}
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Student</TableHead>
                      <TableHead>Quiz</TableHead>
                      <TableHead>Subject</TableHead>
                      <TableHead>Score</TableHead>
                      <TableHead>Points Earned</TableHead>
                      <TableHead>Completed Date</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {analysisResults.map((result) => (
                      <TableRow key={result.id}>
                        <TableCell>
                          <div>
                            <p className="font-medium">
                              {result.profiles?.first_name || 'Unknown'} {result.profiles?.last_name || 'User'}
                            </p>
                            <p className="text-sm text-gray-600">
                              {result.profiles?.admission_number || 'N/A'} - {result.profiles?.student_class || 'N/A'}
                            </p>
                          </div>
                        </TableCell>
                        <TableCell className="font-medium">{result.quizzes?.title || 'Unknown Quiz'}</TableCell>
                        <TableCell>{result.quizzes?.subject || 'Unknown Subject'}</TableCell>
                        <TableCell>
                          <Badge 
                            variant={result.score >= 80 ? 'default' : result.score >= 60 ? 'secondary' : 'destructive'}
                            className={
                              result.score >= 80 ? 'bg-green-100 text-green-800' :
                              result.score >= 60 ? 'bg-yellow-100 text-yellow-800' :
                              'bg-red-100 text-red-800'
                            }
                          >
                            {result.score}%
                          </Badge>
                        </TableCell>
                        <TableCell>{result.points_earned}</TableCell>
                        <TableCell>{new Date(result.completed_at).toLocaleDateString()}</TableCell>
                      </TableRow>
                    ))}
                    {analysisResults.length === 0 && (
                      <TableRow>
                        <TableCell colSpan={6} className="text-center py-4 text-gray-500">
                          No quiz results found
                        </TableCell>
                      </TableRow>
                    )}
                  </TableBody>
                </Table>
                </div>
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="bulk-import">
          <Card>
            <CardContent className="pt-6">
              <BulkImportQuiz
                onDone={loadQuizzes}
                onNavigateToQuizzes={() => {
                  setActiveTab("quizzes");
                }}
              />
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>

      {/* Schedule Live League Modal Dialog */}
      <Dialog open={showScheduleDialog} onOpenChange={setShowScheduleDialog}>
        <DialogContent className="sm:max-w-xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <div className="flex items-center gap-2">
              <div className="p-2 rounded-xl bg-indigo-500/10 text-indigo-600">
                <Calendar className="h-6 w-6" />
              </div>
              <div>
                <DialogTitle className="text-xl font-bold">Schedule Live Quiz League</DialogTitle>
                <DialogDescription>
                  Configure a live, synchronized multiplayer match at a scheduled date and time.
                </DialogDescription>
              </div>
            </div>
          </DialogHeader>

          <form onSubmit={handleCreateLeagueSubmit} className="space-y-4 py-2">
            {/* Choose Quiz */}
            <div className="space-y-1.5">
              <Label htmlFor="quiz-select" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                Base Quiz
              </Label>
              <select
                id="quiz-select"
                value={selectedQuizId}
                onChange={(e) => {
                  setSelectedQuizId(e.target.value);
                  const q = quizzes.find((item) => item.id === e.target.value);
                  if (q) setLeagueName(`${q.title} - Live Championship`);
                }}
                className="w-full h-11 px-3 rounded-xl border border-input bg-background text-sm font-medium focus:outline-none focus:ring-2 focus:ring-indigo-500/40"
                required
              >
                {quizzes.map((q) => (
                  <option key={q.id} value={q.id}>
                    {q.title} ({q.subject} • {q.questions?.length || 0} Qs){!q.isActive ? " [Hidden / Inactive]" : ""}
                  </option>
                ))}
              </select>
            </div>

            {/* League Title */}
            <div className="space-y-1.5">
              <Label htmlFor="league-title" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                League Championship Name
              </Label>
              <Input
                id="league-title"
                value={leagueName}
                onChange={(e) => setLeagueName(e.target.value)}
                placeholder="e.g. KV Sulur National Science Championship"
                className="h-11 rounded-xl font-semibold"
                required
              />
            </div>

            {/* Scheduled Date & Time */}
            <div className="space-y-1.5">
              <Label htmlFor="league-date" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                Scheduled Match Date & Time
              </Label>
              <Input
                id="league-date"
                type="datetime-local"
                value={scheduledDateTime}
                onChange={(e) => setScheduledDateTime(e.target.value)}
                className="h-11 rounded-xl font-mono text-sm"
                required
              />
              <p className="text-[11px] text-muted-foreground">
                Students will see a live digital countdown and can pre-register for chimes.
              </p>
            </div>

            {/* Target Class & Question Duration Row */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label htmlFor="target-class" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                  Target Class
                </Label>
                <select
                  id="target-class"
                  value={targetClass}
                  onChange={(e) => setTargetClass(e.target.value)}
                  className="w-full h-11 px-3 rounded-xl border border-input bg-background text-sm font-medium focus:outline-none focus:ring-2 focus:ring-indigo-500/40"
                >
                  <option value="all">All Classes (School-wide)</option>
                  <option value="6">Class 6</option>
                  <option value="7">Class 7</option>
                  <option value="8">Class 8</option>
                  <option value="9">Class 9</option>
                  <option value="10">Class 10</option>
                  <option value="11">Class 11</option>
                  <option value="12">Class 12</option>
                </select>
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="duration" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                  Time Per Question
                </Label>
                <select
                  id="duration"
                  value={timePerQuestion}
                  onChange={(e) => setTimePerQuestion(Number(e.target.value))}
                  className="w-full h-11 px-3 rounded-xl border border-input bg-background text-sm font-medium focus:outline-none focus:ring-2 focus:ring-indigo-500/40"
                >
                  <option value={10}>10 Seconds (Lightning)</option>
                  <option value={15}>15 Seconds (Blitz)</option>
                  <option value={20}>20 Seconds (Fast)</option>
                  <option value={30}>30 Seconds (Standard Quizizz)</option>
                  <option value={45}>45 Seconds (Relaxed)</option>
                  <option value={60}>60 Seconds (Complex/Math)</option>
                </select>
              </div>
            </div>

            {/* Quizizz Feature Toggles */}
            <div className="space-y-3 pt-2 border-t">
              <div className="flex items-center justify-between p-3 rounded-xl bg-muted/40 border">
                <div className="space-y-0.5">
                  <Label htmlFor="speed-bonus" className="text-sm font-bold flex items-center gap-1.5 cursor-pointer">
                    <Zap className="h-4 w-4 text-amber-500" />
                    Speed Multiplier Bonus
                  </Label>
                  <p className="text-[11px] text-muted-foreground">
                    Award up to +200 bonus points for faster answers.
                  </p>
                </div>
                <Switch id="speed-bonus" checked={speedBonus} onCheckedChange={setSpeedBonus} />
              </div>

              <div className="flex items-center justify-between p-3 rounded-xl bg-muted/40 border">
                <div className="space-y-0.5">
                  <Label htmlFor="streak-bonus" className="text-sm font-bold flex items-center gap-1.5 cursor-pointer">
                    <Flame className="h-4 w-4 text-orange-500" />
                    Consecutive Streak Multiplier
                  </Label>
                  <p className="text-[11px] text-muted-foreground">
                    Award +50 points per consecutive correct answer.
                  </p>
                </div>
                <Switch id="streak-bonus" checked={streakBonus} onCheckedChange={setStreakBonus} />
              </div>

              <div className="flex items-center justify-between p-3 rounded-xl bg-muted/40 border">
                <div className="space-y-0.5">
                  <Label htmlFor="auto-start" className="text-sm font-bold flex items-center gap-1.5 cursor-pointer">
                    <Clock className="h-4 w-4 text-indigo-500" />
                    Auto-Start on Schedule
                  </Label>
                  <p className="text-[11px] text-muted-foreground">
                    Automatically launch the arena when the countdown reaches zero.
                  </p>
                </div>
                <Switch id="auto-start" checked={autoStart} onCheckedChange={setAutoStart} />
              </div>
            </div>

            <DialogFooter className="pt-3">
              <Button type="button" variant="outline" onClick={() => setShowScheduleDialog(false)}>
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isScheduling}
                className="bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 text-white font-bold"
              >
                {isScheduling ? "Scheduling..." : "Schedule Live League"}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Edit Live League Modal Dialog */}
      <Dialog open={!!editingLeagueSession} onOpenChange={(open) => !open && setEditingLeagueSession(null)}>
        <DialogContent className="sm:max-w-xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <div className="flex items-center gap-2">
              <div className="p-2 rounded-xl bg-amber-500/10 text-amber-600">
                <Edit3 className="h-6 w-6" />
              </div>
              <div>
                <DialogTitle className="text-xl font-bold">Edit Live Quiz League</DialogTitle>
                <DialogDescription>
                  Modify league details, name, scheduled timing, and participant limit.
                </DialogDescription>
              </div>
            </div>
          </DialogHeader>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              handleSaveLeagueEdit();
            }}
            className="space-y-4 py-2"
          >
            {/* League Name */}
            <div className="space-y-1.5">
              <Label htmlFor="edit-league-name" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                League Title
              </Label>
              <Input
                id="edit-league-name"
                value={editLeagueName}
                onChange={(e) => setEditLeagueName(e.target.value)}
                placeholder="e.g. Science Olympiad - Grand Finale"
                className="h-11 rounded-xl"
                required
              />
            </div>

            {/* Max Participants & Time Per Question Row */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="space-y-1.5">
                <Label htmlFor="edit-max-participants" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                  Max Participants
                </Label>
                <Input
                  id="edit-max-participants"
                  type="number"
                  min="2"
                  max="1000"
                  value={editMaxParticipants}
                  onChange={(e) => setEditMaxParticipants(e.target.value)}
                  placeholder="e.g. 50 (leave empty for unlimited)"
                  className="h-11 rounded-xl"
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="edit-time-per-question" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                  Time Per Question (Seconds)
                </Label>
                <Input
                  id="edit-time-per-question"
                  type="number"
                  min="5"
                  max="180"
                  value={editTimePerQuestion}
                  onChange={(e) => setEditTimePerQuestion(parseInt(e.target.value) || 30)}
                  className="h-11 rounded-xl"
                  required
                />
              </div>
            </div>

            {/* Scheduled Date & Time */}
            <div className="space-y-1.5">
              <Label htmlFor="edit-scheduled-time" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                Scheduled Start Date & Time
              </Label>
              <Input
                id="edit-scheduled-time"
                type="datetime-local"
                value={editScheduledTime}
                onChange={(e) => setEditScheduledTime(e.target.value)}
                className="h-11 rounded-xl"
              />
            </div>

            {/* Target Class */}
            <div className="space-y-1.5">
              <Label htmlFor="edit-target-class" className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                Eligible Class
              </Label>
              <select
                id="edit-target-class"
                value={editTargetClass}
                onChange={(e) => setEditTargetClass(e.target.value)}
                className="w-full h-11 px-3 rounded-xl border border-input bg-background text-sm font-medium focus:outline-none focus:ring-2 focus:ring-amber-500/40"
              >
                <option value="all">All Classes Eligible</option>
                {[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map((c) => (
                  <option key={c} value={String(c)}>
                    Class {c} Only
                  </option>
                ))}
              </select>
            </div>

            <DialogFooter className="pt-3">
              <Button type="button" variant="outline" onClick={() => setEditingLeagueSession(null)}>
                Cancel
              </Button>
              <Button
                type="submit"
                disabled={isSavingLeagueEdit}
                className="bg-amber-600 hover:bg-amber-700 text-white font-bold"
              >
                {isSavingLeagueEdit ? "Saving..." : "Save Changes"}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={!!viewingLeagueResults} onOpenChange={(open) => !open && setViewingLeagueResults(null)}>
        <DialogContent className="sm:max-w-2xl max-h-[85vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Final League Standings</DialogTitle>
            <DialogDescription>
              {viewingLeagueResults?.league_name || viewingLeagueResults?.quizzes?.title || "Quiz League"}
              {leagueStandings.length > 0 ? ` · ${leagueStandings.length} contestants` : ""}
            </DialogDescription>
          </DialogHeader>
          {leagueStandingsLoading ? (
            <div className="py-10 text-center text-sm text-muted-foreground">Loading saved standings…</div>
          ) : leagueStandings.length === 0 ? (
            <div className="py-10 text-center text-sm text-muted-foreground">
              No submitted results were saved for this league.
            </div>
          ) : (
            <div className="overflow-x-auto rounded-lg border">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Rank</TableHead>
                    <TableHead>Participant</TableHead>
                    <TableHead className="text-right">Score</TableHead>
                    <TableHead className="text-right">Strikes</TableHead>
                    <TableHead className="text-right">Prize</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {leagueStandings.map((standing) => (
                    <TableRow key={standing.user_id}>
                      <TableCell className="font-bold">#{standing.rank_position}</TableCell>
                      <TableCell>
                        {standing.display_name}
                        {standing.disqualified && <Badge variant="destructive" className="ml-2">Disqualified</Badge>}
                      </TableCell>
                      <TableCell className="text-right font-mono">{standing.score.toLocaleString()}</TableCell>
                      <TableCell className="text-right">{standing.strikes}</TableCell>
                      <TableCell className="text-right font-mono">{standing.prize_points.toLocaleString()} pts</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </div>
          )}
        </DialogContent>
      </Dialog>

    </div>
  );
};

export default QuizManager;
