import { useEffect, useState } from "react";
import { BookOpenCheck, Lightbulb, Loader2, Sparkles } from "lucide-react";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { supabase } from "@/integrations/supabase/client";
import MathText from "@/components/student/MathText";
import { StudyAnswerMarkdown, StudyAnswerSources } from "@/components/student/StudyAnswerMarkdown";

const SUBJECTS = ["Mathematics", "Science", "Physics", "Chemistry", "Biology", "Social Science", "English", "Hindi"];

type DoubtAnswer = {
  extracted_question?: string;
  answer?: string;
  final_answer?: string;
  formulas?: string[];
  confidence_note?: string;
  sources?: { id: string; title: string; source_label?: string }[];
};

export interface QuickAskAiDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  selectedText?: string;
  studentClass?: string | number | null;
  subject?: string;
  chapterTitle?: string;
}

export default function QuickAskAiDialog({
  open,
  onOpenChange,
  selectedText = "",
  studentClass,
  subject: initialSubject = "",
  chapterTitle = "",
}: QuickAskAiDialogProps) {
  const parsedClass = Number(String(studentClass || "10").match(/\d+/)?.[0] || 10);
  const defaultClass = String(Math.min(12, Math.max(6, parsedClass)));

  const [classValue, setClassValue] = useState(defaultClass);
  const [subject, setSubject] = useState(initialSubject || "Science");
  const [question, setQuestion] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [answer, setAnswer] = useState<DoubtAnswer | null>(null);

  useEffect(() => {
    if (!open) return;
    setClassValue(defaultClass);
    if (initialSubject && SUBJECTS.includes(initialSubject)) {
      setSubject(initialSubject);
    } else if (initialSubject) {
      setSubject(initialSubject);
    }
    const clean = selectedText.trim();
    const prefix = chapterTitle ? `Chapter: ${chapterTitle}\n\n` : "";
    setQuestion(clean ? `${prefix}Explain this clearly, step by step:\n\n${clean}` : prefix);
    setAnswer(null);
    setError("");
  }, [open, selectedText, defaultClass, initialSubject, chapterTitle]);

  const ask = async (action: "solve" | "simpler" | "formula" = "solve") => {
    if (!subject.trim()) {
      setError("Choose a subject first.");
      return;
    }
    if (!question.trim()) {
      setError("Enter or select some text to ask about.");
      return;
    }
    setLoading(true);
    setError("");
    try {
      const { data, error: invokeError } = await supabase.functions.invoke("solve-study-doubt", {
        body: {
          studentClass: classValue,
          subject,
          question: action === "solve" ? question : answer?.extracted_question || question,
          previousAnswer: action === "solve" ? undefined : answer?.answer,
          action,
        },
      });
      if (invokeError) {
        const response = (invokeError as { context?: Response })?.context;
        let message = invokeError.message || "Could not answer this doubt.";
        if (response && typeof response.clone === "function") {
          try {
            const body = await response.clone().json();
            if (body?.error) message = String(body.error);
          } catch {
            // keep default message
          }
        }
        throw new Error(message);
      }
      if (data?.error) throw new Error(String(data.error));
      setAnswer(data);
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "Could not process your doubt.");
    } finally {
      setLoading(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="flex max-h-[92vh] max-w-3xl flex-col gap-3 overflow-hidden rounded-3xl border-indigo-200/70 bg-gradient-to-br from-white via-indigo-50/40 to-cyan-50/50 p-4 shadow-2xl dark:border-indigo-900/60 dark:from-background dark:via-indigo-950/20 dark:to-cyan-950/20 sm:p-6">
        <DialogHeader className="shrink-0 border-b border-indigo-200/60 pb-3 dark:border-indigo-900/50">
          <DialogTitle className="flex items-center gap-2 text-base sm:text-lg">
            <span className="grid h-10 w-10 place-items-center rounded-2xl bg-gradient-to-br from-violet-600 via-indigo-600 to-cyan-500 text-white shadow-md shadow-indigo-500/25">
              <Sparkles className="h-5 w-5" />
            </span>
            ASK DLMS AI
          </DialogTitle>
          <DialogDescription className="pl-12 text-xs text-muted-foreground sm:text-sm">
            Turn a tricky line into a clear, step-by-step explanation.
          </DialogDescription>
        </DialogHeader>

        <div className="flex-1 overflow-y-auto space-y-3 pr-1">
          {chapterTitle && (
            <div className="rounded-2xl border border-indigo-200/70 bg-gradient-to-r from-indigo-50 via-white to-cyan-50 px-3.5 py-3 dark:border-indigo-900/60 dark:from-indigo-950/40 dark:via-card dark:to-cyan-950/30">
              <p className="text-[10px] font-extrabold uppercase tracking-[0.14em] text-indigo-600 dark:text-indigo-300">Study context</p>
              <p className="mt-1 truncate text-sm font-semibold text-foreground">Class {classValue} <span className="mx-1 text-indigo-400">·</span> {subject} <span className="mx-1 text-indigo-400">·</span> {chapterTitle}</p>
            </div>
          )}
          <div className="grid grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <Label className="text-xs">Class</Label>
              <Select value={classValue} onValueChange={setClassValue}>
                <SelectTrigger className="h-10 rounded-xl border-indigo-200/70 bg-white/80 dark:border-indigo-900/60 dark:bg-background/80">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {Array.from({ length: 7 }, (_, i) => String(i + 6)).map((c) => (
                    <SelectItem key={c} value={c}>Class {c}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1">
              <Label className="text-xs">Subject</Label>
              <Select value={subject} onValueChange={setSubject}>
                <SelectTrigger className="h-10 rounded-xl border-indigo-200/70 bg-white/80 dark:border-indigo-900/60 dark:bg-background/80">
                  <SelectValue placeholder="Choose subject" />
                </SelectTrigger>
                <SelectContent>
                  {SUBJECTS.map((s) => (
                    <SelectItem key={s} value={s}>{s}</SelectItem>
                  ))}
                  {initialSubject && !SUBJECTS.includes(initialSubject) && (
                    <SelectItem value={initialSubject}>{initialSubject}</SelectItem>
                  )}
                </SelectContent>
              </Select>
            </div>
          </div>

          <div className="space-y-1">
            <div className="flex items-center justify-between gap-2">
              <Label htmlFor="quick-ask-question" className="text-xs font-semibold">Your question</Label>
              <span className="text-[11px] text-muted-foreground">You can edit it before sending</span>
            </div>
            <textarea
              id="quick-ask-question"
              value={question}
              onChange={(e) => setQuestion(e.target.value)}
              rows={5}
              maxLength={8000}
              placeholder="Paste or type the line you want explained…"
              className="flex min-h-[136px] w-full resize-y rounded-2xl border border-indigo-200/70 bg-white/90 px-4 py-3 text-sm leading-6 shadow-sm placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-indigo-500/70 dark:border-indigo-900/60 dark:bg-background"
            />
          </div>

          <div className="flex items-center justify-end gap-2">
            <Button type="button" onClick={() => ask("solve")} disabled={loading || !question.trim()} className="min-h-11 gap-2 rounded-xl bg-gradient-to-r from-violet-600 via-indigo-600 to-cyan-600 px-5 font-bold text-white shadow-lg shadow-indigo-500/20 hover:from-violet-700 hover:via-indigo-700 hover:to-cyan-700">
              {loading ? <Loader2 className="h-4 w-4 animate-spin" /> : <Sparkles className="h-4 w-4" />}
              Explain with AI
            </Button>
          </div>

          {error && (
            <p role="alert" className="rounded-xl bg-destructive/10 px-3 py-2 text-sm text-destructive">
              {error}
            </p>
          )}

          {answer && (
            <div className="space-y-3 rounded-3xl border border-indigo-200/70 bg-white/90 p-4 shadow-lg shadow-indigo-900/5 dark:border-indigo-900/60 dark:bg-card/90 sm:p-5">
              <div className="flex items-center gap-2 text-xs font-extrabold uppercase tracking-wider text-indigo-700 dark:text-indigo-300">
                <span className="grid h-7 w-7 place-items-center rounded-xl bg-indigo-100 text-indigo-600 dark:bg-indigo-900/60 dark:text-indigo-300"><BookOpenCheck className="h-4 w-4" /></span>
                Step-by-step explanation
              </div>
              <StudyAnswerMarkdown text={answer.answer || ""} sources={answer.sources} className="text-[15px] leading-7 [&_p]:my-2.5" />
              {answer.formulas?.length ? (
                <div className="rounded-2xl border border-amber-200 bg-gradient-to-r from-amber-50 to-orange-50 p-3 dark:border-amber-900/60 dark:from-amber-950/30 dark:to-orange-950/20">
                  <p className="text-xs font-extrabold uppercase tracking-wide text-amber-800 dark:text-amber-300">✨ Formulas</p>
                  <ul className="mt-2 flex flex-wrap gap-2 text-sm">
                    {answer.formulas.map((f, i) => (
                      <li key={i} className="rounded-xl border border-amber-200/80 bg-white/80 px-3 py-2 font-medium text-amber-950 shadow-sm dark:border-amber-800 dark:bg-amber-950/40 dark:text-amber-100"><MathText text={f} /></li>
                    ))}
                  </ul>
                </div>
              ) : null}
              {answer.final_answer && (
                <div className="rounded-2xl border border-violet-200/80 border-l-4 border-l-violet-500 bg-gradient-to-br from-violet-100 via-indigo-50 to-cyan-50 p-4 shadow-sm dark:border-violet-900/70 dark:from-violet-950/50 dark:via-indigo-950/30 dark:to-cyan-950/30">
                  <p className="text-xs font-black uppercase tracking-wider text-violet-700 dark:text-violet-300">💡 Key takeaway</p>
                  <div className="mt-1.5 text-sm font-semibold leading-6"><StudyAnswerMarkdown text={answer.final_answer} sources={answer.sources} className="[&_p]:my-0" /></div>
                </div>
              )}
              {answer.confidence_note && <StudyAnswerMarkdown text={answer.confidence_note} sources={answer.sources} className="text-xs text-muted-foreground [&_p]:my-0" />}
              <StudyAnswerSources sources={answer.sources} />
              <div className="flex flex-wrap gap-2 border-t border-indigo-100 pt-3 dark:border-indigo-900/50">
                <Button type="button" variant="outline" size="sm" onClick={() => ask("simpler")} disabled={loading}>
                  <Lightbulb className="mr-1.5 h-3.5 w-3.5" /> Explain simpler
                </Button>
                <Button type="button" variant="outline" size="sm" onClick={() => ask("formula")} disabled={loading}>
                  Show formula
                </Button>
              </div>
            </div>
          )}
        </div>
      </DialogContent>
    </Dialog>
  );
}
