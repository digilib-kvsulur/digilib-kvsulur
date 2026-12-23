export const CLASS_6_TO_10 = new Set(["6", "7", "8", "9", "10"]);

export const ALLOWED_SUBJECTS_6_10 = [
  "Mathematics",
  "Science",
  "Social Science",
  "Hindi",
  "English",
  "Sanskrit",
  "AI",
] as const;

export type CanonicalSubject6to10 = typeof ALLOWED_SUBJECTS_6_10[number];

export function isClass6to10(classNumber: string | number | null | undefined): boolean {
  const normalized = String(classNumber ?? "").match(/\d+/)?.[0] || "";
  return CLASS_6_TO_10.has(normalized);
}

/**
 * Normalizes a raw subject string from NCERT/study_materials into one of the
 * 7 allowed Class 6–10 subjects (Mathematics, Science, Social Science, Hindi,
 * English, Sanskrit, AI). Returns null if the subject is not allowed.
 */
export function canonicalizeSubject6to10(rawSubject: string | null | undefined): CanonicalSubject6to10 | null {
  const cleaned = (rawSubject || "")
    .replace(/(_Part\d+| Part \d+)/gi, "")
    .replace(/[_-]+/g, " ")
    .toLowerCase()
    .trim();

  if (!cleaned) return null;

  if (/\b(math|maths|mathematics)\b/.test(cleaned)) return "Mathematics";
  if (/\b(science|vigyan)\b/.test(cleaned) && !/\b(social|computer|political|home|environmental)\b/.test(cleaned)) {
    return "Science";
  }
  if (/\b(sst|social\s*science|social\s*studies|history|geography|civics|economics|democratic\s*politics|our\s*pasts|contemporary\s*india|india\s*and\s*the\s*contemporary)\b/.test(cleaned)) {
    return "Social Science";
  }
  if (/\b(hindi|vasant|sparsh|sanchayan|kshitij|kritika|malhar)\b/.test(cleaned)) return "Hindi";
  if (/\b(english|honeysuckle|honeycomb|honeydew|beehive|first\s*flight|footprints|moments|poorvi|supplementary)\b/.test(cleaned)) {
    return "English";
  }
  if (/\b(sanskrit|ruchira|shemushi|deepakam|abhyaswaan)\b/.test(cleaned)) return "Sanskrit";
  if (/^(ai|artificial\s*intelligence)$/.test(cleaned) || /\b(artificial\s*intelligence|\bai\b)\b/.test(cleaned)) {
    return "AI";
  }

  return null;
}

export function subjectOrderIndex6to10(subject: string): number {
  const idx = ALLOWED_SUBJECTS_6_10.indexOf(subject as CanonicalSubject6to10);
  return idx >= 0 ? idx : 99;
}
