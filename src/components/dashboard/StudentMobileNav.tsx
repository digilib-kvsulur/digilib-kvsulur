import { useEffect, useMemo, useState } from "react";
import { ArrowRight, ChevronDown, LogOut, Search, X } from "lucide-react";
import { Sheet, SheetContent, SheetDescription, SheetTitle } from "@/components/ui/sheet";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { PWAControls } from "@/components/PWAControls";
import { RotationalWinnerBadge } from "@/components/rewards/RotationalWinnerBadge";
import { getAvatarUrl } from "@/lib/utils";

type NavItem = { id: string; label: string; icon: React.ElementType };
type NavSection = { title: string; items: NavItem[] };

interface StudentMobileNavProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  origin?: "top" | "bottom";
  activeTab: string;
  sections: NavSection[];
  onSelect: (id: string) => void;
  onLogout: () => void;
  user: any;
  schoolName?: string;
  schoolTagline?: string;
}

export default function StudentMobileNav({
  open,
  onOpenChange,
  origin = "top",
  activeTab,
  sections,
  onSelect,
  onLogout,
  user,
  schoolName,
  schoolTagline,
}: StudentMobileNavProps) {
  const [query, setQuery] = useState("");
  const [collapsed, setCollapsed] = useState<Record<string, boolean>>({});

  useEffect(() => {
    if (!open) setQuery("");
  }, [open]);

  // Lock the dashboard scroller while the full-screen drawer is open.
  // Hardware/browser back button closing is coordinated by StudentDashboard's useBackHandler.
  useEffect(() => {
    if (!open) return;
    const scroller = document.querySelector<HTMLElement>("[data-dashboard-scroll]");
    const previousOverflow = scroller?.style.overflow;
    if (scroller) scroller.style.overflow = "hidden";
    document.body.style.overflow = "hidden";

    return () => {
      if (scroller) scroller.style.overflow = previousOverflow || "";
      document.body.style.overflow = "";
    };
  }, [open]);

  const filteredSections = useMemo(() => {
    const term = query.trim().toLowerCase();
    if (!term) return sections;
    return sections
      .map((section) => ({
        ...section,
        items: section.items.filter((item) => item.label.toLowerCase().includes(term)),
      }))
      .filter((section) => section.items.length > 0);
  }, [query, sections]);

  const totalResults = filteredSections.reduce((sum, section) => sum + section.items.length, 0);
  const initials = `${user?.first_name?.[0] || ""}${user?.last_name?.[0] || ""}`.trim() || "S";

  const fromBottom = origin === "bottom";

  return (
    <Sheet open={open} onOpenChange={onOpenChange}>
      <SheetContent
        side={fromBottom ? "bottom" : "top"}
        hideCloseButton
        className="inset-0 z-[var(--z-drawer)] flex h-[100dvh] w-screen max-w-none flex-col gap-0 rounded-none border-0 bg-background p-0 data-[state=open]:duration-300 data-[state=closed]:duration-200"
      >
        <SheetTitle className="sr-only">DLMS menu</SheetTitle>
        <SheetDescription className="sr-only">Open any library app, study area, reward, or profile screen.</SheetDescription>

        <header className="flex h-14 shrink-0 items-center justify-between gap-2 border-b border-border/70 bg-card px-3 pt-[env(safe-area-inset-top)]">
          <div className="flex min-w-0 items-center gap-2.5">
            {!fromBottom && (
              <button
                type="button"
                onClick={() => onOpenChange(false)}
                className="grid h-11 w-11 shrink-0 place-items-center rounded-xl text-foreground transition-colors hover:bg-muted active:scale-95"
                aria-label="Close menu"
              >
                <X className="h-5 w-5" />
              </button>
            )}
            <div className="flex shrink-0 items-center -space-x-2">
              <div className="grid h-8 w-8 place-items-center overflow-hidden rounded-full border border-border bg-slate-50 shadow-sm">
                <img src="/logos/pm-shri.png" alt="" className="h-full w-full object-contain p-1" />
              </div>
              <div className="grid h-8 w-8 place-items-center overflow-hidden rounded-full border border-border bg-slate-50 shadow-sm">
                <img src="/logos/kv-square.png" alt="" className="h-full w-full object-contain p-1" />
              </div>
            </div>
            <div className="min-w-0">
              <h2 className="truncate text-sm font-black tracking-tight text-foreground">{schoolName || "DLMS KV Sulur"}</h2>
              <p className="truncate text-[11px] text-muted-foreground">{schoolTagline || "Digital Library Management System"}</p>
            </div>
          </div>
          {!fromBottom && (
            <Button
              variant="outline"
              size="sm"
              className="h-10 shrink-0 rounded-xl px-3 text-xs font-bold"
              onClick={() => {
                onOpenChange(false);
                onLogout();
              }}
            >
              <LogOut className="mr-1.5 h-3.5 w-3.5" /> Log out
            </Button>
          )}
        </header>

        <div className="min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 pb-6 pt-4 [scrollbar-gutter:stable]">
          <button
            type="button"
            onClick={() => {
              onSelect("profile");
              onOpenChange(false);
            }}
            className="mb-4 flex w-full items-center gap-3 rounded-2xl border border-border/70 bg-gradient-to-r from-indigo-500/10 via-card to-card p-3.5 text-left transition-all duration-200 hover:border-primary/30 hover:shadow-sm active:scale-[0.99]"
          >
            <span className="grid h-12 w-12 shrink-0 place-items-center overflow-hidden rounded-2xl gradient-primary text-sm font-black text-white">
              {user?.avatar_url ? (
                <img src={getAvatarUrl(user.avatar_url)} alt="" className="h-full w-full object-cover" />
              ) : (
                initials
              )}
            </span>
            <span className="min-w-0 flex-1">
              <span className="flex flex-wrap items-center gap-1.5">
                <span className="text-sm font-bold leading-snug text-foreground break-words">
                  {`${user?.first_name || ""} ${user?.last_name || ""}`.trim() || "Student"}
                </span>
                <RotationalWinnerBadge userId={user?.id} size="xs" />
              </span>
              <span className="mt-0.5 block text-xs text-muted-foreground break-words">
                {user?.student_class ? `Class ${user.student_class}` : "Student"}
                {user?.admission_number ? ` · ADM #${user.admission_number}` : ""}
              </span>
            </span>
            <span className="flex shrink-0 items-center gap-1 rounded-full bg-card px-2.5 py-1.5 text-xs font-bold text-primary shadow-xs">
              Profile <ArrowRight className="h-3.5 w-3.5" />
            </span>
          </button>

          <div className="sticky top-0 z-10 -mx-1 mb-4 bg-background/95 px-1 pb-2 pt-0.5 backdrop-blur">
            <div className="relative">
              <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={query}
                onChange={(event) => setQuery(event.target.value)}
                placeholder="Search apps, study, rewards…"
                aria-label="Search menu"
                className="h-11 rounded-2xl border-border/70 bg-card pl-10 pr-10 text-sm shadow-none"
              />
              {query && (
                <button
                  type="button"
                  onClick={() => setQuery("")}
                  className="absolute right-1.5 top-1/2 grid h-8 w-8 -translate-y-1/2 place-items-center rounded-xl text-muted-foreground hover:bg-muted"
                  aria-label="Clear search"
                >
                  <X className="h-4 w-4" />
                </button>
              )}
            </div>
          </div>

          {query && (
            <p className="mb-3 px-1 text-[11px] font-semibold text-muted-foreground">
              {totalResults} {totalResults === 1 ? "result" : "results"}
            </p>
          )}

          <div className="space-y-5">
            {filteredSections.map((section, sectionIndex) => (
              <section key={section.title} aria-label={section.title}>
                <button
                  type="button"
                  onClick={() => setCollapsed((current) => ({ ...current, [section.title]: !current[section.title] }))}
                  aria-expanded={query ? true : !collapsed[section.title]}
                  className="mb-2 flex min-h-11 w-full items-center gap-2 rounded-lg px-1 text-left"
                >
                  <span className="text-[11px] font-black uppercase tracking-[0.16em] text-muted-foreground/90">
                    {section.title}
                  </span>
                  <span className="h-px flex-1 bg-border/60" />
                  <ChevronDown className={`h-4 w-4 text-muted-foreground transition-transform ${!query && collapsed[section.title] ? "-rotate-90" : ""}`} />
                </button>
                <div className={`grid grid-cols-2 gap-2.5 sm:grid-cols-3 ${!query && collapsed[section.title] ? "hidden" : ""}`}>
                  {section.items.map((item, itemIndex) => {
                    const active = activeTab === item.id;
                    const Icon = item.icon;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => {
                          onSelect(item.id);
                          onOpenChange(false);
                        }}
                        className={`mobile-nav-tile group flex min-h-[82px] flex-col items-center justify-center gap-2 rounded-2xl border px-3 py-3 text-center transition-all duration-200 active:scale-95 ${
                          active
                            ? "border-primary/35 bg-gradient-to-b from-primary/12 via-primary/5 to-card text-primary shadow-sm"
                            : "border-border/70 bg-card text-foreground hover:border-primary/25 hover:bg-muted/40 hover:shadow-sm"
                        }`}
                        style={{ animationDelay: `${Math.min(sectionIndex * 40 + itemIndex * 28, 360)}ms` }}
                      >
                        <span
                          className={`grid h-10 w-10 place-items-center rounded-xl transition-all duration-200 ${
                            active
                              ? "gradient-primary text-white shadow-md shadow-primary/20"
                              : "bg-muted text-muted-foreground group-hover:bg-primary/10 group-hover:text-primary"
                          }`}
                        >
                          <Icon className="h-5 w-5" />
                        </span>
                        <span className="w-full text-xs font-semibold leading-snug">
                          {item.label}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </section>
            ))}
          </div>

          {query && totalResults === 0 && (
            <div className="mt-8 rounded-2xl border border-dashed border-border px-4 py-8 text-center">
              <p className="text-sm font-semibold text-foreground">No matching app</p>
              <p className="mt-1 text-xs text-muted-foreground">Try “study”, “quiz”, or “profile”.</p>
            </div>
          )}
        </div>

        {fromBottom ? (
          <footer className="shrink-0 border-t border-border/70 bg-card pb-[var(--safe-bottom)]">
            <div className="grid h-[var(--bottom-nav-h)] grid-cols-5 items-center px-2">
              <div className="col-span-2 min-w-0 pr-1">
                <PWAControls userId={user?.id} showText />
              </div>
              <div className="col-span-2 flex justify-end pr-1">
                <Button
                  variant="outline"
                  size="sm"
                  className="h-11 w-full max-w-[136px] rounded-xl px-3 text-xs font-bold"
                  onClick={() => {
                    onOpenChange(false);
                    onLogout();
                  }}
                >
                  <LogOut className="mr-1.5 h-4 w-4" /> Log out
                </Button>
              </div>
              <div className="col-span-1 flex items-center justify-center">
                <button
                  type="button"
                  onClick={() => onOpenChange(false)}
                  className="flex h-12 w-12 flex-col items-center justify-center gap-0.5 rounded-2xl bg-primary/10 text-primary transition-transform hover:bg-primary/15 active:scale-95"
                  aria-label="Close menu"
                >
                  <X className="h-5 w-5" />
                  <span className="text-[10px] font-bold leading-none">Close</span>
                </button>
              </div>
            </div>
          </footer>
        ) : (
          <footer className="shrink-0 border-t border-border/70 bg-card px-4 pb-[max(0.85rem,var(--safe-bottom))] pt-3">
            <div className="flex items-center gap-3">
              <div className="min-w-0 flex-1">
                <PWAControls userId={user?.id} showText />
              </div>
              <Button
                variant="outline"
                size="sm"
                className="h-11 shrink-0 rounded-xl px-4 text-xs font-bold"
                onClick={() => {
                  onOpenChange(false);
                  onLogout();
                }}
              >
                <LogOut className="mr-1.5 h-4 w-4" /> Log out
              </Button>
            </div>
          </footer>
        )}
      </SheetContent>
    </Sheet>
  );
}
