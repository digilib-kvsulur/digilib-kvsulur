const clean = (value: string) => value.toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();

function hasPhrase(text: string, phrase: string) {
  const escaped = phrase.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s+/g, "\\s+");
  return new RegExp(`(?:^|\\s)${escaped}(?:$|\\s)`).test(text);
}

const SUBJECT_ALIASES: Record<string, string[]> = {
  physics: ["physics"],
  chemistry: ["chemistry"],
  mathematics: ["mathematics", "maths", "math"],
  biology: ["biology", "bio"],
  "computer science": ["computer science", "cs"],
  "informatics practices": ["informatics practices", "ip"],
  english: ["english", "eng"],
  accountancy: ["accountancy", "accounts"],
  "business studies": ["business studies", "business"],
  economics: ["economics", "eco"],
  history: ["history"],
  geography: ["geography"],
  "political science": ["political science", "politics"],
  psychology: ["psychology"],
  sociology: ["sociology"],
};

function streamSubjects(stream: string): Set<string> {
  const value = clean(stream);
  const subjects = new Set<string>();
  const add = (...items: string[]) => items.forEach((item) => subjects.add(item));
  const has = (alias: string) => {
    const normalized = clean(alias);
    return new RegExp(`(?:^| )${normalized.replace(/\s+/g, "\\s+")}(?:$| )`).test(value);
  };

  if (value.includes("pcmb")) add("physics", "chemistry", "mathematics", "biology");
  else if (value.includes("pcb")) add("physics", "chemistry", "biology");
  else if (value.includes("pcm")) add("physics", "chemistry", "mathematics");

  if (value.includes("commerce")) add("accountancy", "business studies", "economics");
  if (value.includes("humanities") || value.includes("arts")) {
    add("history", "geography", "political science", "economics", "psychology", "sociology");
  }

  if (has("computer science") || has("cs")) add("computer science");
  if (has("informatics practices") || has("ip")) add("informatics practices");
  if (has("math") || has("maths") || has("mathematics")) add("mathematics");
  if (has("biology") || has("bio")) add("biology");
  if (has("physics")) add("physics");
  if (has("chemistry")) add("chemistry");
  if (has("english") || has("eng")) add("english");
  if (has("accountancy") || has("accounts")) add("accountancy");
  if (has("business studies") || has("business")) add("business studies");
  if (has("economics") || has("eco")) add("economics");
  if (has("history")) add("history");
  if (has("geography")) add("geography");
  if (has("political science") || has("politics")) add("political science");
  if (has("psychology")) add("psychology");
  if (has("sociology")) add("sociology");

  return subjects;
}

export function subjectMatchesStream(subject: string | null | undefined, stream?: string | null): boolean {
  if (!stream?.trim()) return true;
  const name = clean(subject || "");
  if (!name || name === "general") return true;
  const allowed = streamSubjects(stream);
  return Object.entries(SUBJECT_ALIASES).some(([canonical, aliases]) =>
    allowed.has(canonical) && aliases.some((alias) => hasPhrase(name, clean(alias))),
  );
}
