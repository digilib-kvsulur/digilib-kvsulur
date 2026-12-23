import { useCallback, useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { CheckCircle2, Compass, HelpCircle, Sparkles, XCircle } from "lucide-react";

interface GuessPuzzle {
  available: boolean;
  answered: boolean;
  puzzle_id?: number;
  emoji_clue?: string;
  hint_text?: string;
  options?: string[];
  selected_option?: number;
  correct_option?: number;
  is_correct?: boolean;
  xp_awarded?: number;
  book_title?: string;
  book_author?: string;
  search_query?: string;
}

export default function GuessTheBookCard({
  userId,
  onPointsClaimed,
}: {
  userId?: string;
  onPointsClaimed?: () => void;
}) {
  const navigate = useNavigate();
  const { toast } = useToast();
  const [puzzle, setPuzzle] = useState<GuessPuzzle | null>(null);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);

  const load = useCallback(async () => {
    if (!userId) return;
    try {
      const { data, error } = await (supabase as any).rpc("guess_the_book_today");
      if (!error && data?.available) {
        setPuzzle(data as GuessPuzzle);
      }
    } catch {
      // Ignore if migration not yet present
    } finally {
      setLoading(false);
    }
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  const answer = async (optionIdx: number) => {
    if (!puzzle || puzzle.answered || submitting) return;
    setSubmitting(true);
    try {
      const { data, error } = await (supabase as any).rpc("submit_guess_the_book", {
        p_selected_option: optionIdx,
      });
      if (error) throw error;
      if (!data?.ok) {
        toast({
          title: "Already Played Today",
          description: data?.error || "Come back tomorrow for a new book clue!",
        });
        await load();
        return;
      }

      setPuzzle((prev) =>
        prev
          ? {
              ...prev,
              answered: true,
              selected_option: data.selected_option,
              correct_option: data.correct_option,
              is_correct: data.is_correct,
              xp_awarded: data.xp_awarded,
              book_title: data.book_title,
              book_author: data.book_author,
              search_query: data.search_query,
            }
          : prev
      );

      if (data.is_correct) {
        toast({
          title: "Correct! +10 XP",
          description: `It's "${data.book_title}" by ${data.book_author}.`,
        });
        onPointsClaimed?.();
      } else {
        toast({
          title: "Nice try!",
          description: `Today's book was "${data.book_title}" by ${data.book_author}.`,
        });
      }
    } catch (err: any) {
      toast({
        title: "Could not submit guess",
        description: err?.message || "Please try again.",
        variant: "destructive",
      });
    } finally {
      setSubmitting(false);
    }
  };

  if (loading || !puzzle?.available) return null;

  return (
    <Card className="overflow-hidden rounded-3xl border border-border/80 bg-card shadow-sm">
      <CardHeader className="p-4 sm:p-5 pb-3">
        <div className="flex items-center justify-between gap-2">
          <CardTitle className="flex items-center gap-2 text-sm sm:text-base font-black tracking-tight text-foreground">
            <span className="grid h-7 w-7 place-items-center rounded-xl bg-fuchsia-500/15 text-fuchsia-600 dark:text-fuchsia-400">
              <HelpCircle className="h-4 w-4" />
            </span>
            <span>Guess the Book</span>
          </CardTitle>
          <Badge className="bg-fuchsia-500/15 text-fuchsia-700 dark:text-fuchsia-300 border-fuchsia-500/25 text-[10px] font-bold">
            <Sparkles className="mr-1 h-3 w-3" />
            {puzzle.answered ? (puzzle.is_correct ? "+10 XP Won" : "Played Today") : "Daily · +10 XP"}
          </Badge>
        </div>
      </CardHeader>

      <CardContent className="space-y-3 p-4 pt-0 sm:p-5 sm:pt-0">
        <div className="rounded-2xl border border-border/60 bg-gradient-to-br from-indigo-500/5 via-fuchsia-500/5 to-amber-500/5 p-4 text-center">
          <p className="text-3xl sm:text-4xl tracking-widest select-none" aria-label="Emoji clue">
            {puzzle.emoji_clue}
          </p>
          <p className="mt-2 text-xs font-medium text-muted-foreground leading-relaxed">
            {puzzle.hint_text}
          </p>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
          {(puzzle.options || []).map((opt, idx) => {
            const isSelected = puzzle.selected_option === idx;
            const isRight = puzzle.correct_option === idx;
            let classes =
              "h-auto min-h-10 justify-start rounded-xl border border-border/70 bg-background px-3 py-2 text-left text-xs font-semibold text-foreground hover:bg-muted/60 transition-colors";
            if (puzzle.answered) {
              if (isRight) {
                classes =
                  "h-auto min-h-10 justify-start rounded-xl border border-emerald-500/50 bg-emerald-500/15 px-3 py-2 text-left text-xs font-bold text-emerald-800 dark:text-emerald-200";
              } else if (isSelected && !isRight) {
                classes =
                  "h-auto min-h-10 justify-start rounded-xl border border-red-500/40 bg-red-500/10 px-3 py-2 text-left text-xs font-semibold text-red-700 dark:text-red-300";
              } else {
                classes =
                  "h-auto min-h-10 justify-start rounded-xl border border-border/40 bg-muted/20 px-3 py-2 text-left text-xs font-medium text-muted-foreground opacity-70";
              }
            }
            return (
              <Button
                key={opt}
                type="button"
                variant="ghost"
                disabled={puzzle.answered || submitting}
                onClick={() => void answer(idx)}
                className={classes}
              >
                <span className="flex w-full items-center justify-between gap-2">
                  <span className="truncate">{opt}</span>
                  {puzzle.answered && isRight && (
                    <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600 dark:text-emerald-400 shrink-0" />
                  )}
                  {puzzle.answered && isSelected && !isRight && (
                    <XCircle className="h-3.5 w-3.5 text-red-500 shrink-0" />
                  )}
                </span>
              </Button>
            );
          })}
        </div>

        {puzzle.answered && puzzle.book_title && (
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 rounded-xl border border-border/60 bg-muted/30 px-3 py-2.5 text-xs">
            <div className="min-w-0">
              <p className="font-bold text-foreground truncate">{puzzle.book_title}</p>
              <p className="text-[11px] text-muted-foreground truncate">
                by {puzzle.book_author}
              </p>
            </div>
            <Button
              type="button"
              size="sm"
              variant="outline"
              onClick={() =>
                navigate(`/catalog?q=${encodeURIComponent(puzzle.search_query || puzzle.book_title || "")}`)
              }
              className="h-8 rounded-lg text-[11px] font-bold shrink-0 gap-1"
            >
              <Compass className="h-3.5 w-3.5" /> Find in Catalog
            </Button>
          </div>
        )}
      </CardContent>
    </Card>
  );
}
