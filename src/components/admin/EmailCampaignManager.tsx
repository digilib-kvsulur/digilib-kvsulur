import { useEffect, useMemo, useState } from "react";
import {
  Mail, Send, CheckCircle2, Eye, History, Users, BookOpen,
  Bell, Award, BookMarked, AlertCircle, Newspaper, Coffee,
  Calendar, ChevronRight, X, Filter, Trophy, Crown, Zap, Sparkles,
} from "lucide-react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { Badge } from "@/components/ui/badge";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { fetchAllApprovedProfiles } from "@/lib/profileFetcher";
import Papa from "papaparse";

// ─── Types ────────────────────────────────────────────────────────────────────
type Profile = {
  id: string;
  first_name: string | null;
  last_name: string | null;
  student_class: string | null;
  admission_number: string | null;
  email: string | null;
  notification_email: string | null;
  notification_email_confirmed_at: string | null;
};

type Campaign = {
  id: string;
  preset: string;
  subject: string;
  recipient_count: number;
  created_at: string;
};

// ─── Dynamic Merge Tags ───────────────────────────────────────────────────────
export const DYNAMIC_TAGS = [
  { tag: "{{first_name}}", label: "First Name", example: "Arjun" },
  { tag: "{{last_name}}", label: "Last Name", example: "Kumar" },
  { tag: "{{name}}", label: "Full Name", example: "Arjun Kumar" },
  { tag: "{{admission_number}}", label: "Admission No.", example: "5421" },
  { tag: "{{class}}", label: "Class / Sec", example: "10 A" },
  { tag: "{{email}}", label: "Email", example: "student@kvsulur.in" },
];

// ─── Template Definitions ────────────────────────────────────────────────────
interface Template {
  id: string;
  label: string;
  description: string;
  subject: string;
  previewHtml: (name: string, note: string) => string;
  icon: React.ElementType;
  color: string;
  isAutomated?: boolean;
}

