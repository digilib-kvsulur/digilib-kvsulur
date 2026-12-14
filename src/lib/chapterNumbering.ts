/**
 * Canonical chapter numbers for the built-in curriculum.
 *
 * The Class 11 Computer Science content batch was authored as 10 chapters
 * (no "Functions"), so its stored numbers drift from the official NCERT list
 * after chapter 6. Never fall back to an array index: use the official number
 * or leave the chapter unnumbered (e.g. "General Resources").
 */

const CLASS_11_CS_ALIASES: Record<string, number> = {
  "computer system": 1,
  "encoding schemes and number system": 2,
  "encoding schemes & number system": 2,
  "emerging trends": 3,
  "introduction to problem solving": 4,
  "getting started with python": 5,
  "conditional statements and iterative constructs": 6,
  "conditional statements and loops": 6,
  "flow of control": 6,
  functions: 7,
  strings: 8,
  lists: 9,
  "tuples and dictionaries": 10,
  "societal impact": 11,
  "societal impacts": 11,
};

export function normalizeChapterKey(title: string) {
  return (title || "")
    .toLowerCase()
    .replace(/^(chapter|unit|lesson)\s*\d+\s*[–—\-:.)]?\s*/i, "")
    .replace(/\s+/g, " ")
    .trim();
}

export function isGeneralResources(title: string) {
  return normalizeChapterKey(title) === "general resources";
}

function explicitChapterNumber(title: string) {
  const match = (title || "").match(/^(?:chapter|unit|lesson)\s*(\d+)\b/i);
  return match ? Number(match[1]) : null;
}

export function resolveChapterNumber(
  subject: string | null | undefined,
  title: string,
  storedNumber?: number | null,
): number | null {
  if (isGeneralResources(title)) return null;

  const explicit = explicitChapterNumber(title);
  if (explicit) return explicit;

  const key = normalizeChapterKey(title);
  if ((subject || "").toLowerCase().includes("computer science")) {
    const canonical = CLASS_11_CS_ALIASES[key];
    if (canonical) return canonical;
  }

  if (storedNumber && storedNumber > 0) return storedNumber;
  return null;
}

export function chapterSortOrder(
  subject: string | null | undefined,
  title: string,
  storedNumber?: number | null,
) {
  if (isGeneralResources(title)) return Number.MAX_SAFE_INTEGER;
  const resolved = resolveChapterNumber(subject, title, storedNumber);
  return resolved ?? Number.MAX_SAFE_INTEGER - 1;
}
