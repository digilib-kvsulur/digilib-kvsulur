import {
  Activity, Atom, BadgeCheck, BookMarked, BookOpen, Bookmark, Building2,
  Calculator, CalendarDays, Cat, ChartLine, ChartNoAxesCombined, ChefHat,
  CircleDashed, CircleDot, CloudRain, Code2, Compass, Cog, Crown, Dna, Dog,
  Feather, Fish, Flame, Flower2, FlaskConical, Gem, Globe, GraduationCap,
  Heart, Lamp, Landmark, Leaf, Library, Lightbulb, Map, Medal, Microscope,
  Moon, Mountain, Music2, Notebook, Orbit, Palette, PawPrint, Pencil, Pi,
  Plane, Puzzle, Rabbit, Rocket, Ruler, Scroll, Shield, Snowflake, Sparkles,
  Star, Stethoscope, Sun, Squirrel, TableProperties, Telescope, Timer, TreePine,
  Trophy, Turtle, Waves, Wheat, Zap, type LucideIcon,
} from "lucide-react";
import { getCosmeticLabel } from "@/lib/cosmetics";

const SHOP_ICON_DIRECTORY: Record<string, string> = {
  avatar: "avatar",
  frame: "frame",
  banner: "banner",
  theme: "theme",
  name_style: "name-colour",
  card_background: "card-background",
  entry_effect: "entry-effect",
  companion: "companion",
  bookmark: "bookmark",
  highlighter: "highlighter",
  progress_bar: "progress-bar",
  streak_icon: "streak-icon",
  bookshelf: "book-shelf",
  stats_card: "stats-card",
  subject_icon: "subject-icon",
  showcase_slot: "showcase-slot",
  badge: "badge",
};

export function getXpShopIconSrc(name: string, category: string): string | null {
  const directory = SHOP_ICON_DIRECTORY[category];
  if (!directory) return null;
  const catalogPrefix = `catalog_${category}_`;
  const rawName = name.startsWith(catalogPrefix) ? name.slice(catalogPrefix.length) : name;
  const filename = rawName
    .normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
  return `/dlms-icons-handmade/${directory}/${filename}.webp`;
}

const SLOT_ICON: Record<string, LucideIcon> = {
  avatar: BadgeCheck, frame: CircleDashed, banner: Mountain, theme: Palette,
  name_style: Palette, title: Medal, card_background: TableProperties,
  entry_effect: Sparkles, companion: Heart, bookmark: Bookmark,
  highlighter: Pencil, progress_bar: ChartLine, streak_icon: Flame,
  bookshelf: Library, stats_card: ChartNoAxesCombined, subject_icon: Atom,
  showcase_slot: Trophy, perk: Shield, xp_boost: Zap,
};

