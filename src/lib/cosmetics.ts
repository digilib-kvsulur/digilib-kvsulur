export interface CosmeticTitleMeta {
  label: string;
  className: string;
}

export const FRAME_RING_CLASSES: Record<string, string> = {
  frame_santa_cap: "ring-[3px] ring-red-500 ring-offset-2 ring-offset-background shadow-md shadow-red-500/40",
  frame_mint: "ring-2 ring-teal-400 ring-offset-2 ring-offset-background shadow-xs shadow-teal-400/25",
  frame_emerald: "ring-2 ring-emerald-500 ring-offset-2 ring-offset-background shadow-sm shadow-emerald-500/30",
  frame_sky: "ring-2 ring-sky-500 ring-offset-2 ring-offset-background shadow-sm shadow-sky-500/35",
  frame_sunset: "ring-[3px] ring-orange-400 ring-offset-2 ring-offset-background shadow-sm shadow-orange-400/40",
  frame_cosmic: "ring-[3px] ring-violet-500 ring-offset-2 ring-offset-background shadow-md shadow-violet-500/40",
  frame_ruby: "ring-[3px] ring-rose-500 ring-offset-2 ring-offset-background shadow-md shadow-rose-500/45",
  frame_gold: "ring-[3px] ring-amber-400 ring-offset-2 ring-offset-background shadow-md shadow-amber-400/50",
  frame_mythic: "ring-[3px] ring-fuchsia-500 ring-offset-2 ring-offset-background shadow-lg shadow-fuchsia-500/55",
};

export const TITLE_META: Record<string, CosmeticTitleMeta> = {
  title_santas_helper: {
    label: "Santa's Helper",
    className: "bg-red-500/15 text-red-700 border-red-500/35 dark:text-red-300",
  },
  title_curious: {
    label: "Curious Mind",
    className: "bg-teal-500/15 text-teal-700 border-teal-500/35 dark:text-teal-300",
  },
  title_book_ninja: {
    label: "Book Ninja",
    className: "bg-slate-800 text-white border-slate-700 dark:bg-slate-200 dark:text-slate-900",
  },
  title_quiz_champ: {
    label: "Quiz Champion",
    className: "bg-sky-500/15 text-sky-700 border-sky-500/35 dark:text-sky-300",
  },
  title_story_lover: {
    label: "Story Critic",
    className: "bg-rose-500/15 text-rose-700 border-rose-500/35 dark:text-rose-300",
  },
  title_ai_explorer: {
    label: "AI Explorer",
    className: "bg-indigo-500/15 text-indigo-700 border-indigo-500/35 dark:text-indigo-300",
  },
  title_night_owl: {
    label: "Night Owl",
    className: "bg-purple-500/15 text-purple-700 border-purple-500/35 dark:text-purple-300",
  },
  title_page_turner: {
    label: "Page Turner",
    className: "bg-emerald-500/15 text-emerald-700 border-emerald-500/35 dark:text-emerald-300",
  },
  title_royalty: {
    label: "Reading Royalty",
    className: "bg-fuchsia-500/15 text-fuchsia-700 border-fuchsia-500/35 dark:text-fuchsia-300",
  },
  title_legend: {
    label: "Library Legend",
    className: "bg-amber-500/20 text-amber-800 border-amber-500/45 dark:text-amber-300",
  },
  title_grandmaster: {
    label: "Grandmaster",
    className: "bg-gradient-to-r from-amber-500 via-orange-500 to-rose-500 text-white border-0 shadow-sm",
  },
};

export const NAME_STYLE_CLASSES: Record<string, string> = {
  name_christmas: "bg-gradient-to-r from-red-600 via-emerald-600 to-red-600 bg-clip-text text-transparent font-extrabold",
  name_teal: "text-teal-600 dark:text-teal-400 font-bold",
  name_ocean: "text-sky-600 dark:text-sky-400 font-bold",
  name_emerald: "text-emerald-600 dark:text-emerald-400 font-bold",
  name_berry: "bg-gradient-to-r from-pink-500 to-rose-500 bg-clip-text text-transparent font-extrabold",
  name_violet: "bg-gradient-to-r from-indigo-500 via-violet-500 to-fuchsia-500 bg-clip-text text-transparent font-extrabold",
  name_gold: "bg-gradient-to-r from-amber-500 via-yellow-500 to-orange-500 bg-clip-text text-transparent font-black",
};

export function getFrameClass(frameKey?: string | null): string {
  if (!frameKey) return "";
  if (FRAME_RING_CLASSES[frameKey]) return FRAME_RING_CLASSES[frameKey];
  if (frameKey.startsWith("catalog_frame_")) {
    const palette = frameKey.includes("gold") || frameKey.includes("banyan") || frameKey.includes("laurel")
      ? "ring-amber-400 shadow-amber-400/40"
      : frameKey.includes("neon") || frameKey.includes("lightning") || frameKey.includes("circuit")
        ? "ring-violet-400 shadow-violet-400/40"
        : frameKey.includes("leaf") || frameKey.includes("lotus") || frameKey.includes("banyan")
          ? "ring-emerald-400 shadow-emerald-400/40"
          : "ring-sky-400 shadow-sky-400/40";
    return `ring-[3px] ${palette} ring-offset-2 ring-offset-background shadow-md`;
  }
  return "";
}

export function getTitleMeta(titleKey?: string | null): CosmeticTitleMeta | null {
  if (!titleKey) return null;
  if (TITLE_META[titleKey]) return TITLE_META[titleKey];
  if (!titleKey.startsWith("catalog_title_")) return null;
  return {
    label: getCosmeticLabel(titleKey),
    className: "bg-violet-500/15 text-violet-800 border-violet-300/35 dark:text-violet-300",
  };
}

export function getNameStyleClass(styleKey?: string | null): string {
  if (!styleKey) return "";
  if (NAME_STYLE_CLASSES[styleKey]) return NAME_STYLE_CLASSES[styleKey];
  if (!styleKey.startsWith("catalog_name_style_")) return "";
  if (styleKey.includes("gold") || styleKey.includes("ember")) return "text-amber-300 font-extrabold";
  if (styleKey.includes("plum") || styleKey.includes("candy")) return "text-fuchsia-300 font-bold";
  if (styleKey.includes("coral") || styleKey.includes("sunset")) return "text-orange-300 font-bold";
  if (styleKey.includes("emerald") || styleKey.includes("forest")) return "text-emerald-300 font-bold";
  if (styleKey.includes("indigo") || styleKey.includes("aurora")) return "text-indigo-200 font-extrabold";
  return "text-sky-300 font-bold";
}

const CATALOG_SLOTS = [
  "card_background", "entry_effect", "progress_bar", "streak_icon", "subject_icon",
  "showcase_slot", "name_style", "bookshelf", "companion", "highlighter", "avatar",
  "bookmark", "banner", "theme", "stats_card", "frame", "title",
];

export function getCosmeticLabel(key?: string | null): string {
  if (!key) return "";
  const slot = CATALOG_SLOTS.find((candidate) => key.startsWith(`catalog_${candidate}_`));
  const label = slot ? key.slice(`catalog_${slot}_`.length) : key;
  return label.replace(/_animated$/i, "").replace(/_/g, " ").replace(/\b\w/g, (letter) => letter.toUpperCase());
}
