import React, { useState, useEffect, useMemo } from "react";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { 
  Award, Crown, Medal, Calendar, CheckCircle2, AlertTriangle, 
  Printer, Download, RefreshCw, Sparkles, ShieldCheck, UserCheck, 
  HelpCircle, BookOpen, ChevronRight, Info, Mail, FileText, Send
} from "lucide-react";
import { useToast } from "@/hooks/use-toast";
import { supabase } from "@/integrations/supabase/client";
import { 
  computeRotationalBadges, 
  verifyAndPublishRotationalCycle, 
  getActiveRotationalCycle,
  updateRotationalCollectionDetails,
  bulkIssueRotationalCertificates,
  addExtraRotationalWinnerToActiveCycle,
  parseStudentClass,
  RotationalAwardCandidate, 
  StudentScoreCandidate,
  RotationalBadgeSettings, 
  DEFAULT_ROTATIONAL_SETTINGS, 
  VerifiedRotationalCycle,
  VerifiedWinnerRecord,
  RotationalBulkCertConfig,
  DEFAULT_ROTATIONAL_CERT_CONFIG
} from "@/lib/rotationalBadgeService";
import { sendAutoEmail, sendRotationalBadgeEmail } from "@/lib/autoEmail";
import { WinnerCertificateModal, WinnerCertModalData } from "./WinnerCertificateModal";
import CertificateCanvas, { CertificateRenderData } from "@/components/certificates/CertificateCanvas";
import {
  fetchCertificateTemplateUrl,
  fetchCertificateLayout,
  fetchCertificateCommonText,
  DEFAULT_CERTIFICATE_LAYOUT,
  type CertificateLayout,
} from "@/lib/librarySettings";
import { OFFICIAL_KV_TEMPLATE_URL } from "@/components/certificates/BuiltinTemplates";
import { Eye, Sliders, CheckSquare, Settings2, Search } from "lucide-react";

interface RotationalBadgeManagerProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

const MONTH_NAMES = [
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"
];

