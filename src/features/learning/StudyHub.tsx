import { useEffect, useState } from "react";
import {
  Accessibility, BarChart3, BookOpen, Download, FileText, Layers, PenLine, Search, Target, X,
} from "lucide-react";
import { Input } from "@/components/ui/input";
import StudyResources from "@/components/student/StudyResources";
import type { StudyChapterTarget } from "@/components/student/StudyResumeCard";
import { Badge } from "@/components/ui/badge";
import AnswerCoach from "./AnswerCoach";
import FlashcardReview from "./FlashcardReview";
import LearningReport from "./LearningReport";
import MasteryPanel from "./MasteryPanel";
import MockTestRunner from "./MockTestRunner";
import OfflinePacks from "./OfflinePacks";
import ReadingSettings from "./ReadingSettings";
import { useReadingPrefs } from "./useReadingPrefs";
import type { LearningTool } from "./types";

type Tool = "study" | "flashcards" | "mocks" | "mastery" | "coach" | "report" | "offline" | "reading";

const TOOLS: Array<{ value: Tool; label: string; icon: typeof BookOpen }> = [
  { value: "study", label: "Study", icon: BookOpen },
  { value: "flashcards", label: "Flashcards", icon: Layers },
  { value: "mocks", label: "Mock tests", icon: FileText },
  { value: "mastery", label: "Mastery", icon: Target },
  { value: "coach", label: "Answer coach", icon: PenLine },
  { value: "report", label: "Report", icon: BarChart3 },
  { value: "offline", label: "Offline", icon: Download },
  { value: "reading", label: "Reading", icon: Accessibility },
];

const TOOL_VALUES = new Set<string>(TOOLS.map((item) => item.value));

function isTool(value: string | null | undefined): value is Tool {
  return Boolean(value && TOOL_VALUES.has(value));
}

function toolFromUrl() {
  if (typeof window === "undefined") return null;
  const value = new URLSearchParams(window.location.search).get("study");
  return isTool(value) ? value : null;
}

function syncUrl(tool: Tool) {
  if (typeof window === "undefined") return;
  const params = new URLSearchParams(window.location.search);
  params.set("tab", "study-resources");
  if (tool === "study") params.delete("study");
  else params.set("study", tool);
  const search = params.toString();
  window.history.replaceState(window.history.state, "", `${window.location.pathname}${search ? `?${search}` : ""}`);
}

