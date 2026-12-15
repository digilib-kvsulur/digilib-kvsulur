import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from "@/components/ui/dialog";
import { Trophy, Clock, Award, TrendingUp, Star, Play, Sparkles, HelpCircle, Calendar, CheckCircle2, Check, X, Eye, RotateCcw } from "lucide-react";
import { Quiz, QuizResult } from "@/types/quiz";
import { useToast } from "@/hooks/use-toast";
import { useState } from "react";
import { supabase } from "@/integrations/supabase/client";

interface QuizPageProps {
  quizzes: Quiz[];
  results: QuizResult[];
  onSelectQuiz: (quiz: Quiz) => void;
  loading?: boolean;
}

const QuizPage = ({ quizzes, results, onSelectQuiz, loading = false }: QuizPageProps) => {
  const { toast } = useToast();
  const [selectedReview, setSelectedReview] = useState<any | null>(null);
  const [reviewLoadingId, setReviewLoadingId] = useState<string | null>(null);

  const openAnalysis = async (result: any) => {
    if (!result.quizId) return;
    const requestId = result.id || result.quizId;
    setReviewLoadingId(requestId);
    const { data, error } = await supabase
      .from("quizzes")
      .select("id, title, questions")
      .eq("id", result.quizId)
      .maybeSingle();
    setReviewLoadingId(null);
    if (error || !data) {
      toast({ title: "Quiz analysis unavailable", description: "Please try again later.", variant: "destructive" });
      return;
    }
    setSelectedReview({ ...result, quizTitle: result.quizTitle || data.title, quizzes: data });
  };

  const handleStartQuiz = (quiz: Quiz) => {
    try {
      console.log('Starting quiz:', quiz);
      toast({
        title: "Starting Quiz",
        description: `Starting "${quiz.title}" - Good luck!`,
      });
      onSelectQuiz(quiz);
    } catch (error) {
      console.error('Error starting quiz:', error);
      toast({
        title: "Error",
        description: "Unable to start quiz. Please try again.",
        variant: "destructive",
      });
    }
  };

  const getDifficultyStyles = (diff?: string) => {
    switch (diff) {
      case "easy":
        return "bg-green-500/10 text-green-700 dark:text-green-400 border-green-500/20";
      case "medium":
        return "bg-amber-500/10 text-amber-700 dark:text-amber-400 border-amber-500/20";
      case "hard":
        return "bg-rose-500/10 text-rose-700 dark:text-rose-400 border-rose-500/20";
      default:
        return "bg-slate-500/10 text-slate-700 border-slate-500/20";
    }
  };

  const OPTION_LABELS = ["A", "B", "C", "D", "E"];

  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-2xl font-bold text-foreground flex items-center gap-2">
          <Trophy className="h-6 w-6 text-primary" /> Library Quizzes
        </h2>
        <p className="text-sm text-muted-foreground">Challenge yourself, review past performances, and earn points.</p>
      </div>

      <Tabs defaultValue="available" className="w-full space-y-4">
        <TabsList className="bg-muted p-1 rounded-xl w-full sm:w-auto grid grid-cols-2 sm:inline-flex">
          <TabsTrigger value="available" className="min-h-9 rounded-lg">Available Quizzes</TabsTrigger>
          <TabsTrigger value="results" className="min-h-9 rounded-lg">My Results</TabsTrigger>
        </TabsList>

        {/* Available Quizzes Content (flat cards, no card-inside-card) */}
        <TabsContent value="available" className="mt-0 space-y-4">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-xl bg-indigo-500/10 flex items-center justify-center text-indigo-600 dark:text-indigo-400 shrink-0">
              <Play className="h-4 w-4" />
            </div>
            <div className="min-w-0">
              <h3 className="text-base font-bold text-foreground">Active Quizzes</h3>
              <p className="text-xs text-muted-foreground">Select any quiz to test your comprehension</p>
            </div>
          </div>

          {loading ? (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4" role="status" aria-label="Loading quizzes">
              {Array.from({ length: 4 }).map((_, i) => (
                <div key={i} className="rounded-2xl border border-border/70 bg-card p-4 space-y-3">
                  <Skeleton className="h-5 w-3/4 rounded-md" />
                  <Skeleton className="h-4 w-full rounded-md" />
                  <Skeleton className="h-6 w-2/3 rounded-md" />
                  <Skeleton className="h-11 w-full rounded-xl" />
                </div>
              ))}
            </div>
          ) : quizzes.length === 0 ? (
            <div className="text-center py-12 text-muted-foreground bg-muted/30 rounded-2xl border border-dashed border-border">
              <HelpCircle className="h-10 w-10 text-muted-foreground/45 mx-auto mb-2" />
              <p className="text-sm font-semibold text-foreground">No quizzes available</p>
              <p className="text-xs mt-1">Check back later for new reading challenges!</p>
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-3.5 sm:gap-4">
              {quizzes.map((quiz) => {
                const attempt = results.find(r => r.quizId === quiz.id || (r as any).quiz_id === quiz.id);
                return (
                  <div
                    key={quiz.id}
                    className={`group flex flex-col justify-between border rounded-2xl p-4 sm:p-5 bg-card hover:shadow-md transition-all duration-200 ${
                      attempt
                        ? "border-emerald-500/35 bg-emerald-500/[0.03]"
                        : "border-border/80 hover:border-primary/35"
                    }`}
                  >
                    <div className="space-y-2.5">
                      <div className="flex items-center justify-between gap-2">
                        <Badge variant="outline" className={`capitalize text-[11px] font-bold px-2.5 py-0.5 border shrink-0 ${getDifficultyStyles(quiz.difficulty)}`}>
                          {quiz.difficulty || "Standard"}
                        </Badge>
                        {attempt && (
                          <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border border-emerald-500/30 text-[11px] font-bold px-2.5 py-0.5 shadow-none flex items-center gap-1">
                            <CheckCircle2 className="h-3 w-3" />
                            Attempted · {attempt.score}%
                          </Badge>
                        )}
                      </div>

                      <h4 className="font-extrabold text-foreground group-hover:text-primary transition-colors text-base line-clamp-2 leading-snug">
                        {quiz.title}
                      </h4>

                      <p className="text-xs text-muted-foreground line-clamp-2 leading-relaxed">
                        {quiz.description || "Test your reading retention of this book."}
                      </p>

                      {/* Single clean metadata row */}
                      <div className="flex items-center flex-wrap gap-x-3 gap-y-1 pt-0.5 text-xs text-muted-foreground font-medium">
                        <span className="inline-flex items-center gap-1 whitespace-nowrap">
                          <Clock className="h-3.5 w-3.5 text-indigo-500 shrink-0" />
                          {quiz.timeLimit}m
                        </span>
                        <span className="inline-flex items-center gap-1 whitespace-nowrap text-amber-700 dark:text-amber-400 font-semibold">
                          <Award className="h-3.5 w-3.5 text-amber-500 shrink-0" />
                          {quiz.pointsReward} XP
                        </span>
                        <span className="inline-flex items-center gap-1 whitespace-nowrap text-violet-700 dark:text-violet-400 font-semibold">
                          <Sparkles className="h-3.5 w-3.5 text-violet-500 shrink-0" />
                          +{quiz.completionBonus ?? 10} Bonus
                        </span>
                        <span className="inline-flex items-center gap-1 whitespace-nowrap">
                          <HelpCircle className="h-3.5 w-3.5 text-sky-500 shrink-0" />
                          {quiz.questions.length} Qs
                        </span>
                      </div>
                    </div>

                    <div className="pt-4 mt-auto flex items-center gap-2">
                      <Button
                        onClick={() => handleStartQuiz(quiz)}
                        variant={attempt ? "outline" : "default"}
                        className={attempt
                          ? "flex-1 border-primary/30 text-primary hover:bg-primary/5 font-bold rounded-xl min-h-11 text-xs sm:text-sm transition-all"
                          : "w-full gradient-primary border-0 text-white font-bold rounded-xl min-h-11 text-xs sm:text-sm shadow-sm hover:shadow-md active:scale-[0.99] transition-all"
                        }
                      >
                        {attempt ? (
                          <>
                            <RotateCcw className="h-4 w-4 mr-1.5" /> Retake Quiz
                          </>
                        ) : (
                          <>
                            <Play className="h-4 w-4 mr-1.5" /> Start Quiz
                          </>
                        )}
                      </Button>
                      {attempt && (
                        <Button
                          type="button"
                          variant="secondary"
                          size="sm"
                          onClick={() => void openAnalysis(attempt)}
                          className="min-h-11 px-3.5 rounded-xl text-xs font-semibold shrink-0"
                        >
                          <Eye className="h-4 w-4 mr-1" /> Review
                        </Button>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </TabsContent>

        {/* Quiz Results Content */}
        <TabsContent value="results" className="mt-0 space-y-4">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-xl bg-emerald-500/10 flex items-center justify-center text-emerald-600 dark:text-emerald-400 shrink-0">
              <TrendingUp className="h-4 w-4" />
            </div>
            <div className="min-w-0">
              <h3 className="text-base font-bold text-foreground">Quiz Results History</h3>
              <p className="text-xs text-muted-foreground">Your personal performance logs</p>
            </div>
          </div>

          {results.length === 0 ? (
            <div className="text-center py-12 text-muted-foreground bg-muted/30 rounded-2xl border border-dashed border-border">
              <Trophy className="h-10 w-10 text-muted-foreground/45 mx-auto mb-2" />
              <p className="text-sm font-semibold text-foreground">No quizzes taken yet</p>
              <p className="text-xs mt-1">Test your learning by taking your first quiz!</p>
            </div>
          ) : (
            <div className="space-y-3">
              {results.slice(-15).reverse().map((result, index) => {
                const quizTitle = result.quizTitle || (result as any).quizzes?.title || "Quiz";
                const score = result.score || 0;
                const completedAt = result.completedAt || (result as any).completed_at;
                const pointsEarned = result.pointsEarned || (result as any).points_earned || 0;
                const answerList = Array.isArray(result.answers) ? result.answers : [];
                const totalQuestions = result.totalQuestions || answerList.length || 0;
                const correctAnswers = result.correctAnswers !== undefined ? result.correctAnswers : Math.round((score / 100) * totalQuestions);

                return (
                  <div
                    key={index}
                    className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-4 rounded-2xl border border-border/80 bg-card hover:bg-muted/30 transition-colors"
                  >
                    <div className="flex items-center gap-3.5 min-w-0">
                      <div className={`w-9 h-9 rounded-xl flex items-center justify-center shrink-0 ${score >= 75 ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-400' : 'bg-amber-500/15 text-amber-600 dark:text-amber-400'}`}>
                        <CheckCircle2 className="h-5 w-5" />
                      </div>
                      <div className="min-w-0">
                        <h4 className="font-extrabold text-sm text-foreground line-clamp-2">{quizTitle}</h4>
                        <div className="flex items-center flex-wrap gap-x-2 gap-y-0.5 mt-0.5 text-xs text-muted-foreground">
                          <span className="flex items-center gap-1"><Calendar className="h-3 w-3" />{completedAt ? new Date(completedAt).toLocaleDateString("en-IN") : "Unknown"}</span>
                          <span>•</span>
                          <span>{correctAnswers}/{totalQuestions} correct</span>
                        </div>
                      </div>
                    </div>

                    <div className="flex items-center gap-3 self-end sm:self-center">
                      {answerList.length > 0 && result.quizId && (
                        <Button
                          size="sm"
                          variant="outline"
                          className="text-xs min-h-10 text-primary"
                          disabled={reviewLoadingId === (result.id || result.quizId)}
                          onClick={() => void openAnalysis(result)}
                        >
                          <Eye className="h-3.5 w-3.5 mr-1" /> {reviewLoadingId === (result.id || result.quizId) ? "Loading…" : "Analysis"}
                        </Button>
                      )}
                      <div className="text-right">
                        <span className="text-[11px] text-muted-foreground block">Score</span>
                        <span className={`font-black text-sm ${score >= 75 ? 'text-emerald-600 dark:text-emerald-400' : score >= 50 ? 'text-amber-600 dark:text-amber-400' : 'text-rose-600 dark:text-rose-400'}`}>
                          {score}%
                        </span>
                      </div>
                      <Badge variant="secondary" className="bg-amber-500/10 text-amber-700 dark:text-amber-300 font-bold border border-amber-500/20 py-1 text-xs">
                        <Star className="h-3.5 w-3.5 mr-1 fill-amber-500 text-amber-500 shrink-0" />
                        +{pointsEarned} XP
                      </Badge>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </TabsContent>
      </Tabs>

      {/* Quiz Analysis Review Modal */}
      {selectedReview && (
        <Dialog open={!!selectedReview} onOpenChange={(o) => !o && setSelectedReview(null)}>
          <DialogContent className="max-w-2xl max-h-[85vh] overflow-y-auto rounded-2xl">
            <DialogHeader>
              <DialogTitle className="text-lg font-black flex items-center gap-2">
                <Trophy className="h-5 w-5 text-indigo-600" />
                Quiz Analysis: {selectedReview.quizTitle || selectedReview.quizzes?.title}
              </DialogTitle>
              <DialogDescription className="text-xs">
                Review your answers, correct answers, and explanations.
              </DialogDescription>
            </DialogHeader>

            <div className="space-y-4 pt-2">
              <div className="grid grid-cols-3 gap-3 text-center border-b pb-4">
                <div className="bg-slate-50 p-2 rounded-xl">
                  <p className="text-lg font-black text-slate-800">{selectedReview.score}%</p>
                  <p className="text-[10px] text-muted-foreground uppercase font-bold">Your Score</p>
                </div>
                <div className="bg-emerald-50 p-2 rounded-xl">
                  <p className="text-lg font-black text-emerald-700">
                    {selectedReview.correctAnswers !== undefined 
                      ? selectedReview.correctAnswers 
                      : Math.round((selectedReview.score / 100) * (selectedReview.quizzes?.questions?.length || 0))}
                    /{selectedReview.quizzes?.questions?.length || 0}
                  </p>
                  <p className="text-[10px] text-emerald-600 uppercase font-bold">Correct</p>
                </div>
                <div className="bg-amber-50 p-2 rounded-xl">
                  <p className="text-lg font-black text-amber-700">+{selectedReview.pointsEarned || selectedReview.points_earned} XP</p>
                  <p className="text-[10px] text-amber-600 uppercase font-bold">Earned</p>
                </div>
              </div>

              <div className="space-y-3">
                {((selectedReview.quizzes?.questions as any[]) || []).map((q, i) => {
                  const userAnswer = selectedReview.answers?.[i];
                  const isCorrect = userAnswer === q.correctAnswer;
                  
                  return (
                    <div 
                      key={i} 
                      className={`rounded-2xl border p-4 space-y-3 ${isCorrect ? "border-emerald-200 bg-emerald-50/30" : "border-red-200 bg-red-50/30"}`}
                    >
                      <div className="flex items-start gap-2">
                        <div className={`shrink-0 w-6 h-6 rounded-full flex items-center justify-center mt-0.5 ${isCorrect ? "bg-emerald-500" : "bg-red-500"}`}>
                          {isCorrect ? <Check className="h-3.5 w-3.5 text-white" /> : <X className="h-3.5 w-3.5 text-white" />}
                        </div>
                        <div className="min-w-0">
                          <p className="text-sm font-semibold text-foreground leading-snug">Q{i + 1}. {q.question}</p>
                        </div>
                      </div>
                      <div className="grid gap-1.5 pl-8">
                        {(q.options as string[]).map((opt, j) => {
                          const optionIsCorrect = j === q.correctAnswer;
                          const optionIsSelected = j === userAnswer;
                          const cls = optionIsCorrect
                            ? "bg-emerald-100 border-emerald-400 text-emerald-800"
                            : optionIsSelected
                            ? "bg-red-100 border-red-400 text-red-800"
                            : "bg-background border-border/40 text-muted-foreground";

                          return (
                            <div key={j} className={`flex items-center gap-2 rounded-lg border px-3 py-1.5 text-sm ${cls}`}>
                              <span className="font-bold text-xs">{OPTION_LABELS[j]}</span>
                              <span className="flex-1 truncate">{opt}</span>
                              {optionIsCorrect && <Check className="h-3 w-3 shrink-0" />}
                              {!optionIsCorrect && optionIsSelected && <X className="h-3 w-3 shrink-0" />}
                            </div>
                          );
                        })}
                      </div>
                      {q.explanation && (
                        <p className="text-xs text-muted-foreground pl-8 italic border-t border-border/30 pt-2">{q.explanation}</p>
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          </DialogContent>
        </Dialog>
      )}
    </div>
  );
};

export default QuizPage;
