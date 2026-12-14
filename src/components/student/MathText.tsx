import katex from "katex";
import "katex/dist/katex.min.css";
import { fixMojibake } from "@/lib/studyText";

/** Render $inline$ and $$display$$ TeX safely with KaTeX's default non-trusting mode. */
export default function MathText({ text, className = "" }: { text: string; className?: string }) {
  const parts = fixMojibake(text).split(/(\$\$[\s\S]+?\$\$|\$[^$\n]+\$)/g);
  return (
    <span className={className}>
      {parts.map((part, index) => {
        const display = part.startsWith("$$") && part.endsWith("$$");
        const inline = !display && part.startsWith("$") && part.endsWith("$");
        if (!display && !inline) {
          // Do not print whitespace-only fragments above/below a display formula.
          if (!part.trim()) return null;
          return <span key={index} className="whitespace-pre-wrap break-words">{part}</span>;
        }
        const expression = part.slice(display ? 2 : 1, display ? -2 : -1).trim();
        if (!expression) return null;
        const html = katex.renderToString(expression, {
          displayMode: display,
          throwOnError: false,
          strict: "ignore",
          trust: false,
        });
        return (
          <span
            key={index}
            className={
              display
                ? "my-1 block w-full overflow-x-auto overflow-y-hidden py-0.5 text-center [scrollbar-width:thin]"
                : "inline-block max-w-full overflow-x-auto align-middle"
            }
            dangerouslySetInnerHTML={{ __html: html }}
          />
        );
      })}
    </span>
  );
}
