import { useState } from "react";
import { Gift, Sparkles } from "lucide-react";
import { useToast } from "@/hooks/use-toast";

const flakes = Array.from({ length: 34 }, (_, index) => ({
  left: `${(index * 37 + 5) % 100}%`,
  delay: `${-((index * 13) % 18)}s`,
  duration: `${13 + ((index * 7) % 12)}s`,
  size: `${5 + ((index * 11) % 7)}px`,
}));

const surprises = [
  { title: "A tiny holiday surprise!", description: "A snowflake says: every page can lead to a new adventure. ❄️" },
  { title: "You found a festive easter egg!", description: "The library elves recommend sharing a favourite book today. 📚" },
  { title: "Jingle bell bonus!", description: "Keep exploring the dashboard to find another little surprise. 🔔" },
];

export default function ChristmasDashboardEffects() {
  const { toast } = useToast();
  const [found, setFound] = useState<string[]>([]);
  const now = new Date();
  const isHolidaySeason = now.getMonth() === 11 || (now.getMonth() === 0 && now.getDate() <= 6);

  if (!isHolidaySeason) return null;

  const findEgg = (id: string) => {
    if (found.includes(id)) return;
    setFound((current) => [...current, id]);
    const surprise = surprises[found.length % surprises.length];
    toast({ title: surprise.title, description: surprise.description });
  };

  return (
    <>
      <div className="christmas-snow" aria-hidden="true">
        {flakes.map((flake, index) => (
          <span key={index} style={{ left: flake.left, animationDelay: flake.delay, animationDuration: flake.duration, width: flake.size, height: flake.size }} />
        ))}
      </div>
      <div className="christmas-easter-eggs" aria-label="Hidden Christmas surprises">
        <button type="button" className="christmas-egg christmas-egg-tree" onClick={() => findEgg("tree")} aria-label="Find the Christmas tree surprise" title="A tiny festive surprise">
          <span aria-hidden="true">🎄</span>
        </button>
        <button type="button" className="christmas-egg christmas-egg-bell" onClick={() => findEgg("bell")} aria-label="Find the jingle bell surprise" title="A hidden holiday surprise">
          <span aria-hidden="true">🔔</span>
        </button>
        <button type="button" className="christmas-egg christmas-egg-gift" onClick={() => findEgg("gift")} aria-label="Find the gift surprise" title="A hidden gift surprise">
          {found.includes("gift") ? <Sparkles className="h-5 w-5" aria-hidden="true" /> : <Gift className="h-5 w-5" aria-hidden="true" />}
        </button>
      </div>
    </>
  );
}