const TEMPLATES: Template[] = [
  {
    id: "custom",
    label: "Custom Direct Email",
    description: "Compose personalized custom messages using dynamic tags like {{first_name}}, {{admission_number}}, {{class}}",
    subject: "Important Notice from Library: {{name}}",
    icon: Mail,
    color: "text-indigo-600",
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <div style="font-size:14px;color:#1e293b;line-height:1.7;">
        ${(note || "This is a direct notification from the Digital Library & Learning Hub Digital Library.").replace(/\n/g, "<br/>")}
      </div>
      <p style="margin-top:24px;margin-bottom:0;color:#475569;font-size:13px;">
        Warm regards,<br/><strong>Digital Library & Learning Hub Library Team</strong>
      </p>`,
  },
  {
    id: "book_issued",
    label: "Book Issued Receipt",
    description: "Automatic confirmation email sent when a book is issued to a student",
    subject: "Book Issued — Digital Library & Learning Hub",
    icon: BookOpen,
    color: "text-blue-600",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>A book has been issued to your account at the <strong>Digital Library & Learning Hub Digital Library</strong>.</p>
      <div style="background:#f0f9ff;border-left:4px solid #0284c7;padding:16px 20px;border-radius:8px;margin:20px 0;">
        <p style="margin:0;font-size:15px;color:#0369a1;font-weight:700;">📖 Borrow Details</p>
        <p style="margin:8px 0 0 0;font-size:14px;color:#0f172a;">${note || "Book Title: 'Wings of Fire' · Due Date: 14 Days"}</p>
      </div>
      <p style="color:#475569;font-size:13px;">Please handle the book with care and return or renew on time.</p>
      <p style="margin-bottom:0;">Happy Reading!<br/><strong>— Digital Library & Learning Hub Library Team</strong></p>`,
  },
  {
    id: "book_returned",
    label: "Book Returned Receipt",
    description: "Automatic receipt sent when a student returns a borrowed book",
    subject: "Book Return Receipt — Digital Library Library",
    icon: CheckCircle2,
    color: "text-emerald-600",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>Thank you for returning your library book! We have updated your account status.</p>
      <div style="background:#f0fdf4;border-left:4px solid #16a34a;padding:16px 20px;border-radius:8px;margin:20px 0;">
        <p style="margin:0;font-size:15px;color:#15803d;font-weight:700;">✅ Return Summary</p>
        <p style="margin:8px 0 0 0;font-size:14px;color:#0f172a;">${note || "Book Title: 'Wings of Fire' · Returned into collection."}</p>
      </div>
      <p style="color:#475569;font-size:13px;">You are now eligible to borrow your next favorite book from the catalog!</p>
      <p style="margin-bottom:0;">— Digital Library & Learning Hub Library Team</p>`,
  },
  {
    id: "badge_awarded",
    label: "Badge Awarded",
    description: "Celebratory email when a student unlocks a new achievement badge",
    subject: "🏆 Congratulations! You Earned a New Badge — Digital Library Library",
    icon: Award,
    color: "text-amber-500",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>Congratulations! You have been awarded a new achievement badge in the <strong>Digital Library</strong> 🎉</p>
      <div style="background:#fffbeb;border:2px dashed #f59e0b;padding:20px;border-radius:12px;margin:20px 0;text-align:center;">
        <div style="font-size:48px;line-height:1;margin-bottom:10px;">🏆</div>
        <p style="margin:0;font-size:18px;color:#b45309;font-weight:700;">${note || "Master Reader Badge"}</p>
        <p style="margin:6px 0 0 0;font-size:12px;color:#78350f;">View your showcase on the Digital Library Student Dashboard.</p>
      </div>
      <p style="color:#475569;font-size:13px;">Keep participating in library activities, reading books, and taking quizzes to unlock more badges!</p>
      <p style="margin-bottom:0;">— Digital Library & Learning Hub Library Team</p>`,
  },
  {
    id: "level_up",
    label: "Level Up / Rank Earned",
    description: "Notification sent when a student reaches a new level or rank",
    subject: "🌟 Level Up! You Reached a New Rank — Digital Library Library",
    icon: Coffee,
    color: "text-purple-600",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>Awesome progress! Your reading activity and library points have leveled up your rank 🚀</p>
      <div style="background:#faf5ff;border-left:4px solid #9333ea;padding:18px 22px;border-radius:10px;margin:20px 0;">
        <p style="margin:0;font-size:16px;color:#7e22ce;font-weight:700;">🌟 New Rank Unlocked</p>
        <p style="margin:8px 0 0 0;font-size:15px;color:#1e1b4b;font-weight:600;">${note || "Level 5: Scholar Reader (150 Points)"}</p>
      </div>
      <p style="color:#475569;font-size:13px;">Check the Leaderboard on the Digital Library to see your standing among classmates!</p>
      <p style="margin-bottom:0;">— Digital Library & Learning Hub Library Team</p>`,
  },
  {
    id: "library_update",
    label: "Library Update",
    description: "General news or announcement from the library",
    subject: "Digital Library Library — Important Update",
    icon: Bell,
    color: "text-blue-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>There is a new update from the <strong>Digital Library & Learning Hub Digital Library</strong>.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "due_reminder",
    label: "Book Return Reminder",
    description: "Remind students to return or renew overdue books",
    subject: "Reminder: Library Book Return Due",
    icon: BookOpen,
    color: "text-amber-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>This is a friendly reminder that you have <strong>one or more library books due for return</strong>.</p>
      <p>Please return or renew them to avoid fines. You can renew online through the Digital Library.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "event_invite",
    label: "Event Invitation",
    description: "Invite students to an upcoming library event or activity",
    subject: "You're Invited: Digital Library Library Event",
    icon: Calendar,
    color: "text-purple-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>We are excited to invite you to an <strong>upcoming library event</strong>!</p>
      ${note ? `<p>${note}</p>` : "<p>Please check the Digital Library for full event details and timing.</p>"}
      <p>We look forward to seeing you there!</p>
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "certificate_notice",
    label: "Certificate Available",
    description: "Notify that a library certificate has been issued",
    subject: "Your Library Certificate is Ready",
    icon: Award,
    color: "text-yellow-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Great news! A <strong>library certificate</strong> has been issued for you.</p>
      <p>Sign in to the Digital Library to view and download your certificate.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "welcome",
    label: "Welcome",
    description: "Warmly welcome a newly approved student member",
    subject: "Welcome to Digital Library & Learning Hub!",
    icon: Coffee,
    color: "text-emerald-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Welcome to the <strong>Digital Library & Learning Hub Digital Library</strong>! 🎉</p>
      <p>Your account has been approved. You can now borrow books, join quizzes, earn badges, and much more.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>Happy reading!</p>
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "fine_notice",
    label: "Fine Notice",
    description: "Inform a student of an outstanding library fine",
    subject: "Outstanding Library Fine — Action Required",
    icon: AlertCircle,
    color: "text-red-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Our records show that you have an <strong>outstanding library fine</strong>.</p>
      <p>Please clear the fine at the library counter or online at the earliest to continue borrowing.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "book_available",
    label: "Book Now Available",
    description: "Tell a student their reserved/requested book is ready for pickup",
    subject: "Your Requested Book is Now Available",
    icon: BookMarked,
    color: "text-teal-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Good news! A book you requested is now <strong>available for pickup</strong> at the library.</p>
      <p>Please collect it within <strong>2 working days</strong> to avoid losing your reservation.</p>
      ${note ? `<p>${note}</p>` : ""}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "quiz_result",
    label: "Quiz Result / Achievement",
    description: "Share a quiz score, leaderboard position, or badge earned",
    subject: "Your Quiz Result — Digital Library Library",
    icon: CheckCircle2,
    color: "text-indigo-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Results are in for a recent <strong>Library Quiz</strong>!</p>
      ${note ? `<p>${note}</p>` : "<p>Log in to the Digital Library to see your score and leaderboard position.</p>"}
      <p>Keep reading and keep participating — every quiz earns you points!</p>
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "book_club",
    label: "Book Club Update",
    description: "Send a book club meeting notice or chapter discussion reminder",
    subject: "Book Club Update — Digital Library Library",
    icon: Users,
    color: "text-orange-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Your <strong>Library Book Club</strong> has a new update!</p>
      ${note ? `<p>${note}</p>` : "<p>Check the Digital Library for the latest discussion schedule and reading list.</p>"}
      <p>— Digital Library Library Team</p>`,
  },
  {
    id: "event_winner",
    label: "Event Winner Announcement",
    description: "Celebratory award notification sent to event winners with trophy/certificate collection details",
    subject: "🏆 Congratulations! You Won an Award in Library Event — Digital Library",
    icon: Trophy,
    color: "text-amber-500",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>Heartiest Congratulations! We are thrilled to celebrate your outstanding accomplishment in the <strong>Digital Library & Learning Hub Digital Library Event</strong>! 🎉</p>
      <div style="background:#fffbeb;border:2px solid #f59e0b;padding:20px;border-radius:12px;margin:20px 0;">
        <div style="font-size:44px;line-height:1;margin-bottom:10px;text-align:center;">🏆</div>
        <p style="margin:0;font-size:18px;color:#b45309;font-weight:800;text-align:center;">🥇 First Position</p>
        <p style="margin:4px 0 0 0;font-size:14px;color:#78350f;font-weight:600;text-align:center;">National Reading Month Competition 2026</p>
        <div style="margin-top:14px;padding-top:14px;border-top:1px dashed #fcd34d;font-size:13px;color:#451a03;line-height:1.6;">
          ${(note || "Physical Collection Date: Next Monday\nVenue: Central Library Counter\nBring your student ID.").replace(/\n/g, "<br/>")}
        </div>
      </div>
      <p style="color:#475569;font-size:13px;">Your official bilingual e-certificate is available under your <strong>Student Dashboard → Certificates</strong>.</p>
      <p style="margin-bottom:0;">— Digital Library & Learning Hub Library Team</p>`,
  },
  {
    id: "rotational_badge",
    label: "Rotational Badge Award",
    description: "Send congratulations to students winning Best Library User or Reader of the Month honours",
    subject: "👑 Congratulations! You Won the Rotational Badge — Digital Library Library",
    icon: Crown,
    color: "text-purple-600",
    isAutomated: true,
    previewHtml: (name, note) => `
      <p style="margin-top:0;">Dear <strong>${name}</strong>,</p>
      <p>Outstanding reading achievement! You have been awarded the prestigious <strong>Rotational Library Honour</strong>! 🌟</p>
      <div style="background:#fffbeb;border:2px solid #f59e0b;padding:22px;border-radius:12px;margin:20px 0;text-align:center;">
        <div style="font-size:48px;line-height:1;margin-bottom:10px;">👑</div>
        <p style="margin:0;font-size:20px;color:#b45309;font-weight:800;">Best Library User</p>
        <p style="margin:6px 0 0 0;font-size:14px;color:#92400e;font-weight:700;">Class 11 · September 2026 Cycle</p>
        <div style="margin-top:16px;padding-top:14px;border-top:1px dashed #fcd34d;font-size:13px;color:#451a03;text-align:left;line-height:1.6;">
          ${(note || "Physical Badge Handover: Monday Lunch Break\nVenue: Central Library Counter").replace(/\n/g, "<br/>")}
        </div>
      </div>
      <p style="color:#475569;font-size:13px;">Wear your honour proudly and continue inspiring your classmates!</p>
      <p style="margin-bottom:0;">— Digital Library & Learning Hub Library Team</p>`,
  },
  {
    id: "newsletter",
    label: "Monthly Newsletter",
    description: "Send the library's monthly digest / newsletter",
    subject: "Digital Library Library — Monthly Newsletter",
    icon: Newspaper,
    color: "text-pink-500",
    previewHtml: (name, note) => `
      <p>Dear <strong>${name}</strong>,</p>
      <p>Here is the latest edition of the <strong>Digital Library Library Newsletter</strong>!</p>
      ${note ? `<p>${note}</p>` : "<p>Discover new arrivals, upcoming events, quiz toppers, and more inside.</p>"}
      <p>Happy reading!</p>
      <p>— Digital Library Library Team</p>`,
  },
];

// ─── Helpers ──────────────────────────────────────────────────────────────────
function buildFullPreviewHtml(
  template: Template,
  note: string,
  sampleStudent?: Partial<Profile>
): string {
  const p = sampleStudent || {
    first_name: "Arjun",
    last_name: "Kumar",
    admission_number: "5421",
    student_class: "10 A",
    email: "arjun.kumar@kvsulur.in",
  };
  const firstName = p.first_name || "Arjun";
  const lastName = p.last_name || "Kumar";
  const fullName = `${firstName} ${lastName}`.trim() || firstName;
  const adm = p.admission_number || "5421";
  const cls = p.student_class || "10 A";
  const em = p.email || "arjun.kumar@kvsulur.in";

  const replaceTags = (text: string) =>
    (text || "")
      .replace(/{{first_name}}/gi, firstName)
      .replace(/{{last_name}}/gi, lastName)
      .replace(/{{full_name}}/gi, fullName)
      .replace(/{{name}}/gi, fullName)
      .replace(/{{student_name}}/gi, fullName)
      .replace(/{{admission_number}}/gi, adm)
      .replace(/{{admission_no}}/gi, adm)
      .replace(/{{adm_no}}/gi, adm)
      .replace(/{{class}}/gi, cls)
      .replace(/{{student_class}}/gi, cls)
      .replace(/{{email}}/gi, em);

  const resolvedNote = replaceTags(note);
  const body = template.previewHtml(fullName, resolvedNote);
  return `
    <div style="font-family:sans-serif;max-width:580px;margin:0 auto;border:1px solid #e2e8f0;border-radius:16px;overflow:hidden;box-shadow:0 10px 25px -5px rgba(15,23,42,0.08);">
      <div style="background:linear-gradient(135deg, #1e3a8a 0%, #2563eb 50%, #3b82f6 100%);padding:22px 28px;display:flex;align-items:center;gap:14px;">
        <img src="https://dlms.kvsulur.in/logos/dlms-mark.svg" alt="KV Logo" style="width:48px;height:48px;border-radius:50%;background:#fff;padding:2px;box-shadow:0 2px 8px rgba(0,0,0,0.2);object-fit:cover;display:block;" />
        <div>
          <p style="margin:0;color:#bfdbfe;font-size:10px;font-weight:800;letter-spacing:1px;text-transform:uppercase;">Digital Library & Learning Hub</p>
          <p style="color:#fff;margin:4px 0 0 0;font-weight:800;font-size:18px;">📚 Digital Library Management System</p>
        </div>
      </div>
      <div style="background:#f8fafc;padding:12px 28px;border-bottom:1px solid #f1f5f9;display:flex;align-items:center;justify-content:between;">
        <span style="background:#dbeafe;color:#1e40af;font-size:10px;font-weight:700;padding:3px 10px;border-radius:20px;text-transform:uppercase;">${template.label}</span>
      </div>
      <div style="padding:28px;background:#fff;color:#1e293b;font-size:14px;line-height:1.7;">
        ${body}
      </div>
      <div style="background:#f8fafc;padding:16px 28px;border-top:1px solid #e2e8f0;font-size:11px;color:#64748b;text-align:center;">
        Digital Library & Learning Hub · India's First Student Centric KVS DLMS<br/>
        <a href="https://dlms.kvsulur.in" style="color:#2563eb;text-decoration:none;font-weight:600;">dlms.kvsulur.in</a>
      </div>
    </div>`;
}

// ─── Component ────────────────────────────────────────────────────────────────
export default function EmailCampaignManager() {
  const { toast } = useToast();

  // Data
  const [profiles, setProfiles] = useState<Profile[]>([]);
  const [campaigns, setCampaigns] = useState<Campaign[]>([]);

  // Selection / filter
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [search, setSearch] = useState("");
  const [classFilter, setClassFilter] = useState("all");
  const [admissionNumbers, setAdmissionNumbers] = useState("");

  // Compose
  const [activeTemplate, setActiveTemplate] = useState<Template>(TEMPLATES[0]);
  const [customSubject, setCustomSubject] = useState<string>(TEMPLATES[0].subject);
  const [customNote, setCustomNote] = useState("");
  const [sending, setSending] = useState(false);

  // UI tab
  const [tab, setTab] = useState<"compose" | "history">("compose");

  // ── Load data ──────────────────────────────────────────────────────────────
  const loadProfiles = async () => {
    const data = await fetchAllApprovedProfiles(
      "id, first_name, last_name, student_class, admission_number, email, notification_email, notification_email_confirmed_at"
    );
    setProfiles((data as Profile[]) || []);
  };

  const loadCampaigns = async () => {
    const { data } = await supabase
      .from("email_campaigns")
      .select("id, preset, subject, recipient_count, created_at")
      .order("created_at", { ascending: false })
      .limit(20);
    if (data) setCampaigns(data as Campaign[]);
  };

  useEffect(() => {
    loadProfiles();
    loadCampaigns();
  }, []);

  // ── Derived ────────────────────────────────────────────────────────────────
  const verifiedProfiles = profiles.filter(
    (p) => Boolean(p.notification_email || p.email),
  );

  const classes = useMemo(
    () => Array.from(new Set(verifiedProfiles.map((p) => p.student_class).filter(Boolean))).sort() as string[],
    [verifiedProfiles],
  );

  const visible = useMemo(
    () =>
      verifiedProfiles.filter((p) => {
        const q = search.toLowerCase();
        const matchText = `${p.first_name} ${p.last_name} ${p.admission_number} ${p.student_class}`.toLowerCase().includes(q);
        const matchClass = classFilter === "all" || p.student_class === classFilter;
        return matchText && matchClass;
      }),
    [verifiedProfiles, search, classFilter],
  );

  const previewProfile = useMemo(() => {
    if (selected.size === 0) return undefined;
    const firstId = Array.from(selected)[0];
    return profiles.find((p) => p.id === firstId);
  }, [selected, profiles]);

  // ── Handlers ───────────────────────────────────────────────────────────────
  const handleSelectTemplate = (t: Template) => {
    setActiveTemplate(t);
    setCustomSubject(t.subject);
  };

  const insertTag = (tag: string) => {
    setCustomNote((prev) => {
      if (!prev) return tag + " ";
      return prev + (prev.endsWith(" ") ? "" : " ") + tag + " ";
    });
  };

  const toggle = (id: string) =>
    setSelected((old) => {
      const next = new Set(old);
      next.has(id) ? next.delete(id) : next.add(id);
      return next;
    });

  const selectAllVisible = () => setSelected(new Set(visible.map((p) => p.id)));
  const clearSelection = () => setSelected(new Set());

  const addByAdmissionNumbers = (values: string[]) => {
    const wanted = new Set(values.map((value) => value.trim().replace(/^['"]|['"]$/g, "").toLowerCase()).filter(Boolean));
    if (wanted.size === 0) {
      toast({ title: "No admission numbers found", description: "Enter or import one or more admission numbers.", variant: "destructive" });
      return;
    }

    const matches = verifiedProfiles.filter((profile) =>
      profile.admission_number && wanted.has(profile.admission_number.trim().toLowerCase()),
    );
    const matchedIds = new Set(matches.map((profile) => profile.id));
    const unmatchedCount = [...wanted].filter((value) =>
      !verifiedProfiles.some((profile) => profile.admission_number?.trim().toLowerCase() === value),
    ).length;

    setSelected((previous) => new Set([...previous, ...matchedIds]));
    toast({
      title: matchedIds.size ? "Recipients added" : "No eligible recipients found",
      description: `${matchedIds.size} verified recipient${matchedIds.size === 1 ? "" : "s"} added${unmatchedCount ? `; ${unmatchedCount} admission number${unmatchedCount === 1 ? "" : "s"} had no confirmed email match` : ""}.`,
      variant: matchedIds.size ? "default" : "destructive",
    });
  };

  const handleAdmissionImport = async (file: File) => {
    try {
      const text = await file.text();
      const rows = Papa.parse<string[]>(text, { skipEmptyLines: true }).data;
      const normalizeHeader = (value: string) => value.toLowerCase().replace(/[^a-z0-9]/g, "");
      const admissionHeaders = new Set(["admissionnumber", "admissionno", "admission", "admno", "admnumber"]);
      const headerRow = rows[0] || [];
      const admissionColumn = headerRow.findIndex((cell) => admissionHeaders.has(normalizeHeader(cell)));
      const values = admissionColumn >= 0
        ? rows.slice(1).map((row) => row[admissionColumn] || "")
        : rows.map((row) => row[0] || "");
      addByAdmissionNumbers(values);
    } catch {
      toast({ title: "Could not read import file", description: "Use a CSV or text file with admission numbers, one per row.", variant: "destructive" });
    }
  };

  const handleSend = async () => {
    if (!selected.size) {
      return toast({ title: "Select recipients", description: "Choose at least one verified email recipient.", variant: "destructive" });
    }
    setSending(true);

    try {
      const { data, error } = await supabase.functions.invoke("send-email-campaign", {
        body: {
          recipientIds: [...selected],
          preset: activeTemplate.id,
          customMessage: customNote,
          customSubject: customSubject.trim() || activeTemplate.subject,
        },
      });

      if (error) {
        let errorMsg = error.message;
        if ((error as any).context) {
          try {
            const ctx = (error as any).context;
            const text = await ctx.text();
            try {
              const json = JSON.parse(text);
              if (json?.error) errorMsg = json.error;
            } catch (_) {
              if (text && text.length < 300) errorMsg = text;
            }
          } catch (_) {}
        }
        if (errorMsg.includes("Failed to send a request") || errorMsg.includes("CORS") || errorMsg.includes("preflight")) {
          errorMsg = "The Edge Function 'send-email-campaign' is not deployed on your Supabase project (bgwvkpcqmroaokkmpwmb). Please deploy it using CLI: supabase functions deploy send-email-campaign";
        }
        throw new Error(errorMsg);
      }

      toast({
        title: "Email campaign sent ✉️",
        description: `${data?.sent ?? 0} email(s) sent successfully. ${data?.skipped ? `${data.skipped} skipped.` : ""}`,
      });

      clearSelection();
      setCustomNote("");
      loadCampaigns();
    } catch (e: any) {
      toast({
        title: "Email not sent",
        description: e.message || "Failed to send email campaign.",
        variant: "destructive",
      });
    } finally {
      setSending(false);
    }
  };

  // ── Render ─────────────────────────────────────────────────────────────────
  return (
    <div className="space-y-6">
      {/* Header */}
      <div>
        <h2 className="text-2xl font-bold text-foreground flex items-center gap-2">
          <Mail className="h-6 w-6 text-primary" /> Email Centre
        </h2>
        <p className="text-sm text-muted-foreground mt-1">
          Send branded email campaigns to verified library members using ready-made templates.
          &nbsp;<span className="font-medium text-foreground">{verifiedProfiles.length}</span> of{" "}
          {profiles.length} approved users have a confirmed update email.
        </p>
      </div>

      <Tabs value={tab} onValueChange={(v) => setTab(v as any)}>
        <TabsList className="mb-4">
          <TabsTrigger value="compose" className="gap-1.5">
            <Send className="h-4 w-4" /> Compose
          </TabsTrigger>
          <TabsTrigger value="history" className="gap-1.5">
            <History className="h-4 w-4" /> Campaign History
          </TabsTrigger>
        </TabsList>

        {/* ── Compose Tab ─────────────────────────────────────────────────── */}
        <TabsContent value="compose" className="space-y-6 mt-0">
          {/* Active Automations Notice */}
          <div className="flex items-start sm:items-center gap-3 p-3.5 rounded-xl bg-emerald-500/10 border border-emerald-500/25 text-emerald-900 dark:text-emerald-200 text-xs">
            <Zap className="h-4 w-4 shrink-0 text-emerald-600 dark:text-emerald-400 mt-0.5 sm:mt-0" />
            <div>
              <span className="font-bold">⚡ Real-Time Auto Emails Active: </span>
              Book Issued Receipts, Book Returned Receipts, Badge Awards, Level Ups, Event Winners, and Rotational Awards are sent automatically by the system when those events take place. You can also use this screen to send bulk announcements or manual receipts as needed.
            </div>
          </div>

          {/* Template Gallery */}
          <div>
            <Label className="text-base font-semibold mb-3 block">1. Choose a Template</Label>
            <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3">
              {TEMPLATES.map((t) => {
                const Icon = t.icon;
                const active = activeTemplate.id === t.id;
                return (
                  <button
                    key={t.id}
                    onClick={() => handleSelectTemplate(t)}
                    className={`flex flex-col items-center gap-2 p-3 rounded-xl border text-center transition-all text-xs font-medium cursor-pointer relative ${
                      active
                        ? "border-primary bg-primary/5 shadow-sm ring-1 ring-primary"
                        : "border-border/60 hover:border-primary/40 hover:bg-muted/40"
                    }`}
                  >
                    {t.isAutomated && (
                      <span className="absolute top-1.5 right-1.5 text-[8px] font-bold text-emerald-700 dark:text-emerald-300 bg-emerald-100 dark:bg-emerald-950/80 px-1 py-0.2 rounded-full border border-emerald-300/50 dark:border-emerald-700/50 flex items-center gap-0.5">
                        <Zap className="w-2.5 h-2.5 text-emerald-600 dark:text-emerald-400" />
                        Auto
                      </span>
                    )}
                    <div className={`p-2 rounded-full ${active ? "bg-primary/10" : "bg-muted"}`}>
                      <Icon className={`h-5 w-5 ${active ? "text-primary" : t.color}`} />
                    </div>
                    <span className="leading-tight text-foreground">{t.label}</span>
                    {active && <Badge variant="default" className="text-[9px] px-1.5 py-0 h-4">Selected</Badge>}
                  </button>
                );
              })}
            </div>
            <p className="text-xs text-muted-foreground mt-2">
              <span className="font-medium">{activeTemplate.label}:</span> {activeTemplate.description}
              {activeTemplate.isAutomated && (
                <span className="ml-2 font-semibold text-emerald-600 dark:text-emerald-400">
                  (⚡ Dispatched automatically during library operations)
                </span>
              )}
            </p>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Recipients */}
            <div className="lg:col-span-1 space-y-3">
              <Label className="text-base font-semibold block">2. Select Recipients</Label>

              <div className="flex gap-2">
                <div className="relative flex-1">
                  <Input
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    placeholder="Search name / admission / class…"
                    className="pr-8 h-9"
                  />
                  {search && (
                    <button className="absolute right-2 top-2 text-muted-foreground hover:text-foreground" onClick={() => setSearch("")}>
                      <X className="h-4 w-4" />
                    </button>
                  )}
                </div>
                <Select value={classFilter} onValueChange={setClassFilter}>
                  <SelectTrigger className="w-28 h-9">
                    <Filter className="h-3.5 w-3.5 mr-1 shrink-0" />
                    <SelectValue placeholder="Class" />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">All classes</SelectItem>
                    {classes.map((c) => (
                      <SelectItem key={c} value={c}>Class {c}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>

              <div className="flex items-center justify-between text-xs text-muted-foreground px-0.5">
                <span>Showing {visible.length} verified · {selected.size} selected</span>
                <div className="flex gap-2">
                  <button className="text-primary hover:underline" onClick={selectAllVisible}>Select shown</button>
                  {selected.size > 0 && (
                    <button className="text-destructive hover:underline" onClick={clearSelection}>Clear</button>
                  )}
                </div>
              </div>

              <div className="space-y-2 rounded-lg border border-border/70 bg-muted/20 p-3">
                <div>
                  <p className="text-xs font-semibold text-foreground">Add by admission number</p>
                  <p className="text-[11px] text-muted-foreground">Paste one or more numbers separated by commas or new lines, or import a CSV/TXT file.</p>
                </div>
                <Textarea
                  value={admissionNumbers}
                  onChange={(event) => setAdmissionNumbers(event.target.value)}
                  placeholder="Admission numbers (one per line)"
                  rows={3}
                  className="resize-y bg-background text-xs"
                  aria-label="Admission numbers to add as email recipients"
                />
                <div className="flex flex-wrap items-center gap-2">
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    disabled={!admissionNumbers.trim()}
                    onClick={() => {
                      addByAdmissionNumbers(admissionNumbers.split(/[\n,;\t]+/));
                      setAdmissionNumbers("");
                    }}
                  >
                    Add numbers
                  </Button>
                  <label className="inline-flex h-9 cursor-pointer items-center rounded-md border border-input bg-background px-3 text-xs font-medium hover:bg-accent hover:text-accent-foreground">
                    Import CSV/TXT
                    <input
                      type="file"
                      accept=".csv,.txt,text/csv,text/plain"
                      className="sr-only"
                      onChange={(event) => {
                        const file = event.target.files?.[0];
                        if (file) void handleAdmissionImport(file);
                        event.currentTarget.value = "";
                      }}
                    />
                  </label>
                </div>
              </div>

              <div className="max-h-72 overflow-y-auto rounded-lg border divide-y divide-border/50 bg-background">
                {visible.length === 0 && (
                  <p className="p-6 text-center text-sm text-muted-foreground">No verified email users found.</p>
                )}
                {visible.map((p) => (
                  <label
                    key={p.id}
                    className="flex cursor-pointer items-center gap-3 px-3 py-2.5 text-sm hover:bg-muted/50 transition-colors"
                  >
                    <input
                      type="checkbox"
                      checked={selected.has(p.id)}
                      onChange={() => toggle(p.id)}
                      className="rounded text-primary accent-primary"
                    />
                    <span className="flex-1 min-w-0">
                      <span className="font-medium text-foreground">
                        {p.first_name} {p.last_name}
                      </span>
                      <span className="text-muted-foreground text-xs ml-1">
                        {p.admission_number ? `· ${p.admission_number}` : ""}{" "}
                        {p.student_class ? `· Class ${p.student_class}` : ""}
                      </span>
                    </span>
                    <Badge variant="outline" className="text-[9px] px-1.5 shrink-0">
                      <CheckCircle2 className="mr-0.5 h-2.5 w-2.5 text-emerald-600" />
                      Verified
                    </Badge>
                  </label>
                ))}
              </div>
            </div>

            {/* Compose + Preview */}
            <div className="lg:col-span-2 space-y-4">
              <Label className="text-base font-semibold block">3. Compose &amp; Preview</Label>

              {/* Subject Line */}
              <div>
                <div className="flex items-center justify-between mb-1">
                  <Label className="text-xs font-semibold text-foreground">
                    Subject Line {activeTemplate.id === "custom" && <span className="text-primary font-bold">(Customizable)</span>}
                  </Label>
                  {customSubject !== activeTemplate.subject && (
                    <button
                      type="button"
                      onClick={() => setCustomSubject(activeTemplate.subject)}
                      className="text-[11px] text-muted-foreground hover:text-primary transition-colors cursor-pointer"
                    >
                      Reset default
                    </button>
                  )}
                </div>
                <Input
                  value={customSubject}
                  onChange={(e) => setCustomSubject(e.target.value)}
                  placeholder="Email subject line..."
                  className="bg-background text-sm font-medium"
                />
                <p className="text-[11px] text-muted-foreground mt-1">
                  Supports dynamic tags: <code className="bg-muted px-1 py-0.5 rounded text-[10px]">{"{{name}}"}</code>, <code className="bg-muted px-1 py-0.5 rounded text-[10px]">{"{{first_name}}"}</code>, <code className="bg-muted px-1 py-0.5 rounded text-[10px]">{"{{admission_number}}"}</code>
                </p>
              </div>

              {/* Merge Tags Assistant */}
              <div className="p-3 rounded-xl bg-muted/40 border border-border/70 space-y-2">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                    <Sparkles className="w-3.5 h-3.5 text-primary" /> Personalization Merge Tags
                  </span>
                  <span className="text-[11px] text-muted-foreground">Click any tag to insert into message</span>
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {DYNAMIC_TAGS.map((t) => (
                    <button
                      key={t.tag}
                      type="button"
                      onClick={() => insertTag(t.tag)}
                      title={`Click to insert ${t.tag} (Sample: ${t.example})`}
                      className="inline-flex items-center gap-1 text-[11px] font-mono px-2.5 py-1 rounded-md bg-background border border-border/80 hover:bg-primary/10 hover:border-primary/50 text-foreground transition-all cursor-pointer shadow-2xs hover:scale-102 active:scale-98"
                    >
                      <span className="font-semibold text-primary">{t.tag}</span>
                      <span className="text-muted-foreground text-[10px]">({t.label})</span>
                    </button>
                  ))}
                </div>
              </div>

              {/* Message Note / Custom Body */}
              <div>
                <Label className="text-xs font-semibold text-foreground mb-1 block">
                  {activeTemplate.id === "custom" ? (
                    <span>Custom Message Body <span className="text-muted-foreground font-normal">(supports multiline &amp; merge tags)</span></span>
                  ) : (
                    <span>Optional personal note <span className="text-muted-foreground font-normal">(appended to template · max 2 000 chars)</span></span>
                  )}
                </Label>
                <Textarea
                  value={customNote}
                  onChange={(e) => setCustomNote(e.target.value)}
                  maxLength={activeTemplate.id === "custom" ? 4000 : 2000}
                  rows={activeTemplate.id === "custom" ? 6 : 3}
                  placeholder={
                    activeTemplate.id === "custom"
                      ? "Dear {{first_name}},\n\nWe would like to notify you that your account (Adm No: {{admission_number}}, Class: {{class}}) has an announcement...\n\nWarm regards,\nDigital Library & Learning Hub Library"
                      : "Add a date, specific instructions, or a personal message with tags like {{admission_number}}…"
                  }
                />
              </div>

              {/* Live HTML Preview */}
              <div>
                <div className="flex items-center justify-between mb-2">
                  <div className="flex items-center gap-1.5">
                    <Eye className="h-4 w-4 text-muted-foreground" />
                    <Label className="text-xs text-muted-foreground">Live email preview</Label>
                  </div>
                  <span className="text-[11px] text-muted-foreground">
                    Previewing as:{" "}
                    <span className="font-semibold text-foreground">
                      {previewProfile
                        ? `${previewProfile.first_name || ""} ${previewProfile.last_name || ""} (Adm: ${previewProfile.admission_number || "—"}, Class: ${previewProfile.student_class || "—"})`
                        : "Sample Student (Arjun Kumar · Adm: 5421 · Class 10 A)"}
                    </span>
                  </span>
                </div>
                <div className="rounded-xl border border-border/60 overflow-hidden shadow-sm">
                  <iframe
                    title="Email preview"
                    className="w-full"
                    style={{ minHeight: 320, border: "none" }}
                    srcDoc={`<!doctype html><html><head><meta charset="utf-8"/></head><body style="margin:0;padding:16px;background:#f3f4f6;">${buildFullPreviewHtml(activeTemplate, customNote, previewProfile)}</body></html>`}
                  />
                </div>
              </div>

              <Button
                className="w-full gradient-primary border-0 gap-2"
                onClick={handleSend}
                disabled={sending || selected.size === 0}
              >
                <Send className="h-4 w-4" />
                {sending ? "Sending…" : `Send "${activeTemplate.label}" to ${selected.size} recipient${selected.size !== 1 ? "s" : ""}`}
              </Button>
            </div>
          </div>
        </TabsContent>

        {/* ── History Tab ──────────────────────────────────────────────────── */}
        <TabsContent value="history" className="mt-0">
          <Card className="border-border/50">
            <CardHeader>
              <CardTitle className="text-base flex items-center gap-2">
                <History className="h-4 w-4 text-primary" /> Sent Campaigns
              </CardTitle>
              <CardDescription>Last 20 email campaigns dispatched from this library</CardDescription>
            </CardHeader>
            <CardContent>
              {campaigns.length === 0 ? (
                <p className="text-sm text-muted-foreground text-center py-10">No campaigns sent yet.</p>
              ) : (
                <div className="space-y-2">
                  {campaigns.map((c) => {
                    const tpl = TEMPLATES.find((t) => t.id === c.preset);
                    const Icon = tpl?.icon ?? Mail;
                    return (
                      <div
                        key={c.id}
                        className="flex items-center gap-3 p-3 rounded-lg bg-muted/40 border border-transparent hover:border-border/40 transition-all"
                      >
                        <div className={`p-1.5 rounded-full bg-white border border-border/50 shrink-0`}>
                          <Icon className={`h-4 w-4 ${tpl?.color ?? "text-muted-foreground"}`} />
                        </div>
                        <div className="flex-1 min-w-0">
                          <p className="text-sm font-semibold text-foreground truncate">{c.subject}</p>
                          <p className="text-xs text-muted-foreground">
                            {tpl?.label ?? c.preset} · {c.recipient_count} recipient{c.recipient_count !== 1 ? "s" : ""}
                          </p>
                        </div>
                        <span className="text-xs font-mono text-muted-foreground shrink-0">
                          {new Date(c.created_at).toLocaleDateString("en-IN", { day: "2-digit", month: "short", year: "numeric" })}
                        </span>
                        <ChevronRight className="h-4 w-4 text-muted-foreground shrink-0" />
                      </div>
                    );
                  })}
                </div>
              )}
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>
    </div>
  );
}
