/**
 * Study-content text repair.
 *
 * Some legacy rows were imported through a double-encoded UTF-8 path, so
 * punctuation arrives as "Â·", "â€”", "Ã—" and friends. Fix at render time so
 * existing rows look right without waiting for a database migration.
 */
export function fixMojibake(input: string): string {
  if (!input) return "";
  return input
    .replace(/Â·/g, "·")
    .replace(/Â°/g, "°")
    .replace(/Â±/g, "±")
    .replace(/Â²/g, "²")
    .replace(/Â³/g, "³")
    .replace(/Ã—/g, "×")
    .replace(/Ã·/g, "÷")
    .replace(/â€”/g, "—")
    .replace(/â€“/g, "–")
    .replace(/â€™/g, "’")
    .replace(/â€˜/g, "‘")
    .replace(/â€œ/g, "“")
    .replace(/â€/g, "”")
    .replace(/â€¦/g, "…")
    .replace(/âˆ’/g, "−")
    .replace(/â†’/g, "→")
    .replace(/â‰¤/g, "≤")
    .replace(/â‰¥/g, "≥")
    .replace(/Â /g, " ");
}

/** Make plain-text formulas safe for KaTeX. */
export function normalizeFormula(formula: string): string {
  let value = fixMojibake(formula).trim();
  if (!value) return "";

  // "2^10" is valid-looking prose but TeX reads it as 2¹0. Brace multi-digit
  // exponents (and keep existing ^{...} untouched).
  value = value.replace(/\^(\d{2,})/g, "^{$1}");
  value = value.replace(/\^([A-Za-z])(?![A-Za-z{])/g, "^{$1}");

  // Multiplication sign between numbers/units, but never inside identifiers
  // such as "max" or code snippets.
  value = value.replace(/(\d)\s*[xX]\s*(?=\d)/g, "$1 × ");

  return value;
}

/**
 * Convert pipe/tab rows in legacy notes into GFM tables so ReactMarkdown can
 * render real <table> elements instead of one long paragraph.
 */
export function normalizeStudyMarkdown(input: string): string {
  const text = fixMojibake(input || "");
  const lines = text.split(/\r?\n/);
  const out: string[] = [];

  for (let index = 0; index < lines.length; index += 1) {
    const line = lines[index];
    const trimmed = line.trim();

    // Never touch fenced code blocks.
    if (trimmed.startsWith("```")) {
      out.push(line);
      const fence = trimmed.slice(0, 3);
      index += 1;
      while (index < lines.length && !lines[index].trim().startsWith(fence)) {
        out.push(lines[index]);
        index += 1;
      }
      if (index < lines.length) out.push(lines[index]);
      continue;
    }

    const isPipeRow = trimmed.includes("|") && !trimmed.startsWith("|");
    const nextIsPipeRow = index + 1 < lines.length && lines[index + 1].includes("|");
    if (isPipeRow && nextIsPipeRow) {
      const block: string[][] = [];
      let cursor = index;
      while (cursor < lines.length) {
        const candidate = lines[cursor].trim();
        if (!candidate.includes("|") || candidate.startsWith("```")) break;
        const cells = candidate.split("|").map((cell) => cell.trim());
        block.push(cells);
        cursor += 1;
      }
      const columnCount = block[0]?.length || 0;
      const consistent = columnCount >= 2 && block.every((row) => row.length === columnCount && row.every(Boolean));
      if (consistent) {
        const [header, ...rows] = block;
        out.push(`| ${header.join(" | ")} |`);
        out.push(`| ${header.map(() => "---").join(" | ")} |`);
        for (const row of rows) out.push(`| ${row.join(" | ")} |`);
        index = cursor - 1;
        continue;
      }
    }

    out.push(line);
  }

  return out.join("\n");
}
