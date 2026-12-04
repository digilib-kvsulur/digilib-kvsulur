import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import remarkMath from "remark-math";
import rehypeKatex from "rehype-katex";

type AnswerSource = { id: string; title: string; source_label?: string; source_url?: string };

function fixTextEncoding(text: string) {
  return text
    .replace(/â€”/g, "—")
    .replace(/â€“/g, "–")
    .replace(/Â·/g, "·")
    .replace(/â€™/g, "’")
    .replace(/â€œ/g, "“")
    .replace(/â€/g, "”");
}

function formatAnswer(text: string) {
  return fixTextEncoding(text)
    .replace(/\\r\\n|\\n|\\r/g, "\n")
    .replace(/\\t/g, "  ")
    .replace(/([^\n])\s+(\d+\.\s+\*\*[^*\n]+\*\*:)/g, "$1\n\n$2")
    .replace(/(^|\n)(\d+)\.\s+\*\*([^*\n]+)\*\*:/g, "$1\n### $2. $3")
    .replace(/\n(?=\s*\*\*[^*\n]+\*\*:)/g, "\n\n");
}

function cleanAnswer(text: string, sources: AnswerSource[]) {
  const sourceNames = new Map(sources.map((source) => [source.id.toLowerCase(), source.title]));
  return formatAnswer(text)
    .split("\n")
    .filter((line) => !/^\s*[-*]?\s*source:\s*[0-9a-f-]{36}\.?\s*$/i.test(line))
    .join("\n")
    .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, (id) => fixTextEncoding(sourceNames.get(id.toLowerCase()) || "DLMS study material"));
}

export function StudyAnswerMarkdown({ text, sources = [], className = "" }: {
  text: string;
  sources?: AnswerSource[];
  className?: string;
}) {
  if (!text.trim()) return null;

  return (
    <div className={`study-answer-content prose prose-sm max-w-none break-words text-foreground marker:text-violet-500 prose-headings:font-extrabold prose-headings:tracking-tight prose-h2:text-violet-700 prose-h3:text-indigo-700 prose-a:font-semibold prose-a:text-cyan-700 prose-strong:text-fuchsia-700 prose-blockquote:rounded-r-xl prose-blockquote:border-violet-400 prose-blockquote:bg-violet-50/80 prose-blockquote:px-4 prose-blockquote:py-1 prose-code:rounded prose-code:bg-amber-100 prose-code:px-1 prose-code:text-amber-900 dark:prose-invert dark:prose-h2:text-violet-300 dark:prose-h3:text-indigo-300 dark:prose-strong:text-fuchsia-300 dark:prose-blockquote:bg-violet-950/30 dark:prose-code:bg-amber-950/50 dark:prose-code:text-amber-200 ${className}`}>
      <ReactMarkdown remarkPlugins={[remarkGfm, remarkMath]} rehypePlugins={[rehypeKatex]}>
        {cleanAnswer(text, sources)}
      </ReactMarkdown>
    </div>
  );
}

export function StudyAnswerSources({ sources }: { sources?: AnswerSource[] }) {
  if (!sources?.length) return null;

  return (
    <section className="space-y-2 border-t pt-3" aria-label="Study sources">
      <h3 className="text-xs font-bold uppercase tracking-wide text-muted-foreground">Study sources</h3>
      <ul className="grid gap-2 sm:grid-cols-2">
        {sources.map((source) => {
          const label = fixTextEncoding(source.source_label ? `${source.title} · ${source.source_label}` : source.title);
          return (
            <li key={source.id} className="min-w-0 rounded-xl border border-cyan-200/70 bg-gradient-to-r from-cyan-50/80 to-indigo-50/80 px-3 py-2 text-xs leading-5 dark:border-cyan-900/50 dark:from-cyan-950/30 dark:to-indigo-950/30">
              <span className="mr-2 inline-flex h-5 w-5 items-center justify-center rounded-full bg-gradient-to-br from-cyan-500 to-indigo-600 font-bold text-white">{sources.indexOf(source) + 1}</span>
              {source.source_url
                ? <a href={source.source_url} target="_blank" rel="noreferrer" className="break-words text-primary underline-offset-2 hover:underline">{label}</a>
                : <span className="break-words">{label}</span>}
            </li>
          );
        })}
      </ul>
    </section>
  );
}