export default function StudyHub({
  studentClass,
  subjectStream,
  userId,
  studentName,
  onOpenDoubt,
  initialChapter,
  onInitialChapterOpened,
  initialTool,
}: {
  studentClass?: string | number | null;
  subjectStream?: string | null;
  userId?: string;
  studentName?: string;
  onOpenDoubt?: () => void;
  initialChapter?: StudyChapterTarget | null;
  onInitialChapterOpened?: () => void;
  initialTool?: LearningTool | null;
}) {
  const parsedClass = Number(String(studentClass ?? "").match(/\d+/)?.[0] || 10);
  const ownClass = String(Math.min(12, Math.max(6, parsedClass)));
  const [tool, setTool] = useState<Tool>(() => {
    const fromUrl = toolFromUrl();
    if (fromUrl) return fromUrl;
    return isTool(initialTool) ? initialTool : "study";
  });
  const [chapterTarget, setChapterTarget] = useState<StudyChapterTarget | null>(initialChapter || null);
  const [chapterSearch, setChapterSearch] = useState("");
  const [chapterOpen, setChapterOpen] = useState(Boolean(initialChapter));
  const { dataSaver } = useReadingPrefs(userId);

  useEffect(() => {
    setChapterTarget(initialChapter || null);
  }, [initialChapter?.classNumber, initialChapter?.subject, initialChapter?.chapterTitle]);

  useEffect(() => {
    if (!isTool(initialTool)) return;
    setTool(initialTool);
  }, [initialTool]);

  const chooseTool = (next: Tool) => {
    setTool(next);
    if (next !== "study") setChapterOpen(false);
    syncUrl(next);
  };

  const openChapter = (target: StudyChapterTarget) => {
    setChapterTarget(target);
    setChapterOpen(true);
    chooseTool("study");
  };

  return (
    <div className="mx-auto w-full max-w-[1200px] space-y-3">
      <div className="rounded-3xl border border-indigo-200/60 bg-gradient-to-r from-indigo-600/10 via-fuchsia-500/10 to-cyan-500/10 p-3 shadow-sm backdrop-blur-md dark:border-indigo-400/20">
        <div className="flex min-w-0 flex-col gap-2.5 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex shrink-0 items-center gap-2 px-1.5">
          <span className="shrink-0 whitespace-nowrap text-sm font-extrabold tracking-tight">Study Hub</span>
          <Badge variant="secondary" className="shrink-0 rounded-full font-semibold">Class {ownClass}</Badge>
          {ownClass === "11" && subjectStream?.trim() && (
            <span
              className="inline-flex max-w-[105px] truncate rounded-full border border-indigo-200/70 bg-white/70 px-2.5 py-1 text-[11px] font-semibold text-indigo-700 dark:border-indigo-800 dark:bg-slate-900/50 dark:text-indigo-200 sm:max-w-[200px]"
              title={subjectStream.trim()}
              aria-label={`Selected Class 11 stream: ${subjectStream.trim()}`}
            >
              {subjectStream.trim()}
            </span>
          )}
        </div>
        <div className="flex min-w-0 flex-1 justify-start gap-1.5 overflow-x-auto pb-1 no-scrollbar sm:justify-end sm:pb-0" role="toolbar" aria-label="Study tools">
          {TOOLS.map((item) => {
            const Icon = item.icon;
            const active = tool === item.value;
            return (
              <button
                key={item.value}
                type="button"
                aria-pressed={active}
                onClick={() => chooseTool(item.value)}
                className={`inline-flex min-h-10 shrink-0 items-center gap-1.5 rounded-xl px-3 text-xs font-semibold transition-all duration-200 active:scale-[0.97] sm:text-sm ${
                  active
                    ? "bg-gradient-to-r from-violet-600 via-indigo-600 to-cyan-600 text-white shadow-md shadow-indigo-500/25"
                    : "text-muted-foreground hover:bg-white/70 hover:text-indigo-700 dark:hover:bg-white/10 dark:hover:text-indigo-200"
                }`}
              >
                <Icon className="h-4 w-4" /> {item.label}
              </button>
            );
          })}
        </div>
        </div>
        {tool === "study" && !chapterOpen && (
          <div className="relative mt-2 border-t border-indigo-200/50 pt-2 dark:border-indigo-900/50">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-indigo-500/80" />
            <Input
              value={chapterSearch}
              onChange={(event) => setChapterSearch(event.target.value)}
              placeholder="Search chapters and study resources"
              aria-label="Search chapters and study resources"
              className="h-10 rounded-xl border-indigo-200/60 bg-white/75 pl-10 pr-10 shadow-none placeholder:text-muted-foreground/80 focus-visible:ring-indigo-400/60 dark:border-indigo-800/60 dark:bg-slate-950/35"
            />
            {chapterSearch && (
              <button type="button" onClick={() => setChapterSearch("")} aria-label="Clear search" className="absolute right-2 top-1/2 grid h-8 w-8 -translate-y-1/2 place-items-center rounded-lg text-muted-foreground hover:bg-indigo-100 hover:text-indigo-700 dark:hover:bg-indigo-900/50">
                <X className="h-4 w-4" />
              </button>
            )}
          </div>
        )}
      </div>

      <div key={tool} className="animate-in fade-in slide-in-from-bottom-2 duration-200">
        {tool === "study" && (
          <StudyResources
            studentClass={studentClass}
            subjectStream={subjectStream}
            chapterSearch={chapterSearch}
            onChapterSelectionChange={setChapterOpen}
            userId={userId}
            initialChapter={chapterTarget}
            onInitialChapterOpened={() => {
              setChapterTarget(null);
              onInitialChapterOpened?.();
            }}
            onOpenDoubt={onOpenDoubt}
            dataSaver={dataSaver}
          />
        )}
        {tool === "flashcards" && <FlashcardReview studentClass={ownClass} subjectStream={subjectStream} />}
        {tool === "mocks" && <MockTestRunner studentClass={ownClass} subjectStream={subjectStream} />}
        {tool === "mastery" && (
          <MasteryPanel
            studentClass={ownClass}
            subjectStream={subjectStream}
            onOpenChapter={(target) => openChapter({ classNumber: ownClass, subject: target.subject, chapterTitle: target.chapterTitle })}
          />
        )}
        {tool === "coach" && <AnswerCoach studentClass={ownClass} userId={userId} />}
        {tool === "report" && <LearningReport studentName={studentName} studentClass={ownClass} />}
        {tool === "offline" && <OfflinePacks studentClass={ownClass} subjectStream={subjectStream} userId={userId} />}
        {tool === "reading" && <ReadingSettings userId={userId} />}
      </div>
    </div>
  );
}