const ITEM_ICON_RULES: Array<[RegExp, LucideIcon]> = [
  [/owl/, Feather], [/parrot|sparrow|peacock|phoenix|bird/, Feather],
  [/cat|kitten|tiger|leopard|panda|koala/, Cat], [/rabbit|bunny/, Rabbit], [/turtle/, Turtle],
  [/dolphin|fish|coral|reef|deep sea|ocean/, Fish], [/squirrel/, Squirrel], [/puppy|dog/, Dog],
  [/elephant/, PawPrint], [/frog|snail|butterfly|dragon/, Puzzle],
  [/scientist|science|laboratory|lab|microscope|goggles/, Microscope],
  [/astronaut|space|mars|rocket|chandrayaan/, Rocket], [/explorer|journey|compass/, Compass],
  [/painter|paint|palette/, Palette], [/musician|music|notes/, Music2], [/athlete|sports/, Activity],
  [/coder|code|terminal|cyber/, Code2], [/chef|cooking/, ChefHat], [/doctor|health/, Stethoscope],
  [/pilot|aircraft|plane/, Plane], [/robot|android/, Cog], [/wizard|magic/, Lightbulb],
  [/leaf|forest|banyan|nature|garden/, Leaf], [/chalk|circle/, CircleDashed],
  [/spiral|notebook/, Notebook], [/rope|knot|link/, Bookmark], [/polka|dot/, CircleDot],
  [/kolam|lotus|flower|petal/, Flower2], [/circuit|gear|wheel/, Cog], [/periodic|table/, TableProperties],
  [/protractor|ruler|arc/, Ruler], [/neon|lightning|pulse|electric/, Zap], [/dna|helix/, Dna],
  [/orbit|planet/, Orbit], [/fire|flame|ember/, Sparkles], [/aurora|prism|crystal|gem/, Gem],
  [/gold|golden|royal|crown/, Crown], [/graph|grid|math/, Calculator], [/blackboard|whiteboard|chalkboard/, Pencil],
  [/sky|sunrise|sunset|sun/, Sun], [/field|grass/, TreePine], [/nilgiri|himalaya|mountain|ghats/, Mountain],
  [/monsoon|rain|umbrella|rain drops/, CloudRain], [/city|lights/, Building2], [/gopuram|landmark/, Landmark],
  [/university|knowledge|scholar|graduation/, GraduationCap], [/desert|dune/, Wheat], [/map|world|globe|history/, Map],
  [/cherry|blossom/, Flower2], [/midnight|night|moon/, Moon], [/wave|river|water|bubble/, Waves],
  [/galaxy|cosmic|comet|star/, Telescope], [/book|library|worm|page turner|story|shelf/, BookOpen],
  [/bookmark|ribbon|crane|quill/, BookMarked], [/sepia|retro|blueprint/, Scroll],
  [/candy|citrus|sunset/, Palette], [/dots|stripes|pattern|doodle|constellation|symbol/, CircleDot],
  [/fade|slide|pop|entry/, Sparkles], [/firework|burst|comet trail/, Star],
  [/rocket launch/, Rocket], [/train|track/, Activity], [/diya|lantern|streak/, Flame],
  [/treasure|chest/, Gem], [/sticky note|plain paper|library card/, BookMarked],
  [/scoreboard|stats|holographic/, ChartNoAxesCombined], [/atom|physics/, Atom], [/flask|chemistry/, FlaskConical],
  [/biology/, Leaf], [/pi|maths|formula|infinity/, Pi], [/english|word/, Feather], [/hindi|lamp/, Lamp],
  [/social science/, Globe], [/badge pin|showcase|pin/, BadgeCheck], [/freeze|snow|winter/, Snowflake],
  [/renew/, CalendarDays], [/boost|xp|energy/, Zap], [/timer/, Timer],
];

const COSMETIC_PALETTES: Array<[string, string, string]> = [
  ["#4f46e5", "#c7d2fe", "#e0e7ff"], ["#0891b2", "#a5f3fc", "#cffafe"],
  ["#059669", "#a7f3d0", "#d1fae5"], ["#16a34a", "#bbf7d0", "#dcfce7"],
  ["#ca8a04", "#fef08a", "#fef9c3"], ["#ea580c", "#fed7aa", "#ffedd5"],
  ["#e11d48", "#fecdd3", "#ffe4e6"], ["#db2777", "#fbcfe8", "#fce7f3"],
  ["#9333ea", "#e9d5ff", "#f3e8ff"], ["#7c3aed", "#ddd6fe", "#ede9fe"],
  ["#2563eb", "#bfdbfe", "#dbeafe"], ["#0f766e", "#99f6e4", "#ccfbf1"],
  ["#b45309", "#fde68a", "#fef3c7"], ["#475569", "#cbd5e1", "#e2e8f0"],
  ["#c026d3", "#f5d0fe", "#fae8ff"], ["#be123c", "#fda4af", "#ffe4e6"],
];

export function getCosmeticPalette(key?: string | null): [string, string, string] {
  const source = key || "default-cosmetic";
  const hash = [...source].reduce((value, char) => (value * 31 + char.charCodeAt(0)) >>> 0, 7);
  return COSMETIC_PALETTES[hash % COSMETIC_PALETTES.length];
}

const THEME_COLORS: Record<string, string> = {
  mint: "#0d9488", lavender: "#8b5cf6", sunset: "#ea580c", sky: "#0284c7",
  sandalwood: "#a16207", sepia: "#92734c", sepia_reader: "#92734c", forest: "#15803d", ocean: "#0369a1",
  midnight: "#4f46e5", cherry: "#db2777", blueprint: "#2563eb",
  retro: "#16a34a", retro_terminal: "#16a34a", deep_space: "#7c3aed", comic_pop: "#e11d48", royal_gold: "#b45309",
};

export function getCosmeticThemeColor(key?: string | null): string | null {
  if (!key) return null;
  const label = getCosmeticLabel(key).toLowerCase().replace(/[ -]+/g, "_");
  return THEME_COLORS[label] || null;
}

export function getCosmeticIcon(key?: string | null, slot?: string | null): LucideIcon {
  const label = getCosmeticLabel(key).toLowerCase();
  return ITEM_ICON_RULES.find(([pattern]) => pattern.test(label))?.[1]
    || SLOT_ICON[slot || ""]
    || BadgeCheck;
}
