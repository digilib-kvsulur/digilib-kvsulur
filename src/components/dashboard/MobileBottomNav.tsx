import {
  Home, BookOpen, FileText, Menu, Brain, User,
  BookCheck, Compass, Timer, Award, Medal, CalendarDays,
  StickyNote, LifeBuoy, MessageSquare, Gamepad2, Sparkles, Palette, Sun,
  Newspaper, Bot, Briefcase, FileBadge, Bug
} from "lucide-react";

type Tab = string;

interface MobileBottomNavProps {
  activeTab: Tab;
  onTabChange: (tab: Tab) => void;
  onOpenMenu: () => void;
  showVacationCenter?: boolean;
}

const primaryTabs: { id: Tab; label: string; icon: React.ElementType; center?: boolean }[] = [
  { id: "overview", label: "Home", icon: Home },
  { id: "study-resources", label: "Study", icon: BookOpen },
  { id: "catalog", label: "Catalog", icon: BookCheck },
  { id: "quizzes", label: "Quizzes", icon: Brain },
];

const vacationPrimaryTabs: { id: Tab; label: string; icon: React.ElementType; center?: boolean }[] = [
  { id: "overview", label: "Home", icon: Home },
  { id: "study-resources", label: "Study", icon: BookOpen },
  { id: "catalog", label: "Catalog", icon: BookCheck },
  { id: "vacation", label: "Vacation", icon: Sun, center: true },
];

const tabBase =
  "group relative mx-0.5 flex flex-col items-center justify-center gap-1 rounded-2xl text-[10.5px] font-semibold leading-none transition-colors duration-200 active:scale-95 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/60";

export default function MobileBottomNav({ activeTab, onTabChange, onOpenMenu, showVacationCenter }: MobileBottomNavProps) {
  const tabs = showVacationCenter ? vacationPrimaryTabs : primaryTabs;
  const isPrimaryActive = tabs.some((t) => t.id === activeTab);

  return (
    <nav
      aria-label="Primary"
      className="fixed inset-x-0 bottom-0 z-[var(--z-nav)] border-t border-border/70 bg-card/95 pb-[var(--safe-bottom)] shadow-[0_-10px_30px_-16px_rgba(15,23,42,0.28)] backdrop-blur-xl lg:hidden"
    >
      <div className="mx-auto grid h-[var(--bottom-nav-h)] max-w-lg grid-cols-5 px-1">
        {tabs.map((item) => {
          const active = activeTab === item.id;
          if (item.center) {
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onTabChange(item.id)}
                aria-current={active ? "page" : undefined}
                className={tabBase}
              >
                <span className="h-8" aria-hidden="true" />
                <span
                  className={`absolute -top-4 left-1/2 grid h-12 w-12 -translate-x-1/2 place-items-center rounded-full border-4 border-card text-white shadow-lg transition-transform duration-200 group-active:scale-90 ${
                    active ? "scale-105 bg-amber-600 shadow-amber-500/30" : "bg-amber-500 group-hover:bg-amber-600"
                  }`}
                >
                  <item.icon className="h-[22px] w-[22px]" strokeWidth={2.2} />
                </span>
                <span className={`relative ${active ? "font-bold text-amber-700 dark:text-amber-300" : "text-muted-foreground"}`}>
                  {item.label}
                </span>
              </button>
            );
          }
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onTabChange(item.id)}
              aria-current={active ? "page" : undefined}
              className={`${tabBase} ${active ? "text-primary" : "text-muted-foreground hover:text-foreground"}`}
            >
              <span
                className={`grid h-8 w-14 place-items-center rounded-full transition-colors duration-200 ${
                  active ? "bg-primary/10" : "bg-transparent group-hover:bg-muted/70"
                }`}
              >
                <item.icon
                  className={`h-5 w-5 transition-transform duration-200 ${active ? "scale-105" : ""}`}
                  strokeWidth={active ? 2.4 : 2}
                />
              </span>
              <span className={active ? "font-bold" : undefined}>{item.label}</span>
            </button>
          );
        })}
        <button
          type="button"
          onClick={onOpenMenu}
          aria-label="Open all sections"
          aria-current={!isPrimaryActive ? "page" : undefined}
          className={`${tabBase} ${!isPrimaryActive ? "text-primary" : "text-muted-foreground hover:text-foreground"}`}
        >
          <span
            className={`grid h-8 w-14 place-items-center rounded-full transition-colors duration-200 ${
              !isPrimaryActive ? "bg-primary/10" : "bg-transparent group-hover:bg-muted/70"
            }`}
          >
            <Menu className={`h-5 w-5 transition-transform duration-200 ${!isPrimaryActive ? "scale-105" : ""}`} strokeWidth={!isPrimaryActive ? 2.4 : 2} />
          </span>
          <span className={!isPrimaryActive ? "font-bold" : undefined}>More</span>
        </button>
      </div>
    </nav>
  );
}


export const mobileNavSections: { title: string; items: { id: Tab; label: string; icon: React.ElementType }[] }[] = [
  {
    title: "Home",
    items: [
      { id: "overview", label: "Overview", icon: Home },
      { id: "portfolio", label: "My Portfolio", icon: FileText },
    ],
  },
  {
    title: "Study",
    items: [
      { id: "study-resources", label: "Study (NCERT & Notes)", icon: BookOpen },
      { id: "skills-lab", label: "Skills Lab", icon: Sparkles },
      { id: "career-hub", label: "Career Hub", icon: Briefcase },
      { id: "doubt-solver", label: "AI Doubt Solver", icon: Bot },
      { id: "notes", label: "My Notes", icon: StickyNote },
    ],
  },
  {
    title: "Library",
    items: [
      { id: "issued", label: "My Books & Issues", icon: BookCheck },
      { id: "catalog", label: "Books Catalog", icon: BookOpen },
      { id: "locator", label: "Library Map", icon: Compass },
      { id: "periodicals", label: "Periodicals", icon: Newspaper },
    ],
  },
  {
    title: "Rewards",
    items: [
      { id: "quizzes", label: "Quizzes", icon: Brain },
      { id: "badges", label: "Badge Cabinet", icon: Award },
      { id: "certificates", label: "Certificates", icon: FileBadge },
      { id: "rankings", label: "Rankings", icon: Medal },
      { id: "events", label: "Events", icon: CalendarDays },
      { id: "vacation", label: "Vacation Campaign", icon: Sun },
      { id: "bounty", label: "Bug Bounty", icon: Bug },
      { id: "games", label: "Games Corner", icon: Gamepad2 },
      { id: "ui-reform", label: "UI Reform", icon: Palette },
    ],
  },
  {
    title: "Profile",
    items: [
      { id: "profile", label: "Profile", icon: User },
      { id: "support", label: "Help & Support", icon: LifeBuoy },
      { id: "feedback", label: "Feedback", icon: MessageSquare },
    ],
  },
];