export const RotationalBadgeManager: React.FC<RotationalBadgeManagerProps> = ({
  open,
  onOpenChange,
}) => {
  const { toast } = useToast();

  const now = new Date();
  const [evalMode, setEvalMode] = useState<"monthly" | "date_range" | "lifetime">("monthly");
  const [selectedYear, setSelectedYear] = useState<number>(now.getFullYear());
  const [selectedMonth, setSelectedMonth] = useState<number>(now.getMonth() + 1);

  const firstDayStr = new Date(now.getFullYear(), now.getMonth(), 1).toISOString().split("T")[0];
  const todayStr = now.toISOString().split("T")[0];
  const [customStartDate, setCustomStartDate] = useState<string>(firstDayStr);
  const [customEndDate, setCustomEndDate] = useState<string>(todayStr);

  const [settings, setSettings] = useState<RotationalBadgeSettings>(DEFAULT_ROTATIONAL_SETTINGS);
  const [loading, setLoading] = useState(false);
  const [verifying, setVerifying] = useState(false);
  const [verifyConfirmOpen, setVerifyConfirmOpen] = useState(false);
  const [editDate, setEditDate] = useState("");
  const [editVenue, setEditVenue] = useState("");
  const [editNote, setEditNote] = useState("");
  const [savingCollection, setSavingCollection] = useState(false);
  const [managingWinnerId, setManagingWinnerId] = useState<string | null>(null);

  // Certificate Modal & Separate Email state
  const [certModalOpen, setCertModalOpen] = useState(false);
  const [certModalData, setCertModalData] = useState<WinnerCertModalData | null>(null);
  const [sendingEmails, setSendingEmails] = useState(false);

  // Bulk Certificate State
  const [bulkCertConfig, setBulkCertConfig] = useState<RotationalBulkCertConfig>({
    ...DEFAULT_ROTATIONAL_CERT_CONFIG,
    description: "September-October Month",
  });
  const [bulkCertModalOpen, setBulkCertModalOpen] = useState(false);
  const [bulkIssuingCerts, setBulkIssuingCerts] = useState(false);
  const [previewAwardType, setPreviewAwardType] = useState<"best_library_user" | "reader_of_the_month">("best_library_user");
  const [templateUrl, setTemplateUrl] = useState<string>(OFFICIAL_KV_TEMPLATE_URL);
  const [layout, setLayout] = useState<CertificateLayout>(DEFAULT_CERTIFICATE_LAYOUT);
  const [commonText, setCommonText] = useState<string>("");

  // Winner Announcement Schedule
  const [scheduledAnnouncementAt, setScheduledAnnouncementAt] = useState<string>("");
  const [savingSchedule, setSavingSchedule] = useState(false);

  // Add Extra Winner
  const [extraWinnerPanelOpen, setExtraWinnerPanelOpen] = useState(false);
  const [extraWinnerSearch, setExtraWinnerSearch] = useState("");
  const [extraWinnerSearchResults, setExtraWinnerSearchResults] = useState<StudentScoreCandidate[]>([]);
  const [extraWinnerSelected, setExtraWinnerSelected] = useState<StudentScoreCandidate | null>(null);
  const [extraWinnerBadgeType, setExtraWinnerBadgeType] = useState<"best_library_user" | "reader_of_the_month">("reader_of_the_month");
  const [extraWinnerScopeValue, setExtraWinnerScopeValue] = useState("");
  const [extraWinnerReason, setExtraWinnerReason] = useState("");
  const [addingExtraWinner, setAddingExtraWinner] = useState(false);
  const [searchingExtraStudent, setSearchingExtraStudent] = useState(false);

  const sendIndividualWinnerEmail = async (studentId: string, badgeName: string, scopeValue: string) => {
    try {
      const ok = await sendRotationalBadgeEmail(studentId, {
        badgeName,
        scopeValue,
        cycleLabel: activeCycle?.cycleLabel || cycleLabel,
        collectionDate: settings.collectionDate,
        collectionVenue: settings.collectionVenue,
        librarianNote: settings.librarianNote,
      });

      if (ok) {
        toast({ title: "📧 Email Sent!", description: `Dispatched award email for ${badgeName}.` });
      } else {
        toast({ title: "Email Dispatch Warning", description: "Email attempt completed.", variant: "destructive" });
      }
    } catch (err: any) {
      toast({ title: "Email Failed", description: err?.message, variant: "destructive" });
    }
  };

  const resendAllWinnerEmails = async () => {
    if (!activeCycle || !activeCycle.winners?.length) return;
    setSendingEmails(true);
    try {
      let sentCount = 0;
      for (const w of activeCycle.winners) {
        await sendRotationalBadgeEmail(w.studentId, {
          badgeName: w.badgeName,
          scopeValue: w.scopeValue,
          cycleLabel: activeCycle.cycleLabel,
          collectionDate: activeCycle.settings.collectionDate,
          collectionVenue: activeCycle.settings.collectionVenue,
          librarianNote: activeCycle.settings.librarianNote,
        });
        sentCount++;
      }
      toast({ title: "📧 Emails Dispatched!", description: `Sent email notifications to ${sentCount} winner(s).` });
    } catch (err: any) {
      toast({ title: "Dispatch Failed", description: err?.message, variant: "destructive" });
    } finally {
      setSendingEmails(false);
    }
  };

  // Analysis state
  const [classAwards, setClassAwards] = useState<RotationalAwardCandidate[]>([]);
  const [sectionAwards, setSectionAwards] = useState<RotationalAwardCandidate[]>([]);
  const [allCandidates, setAllCandidates] = useState<StudentScoreCandidate[]>([]);
  const [excludedAwardScopes, setExcludedAwardScopes] = useState<string[]>([]);
  const [customWinnersMap, setCustomWinnersMap] = useState<Record<string, string>>({});
  const [stats, setStats] = useState<{
    totalStudentsEvaluated: number;
    eligibleStudentsCount: number;
    classesCount: number;
    sectionsCount: number;
    totalBadgesAwarded: number;
    noAwardCount: number;
  }>({
    totalStudentsEvaluated: 0,
    eligibleStudentsCount: 0,
    classesCount: 0,
    sectionsCount: 0,
    totalBadgesAwarded: 0,
    noAwardCount: 0,
  });

  // Active verified cycle
  const [activeCycle, setActiveCycle] = useState<VerifiedRotationalCycle | null>(null);
  const [activeTab, setActiveTab] = useState<"analysis" | "activeCycle" | "settings">("analysis");

  const cycleLabel = useMemo(() => {
    if (evalMode === "lifetime") return "Lifetime (All-Time Cumulative)";
    if (evalMode === "date_range") return `${customStartDate} to ${customEndDate}`;
    return `${MONTH_NAMES[selectedMonth - 1]} ${selectedYear}`;
  }, [evalMode, selectedMonth, selectedYear, customStartDate, customEndDate]);

  const cycleId = useMemo(() => {
    if (evalMode === "lifetime") return `lifetime-${selectedYear}`;
    if (evalMode === "date_range") return `date-${customStartDate}-${customEndDate}`;
    return `${selectedYear}-${String(selectedMonth).padStart(2, "0")}`;
  }, [evalMode, selectedYear, selectedMonth, customStartDate, customEndDate]);

  useEffect(() => {
    if (open) {
      loadActiveCycle();
      runAnalysis();
      fetchCertificateTemplateUrl().then((tpl) => setTemplateUrl(tpl || OFFICIAL_KV_TEMPLATE_URL)).catch(() => {});
      fetchCertificateLayout().then((l) => setLayout(l)).catch(() => {});
      fetchCertificateCommonText().then((txt) => setCommonText(txt)).catch(() => {});
    }
  }, [open, selectedYear, selectedMonth, evalMode, customStartDate, customEndDate]);

  const previewRenderData: CertificateRenderData = useMemo(() => {
    const isBest = previewAwardType === "best_library_user";
    const title = isBest ? bulkCertConfig.bestUserTitle : bulkCertConfig.readerMonthTitle;
    const titleHindi = isBest ? bulkCertConfig.bestUserTitleHindi : bulkCertConfig.readerMonthTitleHindi;

    let studentName = isBest ? "Priya Sharma" : "Rahul Verma";
    let studentClass = isBest ? "11-A" : "10-B";
    let nameHindi = isBest ? "प्रिया शर्मा" : "राहुल वर्मा";

    if (activeCycle?.winners?.length) {
      const match = activeCycle.winners.find((w) => w.badgeType === previewAwardType);
      if (match) {
        studentName = match.studentName;
        studentClass = match.studentClass || match.scopeValue;
      }
    } else {
      const match = (isBest ? classAwards : sectionAwards).find((a) => a.status === "awarded" && a.winner);
      if (match?.winner) {
        studentName = `${match.winner.first_name} ${match.winner.last_name || ""}`.trim();
        studentClass = match.winner.student_class || match.scopeValue;
      }
    }

    return {
      certNumber: "KVS-LIB-2026-0001",
      issuedAt: bulkCertConfig.issuedAt,
      studentName,
      nameHindi,
      studentClass: `Class ${studentClass}`,
      classHindi: `Class ${studentClass}`,
      eventName: bulkCertConfig.eventSubtitle,
      eventHindi: bulkCertConfig.eventSubtitleHindi || bulkCertConfig.eventSubtitle,
      during: bulkCertConfig.duringText,
      title,
      titleHindi,
      description: bulkCertConfig.description,
      commonText: commonText || undefined,
      templateUrl,
    };
  }, [previewAwardType, bulkCertConfig, activeCycle, classAwards, sectionAwards, commonText, templateUrl]);

  const handleBulkIssueActiveCycleCerts = async () => {
    if (!activeCycle || !activeCycle.winners?.length) {
      toast({ title: "No winners", description: "No active winners found in this cycle.", variant: "destructive" });
      return;
    }
    setBulkIssuingCerts(true);
    try {
      const res = await bulkIssueRotationalCertificates(activeCycle.winners, bulkCertConfig);
      if (res.success) {
        toast({
          title: "🎉 E-Certificates Generated!",
          description: `Successfully issued & updated ${res.count} e-certificates for ${activeCycle.cycleLabel}.`,
        });
        setBulkCertModalOpen(false);
        await loadActiveCycle();
      } else {
        toast({
          title: "Certificate Issuance Error",
          description: res.error || "Failed to generate certificates.",
          variant: "destructive",
        });
      }
    } catch (err: any) {
      toast({ title: "Error", description: err?.message, variant: "destructive" });
    } finally {
      setBulkIssuingCerts(false);
    }
  };

  const saveCollectionDetails = async (notify: boolean) => {
    if (!editDate) {
      toast({ title: "Date required", description: "Pick a badge collection date first.", variant: "destructive" });
      return;
    }
    setSavingCollection(true);
    try {
      const res = await updateRotationalCollectionDetails(
        { collectionDate: editDate, collectionVenue: editVenue, librarianNote: editNote },
        notify
      );
      if (!res.success) throw new Error(res.error);
      toast({
        title: "Collection details updated",
        description: notify
          ? `${res.notified} winner(s) notified about the new collection date.`
          : "Saved without sending notifications.",
      });
      await loadActiveCycle();
    } catch (err: any) {
      toast({ title: "Update failed", description: err?.message || "Please try again.", variant: "destructive" });
    } finally {
      setSavingCollection(false);
    }
  };

  const saveAnnouncementSchedule = async (clear?: boolean) => {
    if (!activeCycle) return;
    setSavingSchedule(true);
    try {
      const updatedCycle = {
        ...activeCycle,
        settings: {
          ...activeCycle.settings,
          scheduledAnnouncementAt: clear ? undefined : (scheduledAnnouncementAt || undefined),
        },
      };
      const { error } = await supabase.from("system_settings").upsert(
        { key: "rotational_badge_active_cycle", value: updatedCycle as any },
        { onConflict: "key" }
      );
      if (error) throw error;
      setActiveCycle(updatedCycle);
      if (clear) setScheduledAnnouncementAt("");
      toast({
        title: clear ? "🔔 Announcement is live!" : "⏰ Announcement scheduled!",
        description: clear
          ? "Winners can now see their winning popup immediately."
          : `Winners will see their popup from ${new Date(scheduledAnnouncementAt).toLocaleString("en-IN")}.`,
      });
    } catch (err: any) {
      toast({ title: "Failed", description: err?.message, variant: "destructive" });
    } finally {
      setSavingSchedule(false);
    }
  };

  const searchStudentsForExtra = async (query: string) => {
    const q = (query || "").trim().toLowerCase();
    if (!q) {
      setExtraWinnerSearchResults([]);
      return;
    }

    // 1. Search in-memory candidates immediately
    const inMemMatches = allCandidates
      .filter((c) => {
        const fullName = `${c.first_name} ${c.last_name || ""}`.toLowerCase();
        const admn = (c.admission_number || "").toLowerCase();
        const stdClass = (c.student_class || "").toLowerCase();
        return fullName.includes(q) || admn.includes(q) || stdClass.includes(q);
      })
      .slice(0, 10);

    setExtraWinnerSearchResults(inMemMatches);

    // 2. Query database profiles table (profiles does NOT have section column)
    try {
      setSearchingExtraStudent(true);
      const { data, error } = await supabase
        .from("profiles")
        .select("id, first_name, last_name, student_class, admission_number, points, role")
        .or(`first_name.ilike.%${q}%,last_name.ilike.%${q}%,admission_number.ilike.%${q}%,student_class.ilike.%${q}%`)
        .eq("role", "student")
        .limit(15);

      if (!error && data) {
        const dbMatches: StudentScoreCandidate[] = data.map((p: any) => {
          const { standard, section } = parseStudentClass(p.student_class || "");
          return {
            id: p.id,
            first_name: p.first_name || "Student",
            last_name: p.last_name || null,
            student_class: p.student_class || "",
            standard: standard || (p.student_class ? `Class ${p.student_class.replace(/[A-Za-z\s-]/g, "")}` : ""),
            section: section || (p.student_class || ""),
            admission_number: p.admission_number || null,
            points: p.points || 0,
            booksIssuedCount: 0,
            compositeScore: p.points || 0,
            isEligible: true,
          };
        });

        // Merge memory and database matches, deduplicating by ID
        const merged = new Map<string, StudentScoreCandidate>();
        inMemMatches.forEach((s) => merged.set(s.id, s));
        dbMatches.forEach((s) => merged.set(s.id, s));
        setExtraWinnerSearchResults(Array.from(merged.values()).slice(0, 15));
      }
    } catch (err) {
      console.error("Error searching students for extra award:", err);
    } finally {
      setSearchingExtraStudent(false);
    }
  };

  const handleAddExtraWinner = async () => {
    if (!extraWinnerSelected || !activeCycle) return;
    if (!extraWinnerScopeValue.trim()) {
      toast({ title: "Scope required", description: "Enter a scope (e.g. Class 10 or Section 10A)", variant: "destructive" });
      return;
    }
    setAddingExtraWinner(true);
    try {
      const res = await addExtraRotationalWinnerToActiveCycle(
        {
          studentId: extraWinnerSelected.id,
          studentName: `${extraWinnerSelected.first_name} ${extraWinnerSelected.last_name || ""}`.trim(),
          admissionNumber: extraWinnerSelected.admission_number || "—",
          studentClass: extraWinnerSelected.student_class,
          standard: extraWinnerSelected.standard,
          section: extraWinnerSelected.section,
          badgeType: extraWinnerBadgeType,
          scopeValue: extraWinnerScopeValue.trim(),
          points: extraWinnerSelected.points,
          booksIssuedCount: extraWinnerSelected.booksIssuedCount,
          compositeScore: extraWinnerSelected.compositeScore,
          extraReason: extraWinnerReason.trim() || undefined,
        },
        bulkCertConfig.issueCertificates ? bulkCertConfig : undefined
      );
      if (!res.success) throw new Error(res.error);
      toast({
        title: "🌟 Extra winner added!",
        description: `${extraWinnerSelected.first_name} has been awarded ${extraWinnerBadgeType === "best_library_user" ? "Best Library User" : "Reader of the Month"} and notified.`,
      });
      setExtraWinnerSelected(null);
      setExtraWinnerSearch("");
      setExtraWinnerSearchResults([]);
      setExtraWinnerScopeValue("");
      setExtraWinnerReason("");
      setExtraWinnerPanelOpen(false);
      await loadActiveCycle();
    } catch (err: any) {
      toast({ title: "Failed", description: err?.message, variant: "destructive" });
    } finally {
      setAddingExtraWinner(false);
    }
  };

  const manageWinner = async (winner: any, action: "reissue" | "remove") => {
    if (!activeCycle) return;
    if (action === "remove" && !window.confirm(`Remove ${winner.studentName}'s rotational badge from this active cycle?`)) return;
    setManagingWinnerId(winner.studentId + winner.badgeType);
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (action === "reissue") {
        const { error } = await supabase.from("notifications").insert({ target_user_id: winner.studentId, sent_by: user?.id, title: `🏆 Rotational badge reissued: ${winner.badgeName}`, message: `Your ${winner.badgeName} award for ${winner.scopeValue} (${activeCycle.cycleLabel}) has been reissued. Collection: ${activeCycle.settings.collectionDate} at ${activeCycle.settings.collectionVenue}.`, type: "award", action_link: "/student-dashboard?tab=badges" });
        if (error) throw error;
        toast({ title: "Award notice reissued", description: `${winner.studentName} will see a fresh badge notification.` });
      } else {
        const nextCycle = { ...activeCycle, winners: activeCycle.winners.filter((w) => !(w.studentId === winner.studentId && w.badgeType === winner.badgeType)) };
        const { error: cycleError } = await supabase.from("system_settings").upsert({ key: "rotational_badge_active_cycle", value: nextCycle as any }, { onConflict: "key" });
        if (cycleError) throw cycleError;
        await supabase.from("badge_awards").delete().eq("user_id", winner.studentId).eq("award_type", "rotational_award").ilike("note", `%(${activeCycle.cycleLabel})%`);
        await supabase.from("notifications").insert({ target_user_id: winner.studentId, sent_by: user?.id, title: "Rotational badge record updated", message: `Your ${winner.badgeName} award for ${activeCycle.cycleLabel} has been removed by the library team.`, type: "info" });
        setActiveCycle(nextCycle);
        toast({ title: "Rotational award removed" });
      }
    } catch (error: any) { toast({ title: "Could not update award", description: error.message, variant: "destructive" }); }
    finally { setManagingWinnerId(null); }
  };

  const loadActiveCycle = async () => {
    try {
      const cycle = await getActiveRotationalCycle();
      setActiveCycle(cycle);
      if (cycle?.settings) {
        setEditDate(cycle.settings.collectionDate || "");
        setEditVenue(cycle.settings.collectionVenue || "");
        setEditNote(cycle.settings.librarianNote || "");
        setScheduledAnnouncementAt(cycle.settings.scheduledAnnouncementAt || "");
      }
      if (cycle?.settings?.collectionDate) {
        setSettings((prev) => ({
          ...prev,
          collectionDate: cycle.settings.collectionDate,
          collectionVenue: cycle.settings.collectionVenue || prev.collectionVenue,
          librarianNote: cycle.settings.librarianNote || prev.librarianNote,
          minPointsThreshold: cycle.settings.minPointsThreshold ?? prev.minPointsThreshold,
          scheduledAnnouncementAt: cycle.settings.scheduledAnnouncementAt,
        }));
      }
    } catch (err) {
      console.error("Failed to load active cycle:", err);
    }
  };

  const runAnalysis = async () => {
    setLoading(true);
    try {
      const currentSettings: RotationalBadgeSettings = {
        ...settings,
        mode: evalMode,
        startDate: evalMode === "date_range" ? customStartDate : undefined,
        endDate: evalMode === "date_range" ? customEndDate : undefined,
      };
      const res = await computeRotationalBadges(currentSettings, selectedYear, selectedMonth);
      setAllCandidates(res.allCandidates);
      setClassAwards(res.classAwards);
      setSectionAwards(res.sectionAwards);
      setStats(res.statistics);
      setExcludedAwardScopes([]);
      setCustomWinnersMap({});
    } catch (err: any) {
      console.error("Error computing rotational badges:", err);
      toast({
        title: "Analysis Failed",
        description: err?.message || "Could not analyze library points & issues.",
        variant: "destructive",
      });
    } finally {
      setLoading(false);
    }
  };

  const handleVerifyAndPublish = async () => {
    if (!settings.collectionDate) {
      toast({
        title: "Date Required",
        description: "Please set the date of collecting the physical badges.",
        variant: "destructive",
      });
      return;
    }

    setVerifying(true);
    try {
      const currentSettings: RotationalBadgeSettings = {
        ...settings,
        mode: evalMode,
        startDate: evalMode === "date_range" ? customStartDate : undefined,
        endDate: evalMode === "date_range" ? customEndDate : undefined,
      };

      // Filter and apply selective winner overrides
      const effectiveClassAwards = classAwards
        .filter((ca) => !excludedAwardScopes.includes(`class-${ca.scopeValue}`))
        .map((ca) => {
          const customId = customWinnersMap[`class-${ca.scopeValue}`];
          if (customId) {
            const cand = allCandidates.find((c) => c.id === customId);
            if (cand) return { ...ca, winner: cand, status: "awarded" as const, runnerUpNote: "Selected by Admin" };
          }
          return ca;
        });

      const effectiveSectionAwards = sectionAwards
        .filter((sa) => !excludedAwardScopes.includes(`section-${sa.scopeValue}`))
        .map((sa) => {
          const customId = customWinnersMap[`section-${sa.scopeValue}`];
          if (customId) {
            const cand = allCandidates.find((c) => c.id === customId);
            if (cand) return { ...sa, winner: cand, status: "awarded" as const, runnerUpNote: "Selected by Admin" };
          }
          return sa;
        });

      const result = await verifyAndPublishRotationalCycle(
        cycleId,
        cycleLabel,
        currentSettings,
        effectiveClassAwards,
        effectiveSectionAwards,
        bulkCertConfig
      );

      if (result.success) {
        toast({
          title: "🎉 Badges & Certificates Issued!",
          description: `Successfully awarded ${result.winnersCount} rotational badges${result.certsCount ? ` and issued ${result.certsCount} bilingual e-certificates` : ""} for ${cycleLabel}. Students have been notified with the badge collection date!`,
        });
        setVerifyConfirmOpen(false);
        await loadActiveCycle();
        setActiveTab("activeCycle");
      } else {
        toast({
          title: "Verification Error",
          description: result.error || "Failed to publish rotational badges.",
          variant: "destructive",
        });
      }
    } catch (err: any) {
      toast({
        title: "Error",
        description: err?.message || "An unexpected error occurred.",
        variant: "destructive",
      });
    } finally {
      setVerifying(false);
    }
  };

  const handlePrint = () => {
    const printWindow = window.open("", "_blank");
    if (!printWindow) return;

    const formattedCollectionDate = new Date(settings.collectionDate).toLocaleDateString("en-IN", {
      weekday: "long",
      year: "numeric",
      month: "long",
      day: "numeric"
    });

    const rows = [
      ...classAwards
        .filter((a) => a.status === "awarded" && a.winner)
        .map((a) => ({
          tier: "Class Standard Award",
          badge: "👑 Best Library User",
          scope: a.scopeValue,
          name: `${a.winner!.first_name} ${a.winner!.last_name || ""}`.trim(),
          admn: a.winner!.admission_number || "—",
          section: a.winner!.section,
          points: a.winner!.points,
          books: a.winner!.booksIssuedCount,
          score: a.winner!.compositeScore,
        })),
      ...sectionAwards
        .filter((a) => a.status === "awarded" && a.winner)
        .map((a) => ({
          tier: "Section Award",
          badge: "📚 Reader of the Month",
          scope: `Section ${a.scopeValue}`,
          name: `${a.winner!.first_name} ${a.winner!.last_name || ""}`.trim(),
          admn: a.winner!.admission_number || "—",
          section: a.winner!.section,
          points: a.winner!.points,
          books: a.winner!.booksIssuedCount,
          score: a.winner!.compositeScore,
        })),
    ];

    printWindow.document.write(`
      <html>
      <head>
        <title>Digital Library & Learning Hub - Rotational Library Badge Distribution Sheet (${cycleLabel})</title>
        <style>
          body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; padding: 24px; color: #111; }
          .header { text-align: center; border-bottom: 2px solid #000; padding-bottom: 12px; margin-bottom: 16px; }
          h1 { margin: 0; font-size: 20px; font-weight: 900; text-transform: uppercase; }
          h2 { margin: 4px 0; font-size: 14px; font-weight: 700; }
          h3 { margin: 6px 0; font-size: 16px; font-weight: 800; text-transform: uppercase; color: #1e3a8a; }
          .meta-box { display: flex; justify-content: space-between; font-size: 12px; margin-bottom: 16px; background: #f1f5f9; padding: 8px 12px; border-radius: 4px; }
          table { width: 100%; border-collapse: collapse; font-size: 11px; margin-top: 10px; }
          th, td { border: 1px solid #333; padding: 6px 8px; text-align: left; }
          th { background: #e2e8f0; font-weight: 700; text-transform: uppercase; }
          .class-badge { background: #fef3c7; font-weight: bold; }
          .section-badge { background: #e0e7ff; font-weight: bold; }
          .sig-box { margin-top: 50px; display: flex; justify-content: space-between; font-size: 12px; font-weight: bold; }
        </style>
      </head>
      <body>
        <div class="header">
          <h1>Digital Library & Learning Hub</h1>
          <h2>DIGITAL LIBRARY MANAGEMENT SYSTEM (DLMS)</h2>
          <h3>ROTATIONAL BADGE DISTRIBUTION &amp; VERIFICATION SHEET</h3>
          <p style="font-size: 12px; margin: 2px 0;">Cycle: <strong>${cycleLabel}</strong></p>
        </div>
        <div class="meta-box">
          <span><strong>Physical Badge Collection Date:</strong> ${formattedCollectionDate}</span>
          <span><strong>Collection Venue:</strong> ${settings.collectionVenue}</span>
          <span><strong>Total Badges:</strong> ${rows.length}</span>
        </div>
        <table>
          <thead>
            <tr>
              <th style="width: 35px; text-align: center;">S.No</th>
              <th style="width: 150px;">Award Badge</th>
              <th style="width: 80px;">Scope</th>
              <th>Student Name</th>
              <th style="width: 90px; text-align: center;">Admn No</th>
              <th style="width: 70px; text-align: center;">Class/Sec</th>
              <th style="width: 55px; text-align: right;">Points</th>
              <th style="width: 55px; text-align: right;">Issues</th>
              <th style="width: 65px; text-align: right;">Score</th>
              <th style="width: 120px; text-align: center;">Recipient Signature</th>
            </tr>
          </thead>
          <tbody>
            ${rows
              .map(
                (r, idx) => `
              <tr>
                <td style="text-align: center;">${idx + 1}</td>
                <td class="${r.tier.includes("Class") ? "class-badge" : "section-badge"}">${r.badge}</td>
                <td><strong>${r.scope}</strong></td>
                <td><strong>${r.name}</strong></td>
                <td style="text-align: center; font-family: monospace;">${r.admn}</td>
                <td style="text-align: center;">${r.section}</td>
                <td style="text-align: right;">${r.points}</td>
                <td style="text-align: right;">${r.books}</td>
                <td style="text-align: right; font-weight: bold;">${r.score}</td>
                <td></td>
              </tr>
            `
              )
              .join("")}
          </tbody>
        </table>
        <div class="sig-box">
          <div>
            <p>_____________________________</p>
            <p>Student Library Committee Member</p>
          </div>
          <div>
            <p>_____________________________</p>
            <p>Librarian Signature</p>
          </div>
          <div>
            <p>_____________________________</p>
            <p>Principal Signature</p>
          </div>
        </div>
      </body>
      </html>
    `);
    printWindow.document.close();
    printWindow.focus();
    setTimeout(() => {
      printWindow.print();
    }, 400);
  };

  const handleExportCSV = () => {
    const rows = [
      ["Cycle", "Category", "Award", "Class/Section", "Student Name", "Admission No", "Points", "Books Issued", "Score", "Collection Date", "Collection Venue"]
    ];

    const allAwards = [
      ...classAwards
        .filter((a) => a.status === "awarded" && a.winner)
        .map((a) => [
          `"${cycleLabel}"`,
          `"Class Standard"`,
          `"Best Library User"`,
          `"${a.scopeValue}"`,
          `"${a.winner!.first_name} ${a.winner!.last_name || ""}".trim()`,
          `"${a.winner!.admission_number}"`,
          `"${a.winner!.points}"`,
          `"${a.winner!.booksIssuedCount}"`,
          `"${a.winner!.compositeScore}"`,
          `"${settings.collectionDate}"`,
          `"${settings.collectionVenue}"`
        ]),
      ...sectionAwards
        .filter((a) => a.status === "awarded" && a.winner)
        .map((a) => [
          `"${cycleLabel}"`,
          `"Section"`,
          `"Reader of the Month"`,
          `"${a.scopeValue}"`,
          `"${a.winner!.first_name} ${a.winner!.last_name || ""}".trim()`,
          `"${a.winner!.admission_number}"`,
          `"${a.winner!.points}"`,
          `"${a.winner!.booksIssuedCount}"`,
          `"${a.winner!.compositeScore}"`,
          `"${settings.collectionDate}"`,
          `"${settings.collectionVenue}"`
        ])
    ];

    rows.push(...(allAwards as any));

    const csvContent = "data:text/csv;charset=utf-8," + rows.map((e) => e.join(",")).join("\n");
    const encodedUri = encodeURI(csvContent);
    const link = document.createElement("a");
    link.setAttribute("href", encodedUri);
    link.setAttribute("download", `KV-your community-Rotational-Badges-${cycleId}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);

    toast({
      title: "CSV Exported",
      description: `Downloaded rotational badge list for ${cycleLabel}.`,
    });
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-6xl max-h-[92vh] flex flex-col p-0 overflow-hidden">
        {/* Header */}
        <div className="p-5 pb-3 border-b bg-muted/20">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div>
              <DialogTitle className="text-xl font-bold flex items-center gap-2">
                <Crown className="h-6 w-6 text-amber-500" />
                Rotational Library Badges System
              </DialogTitle>
              <DialogDescription className="text-xs text-muted-foreground mt-0.5">
                Monthly Section-wise &ldquo;Reader of the Month&rdquo; &amp; Class-wise &ldquo;Best Library User&rdquo; with intelligent points/issue analysis.
              </DialogDescription>
            </div>

            {/* Evaluation Mode & Scope Selector */}
            <div className="flex items-center gap-2 flex-wrap justify-end">
              <div className="flex items-center bg-muted p-1 rounded-lg border text-xs">
                <Button
                  variant={evalMode === "monthly" ? "default" : "ghost"}
                  size="sm"
                  onClick={() => setEvalMode("monthly")}
                  className="h-7 text-xs px-2.5 font-bold"
                >
                  Monthly
                </Button>
                <Button
                  variant={evalMode === "date_range" ? "default" : "ghost"}
                  size="sm"
                  onClick={() => setEvalMode("date_range")}
                  className="h-7 text-xs px-2.5 font-bold"
                >
                  By Date Range
                </Button>
                <Button
                  variant={evalMode === "lifetime" ? "default" : "ghost"}
                  size="sm"
                  onClick={() => setEvalMode("lifetime")}
                  className="h-7 text-xs px-2.5 font-bold"
                >
                  Lifetime (All-Time)
                </Button>
              </div>

              {evalMode === "monthly" && (
                <div className="flex items-center gap-1.5">
                  <select
                    value={selectedMonth}
                    onChange={(e) => setSelectedMonth(Number(e.target.value))}
                    className="text-xs font-semibold px-2.5 py-1 rounded-lg border bg-background text-foreground h-8"
                  >
                    {MONTH_NAMES.map((m, idx) => (
                      <option key={m} value={idx + 1}>
                        {m}
                      </option>
                    ))}
                  </select>

                  <select
                    value={selectedYear}
                    onChange={(e) => setSelectedYear(Number(e.target.value))}
                    className="text-xs font-semibold px-2.5 py-1 rounded-lg border bg-background text-foreground h-8"
                  >
                    {[now.getFullYear() - 1, now.getFullYear(), now.getFullYear() + 1].map((yr) => (
                      <option key={yr} value={yr}>
                        {yr}
                      </option>
                    ))}
                  </select>
                </div>
              )}

              {evalMode === "date_range" && (
                <div className="flex items-center gap-1.5">
                  <div className="flex items-center gap-1">
                    <span className="text-[10px] text-muted-foreground font-semibold">From:</span>
                    <Input
                      type="date"
                      value={customStartDate}
                      onChange={(e) => setCustomStartDate(e.target.value)}
                      className="h-8 text-xs w-32 px-2"
                    />
                  </div>
                  <div className="flex items-center gap-1">
                    <span className="text-[10px] text-muted-foreground font-semibold">To:</span>
                    <Input
                      type="date"
                      value={customEndDate}
                      onChange={(e) => setCustomEndDate(e.target.value)}
                      className="h-8 text-xs w-32 px-2"
                    />
                  </div>
                </div>
              )}

              {evalMode === "lifetime" && (
                <Badge variant="outline" className="bg-amber-50 dark:bg-amber-950/30 text-amber-700 dark:text-amber-300 font-bold border-amber-300 text-xs h-8 px-3">
                  ♾️ All-Time Cumulative XP &amp; Issues
                </Badge>
              )}

              <Button
                variant="outline"
                size="sm"
                onClick={runAnalysis}
                disabled={loading}
                className="h-8 text-xs font-semibold"
              >
                <RefreshCw className={`h-3.5 w-3.5 mr-1.5 ${loading ? "animate-spin" : ""}`} />
                Analyze
              </Button>
            </div>
          </div>

          {/* Highlights & Constraints Banner */}
          <div className="mt-3 grid grid-cols-2 sm:grid-cols-4 gap-2 text-xs">
            <div className="p-2 rounded-lg bg-amber-50 dark:bg-amber-950/30 border border-amber-200/50">
              <span className="text-[10px] uppercase font-bold text-amber-800 dark:text-amber-300 block">
                Rule 1
              </span>
              <span className="font-semibold text-amber-900 dark:text-amber-200">
                1 Badge Per User Strictly
              </span>
            </div>
            <div className="p-2 rounded-lg bg-indigo-50 dark:bg-indigo-950/30 border border-indigo-200/50">
              <span className="text-[10px] uppercase font-bold text-indigo-800 dark:text-indigo-300 block">
                Class Standard Level
              </span>
              <span className="font-semibold text-indigo-900 dark:text-indigo-200">
                Best Library User
              </span>
            </div>
            <div className="p-2 rounded-lg bg-emerald-50 dark:bg-emerald-950/30 border border-emerald-200/50">
              <span className="text-[10px] uppercase font-bold text-emerald-800 dark:text-emerald-300 block">
                Section Level
              </span>
              <span className="font-semibold text-emerald-900 dark:text-emerald-200">
                Reader of the Month
              </span>
            </div>
            <div className="p-2 rounded-lg bg-purple-50 dark:bg-purple-950/30 border border-purple-200/50">
              <span className="text-[10px] uppercase font-bold text-purple-800 dark:text-purple-300 block">
                Points Safeguard
              </span>
              <span className="font-semibold text-purple-900 dark:text-purple-200">
                Min {settings.minPointsThreshold} XP Required
              </span>
            </div>
          </div>
        </div>

        {/* Content Tabs */}
        <div className="flex-1 min-h-0 flex flex-col p-5 overflow-hidden">
          <Tabs
            value={activeTab}
            onValueChange={(v: any) => setActiveTab(v)}
            className="flex-1 flex flex-col min-h-0"
          >
            <div className="flex flex-wrap items-center justify-between gap-2 mb-3">
              <div className="max-w-full overflow-x-auto">
              <TabsList className="grid grid-cols-3 w-[420px]">
                <TabsTrigger value="analysis" className="text-xs">
                  <Sparkles className="h-3.5 w-3.5 mr-1 text-amber-500" />
                  Nominees ({stats.totalBadgesAwarded})
                </TabsTrigger>
                <TabsTrigger value="activeCycle" className="text-xs">
                  <CheckCircle2 className="h-3.5 w-3.5 mr-1 text-emerald-500" />
                  Active Award ({activeCycle?.winners?.length || 0})
                </TabsTrigger>
                <TabsTrigger value="settings" className="text-xs">
                  <ShieldCheck className="h-3.5 w-3.5 mr-1 text-primary" />
                  Collection &amp; Thresholds
                </TabsTrigger>
              </TabsList>
              </div>

              <div className="flex items-center gap-2 ml-auto">
                <Button
                  variant="outline"
                  size="sm"
                  onClick={handleExportCSV}
                  className="h-8 text-xs font-semibold"
                >
                  <Download className="h-3.5 w-3.5 mr-1.5" />
                  CSV
                </Button>
                <Button
                  variant="outline"
                  size="sm"
                  onClick={handlePrint}
                  className="h-8 text-xs font-semibold"
                >
                  <Printer className="h-3.5 w-3.5 mr-1.5" />
                  Print Sheet
                </Button>
              </div>
            </div>

            {/* Tab 1: Analysis & Proposed Nominees */}
            <TabsContent value="analysis" className="flex-1 min-h-0 overflow-y-auto space-y-6 pr-1">
              {/* Summary Metrics */}
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
                <Card className="border-border/60 shadow-2xs">
                  <CardContent className="p-3.5 flex items-center justify-between">
                    <div>
                      <p className="text-[11px] text-muted-foreground font-semibold">Total Students</p>
                      <p className="text-xl font-black text-foreground">{stats.totalStudentsEvaluated}</p>
                    </div>
                    <BookOpen className="h-5 w-5 text-muted-foreground/60" />
                  </CardContent>
                </Card>
                <Card className="border-border/60 shadow-2xs">
                  <CardContent className="p-3.5 flex items-center justify-between">
                    <div>
                      <p className="text-[11px] text-muted-foreground font-semibold">Qualified Readers</p>
                      <p className="text-xl font-black text-emerald-600">{stats.eligibleStudentsCount}</p>
                    </div>
                    <UserCheck className="h-5 w-5 text-emerald-500" />
                  </CardContent>
                </Card>
                <Card className="border-border/60 shadow-2xs">
                  <CardContent className="p-3.5 flex items-center justify-between">
                    <div>
                      <p className="text-[11px] text-muted-foreground font-semibold">Badges to Issue</p>
                      <p className="text-xl font-black text-amber-500">{stats.totalBadgesAwarded}</p>
                    </div>
                    <Award className="h-5 w-5 text-amber-500" />
                  </CardContent>
                </Card>
                <Card className="border-border/60 shadow-2xs">
                  <CardContent className="p-3.5 flex items-center justify-between">
                    <div>
                      <p className="text-[11px] text-muted-foreground font-semibold">Unawarded (&lt; {settings.minPointsThreshold} XP)</p>
                      <p className="text-xl font-black text-rose-500">{stats.noAwardCount}</p>
                    </div>
                    <AlertTriangle className="h-5 w-5 text-rose-500" />
                  </CardContent>
                </Card>
              </div>

              {/* Section 1: Standard-wise "Best Library User" */}
              <div className="space-y-3">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-bold text-foreground flex items-center gap-2">
                    <Crown className="h-4 w-4 text-amber-500" />
                    Class Standard Level: &ldquo;Best Library User&rdquo;
                  </h3>
                  <Badge variant="secondary" className="text-[10px] font-bold">
                    1 Winner per Standard (Includes All Sections)
                  </Badge>
                </div>

                <div className="border rounded-xl overflow-hidden shadow-2xs divide-y divide-border">
                  {classAwards.map((ca) => {
                    const scopeKey = `class-${ca.scopeValue}`;
                    const isExcluded = excludedAwardScopes.includes(scopeKey);
                    const customWinnerId = customWinnersMap[scopeKey];
                    const activeWinner = customWinnerId
                      ? allCandidates.find((c) => c.id === customWinnerId) || ca.winner
                      : ca.winner;
                    const scopeCandidates = allCandidates.filter((c) => c.standard === ca.scopeValue);

                    return (
                      <div
                        key={ca.scopeValue}
                        className={`p-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3 transition-colors ${
                          isExcluded ? "bg-rose-50/40 dark:bg-rose-950/10 opacity-60" : "hover:bg-muted/30"
                        }`}
                      >
                        <div className="flex items-center gap-3 min-w-0">
                          <input
                            type="checkbox"
                            checked={!isExcluded}
                            onChange={(e) => {
                              if (e.target.checked) {
                                setExcludedAwardScopes((prev) => prev.filter((k) => k !== scopeKey));
                              } else {
                                setExcludedAwardScopes((prev) => [...prev, scopeKey]);
                              }
                            }}
                            className="h-4 w-4 rounded border-gray-300 text-amber-600 focus:ring-amber-500 shrink-0"
                            title="Include/Exclude this class award"
                          />
                          <div className="w-10 h-10 rounded-xl bg-amber-500/10 text-amber-600 border border-amber-500/20 flex items-center justify-center font-bold text-xs shrink-0">
                            {ca.scopeValue.replace("Class ", "Std ")}
                          </div>
                          <div className="min-w-0">
                            <div className="flex items-center gap-2 flex-wrap">
                              <span className="font-bold text-sm text-foreground">{ca.scopeValue}</span>
                              <Badge className="bg-amber-500 hover:bg-amber-600 text-[10px] text-white">
                                👑 Best Library User
                              </Badge>
                              {customWinnerId && (
                                <Badge variant="outline" className="text-[9px] font-bold border-amber-500 text-amber-600">
                                  ✏️ Custom Override
                                </Badge>
                              )}
                              {isExcluded && (
                                <Badge variant="destructive" className="text-[9px] font-bold">
                                  Excluded
                                </Badge>
                              )}
                            </div>
                            {activeWinner && !isExcluded ? (
                              <p className="text-xs text-muted-foreground mt-0.5">
                                Winner: <strong className="text-foreground">{activeWinner.first_name} {activeWinner.last_name || ""}</strong> (Sec {activeWinner.section} · Admn #{activeWinner.admission_number})
                              </p>
                            ) : (
                              <p className="text-xs text-rose-500 font-medium mt-0.5">
                                {isExcluded ? "Badge excluded for this cycle." : (ca.runnerUpNote || "No student met minimum threshold.")}
                              </p>
                            )}
                          </div>
                        </div>

                        {!isExcluded && (
                          <div className="flex items-center gap-3 shrink-0 flex-wrap sm:justify-end">
                            {/* Override dropdown */}
                            {scopeCandidates.length > 0 && (
                              <select
                                value={customWinnerId || (activeWinner ? activeWinner.id : "")}
                                onChange={(e) => {
                                  const val = e.target.value;
                                  setCustomWinnersMap((prev) => ({ ...prev, [scopeKey]: val }));
                                }}
                                className="text-xs font-medium px-2 py-1 rounded-md border bg-background text-foreground max-w-[180px]"
                              >
                                {scopeCandidates.map((cand) => (
                                  <option key={cand.id} value={cand.id}>
                                    {cand.first_name} {cand.last_name || ""} ({cand.compositeScore} Score)
                                  </option>
                                ))}
                              </select>
                            )}

                            {activeWinner ? (
                              <div className="text-right">
                                <span className="text-xs font-black text-primary block">
                                  {activeWinner.compositeScore} Score
                                </span>
                                <span className="text-[10px] text-muted-foreground">
                                  {activeWinner.points} XP · {activeWinner.booksIssuedCount} Books
                                </span>
                              </div>
                            ) : (
                              <Badge variant="outline" className="text-[10px] font-bold border-rose-400 text-rose-600 bg-rose-50 dark:bg-rose-950/30">
                                No Badge
                              </Badge>
                            )}
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              </div>

              {/* Section 2: Section-wise "Reader of the Month" */}
              <div className="space-y-3">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-bold text-foreground flex items-center gap-2">
                    <Award className="h-4 w-4 text-indigo-500" />
                    Section Level: &ldquo;Reader of the Month&rdquo;
                  </h3>
                  <Badge variant="secondary" className="text-[10px] font-bold">
                    1 Winner per Section (Single Badge Per User)
                  </Badge>
                </div>

                <div className="border rounded-xl overflow-hidden shadow-2xs divide-y divide-border">
                  {sectionAwards.map((sa) => {
                    const scopeKey = `section-${sa.scopeValue}`;
                    const isExcluded = excludedAwardScopes.includes(scopeKey);
                    const customWinnerId = customWinnersMap[scopeKey];
                    const activeWinner = customWinnerId
                      ? allCandidates.find((c) => c.id === customWinnerId) || sa.winner
                      : sa.winner;
                    const scopeCandidates = allCandidates.filter((c) => c.section === sa.scopeValue);

                    return (
                      <div
                        key={sa.scopeValue}
                        className={`p-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3 transition-colors ${
                          isExcluded ? "bg-rose-50/40 dark:bg-rose-950/10 opacity-60" : "hover:bg-muted/30"
                        }`}
                      >
                        <div className="flex items-center gap-3 min-w-0">
                          <input
                            type="checkbox"
                            checked={!isExcluded}
                            onChange={(e) => {
                              if (e.target.checked) {
                                setExcludedAwardScopes((prev) => prev.filter((k) => k !== scopeKey));
                              } else {
                                setExcludedAwardScopes((prev) => [...prev, scopeKey]);
                              }
                            }}
                            className="h-4 w-4 rounded border-gray-300 text-indigo-600 focus:ring-indigo-500 shrink-0"
                            title="Include/Exclude this section award"
                          />
                          <div className="w-10 h-10 rounded-xl bg-indigo-500/10 text-indigo-600 border border-indigo-500/20 flex items-center justify-center font-bold text-xs shrink-0">
                            {sa.scopeValue}
                          </div>
                          <div className="min-w-0">
                            <div className="flex items-center gap-2 flex-wrap">
                              <span className="font-bold text-sm text-foreground">Section {sa.scopeValue}</span>
                              <Badge className="bg-indigo-600 hover:bg-indigo-700 text-[10px] text-white">
                                📚 Reader of the Month
                              </Badge>
                              {customWinnerId && (
                                <Badge variant="outline" className="text-[9px] font-bold border-indigo-500 text-indigo-600">
                                  ✏️ Custom Override
                                </Badge>
                              )}
                              {isExcluded && (
                                <Badge variant="destructive" className="text-[9px] font-bold">
                                  Excluded
                                </Badge>
                              )}
                            </div>
                            {activeWinner && !isExcluded ? (
                              <div>
                                <p className="text-xs text-muted-foreground mt-0.5">
                                  Winner: <strong className="text-foreground">{activeWinner.first_name} {activeWinner.last_name || ""}</strong> (Admn #{activeWinner.admission_number})
                                </p>
                                {sa.runnerUpNote && !customWinnerId && (
                                  <p className="text-[10px] text-amber-700 dark:text-amber-300 font-medium mt-0.5 flex items-center gap-1">
                                    <Info className="h-3 w-3 inline shrink-0" />
                                    {sa.runnerUpNote}
                                  </p>
                                )}
                              </div>
                            ) : (
                              <p className="text-xs text-rose-500 font-medium mt-0.5">
                                {isExcluded ? "Badge excluded for this section." : (sa.runnerUpNote || "No student met minimum threshold.")}
                              </p>
                            )}
                          </div>
                        </div>

                        {!isExcluded && (
                          <div className="flex items-center gap-3 shrink-0 flex-wrap sm:justify-end">
                            {/* Override dropdown */}
                            {scopeCandidates.length > 0 && (
                              <select
                                value={customWinnerId || (activeWinner ? activeWinner.id : "")}
                                onChange={(e) => {
                                  const val = e.target.value;
                                  setCustomWinnersMap((prev) => ({ ...prev, [scopeKey]: val }));
                                }}
                                className="text-xs font-medium px-2 py-1 rounded-md border bg-background text-foreground max-w-[180px]"
                              >
                                {scopeCandidates.map((cand) => (
                                  <option key={cand.id} value={cand.id}>
                                    {cand.first_name} {cand.last_name || ""} ({cand.compositeScore} Score)
                                  </option>
                                ))}
                              </select>
                            )}

                            {activeWinner ? (
                              <div className="text-right">
                                <span className="text-xs font-black text-primary block">
                                  {activeWinner.compositeScore} Score
                                </span>
                                <span className="text-[10px] text-muted-foreground">
                                  {activeWinner.points} XP · {activeWinner.booksIssuedCount} Books
                                </span>
                              </div>
                            ) : (
                              <Badge variant="outline" className="text-[10px] font-bold border-rose-400 text-rose-600 bg-rose-50 dark:bg-rose-950/30">
                                No Badge
                              </Badge>
                            )}
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              </div>
            </TabsContent>

            {/* Tab 2: Currently Active Verified Cycle */}
            <TabsContent value="activeCycle" className="flex-1 min-h-0 overflow-y-auto space-y-4 pr-1">
              {activeCycle ? (
                <div className="space-y-4">
                  <Card className="border-emerald-500/30 bg-emerald-50/20 dark:bg-emerald-950/10">
                    <CardHeader className="p-4 pb-2">
                      <div className="flex items-center justify-between">
                        <div>
                          <CardTitle className="text-base font-bold flex items-center gap-2 text-emerald-700 dark:text-emerald-300">
                            <CheckCircle2 className="h-5 w-5 text-emerald-500" />
                            Verified Active Cycle: {activeCycle.cycleLabel}
                          </CardTitle>
                          <CardDescription className="text-xs">
                            Verified on {new Date(activeCycle.verifiedAt).toLocaleString("en-IN")}. {activeCycle.winners.length} students awarded badges.
                          </CardDescription>
                        </div>
                        <Badge className="bg-emerald-600 text-white font-bold">
                          Live Active Awards
                        </Badge>
                      </div>
                    </CardHeader>
                    <CardContent className="p-4 pt-2">
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 text-xs bg-background p-3 rounded-lg border">
                        <div>
                          <span className="text-muted-foreground block text-[11px]">Badge Collection Date</span>
                          <span className="font-bold text-foreground text-sm flex items-center gap-1.5 mt-0.5 text-primary">
                            <Calendar className="h-4 w-4" />
                            {new Date(activeCycle.settings.collectionDate).toLocaleDateString("en-IN", {
                              weekday: "long",
                              year: "numeric",
                              month: "long",
                              day: "numeric"
                            })}
                          </span>
                        </div>
                        <div>
                          <span className="text-muted-foreground block text-[11px]">Collection Venue</span>
                          <span className="font-semibold text-foreground block mt-0.5">
                            {activeCycle.settings.collectionVenue}
                          </span>
                        </div>
                      </div>

                      <div className="mt-3 rounded-lg border bg-background p-3 space-y-3">
                        <p className="text-xs font-bold flex items-center gap-1.5">
                          <Calendar className="h-3.5 w-3.5 text-primary" />
                          Change collection details &amp; notify winners
                        </p>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                          <div>
                            <Label className="text-[11px] font-bold">New Collection Date</Label>
                            <Input type="date" value={editDate} onChange={(e) => setEditDate(e.target.value)} />
                          </div>
                          <div>
                            <Label className="text-[11px] font-bold">Collection Venue</Label>
                            <Input value={editVenue} onChange={(e) => setEditVenue(e.target.value)} />
                          </div>
                        </div>
                        <div>
                          <Label className="text-[11px] font-bold">Message to winners</Label>
                          <Textarea
                            rows={2}
                            value={editNote}
                            onChange={(e) => setEditNote(e.target.value)}
                            placeholder="Bring your student ID card to collect the badge."
                          />
                        </div>
                        <div className="flex flex-wrap gap-2">
                          <Button size="sm" disabled={savingCollection} onClick={() => saveCollectionDetails(true)}>
                            {savingCollection ? (
                              <RefreshCw className="h-4 w-4 mr-2 animate-spin" />
                            ) : (
                              <UserCheck className="h-4 w-4 mr-2" />
                            )}
                            Update &amp; Notify {activeCycle.winners.length} Winner(s)
                          </Button>
                          <Button
                            size="sm"
                            variant="outline"
                            disabled={sendingEmails}
                            onClick={resendAllWinnerEmails}
                            className="border-indigo-200 text-indigo-700 hover:bg-indigo-50 font-bold"
                          >
                            <Mail className="h-4 w-4 mr-1.5" />
                            {sendingEmails ? "Sending Emails..." : `📧 Resend Winner Emails (${activeCycle.winners.length})`}
                          </Button>
                          <Button
                            size="sm"
                            variant="outline"
                            disabled={bulkIssuingCerts}
                            onClick={() => setBulkCertModalOpen(true)}
                            className="border-emerald-300 text-emerald-800 hover:bg-emerald-50 font-bold dark:text-emerald-300"
                          >
                            <FileText className="h-4 w-4 mr-1.5 text-emerald-600" />
                            📜 Bulk Edit &amp; Issue Certificates ({activeCycle.winners.length})
                          </Button>
                          <Button
                            size="sm"
                            variant="outline"
                            disabled={savingCollection}
                            onClick={() => saveCollectionDetails(false)}
                          >
                            Save without notifying
                          </Button>
                        </div>
                      </div>
                    </CardContent>
                  </Card>

                  {/* List of active winners */}
                  <div className="border rounded-xl divide-y divide-border overflow-hidden">
                    <div className="p-3 bg-muted/40 font-bold text-xs flex justify-between">
                      <span>Award Winner</span>
                      <span>Award controls &amp; E-Certificates</span>
                    </div>
                    {activeCycle.winners.map((w) => (
                      <div key={w.studentId + w.badgeType} className="p-3 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs hover:bg-muted/20">
                        <div>
                          <p className="font-bold text-foreground text-sm">
                            {w.studentName}
                            {(w as any).isExtra && (
                              <span className="ml-2 text-[10px] font-semibold bg-violet-100 dark:bg-violet-950/50 text-violet-700 dark:text-violet-300 rounded px-1.5 py-0.5">⭐ Extra</span>
                            )}
                          </p>
                          <p className="text-muted-foreground text-[11px]">
                            {w.scopeValue} · Admn #{w.admissionNumber} · {w.points} XP · {w.booksIssuedCount} Books Borrowed
                            {(w as any).extraReason && <span className="ml-1 italic">· {(w as any).extraReason}</span>}
                          </p>
                        </div>
                        <div className="flex items-center gap-1.5 flex-wrap sm:justify-end">
                          <Badge className={w.badgeType === "best_library_user" ? "bg-amber-500 text-white" : "bg-indigo-600 text-white"}>{w.badgeType === "best_library_user" ? "👑 Best Library User" : "📚 Reader of the Month"}</Badge>
                          
                          <Button
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px] font-bold border-indigo-200 text-indigo-700 hover:bg-indigo-50"
                            onClick={() => {
                              const isBestUser = w.badgeType === "best_library_user";
                              setCertModalData({
                                userId: w.studentId,
                                studentName: w.studentName,
                                studentClass: w.studentClass,
                                admissionNumber: w.admissionNumber,
                                awardTitle: isBestUser ? bulkCertConfig.bestUserTitle : bulkCertConfig.readerMonthTitle,
                                awardTitleHindi: isBestUser ? bulkCertConfig.bestUserTitleHindi : bulkCertConfig.readerMonthTitleHindi,
                                eventSubtitle: bulkCertConfig.eventSubtitle,
                                eventSubtitleHindi: bulkCertConfig.eventSubtitleHindi,
                                duringText: bulkCertConfig.duringText,
                                description: bulkCertConfig.description,
                                certificateId: w.certificateId || null,
                                issuedAt: bulkCertConfig.issuedAt,
                                unlockAt: bulkCertConfig.unlockAt,
                              });
                              setCertModalOpen(true);
                            }}
                          >
                            <FileText className="h-3 w-3 mr-1" />
                            📜 Certificate
                          </Button>

                          <Button
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px]"
                            onClick={() => sendIndividualWinnerEmail(w.studentId, w.badgeName, w.scopeValue)}
                          >
                            <Mail className="h-3 w-3 mr-1" />
                            Email
                          </Button>

                          <Button size="sm" variant="outline" className="h-7 px-2 text-[11px]" disabled={!!managingWinnerId} onClick={() => manageWinner(w, "reissue")}>Reissue</Button>
                          <Button size="sm" variant="ghost" className="h-7 px-2 text-[11px] text-destructive" disabled={!!managingWinnerId} onClick={() => manageWinner(w, "remove")}>Remove</Button>
                        </div>
                      </div>
                    ))}
                  </div>

                  {/* ── Announcement Schedule Card ── */}
                  <Card className="border border-amber-200 dark:border-amber-900/40 bg-amber-50/40 dark:bg-amber-950/10">
                    <CardHeader className="p-4 pb-2">
                      <CardTitle className="text-sm font-bold flex items-center gap-2 text-amber-800 dark:text-amber-200">
                        <Calendar className="h-4 w-4 text-amber-500" />
                        Winner Announcement Schedule
                      </CardTitle>
                      <CardDescription className="text-xs">
                        Control <strong>when</strong> the celebratory popup appears to winners. Keep it hidden until the official announcement assembly / date.
                      </CardDescription>
                    </CardHeader>
                    <CardContent className="p-4 space-y-3">
                      {activeCycle.settings?.scheduledAnnouncementAt ? (
                        <div className="flex items-center gap-2 p-2.5 rounded-lg bg-amber-100 dark:bg-amber-950/40 border border-amber-300 dark:border-amber-800">
                          <Calendar className="h-4 w-4 text-amber-600 flex-shrink-0" />
                          <div className="flex-1 min-w-0">
                            <p className="text-xs font-bold text-amber-800 dark:text-amber-200">Announcement scheduled for:</p>
                            <p className="text-xs text-amber-700 dark:text-amber-300">
                              {new Date(activeCycle.settings.scheduledAnnouncementAt).toLocaleString("en-IN", {
                                weekday: "long", year: "numeric", month: "long",
                                day: "numeric", hour: "2-digit", minute: "2-digit"
                              })}
                            </p>
                          </div>
                          <Button
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px] font-bold border-amber-400 text-amber-800 hover:bg-amber-100"
                            disabled={savingSchedule}
                            onClick={() => saveAnnouncementSchedule(true)}
                          >
                            {savingSchedule ? <RefreshCw className="h-3 w-3 animate-spin" /> : "🔔 Go Live Now"}
                          </Button>
                        </div>
                      ) : (
                        <div className="flex items-center gap-2 p-2 rounded-lg bg-emerald-50 dark:bg-emerald-950/20 border border-emerald-200 dark:border-emerald-900">
                          <CheckCircle2 className="h-4 w-4 text-emerald-600 flex-shrink-0" />
                          <p className="text-xs text-emerald-700 dark:text-emerald-300 font-medium">
                            Winners can see their announcement <strong>immediately</strong> (no schedule set).
                          </p>
                        </div>
                      )}

                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 items-end">
                        <div>
                          <Label className="text-[10px] font-bold text-muted-foreground">Schedule Announcement Date &amp; Time</Label>
                          <Input
                            type="datetime-local"
                            value={scheduledAnnouncementAt}
                            onChange={(e) => setScheduledAnnouncementAt(e.target.value)}
                            className="h-9 text-xs mt-0.5"
                          />
                          <p className="text-[10px] text-muted-foreground mt-0.5">
                            Winners will only see the popup after this date &amp; time.
                          </p>
                        </div>
                        <div className="flex gap-2">
                          <Button
                            size="sm"
                            disabled={!scheduledAnnouncementAt || savingSchedule}
                            onClick={() => saveAnnouncementSchedule(false)}
                            className="h-9 text-xs font-bold bg-amber-500 hover:bg-amber-600 text-white flex-1"
                          >
                            {savingSchedule ? <RefreshCw className="h-3.5 w-3.5 animate-spin mr-1" /> : <Calendar className="h-3.5 w-3.5 mr-1" />}
                            Schedule
                          </Button>
                          {activeCycle.settings?.scheduledAnnouncementAt && (
                            <Button
                              size="sm"
                              variant="outline"
                              disabled={savingSchedule}
                              onClick={() => saveAnnouncementSchedule(true)}
                              className="h-9 text-xs"
                            >
                              Clear
                            </Button>
                          )}
                        </div>
                      </div>
                    </CardContent>
                  </Card>

                  {/* ── Add Extra Winner Card ── */}
                  <Card className="border border-violet-200 dark:border-violet-900/40 bg-violet-50/30 dark:bg-violet-950/10">
                    <CardHeader className="p-4 pb-2">
                      <CardTitle className="text-sm font-bold flex items-center justify-between">
                        <span className="flex items-center gap-2 text-violet-800 dark:text-violet-200">
                          <UserCheck className="h-4 w-4 text-violet-500" />
                          Add Extra Awardee
                        </span>
                        <Button
                          size="sm"
                          variant="outline"
                          className="h-7 text-[11px] font-bold border-violet-300 text-violet-700 hover:bg-violet-100 dark:text-violet-300"
                          onClick={() => setExtraWinnerPanelOpen((v) => !v)}
                        >
                          {extraWinnerPanelOpen ? "▲ Collapse" : "▼ Expand & Add"}
                        </Button>
                      </CardTitle>
                      <CardDescription className="text-xs">
                        Honour an additional student with <strong>Best Library User</strong> or <strong>Reader of the Month</strong> outside the auto-computed list.
                      </CardDescription>
                    </CardHeader>

                    {extraWinnerPanelOpen && (
                      <CardContent className="p-4 space-y-3">
                        {/* Badge type selector */}
                        <div className="grid grid-cols-2 gap-2">
                          <Button
                            size="sm"
                            variant={extraWinnerBadgeType === "best_library_user" ? "default" : "outline"}
                            onClick={() => setExtraWinnerBadgeType("best_library_user")}
                            className={`h-9 text-xs font-bold ${extraWinnerBadgeType === "best_library_user" ? "bg-amber-500 hover:bg-amber-600 text-white" : "border-amber-300 text-amber-700"}`}
                          >
                            👑 Best Library User
                          </Button>
                          <Button
                            size="sm"
                            variant={extraWinnerBadgeType === "reader_of_the_month" ? "default" : "outline"}
                            onClick={() => setExtraWinnerBadgeType("reader_of_the_month")}
                            className={`h-9 text-xs font-bold ${extraWinnerBadgeType === "reader_of_the_month" ? "bg-indigo-600 hover:bg-indigo-700 text-white" : "border-indigo-300 text-indigo-700"}`}
                          >
                            📚 Reader of the Month
                          </Button>
                        </div>

                        {/* Student Search */}
                        <div className="space-y-1.5">
                          <Label className="text-[10px] font-bold text-muted-foreground">Search Student</Label>
                          <div className="relative">
                            {searchingExtraStudent ? (
                              <RefreshCw className="absolute left-2.5 top-1/2 -translate-y-1/2 h-3.5 w-3.5 text-indigo-500 animate-spin" />
                            ) : (
                              <Search className="absolute left-2.5 top-1/2 -translate-y-1/2 h-3.5 w-3.5 text-muted-foreground" />
                            )}
                            <Input
                              value={extraWinnerSearch}
                              onChange={(e) => {
                                setExtraWinnerSearch(e.target.value);
                                searchStudentsForExtra(e.target.value);
                              }}
                              placeholder="Type name, class, or admission no..."
                              className="h-9 pl-8 text-xs"
                            />
                          </div>
                          {extraWinnerSearchResults.length > 0 && !extraWinnerSelected && (
                            <div className="border rounded-lg divide-y max-h-48 overflow-y-auto bg-background shadow-md">
                              {extraWinnerSearchResults.map((s) => (
                                <button
                                  key={s.id}
                                  type="button"
                                  className="w-full text-left px-3 py-2 text-xs hover:bg-violet-50 dark:hover:bg-violet-950/40 transition-colors flex items-center justify-between"
                                  onClick={() => {
                                    setExtraWinnerSelected(s);
                                    setExtraWinnerSearch(`${s.first_name} ${s.last_name || ""}`.trim());
                                    setExtraWinnerSearchResults([]);
                                    setExtraWinnerScopeValue(s.student_class ? `Class ${s.student_class}` : (s.standard || "Class Standard"));
                                  }}
                                >
                                  <div>
                                    <span className="font-bold text-foreground">{s.first_name} {s.last_name || ""}</span>
                                    <span className="text-muted-foreground ml-2 text-[11px]">· Class {s.student_class || "—"} · Admn #{s.admission_number || "—"}</span>
                                  </div>
                                  <Badge variant="outline" className="text-[10px] h-5">{s.points} XP</Badge>
                                </button>
                              ))}
                            </div>
                          )}
                          {extraWinnerSearchResults.length === 0 && extraWinnerSearch.trim().length > 1 && !extraWinnerSelected && !searchingExtraStudent && (
                            <div className="border rounded-lg p-2.5 text-center text-xs text-muted-foreground bg-muted/20">
                              No students found matching &quot;{extraWinnerSearch}&quot;
                            </div>
                          )}
                          {extraWinnerSelected && (
                            <div className="flex items-center gap-2 p-2 bg-violet-50 dark:bg-violet-950/30 rounded-lg border border-violet-200 dark:border-violet-900">
                              <CheckCircle2 className="h-4 w-4 text-violet-600 flex-shrink-0" />
                              <div className="flex-1 text-xs">
                                <span className="font-bold text-foreground">{extraWinnerSelected.first_name} {extraWinnerSelected.last_name || ""}</span>
                                <span className="text-muted-foreground ml-1">· Class {extraWinnerSelected.student_class} · {extraWinnerSelected.points} XP</span>
                              </div>
                              <Button size="sm" variant="ghost" className="h-6 w-6 p-0 text-muted-foreground hover:text-destructive"
                                onClick={() => { setExtraWinnerSelected(null); setExtraWinnerSearch(""); }}>
                                ✕
                              </Button>
                            </div>
                          )}
                        </div>

                        {/* Scope & Reason */}
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Scope / Award Category *</Label>
                            <Input
                              value={extraWinnerScopeValue}
                              onChange={(e) => setExtraWinnerScopeValue(e.target.value)}
                              placeholder="e.g. Class 10 or Section 10A"
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Reason / Note (optional)</Label>
                            <Input
                              value={extraWinnerReason}
                              onChange={(e) => setExtraWinnerReason(e.target.value)}
                              placeholder="e.g. Special initiative, tie-break..."
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                        </div>

                        <Button
                          size="sm"
                          disabled={!extraWinnerSelected || !extraWinnerScopeValue.trim() || addingExtraWinner}
                          onClick={handleAddExtraWinner}
                          className="w-full bg-violet-600 hover:bg-violet-700 text-white font-bold h-9"
                        >
                          {addingExtraWinner
                            ? <><RefreshCw className="h-3.5 w-3.5 mr-1.5 animate-spin" /> Adding…</>
                            : <><UserCheck className="h-3.5 w-3.5 mr-1.5" /> Award Extra {extraWinnerBadgeType === "best_library_user" ? "👑 Best Library User" : "📚 Reader of Month"}</>
                          }
                        </Button>
                      </CardContent>
                    )}
                  </Card>
                </div>
              ) : (
                <div className="p-12 text-center text-muted-foreground space-y-3">
                  <Award className="h-12 w-12 text-muted-foreground/40 mx-auto" />
                  <h4 className="font-bold text-base text-foreground">No Verified Active Cycle Yet</h4>
                  <p className="text-xs max-w-sm mx-auto">
                    Run the analysis for {cycleLabel}, verify the candidate list, set the collection date, and click &ldquo;Verify &amp; Issue Badges&rdquo;.
                  </p>
                </div>
              )}
            </TabsContent>

            {/* Tab 3: Settings & Verification Config */}
            <TabsContent value="settings" className="flex-1 min-h-0 overflow-y-auto space-y-4 pr-1">
              <Card className="border-border/60">
                <CardHeader className="p-4 pb-2">
                  <CardTitle className="text-sm font-bold flex items-center gap-2">
                    <Calendar className="h-4 w-4 text-primary" />
                    Physical Badge Collection Setup (Required for Student Popup)
                  </CardTitle>
                  <CardDescription className="text-xs">
                    This date and location will be displayed in the celebratory popup modal shown to student winners upon login.
                  </CardDescription>
                </CardHeader>
                <CardContent className="p-4 space-y-4">
                  <div>
                    <Label className="text-xs font-bold">Physical Badge Collection Date *</Label>
                    <Input
                      type="date"
                      value={settings.collectionDate}
                      onChange={(e) => setSettings({ ...settings, collectionDate: e.target.value })}
                      className="mt-1.5 h-10"
                    />
                    <p className="text-[11px] text-muted-foreground mt-1">
                      Students will be notified to visit the library on this specific date.
                    </p>
                  </div>

                  <div>
                    <Label className="text-xs font-bold">Collection Venue / Instructions *</Label>
                    <Input
                      value={settings.collectionVenue}
                      onChange={(e) => setSettings({ ...settings, collectionVenue: e.target.value })}
                      placeholder="e.g. Central Library Counter during Lunch Break / 4th Period"
                      className="mt-1.5 h-10"
                    />
                  </div>

                  <div>
                    <Label className="text-xs font-bold">Librarian Congratulatory Note</Label>
                    <Textarea
                      rows={2}
                      value={settings.librarianNote}
                      onChange={(e) => setSettings({ ...settings, librarianNote: e.target.value })}
                      className="mt-1.5 text-xs"
                      placeholder="Special note or instructions for the winners..."
                    />
                  </div>

                  {/* Announcement Schedule in Settings */}
                  <div className="p-3 bg-amber-50/60 dark:bg-amber-950/10 rounded-xl border border-amber-200 dark:border-amber-900/40 space-y-2">
                    <Label className="text-xs font-bold flex items-center gap-1.5 text-amber-800 dark:text-amber-200">
                      <Calendar className="h-3.5 w-3.5 text-amber-500" />
                      Scheduled Announcement Date &amp; Time (pre-publish)
                    </Label>
                    <Input
                      type="datetime-local"
                      value={settings.scheduledAnnouncementAt || ""}
                      onChange={(e) => setSettings({ ...settings, scheduledAnnouncementAt: e.target.value || undefined })}
                      className="h-9 text-xs"
                    />
                    <p className="text-[11px] text-amber-700 dark:text-amber-400">
                      Set a future time to delay winner popups. Leave blank to show winners immediately after badge issuance. This can also be changed from the Active Cycle tab after publishing.
                    </p>
                  </div>
                </CardContent>
              </Card>

              {/* Thresholds and Weights Card */}
              <Card className="border-border/60">
                <CardHeader className="p-4 pb-2">
                  <CardTitle className="text-sm font-bold flex items-center gap-2">
                    <ShieldCheck className="h-4 w-4 text-primary" />
                    Intelligent Scoring &amp; Threshold Rules
                  </CardTitle>
                  <CardDescription className="text-xs">
                    Adjust the minimum XP required and weightage for book issues vs XP.
                  </CardDescription>
                </CardHeader>
                <CardContent className="p-4 space-y-4">
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <div>
                      <Label className="text-xs font-bold">Minimum Points Threshold (XP)</Label>
                      <Input
                        type="number"
                        min={0}
                        value={settings.minPointsThreshold}
                        onChange={(e) =>
                          setSettings({
                            ...settings,
                            minPointsThreshold: Math.max(0, parseInt(e.target.value) || 0),
                          })
                        }
                        className="mt-1.5 h-10 font-bold"
                      />
                      <p className="text-[10px] text-muted-foreground mt-1">
                        If student XP &lt; this, no badge is awarded to anyone in that section/class.
                      </p>
                    </div>

                    <div>
                      <Label className="text-xs font-bold">Books Issue Weight (Points per Book)</Label>
                      <Input
                        type="number"
                        min={0}
                        value={settings.booksIssueWeight}
                        onChange={(e) =>
                          setSettings({
                            ...settings,
                            booksIssueWeight: Math.max(0, parseInt(e.target.value) || 0),
                          })
                        }
                        className="mt-1.5 h-10 font-bold"
                      />
                      <p className="text-[10px] text-muted-foreground mt-1">
                        Default: 25 pts per book borrowed in the evaluation period.
                      </p>
                    </div>

                    <div>
                      <Label className="text-xs font-bold">XP Points Weight Multiplier</Label>
                      <Input
                        type="number"
                        step={0.1}
                        min={0.1}
                        value={settings.pointsWeight}
                        onChange={(e) =>
                          setSettings({
                            ...settings,
                            pointsWeight: Math.max(0.1, parseFloat(e.target.value) || 1.0),
                          })
                        }
                        className="mt-1.5 h-10 font-bold"
                      />
                      <p className="text-[10px] text-muted-foreground mt-1">
                        Multiplier applied to student XP (default: 1.0).
                      </p>
                    </div>
                  </div>

                  <div className="pt-2 flex justify-end">
                    <Button
                      size="sm"
                      onClick={() => {
                        runAnalysis();
                        toast({ title: "Rules Applied & Re-calculated" });
                      }}
                      className="text-xs font-semibold"
                    >
                      Apply &amp; Re-analyze
                    </Button>
                  </div>
                </CardContent>
              </Card>
            </TabsContent>
          </Tabs>
        </div>

        {/* Footer Actions */}
        <div className="p-4 border-t bg-muted/20 flex flex-col sm:flex-row items-center justify-between gap-3">
          <div className="text-xs text-muted-foreground">
            Cycle: <strong className="text-foreground">{cycleLabel}</strong> ·{" "}
            <strong>{stats.totalBadgesAwarded}</strong> Badges Ready to Issue
          </div>

          <div className="flex items-center gap-2">
            <Button variant="outline" size="sm" onClick={() => onOpenChange(false)}>
              Close
            </Button>
            <Button
              size="sm"
              onClick={() => setVerifyConfirmOpen(true)}
              disabled={stats.totalBadgesAwarded === 0 || loading || verifying}
              className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold shadow-md"
            >
              <CheckCircle2 className="h-4 w-4 mr-1.5" />
              Verify &amp; Issue Badges ({stats.totalBadgesAwarded})
            </Button>
          </div>
        </div>

        {/* Confirmation & Bulk Certificate Issuance Dialog */}
        <Dialog open={verifyConfirmOpen} onOpenChange={setVerifyConfirmOpen}>
          <DialogContent className="max-w-4xl max-h-[92vh] overflow-y-auto p-0 border-2 border-indigo-500/30 rounded-2xl">
            <DialogHeader className="p-5 bg-gradient-to-r from-indigo-500/10 via-purple-500/10 to-amber-500/5 border-b">
              <DialogTitle className="text-lg font-bold flex items-center gap-2 text-foreground">
                <Crown className="h-5 w-5 text-amber-500" />
                Confirm Rotational Badges &amp; Bulk E-Certificates: {cycleLabel}
              </DialogTitle>
              <DialogDescription className="text-xs text-muted-foreground mt-1">
                Verify monthly winners, set badge collection schedule, and bulk-customise bilingual e-certificates.
              </DialogDescription>
            </DialogHeader>

            <div className="p-5 space-y-4">
              <div className="p-3 bg-muted/50 rounded-xl space-y-1 text-xs border">
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                  <div>
                    <span className="text-[10px] text-muted-foreground font-semibold block">Total Badges</span>
                    <strong className="text-sm font-bold text-foreground">{stats.totalBadgesAwarded} Awards</strong>
                  </div>
                  <div>
                    <span className="text-[10px] text-muted-foreground font-semibold block">Class Toppers</span>
                    <strong className="text-sm font-bold text-amber-600 dark:text-amber-400">
                      {classAwards.filter((ca) => ca.status === "awarded" && ca.winner).length} Best Users
                    </strong>
                  </div>
                  <div>
                    <span className="text-[10px] text-muted-foreground font-semibold block">Collection Date</span>
                    <strong className="text-xs font-bold text-foreground">{settings.collectionDate}</strong>
                  </div>
                  <div>
                    <span className="text-[10px] text-muted-foreground font-semibold block">Collection Venue</span>
                    <strong className="text-xs font-bold text-foreground truncate block">{settings.collectionVenue}</strong>
                  </div>
                </div>
              </div>

              {/* Bulk Certificate Customizer Form */}
              <div className="space-y-3">
                <div className="p-3 bg-indigo-500/5 rounded-xl border border-indigo-200 dark:border-indigo-900/50 space-y-2">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-2">
                      <FileText className="h-4 w-4 text-indigo-600" />
                      <Label htmlFor="issue-certs-toggle" className="text-xs font-bold text-foreground cursor-pointer">
                        Generate &amp; Issue Bilingual E-Certificates for All Winners in Bulk
                      </Label>
                    </div>
                    <input
                      id="issue-certs-toggle"
                      type="checkbox"
                      checked={bulkCertConfig.issueCertificates}
                      onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, issueCertificates: e.target.checked })}
                      className="h-4 w-4 rounded border-gray-300 text-indigo-600 focus:ring-indigo-500 cursor-pointer"
                    />
                  </div>
                  <p className="text-[11px] text-muted-foreground">
                    Automatically issues tamper-evident bilingual e-certificates to all awarded students, saves them to portfolios, and dispatches email notifications.
                  </p>
                </div>

                {bulkCertConfig.issueCertificates && (
                  <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 pt-1">
                    {/* Left Form Inputs */}
                    <div className="lg:col-span-6 space-y-3">
                      {/* Award 1: Best Library User */}
                      <div className="p-3 bg-amber-50/50 dark:bg-amber-950/20 rounded-xl border border-amber-200 dark:border-amber-900/40 space-y-2">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-amber-800 dark:text-amber-300 flex items-center gap-1">
                          <Crown className="h-3.5 w-3.5 text-amber-500" />
                          1. Best Library User (Class Awards)
                        </span>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Award Title (English)</Label>
                            <Input
                              value={bulkCertConfig.bestUserTitle}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, bestUserTitle: e.target.value })}
                              placeholder="Best Library User"
                              className="h-8 text-xs mt-0.5 font-semibold"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Award Title (Hindi / हिंदी)</Label>
                            <Input
                              value={bulkCertConfig.bestUserTitleHindi}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, bestUserTitleHindi: e.target.value })}
                              placeholder="सर्वश्रेष्ठ पुस्तकालय उपयोगकर्ता"
                              className="h-8 text-xs mt-0.5 font-semibold text-amber-950 dark:text-amber-200"
                            />
                          </div>
                        </div>
                      </div>

                      {/* Award 2: Reader of the Month */}
                      <div className="p-3 bg-indigo-50/50 dark:bg-indigo-950/20 rounded-xl border border-indigo-200 dark:border-indigo-900/40 space-y-2">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-700 dark:text-indigo-300 flex items-center gap-1">
                          <Medal className="h-3.5 w-3.5 text-indigo-500" />
                          2. Reader of the Month (Section Awards)
                        </span>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Award Title (English)</Label>
                            <Input
                              value={bulkCertConfig.readerMonthTitle}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, readerMonthTitle: e.target.value })}
                              placeholder="Reader of the Month"
                              className="h-8 text-xs mt-0.5 font-semibold"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Award Title (Hindi / हिंदी)</Label>
                            <Input
                              value={bulkCertConfig.readerMonthTitleHindi}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, readerMonthTitleHindi: e.target.value })}
                              placeholder="महीने का पाठक"
                              className="h-8 text-xs mt-0.5 font-semibold text-indigo-950 dark:text-indigo-200"
                            />
                          </div>
                        </div>
                      </div>

                      {/* Event Subtitle & Period Details */}
                      <div className="p-3 bg-muted/30 rounded-xl border space-y-2">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1">
                          <Sparkles className="h-3 w-3 text-amber-500" />
                          Event Subtitle &amp; Period Details
                        </span>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Event / Subtitle (English)</Label>
                            <Input
                              value={bulkCertConfig.eventSubtitle}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, eventSubtitle: e.target.value })}
                              placeholder="Reading Promotion Events"
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Event / Subtitle (Hindi / प्रतियोगिता)</Label>
                            <Input
                              value={bulkCertConfig.eventSubtitleHindi}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, eventSubtitleHindi: e.target.value })}
                              placeholder="पढ़ने का प्रचार गतिविधियाँ"
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                        </div>

                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">During Text / Academic Year</Label>
                            <Input
                              value={bulkCertConfig.duringText}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, duringText: e.target.value })}
                              placeholder="e.g. वर्ष 2026-2027 / Year 2026-2027"
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Certificate Description</Label>
                            <Input
                              value={bulkCertConfig.description}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, description: e.target.value })}
                              placeholder="September-October Month"
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                        </div>

                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Issued Date</Label>
                            <Input
                              type="date"
                              value={bulkCertConfig.issuedAt}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, issuedAt: e.target.value })}
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                          <div>
                            <Label className="text-[10px] font-bold text-muted-foreground">Unlock Date (optional)</Label>
                            <Input
                              type="datetime-local"
                              value={bulkCertConfig.unlockAt}
                              onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, unlockAt: e.target.value })}
                              className="h-8 text-xs mt-0.5"
                            />
                          </div>
                        </div>
                      </div>
                    </div>

                    {/* Right Live Canvas Preview */}
                    <div className="lg:col-span-6 space-y-2 flex flex-col justify-between">
                      <div>
                        <div className="flex items-center justify-between mb-1.5">
                          <span className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                            <Eye className="h-3.5 w-3.5 text-indigo-500" />
                            Live Certificate Preview
                          </span>
                          <div className="flex gap-1">
                            <Button
                              size="sm"
                              variant={previewAwardType === "best_library_user" ? "default" : "outline"}
                              className="h-6 text-[10px] px-2 font-bold"
                              onClick={() => setPreviewAwardType("best_library_user")}
                            >
                              👑 Best User
                            </Button>
                            <Button
                              size="sm"
                              variant={previewAwardType === "reader_of_the_month" ? "default" : "outline"}
                              className="h-6 text-[10px] px-2 font-bold"
                              onClick={() => setPreviewAwardType("reader_of_the_month")}
                            >
                              📚 Reader of Month
                            </Button>
                          </div>
                        </div>

                        <div className="border-2 border-indigo-200 dark:border-indigo-900 rounded-xl overflow-hidden bg-slate-900 shadow-sm p-1.5 flex items-center justify-center min-h-[220px]">
                          <div className="w-full transform scale-90 origin-center">
                            <CertificateCanvas
                              data={previewRenderData}
                              layout={layout}
                            />
                          </div>
                        </div>
                      </div>

                      <div className="text-[11px] text-muted-foreground bg-muted/40 p-2.5 rounded-lg border">
                        <span className="font-semibold text-foreground">💡 Bilingual Certificate Guarantee:</span> Students with recorded Hindi names will automatically have their names displayed in both English and Hindi on official certificates.
                      </div>
                    </div>
                  </div>
                )}
              </div>
            </div>

            <DialogFooter className="p-4 bg-muted/30 border-t flex items-center justify-between gap-2">
              <Button variant="outline" size="sm" onClick={() => setVerifyConfirmOpen(false)}>
                Cancel
              </Button>
              <Button
                size="sm"
                onClick={handleVerifyAndPublish}
                disabled={verifying}
                className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold shadow-md"
              >
                {verifying
                  ? "Issuing Badges & Certificates..."
                  : bulkCertConfig.issueCertificates
                  ? `📜 Confirm & Issue ${stats.totalBadgesAwarded} Badges + E-Certificates`
                  : `Confirm & Issue ${stats.totalBadgesAwarded} Badges`}
              </Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>

        {/* Dedicated Bulk Edit & Issue E-Certificates Modal for Active Cycle */}
        <Dialog open={bulkCertModalOpen} onOpenChange={setBulkCertModalOpen}>
          <DialogContent className="max-w-4xl max-h-[92vh] overflow-y-auto p-0 border-2 border-emerald-500/30 rounded-2xl">
            <DialogHeader className="p-5 bg-gradient-to-r from-emerald-500/10 via-teal-500/10 to-indigo-500/5 border-b">
              <DialogTitle className="text-lg font-bold flex items-center gap-2 text-foreground">
                <FileText className="h-5 w-5 text-emerald-600" />
                Bulk Edit &amp; Issue E-Certificates: {activeCycle?.cycleLabel}
              </DialogTitle>
              <DialogDescription className="text-xs text-muted-foreground mt-1">
                Customise award titles, Hindi translations, and event details for all {activeCycle?.winners.length || 0} active winners at once.
              </DialogDescription>
            </DialogHeader>

            <div className="p-5 space-y-4">
              <div className="grid grid-cols-1 lg:grid-cols-12 gap-5">
                {/* Left Form Inputs */}
                <div className="lg:col-span-6 space-y-3">
                  {/* Award 1: Best Library User */}
                  <div className="p-3 bg-amber-50/50 dark:bg-amber-950/20 rounded-xl border border-amber-200 dark:border-amber-900/40 space-y-2">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-amber-800 dark:text-amber-300 flex items-center gap-1">
                      <Crown className="h-3.5 w-3.5 text-amber-500" />
                      1. Best Library User (Class Awards)
                    </span>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Award Title (English)</Label>
                        <Input
                          value={bulkCertConfig.bestUserTitle}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, bestUserTitle: e.target.value })}
                          placeholder="Best Library User"
                          className="h-8 text-xs mt-0.5 font-semibold"
                        />
                      </div>
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Award Title (Hindi / हिंदी)</Label>
                        <Input
                          value={bulkCertConfig.bestUserTitleHindi}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, bestUserTitleHindi: e.target.value })}
                          placeholder="सर्वश्रेष्ठ पुस्तकालय उपयोगकर्ता"
                          className="h-8 text-xs mt-0.5 font-semibold text-amber-950 dark:text-amber-200"
                        />
                      </div>
                    </div>
                  </div>

                  {/* Award 2: Reader of the Month */}
                  <div className="p-3 bg-indigo-50/50 dark:bg-indigo-950/20 rounded-xl border border-indigo-200 dark:border-indigo-900/40 space-y-2">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-indigo-700 dark:text-indigo-300 flex items-center gap-1">
                      <Medal className="h-3.5 w-3.5 text-indigo-500" />
                      2. Reader of the Month (Section Awards)
                    </span>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Award Title (English)</Label>
                        <Input
                          value={bulkCertConfig.readerMonthTitle}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, readerMonthTitle: e.target.value })}
                          placeholder="Reader of the Month"
                          className="h-8 text-xs mt-0.5 font-semibold"
                        />
                      </div>
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Award Title (Hindi / हिंदी)</Label>
                        <Input
                          value={bulkCertConfig.readerMonthTitleHindi}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, readerMonthTitleHindi: e.target.value })}
                          placeholder="महीने का पाठक"
                          className="h-8 text-xs mt-0.5 font-semibold text-indigo-950 dark:text-indigo-200"
                        />
                      </div>
                    </div>
                  </div>

                  {/* Event Subtitle & Period Details */}
                  <div className="p-3 bg-muted/30 rounded-xl border space-y-2">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1">
                      <Sparkles className="h-3 w-3 text-amber-500" />
                      Event Subtitle &amp; Period Details
                    </span>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Event / Subtitle (English)</Label>
                        <Input
                          value={bulkCertConfig.eventSubtitle}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, eventSubtitle: e.target.value })}
                          placeholder="Reading Promotion Events"
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Event / Subtitle (Hindi / प्रतियोगिता)</Label>
                        <Input
                          value={bulkCertConfig.eventSubtitleHindi}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, eventSubtitleHindi: e.target.value })}
                          placeholder="पढ़ने का प्रचार गतिविधियाँ"
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                    </div>

                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">During Text / Academic Year</Label>
                        <Input
                          value={bulkCertConfig.duringText}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, duringText: e.target.value })}
                          placeholder="e.g. वर्ष 2026-2027 / Year 2026-2027"
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Certificate Description</Label>
                        <Input
                          value={bulkCertConfig.description}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, description: e.target.value })}
                          placeholder="September-October Month"
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                    </div>

                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 pt-1">
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Issued Date</Label>
                        <Input
                          type="date"
                          value={bulkCertConfig.issuedAt}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, issuedAt: e.target.value })}
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                      <div>
                        <Label className="text-[10px] font-bold text-muted-foreground">Unlock Date (optional)</Label>
                        <Input
                          type="datetime-local"
                          value={bulkCertConfig.unlockAt}
                          onChange={(e) => setBulkCertConfig({ ...bulkCertConfig, unlockAt: e.target.value })}
                          className="h-8 text-xs mt-0.5"
                        />
                      </div>
                    </div>
                  </div>
                </div>

                {/* Right Live Canvas Preview */}
                <div className="lg:col-span-6 space-y-2 flex flex-col justify-between">
                  <div>
                    <div className="flex items-center justify-between mb-1.5">
                      <span className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground flex items-center gap-1.5">
                        <Eye className="h-3.5 w-3.5 text-indigo-500" />
                        Live Certificate Preview
                      </span>
                      <div className="flex gap-1">
                        <Button
                          size="sm"
                          variant={previewAwardType === "best_library_user" ? "default" : "outline"}
                          className="h-6 text-[10px] px-2 font-bold"
                          onClick={() => setPreviewAwardType("best_library_user")}
                        >
                          👑 Best User
                        </Button>
                        <Button
                          size="sm"
                          variant={previewAwardType === "reader_of_the_month" ? "default" : "outline"}
                          className="h-6 text-[10px] px-2 font-bold"
                          onClick={() => setPreviewAwardType("reader_of_the_month")}
                        >
                          📚 Reader of Month
                        </Button>
                      </div>
                    </div>

                    <div className="border-2 border-emerald-200 dark:border-emerald-900 rounded-xl overflow-hidden bg-slate-900 shadow-sm p-1.5 flex items-center justify-center min-h-[220px]">
                      <div className="w-full transform scale-90 origin-center">
                        <CertificateCanvas
                          data={previewRenderData}
                          layout={layout}
                        />
                      </div>
                    </div>
                  </div>

                  <div className="text-[11px] text-muted-foreground bg-muted/40 p-2.5 rounded-lg border">
                    <span className="font-semibold text-foreground">💡 Bulk Update:</span> Generating will update all {activeCycle?.winners.length || 0} winners' certificates with these parameters and send automated e-certificate email notifications.
                  </div>
                </div>
              </div>
            </div>

            <DialogFooter className="p-4 bg-muted/30 border-t flex items-center justify-between gap-2">
              <Button variant="outline" size="sm" onClick={() => setBulkCertModalOpen(false)}>
                Cancel
              </Button>
              <Button
                size="sm"
                onClick={handleBulkIssueActiveCycleCerts}
                disabled={bulkIssuingCerts || !activeCycle?.winners?.length}
                className="bg-emerald-600 hover:bg-emerald-700 text-white font-bold shadow-md"
              >
                {bulkIssuingCerts ? (
                  <RefreshCw className="h-4 w-4 mr-1.5 animate-spin" />
                ) : (
                  <FileText className="h-4 w-4 mr-1.5" />
                )}
                {bulkIssuingCerts ? "Generating Certificates..." : `Generate & Save ${activeCycle?.winners?.length || 0} E-Certificates`}
              </Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>

        {/* Individual Winner E-Certificate Generation & Preview Modal */}
        <WinnerCertificateModal
          open={certModalOpen}
          onOpenChange={setCertModalOpen}
          data={certModalData}
        />
      </DialogContent>
    </Dialog>
  );
};

export default RotationalBadgeManager;
