import { useEffect, useMemo, useState } from "react";
import { ExternalLink, FileText, Loader2, ShieldAlert, Sparkles } from "lucide-react";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { formatGoogleDriveUrl } from "@/lib/utils";
import { getStudyMaterialAccessUrl } from "@/lib/studyMaterialAccess";
import QuickAskAiDialog from "./QuickAskAiDialog";

export interface InAppReaderItem {
  title: string;
  url: string;
  subject?: string;
  studentClass?: string | number | null;
  chapterTitle?: string;
}

// These hosts explicitly send X-Frame-Options: SAMEORIGIN, so an iframe can
// never work from the DLMS origin. Show a source card instead of a grey box.
const EMBED_BLOCKED_HOSTS = ["ncert.nic.in", "www.ncert.nic.in", "cbseacademic.nic.in", "www.cbseacademic.nic.in"];

function isEmbedBlocked(url: string) {
  try {
    const host = new URL(url).hostname.toLowerCase();
    return EMBED_BLOCKED_HOSTS.some((blocked) => host === blocked || host.endsWith(`.${blocked}`));
  } catch {
    return false;
  }
}

export default function InAppReaderDialog({
  item,
  onClose,
}: {
  item: InAppReaderItem | null;
  onClose: () => void;
}) {
  const [resolvedUrl, setResolvedUrl] = useState("");
  const [loadingUrl, setLoadingUrl] = useState(false);
  const [frameFailed, setFrameFailed] = useState(false);
  const [askOpen, setAskOpen] = useState(false);

  useEffect(() => {
    let active = true;
    if (!item?.url) {
      setResolvedUrl("");
      setFrameFailed(false);
      return;
    }
    setLoadingUrl(true);
    setFrameFailed(false);
    getStudyMaterialAccessUrl(item.url)
      .then((url) => {
        if (active) setResolvedUrl(formatGoogleDriveUrl(url));
      })
      .catch(() => {
        if (active) setResolvedUrl(formatGoogleDriveUrl(item.url));
      })
      .finally(() => {
        if (active) setLoadingUrl(false);
      });
    return () => { active = false; };
  }, [item]);

  const blocked = useMemo(() => Boolean(resolvedUrl && isEmbedBlocked(resolvedUrl)), [resolvedUrl]);
  const showFallback = Boolean(resolvedUrl && (blocked || frameFailed));

  // A frame that never fires load is almost always a blocked/expired source.
  useEffect(() => {
    if (!resolvedUrl || blocked || frameFailed) return;
    const timer = window.setTimeout(() => setFrameFailed(true), 9000);
    return () => window.clearTimeout(timer);
  }, [resolvedUrl, blocked, frameFailed]);

  return (
    <>
      <Dialog open={!!item} onOpenChange={(open) => { if (!open) onClose(); }}>
        <DialogContent className="flex h-[100dvh] max-h-[100dvh] w-full max-w-5xl flex-col overflow-hidden rounded-none p-0 sm:h-[90vh] sm:max-h-[90vh] sm:rounded-2xl">
          <DialogHeader className="shrink-0 border-b bg-muted/20 p-3 pt-[max(0.75rem,env(safe-area-inset-top))] sm:p-4 sm:pt-4">
            <div className="flex flex-wrap items-center justify-between gap-2 pr-10 sm:pr-8">
              <DialogTitle className="flex min-w-0 items-center gap-2 text-sm font-bold sm:text-base">
                <FileText className="h-4 w-4 shrink-0 text-primary sm:h-5 sm:w-5" />
                <span className="truncate">{item?.title}</span>
              </DialogTitle>
              <div className="flex shrink-0 items-center gap-2">
                <Button
                  type="button"
                  size="sm"
                  onClick={() => setAskOpen(true)}
                  className="h-9 gap-1.5 rounded-lg text-xs font-semibold"
                >
                  <Sparkles className="h-3.5 w-3.5" />
                  <span className="hidden xs:inline">Ask</span> AI
                </Button>
                {resolvedUrl && (
                  <Button asChild size="sm" variant="outline" className="h-9 rounded-lg text-xs">
                    <a href={resolvedUrl} target="_blank" rel="noopener noreferrer">
                      <ExternalLink className="h-3.5 w-3.5 sm:mr-1" />
                      <span className="hidden sm:inline">Open in new tab</span>
                      <span className="sm:hidden">Open</span>
                    </a>
                  </Button>
                )}
              </div>
            </div>
          </DialogHeader>

          <div className="relative h-full min-h-0 w-full flex-1 bg-muted/10">
            {loadingUrl ? (
              <div className="flex h-full items-center justify-center gap-2 text-sm text-muted-foreground">
                <Loader2 className="h-4 w-4 animate-spin" /> Loading inside DLMS…
              </div>
            ) : showFallback ? (
              <div className="flex h-full items-center justify-center p-4">
                <div className="w-full max-w-md rounded-2xl border border-border bg-card p-5 text-center shadow-sm sm:p-7">
                  <div className="mx-auto grid h-14 w-14 place-items-center rounded-2xl bg-amber-500/10 text-amber-600 dark:text-amber-300">
                    <ShieldAlert className="h-7 w-7" />
                  </div>
                  <h2 className="mt-4 text-base font-bold text-foreground sm:text-lg">This source can’t be embedded</h2>
                  <p className="mt-2 text-sm leading-6 text-muted-foreground">
                    {blocked
                      ? "NCERT blocks other websites from framing its PDFs. Open the chapter in a new tab to read the official textbook."
                      : "The PDF did not finish loading. It may require a sign-in or block embedding. Open it in a new tab instead."}
                  </p>
                  <div className="mt-5 flex flex-col gap-2 sm:flex-row sm:justify-center">
                    <Button asChild className="min-h-11 rounded-xl font-bold">
                      <a href={resolvedUrl} target="_blank" rel="noopener noreferrer">
                        <ExternalLink className="mr-2 h-4 w-4" /> Open chapter in new tab
                      </a>
                    </Button>
                    <Button asChild variant="outline" className="min-h-11 rounded-xl font-semibold">
                      <a href={resolvedUrl} download target="_blank" rel="noopener noreferrer">
                        Download PDF
                      </a>
                    </Button>
                  </div>
                  <p className="mt-4 text-[11px] leading-5 text-muted-foreground">
                    Keeping the chapter in a new tab also lets you zoom, search and download it with your browser’s PDF viewer.
                  </p>
                </div>
              </div>
            ) : resolvedUrl ? (
              <iframe
                src={resolvedUrl}
                title={item?.title || "DLMS Reader"}
                className="absolute inset-0 h-full w-full border-0"
                allow="autoplay"
                onLoad={() => setFrameFailed(false)}
                onError={() => setFrameFailed(true)}
              />
            ) : null}
          </div>
        </DialogContent>
      </Dialog>

      <QuickAskAiDialog
        open={askOpen}
        onOpenChange={setAskOpen}
        studentClass={item?.studentClass}
        subject={item?.subject}
        chapterTitle={item?.chapterTitle || item?.title}
      />
    </>
  );
}
