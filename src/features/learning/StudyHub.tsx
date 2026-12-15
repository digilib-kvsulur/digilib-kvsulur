import { useEffect, useRef, useState } from "react";
import {
  Accessibility, ArrowRight, BarChart3, BookOpen, Download, FileText, GraduationCap, Layers, PenLine, Search, Sparkles, Target, X,
} from "lucide-react";
import { Input } from "@/components/ui/input";
import StudyResources from "@/components/student/StudyResources";
import type { StudyChapterTarget } from "@/components/student/StudyResumeCard";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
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

const TOOLS: Array<{ value: Tool; label: string; shortLabel: string; icon: typeof BookOpen }> = [
  { value: "study", label: "Study", shortLabel: "Study", icon: BookOpen },
  { value: "flashcards", label: "Flashcards", shortLabel: "Cards", icon: Layers },
  { value: "mocks", label: "Mock tests", shortLabel: "Mocks", icon: FileText },
  { value: "mastery", label: "Mastery", shortLabel: "Mastery", icon: Target },
  { value: "coach", label: "Answer coach", shortLabel: "Coach", icon: PenLine },
  { value: "report", label: "Report", shortLabel: "Report", icon: BarChart3 },
  { value: "offline", label: "Offline", shortLabel: "Offline", icon: Download },
  { value: "reading", label: "Reading", shortLabel: "Reading", icon: Accessibility },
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

function scrollDashboardTop() {
  const scroller = document.querySelector<HTMLElement>("[data-dashboard-scroll]");
  scroller?.scrollTo({ top: 0, behavior: "smooth" });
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
  const toolRailRef = useRef<HTMLDivElement>(null);
  const activeToolRef = useRef<HTMLButtonElement>(null);
  const { dataSaver } = useReadingPrefs(userId);

  useEffect(() => {
    setChapterTarget(initialChapter || null);
  }, [initialChapter?.classNumber, initialChapter?.subject, initialChapter?.chapterTitle]);

  useEffect(() => {
    if (!isTool(initialTool)) return;
    setTool(initialTool);
  }, [initialTool]);

  useEffect(() => {
    activeToolRef.current?.scrollIntoView({ inline: "center", block: "nearest", behavior: "smooth" });
  }, [tool]);

  const chooseTool = (next: Tool) => {
    setTool(next);
    if (next !== "study") setChapterOpen(false);
    syncUrl(next);
    scrollDashboardTop();
  };

  const openChapter = (target: StudyChapterTarget) => {
    setChapterTarget(target);
    setChapterOpen(true);
    chooseTool("study");
  };

  return (
    <div className="study-hub mx-auto w-full min-w-0 max-w-[1200px] space-y-3">
      {!(chapterOpen && tool === "study") && (
        <div className="study-hub-bar rounded-2xl border border-indigo-200/70 bg-gradient-to-r from-indigo-600/10 via-fuchsia-500/10 to-cyan-500/10 p-3.5 shadow-xs dark:border-indigo-400/20">
          <div className="flex min-w-0 items-center justify-between gap-2.5">
            <div className="flex min-w-0 items-center gap-2.5">
              <span className="grid h-9 w-9 shrink-0 place-items-center rounded-xl bg-gradient-to-br from-indigo-600 via-violet-600 to-cyan-500 text-white shadow-sm">
                <GraduationCap className="h-5 w-5" />
              </span>
              <div className="min-w-0">
                <div className="flex min-w-0 flex-wrap items-center gap-1.5">
                  <h1 className="shrink-0 text-sm sm:text-base font-extrabold tracking-tight text-foreground">Study Hub</h1>
                  <Badge variant="secondary" className="shrink-0 rounded-full px-2 py-0 text-[11px] font-bold">
                    Class {ownClass}
                  </Badge>
                  {ownClass === "11" && subjectStream?.trim() && (
                    <span
                      className="hidden max-w-[220px] truncate rounded-full border border-indigo-200/70 bg-white/70 px-2.5 py-0.5 text-[11px] font-semibold text-indigo-700 dark:border-indigo-800 dark:bg-slate-900/50 dark:text-indigo-200 sm:inline-flex"
                      title={subjectStream.trim()}
                      aria-label={`Selected Class 11 stream: ${subjectStream.trim()}`}
                    >
                      {subjectStream.trim()}
                    </span>
                  )}
                </div>
                <p className="mt-0.5 text-xs leading-4 text-muted-foreground">
                  Chapters, notes, formulas &amp; PYQs
                </p>
              </div>
            </div>
            {onOpenDoubt && (
              <Button
                type="button"
                size="sm"
                onClick={onOpenDoubt}
                className="min-h-10 shrink-0 rounded-xl gradient-primary px-3 text-xs font-bold text-white shadow-sm transition-transform hover:opacity-95 active:scale-95"
              >
                <Sparkles className="mr-1.5 h-3.5 w-3.5" />
                Ask AI
              </Button>
            )}
          </div>

          <div
            ref={toolRailRef}
            className="study-tool-rail no-scrollbar mt-3 grid min-w-0 grid-cols-4 gap-1.5 pb-0.5 sm:flex sm:gap-2 sm:overflow-x-auto"
            role="toolbar"
            aria-label="Study tools"
          >
            {TOOLS.map((item) => {
              const Icon = item.icon;
              const active = tool === item.value;
              return (
                <button
                  key={item.value}
                  ref={active ? activeToolRef : undefined}
                  type="button"
                  aria-label={item.label}
                  aria-pressed={active}
                  onClick={() => chooseTool(item.value)}
                  className={`study-tool-btn group inline-flex min-h-[48px] shrink-0 snap-start flex-col items-center justify-center gap-1 rounded-xl px-1 text-[11px] font-semibold leading-tight transition-all duration-200 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-indigo-400 focus-visible:ring-offset-2 focus-visible:ring-offset-background active:scale-[0.97] sm:min-h-10 sm:flex-row sm:gap-1.5 sm:px-3 sm:text-sm ${
                    active
                      ? "bg-gradient-to-r from-violet-600 via-indigo-600 to-cyan-600 text-white shadow-md shadow-indigo-500/25"
                      : "text-muted-foreground hover:bg-white/75 hover:text-indigo-700 dark:hover:bg-white/10 dark:hover:text-indigo-200"
                  }`}
                >
                  <Icon className={`h-4 w-4 shrink-0 transition-transform duration-200 ${active ? "scale-110" : "group-hover:scale-110"}`} />
                  <span className="truncate max-w-full sm:hidden">{item.shortLabel}</span>
                  <span className="hidden sm:inline whitespace-nowrap">{item.label}</span>
                  {active && <span className="ml-0.5 hidden h-1.5 w-1.5 rounded-full bg-white/80 sm:inline-block" aria-hidden="true" />}
                </button>
              );
            })}
          </div>

          {tool === "study" && (
            <div className="relative mt-2.5 border-t border-indigo-200/50 pt-2.5 dark:border-indigo-900/50">
              <Search className="pointer-events-none absolute left-3.5 top-[calc(50%+5px)] h-4 w-4 -translate-y-1/2 text-indigo-500/80" />
              <Input
                value={chapterSearch}
                onChange={(event) => setChapterSearch(event.target.value)}
                placeholder="Search chapters"
                aria-label="Search chapters"
                className="h-11 rounded-xl border-indigo-200/60 bg-white/80 pl-10 pr-10 text-sm shadow-none placeholder:text-muted-foreground/80 focus-visible:ring-indigo-400/60 dark:border-indigo-800/60 dark:bg-slate-950/35"
              />
              {chapterSearch && (
                <button
                  type="button"
                  onClick={() => setChapterSearch("")}
                  aria-label="Clear search"
                  className="absolute right-1.5 top-[calc(50%+5px)] grid h-9 w-9 -translate-y-1/2 place-items-center rounded-lg text-muted-foreground transition-colors hover:bg-indigo-100 hover:text-indigo-700 dark:hover:bg-indigo-900/50"
                >
                  <X className="h-4 w-4" />
                </button>
              )}
            </div>
          )}
        </div>
      )}

      <div key={tool} className="min-w-0 animate-in fade-in slide-in-from-bottom-2 duration-200">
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

      <div className="flex items-center justify-center gap-1.5 pb-1 text-[10px] font-medium text-muted-foreground/80">
        <ArrowRight className="h-3 w-3" />
        Progress saves automatically as you study
      </div>
    </div>
  );
}
