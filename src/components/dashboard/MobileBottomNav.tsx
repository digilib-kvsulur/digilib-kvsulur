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

export default function MobileBottomNav({ activeTab, onTabChange, onOpenMenu, showVacationCenter }: MobileBottomNavProps) {
  const tabs = showVacationCenter ? vacationPrimaryTabs : primaryTabs;
  const isPrimaryActive = tabs.some((t) => t.id === activeTab);

  return (
    <nav className="fixed bottom-0 left-0 right-0 z-[var(--z-nav)] border-t border-border/70 bg-card/95 pb-[var(--safe-bottom)] shadow-[0_-8px_30px_-12px_rgba(15,23,42,0.18)] backdrop-blur-xl lg:hidden">
      <div className="grid h-[var(--bottom-nav-h)] grid-cols-5">
        {tabs.map((item) => {
          const active = activeTab === item.id;
          if (item.center) {
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onTabChange(item.id)}
                className="group relative mx-0.5 flex flex-col items-center justify-center gap-0.5 rounded-2xl text-[10px] font-semibold transition-all duration-300 active:scale-95"
              >
                <div className="h-5 w-5" aria-hidden="true" />
                <div className="pointer-events-none absolute -top-3.5 left-1/2 flex -translate-x-1/2 items-center justify-center">
                  <span
                    className={`flex h-12 w-12 items-center justify-center rounded-full border-4 border-card shadow-lg transition-all duration-300 group-active:scale-90 ${
                      active ? "scale-105 bg-amber-600 text-white shadow-amber-500/30" : "bg-amber-500 text-white group-hover:bg-amber-600"
                    }`}
                  >
                    <item.icon className="h-6 w-6" />
                  </span>
                </div>
                <span
                  className={`max-w-[62px] text-center text-[10.5px] leading-[12px] transition-colors duration-200 ${
                    active ? "font-bold text-amber-700 dark:text-amber-300" : "text-muted-foreground"
                  }`}
                >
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
              className={`group relative mx-0.5 flex flex-col items-center justify-center gap-0.5 rounded-2xl text-[10px] font-semibold transition-all duration-300 active:scale-95 ${
                active ? "text-primary" : "text-muted-foreground hover:bg-muted/60 hover:text-foreground"
              }`}
            >
              <span
                className={`absolute inset-x-4 top-1 h-8 rounded-full bg-primary/10 transition-all duration-300 ${
                  active ? "scale-100 opacity-100" : "scale-75 opacity-0"
                }`}
                aria-hidden="true"
              />
              <item.icon
                className={`relative h-5 w-5 transition-all duration-300 ${
                  active ? "-translate-y-0.5 scale-110 text-primary" : "group-hover:-translate-y-0.5"
                }`}
              />
              <span className="relative max-w-[62px] text-center text-[10.5px] leading-[12px]">{item.label}</span>
              <span
                className={`absolute bottom-1 h-1 w-1 rounded-full bg-primary transition-all duration-300 ${
                  active ? "scale-100 opacity-100" : "scale-0 opacity-0"
                }`}
                aria-hidden="true"
              />
            </button>
          );
        })}
        <button
          type="button"
          onClick={onOpenMenu}
          className={`group relative mx-0.5 flex flex-col items-center justify-center gap-0.5 rounded-2xl text-[10px] font-semibold transition-all duration-300 active:scale-95 ${
            !isPrimaryActive ? "text-primary" : "text-muted-foreground hover:bg-muted/60 hover:text-foreground"
          }`}
        >
          <span
            className={`absolute inset-x-4 top-1 h-8 rounded-full bg-primary/10 transition-all duration-300 ${
              !isPrimaryActive ? "scale-100 opacity-100" : "scale-75 opacity-0"
            }`}
            aria-hidden="true"
          />
          <Menu
            className={`relative h-5 w-5 transition-all duration-300 ${
              !isPrimaryActive ? "-translate-y-0.5 scale-110" : "group-hover:-translate-y-0.5"
            }`}
          />
          <span>More</span>
          <span
            className={`absolute bottom-1 h-1 w-1 rounded-full bg-primary transition-all duration-300 ${
              !isPrimaryActive ? "scale-100 opacity-100" : "scale-0 opacity-0"
            }`}
            aria-hidden="true"
          />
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
