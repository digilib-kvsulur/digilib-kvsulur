import { useMemo, useState } from "react";
import { Gift, Snowflake, Sparkles } from "lucide-react";
import { Card, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";

const quests = [
  { title: "The Snowy Word Scramble", task: "Unscramble S N O W F L A K E in Games Corner.", game: "word-scramble", surprise: "A tiny snowflake has joined your winter collection! ❄️" },
  { title: "Books by the Fireplace", task: "Play Book Match and find three title-author pairs.", game: "book-match", surprise: "You found a golden bookmark tucked between the pages! 📖" },
  { title: "Holiday Riddle Trail", task: "Try Riddle Rounds and solve a winter themed clue.", game: "riddle-rounds", surprise: "A friendly reindeer left you a reading recommendation! 🦌" },
  { title: "The Gift of Reading", task: "Complete a daily mission and open its mystery chest.", game: "missions", surprise: "A little library elf says: your next great story is waiting. 🎁" },
];

export default function ChristmasSeasonCard({ onNavigateTab }: { onNavigateTab?: (tab: string) => void }) {
  const [revealed, setRevealed] = useState(false);
  const [answer, setAnswer] = useState("");
  const day = useMemo(() => Math.floor(Date.now() / 86_400_000), []);
  const quest = quests[day % quests.length];
  const isQuestComplete = typeof window !== "undefined" && localStorage.getItem(`winter-quest-${day}`) === "done";

  const reveal = () => {
    if (answer !== "snowflake") return;
    localStorage.setItem(`winter-quest-${day}`, "done");
    setRevealed(true);
  };

  return (
    <Card className="relative overflow-hidden border-emerald-300/70 bg-gradient-to-br from-red-50 via-background to-emerald-50 dark:from-red-950/30 dark:to-emerald-950/30">
      <div className="pointer-events-none absolute -right-3 -top-4 text-6xl opacity-15">🎄</div>
      <CardContent className="relative flex flex-col gap-4 p-4 sm:flex-row sm:items-center sm:justify-between sm:p-5">
        <div className="space-y-2">
          <div className="flex flex-wrap items-center gap-2">
            <Snowflake className="h-5 w-5 text-sky-600" />
            <h3 className="font-bold">Winter Wonder Quest</h3>
            <Badge className="bg-red-600 hover:bg-red-600">Seasonal</Badge>
          </div>
          <p className="font-semibold">{quest.title}</p>
          <p className="text-sm text-muted-foreground">{quest.task}</p>
          <p className="text-xs font-medium">Quick puzzle: What is a six-sided ice crystal called?</p>
          <div className="flex flex-wrap gap-2">
            {["Snowball", "Snowflake", "Icicle"].map((option) => <Button key={option} size="sm" variant={answer === option.toLowerCase() ? "default" : "outline"} onClick={() => setAnswer(option.toLowerCase())}>{option}</Button>)}
          </div>
          {revealed && <p className="text-sm font-medium text-emerald-700 dark:text-emerald-300"><Sparkles className="mr-1 inline h-4 w-4" />{quest.surprise}</p>}
        </div>
        <div className="flex shrink-0 gap-2">
          <Button variant="outline" onClick={() => onNavigateTab?.(quest.game === "missions" ? "overview" : "games")}>
            {quest.game === "missions" ? "See missions" : "Play quest"}
          </Button>
          <Button onClick={reveal} disabled={revealed || isQuestComplete || answer !== "snowflake"} className="bg-emerald-700 hover:bg-emerald-800">
            <Gift className="mr-2 h-4 w-4" />{revealed || isQuestComplete ? "Surprise opened" : "Solve & open"}
          </Button>
        </div>
      </CardContent>
    </Card>
  );
}
