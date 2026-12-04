import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import remarkMath from "remark-math";
import rehypeKatex from "rehype-katex";
import "katex/dist/katex.min.css";

export default function MarkdownBlock({ children, className = "" }: { children: string; className?: string }) {
  return (
    <div className={`prose prose-sm max-w-none break-words prose-headings:font-extrabold prose-headings:tracking-tight prose-h2:text-violet-700 prose-h3:text-indigo-700 prose-a:font-semibold prose-a:text-cyan-700 prose-strong:text-fuchsia-700 prose-blockquote:rounded-r-xl prose-blockquote:border-violet-400 prose-blockquote:bg-violet-50/80 prose-blockquote:px-4 prose-blockquote:py-1 prose-code:rounded prose-code:bg-amber-100 prose-code:px-1 prose-code:text-amber-900 marker:text-violet-500 dark:prose-invert dark:prose-h2:text-violet-300 dark:prose-h3:text-indigo-300 dark:prose-a:text-cyan-300 dark:prose-strong:text-fuchsia-300 dark:prose-blockquote:bg-violet-950/30 dark:prose-code:bg-amber-950/50 dark:prose-code:text-amber-200 reading-content ${className}`}>
      <ReactMarkdown remarkPlugins={[remarkGfm, remarkMath]} rehypePlugins={[rehypeKatex]}>{children}</ReactMarkdown>
    </div>
  );
}
