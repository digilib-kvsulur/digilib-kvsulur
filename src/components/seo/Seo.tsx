import { useEffect } from "react";
import { useLocation } from "react-router-dom";

const PRIMARY_DOMAIN = "https://dlms.kvsulur.in";
const configuredSiteUrl = import.meta.env.VITE_SITE_URL?.replace(/\/$/, "") || PRIMARY_DOMAIN;
const DEFAULT_DESCRIPTION =
  "Official Digital Library Management System (DLMS) for students. Search book catalogue, track reading progress, and access educational resources.";

type PageDetails = {
  title: string;
  description: string;
  index?: boolean;
};

const publicPages: Record<string, PageDetails> = {
  "/": {
    title: "Digital Library & Learning Hub | Official DLMS Portal",
    description: DEFAULT_DESCRIPTION,
  },
  "/catalog": {
    title: "Book Catalogue & Search | Digital Library & Learning Hub",
    description: "Search and browse physical books, CBSE textbooks, reference materials, and literature available in the digital library.",
  },
  "/download": {
    title: "Download Library App (Android & Windows) | Digital Library",
    description: "Download the official Digital Library & Learning Hub mobile app (Android APK) and Windows desktop client for offline access and reading updates.",
  },
  "/support": {
    title: "Library Help & Support Desk | Digital Library & Learning Hub",
    description: "Get immediate help with book issuing, account login, student admission credentials, and library services in the digital library.",
  },
  "/feedback": {
    title: "Feedback & Book Requests | Digital Library & Learning Hub",
    description: "Submit feedback, suggest new book purchases, and help us improve the Digital Library & Learning Hub experience.",
  },
  "/login": {
    title: "Sign In | Digital Library & Learning Hub",
    description: "Sign in to access your student or teacher reading dashboard, quizzes, and book requests.",
    index: false,
  },
  "/register": {
    title: "Create Student Account | Digital Library & Learning Hub",
    description: "Register a new student account for Digital Library & Learning Hub.",
    index: false,
  },
  "/reset-password": {
    title: "Reset Password | Digital Library & Learning Hub",
    description: "Reset your Digital Library & Learning Hub account password.",
    index: false,
  },
  "/dashboard": {
    title: "Dashboard | Digital Library & Learning Hub",
    description: "User dashboard for Digital Library & Learning Hub.",
    index: false,
  },
  "/student-dashboard": {
    title: "Student Dashboard | Digital Library & Learning Hub",
    description: "Access books, quizzes, reading challenges, and streaks.",
    index: false,
  },
  "/admin-dashboard": {
    title: "Admin Dashboard | Digital Library & Learning Hub",
    description: "Library administration, circulation, and user management.",
    index: false,
  },
  "/teacher-dashboard": {
    title: "Teacher Dashboard | Digital Library & Learning Hub",
    description: "Manage class reading activity and student achievements.",
    index: false,
  },
  "/points-history": {
    title: "Points & XP History | Digital Library & Learning Hub",
    description: "View earned library points and reading streak achievements.",
    index: false,
  },
  "/student-portfolio": {
    title: "Student Reading Portfolio | Digital Library & Learning Hub",
    description: "Student reading statistics, digital library card, and badges.",
    index: false,
  },
};

const setMeta = (selector: string, attribute: "name" | "property", key: string, content: string) => {
  let element = document.head.querySelector<HTMLMetaElement>(selector);
  if (!element) {
    element = document.createElement("meta");
    element.setAttribute(attribute, key);
    document.head.appendChild(element);
  }
  element.content = content;
};

export const Seo = () => {
  const { pathname } = useLocation();

  useEffect(() => {
    const details = pathname.startsWith("/book/")
      ? {
          title: "Book Details | Digital Library & Learning Hub",
          description: "View book availability, summaries, and issue details in the digital library.",
        }
      : pathname.startsWith("/portfolio/")
        ? {
            title: "Student Reading Portfolio | Digital Library & Learning Hub",
            description: "Student reading portfolio from Digital Library & Learning Hub.",
            index: false,
          }
        : publicPages[pathname] ?? {
            title: "Page Not Found | Digital Library & Learning Hub",
            description: "The requested page could not be found.",
            index: false,
          };

    // Use primary production domain dlms.kvsulur.in for canonical indexing
    const canonicalBase = configuredSiteUrl.includes("localhost") ? window.location.origin : PRIMARY_DOMAIN;
    const canonicalUrl = new URL(pathname, canonicalBase).href;

    document.title = details.title;
    setMeta('meta[name="description"]', "name", "description", details.description);
    setMeta('meta[name="robots"]', "name", "robots", details.index === false ? "noindex, nofollow" : "index, follow, max-snippet:-1, max-image-preview:large, max-video-preview:-1");
    setMeta('meta[property="og:title"]', "property", "og:title", details.title);
    setMeta('meta[property="og:description"]', "property", "og:description", details.description);
    setMeta('meta[property="og:url"]', "property", "og:url", canonicalUrl);
    setMeta('meta[name="twitter:title"]', "name", "twitter:title", details.title);
    setMeta('meta[name="twitter:description"]', "name", "twitter:description", details.description);

    let canonical = document.head.querySelector<HTMLLinkElement>('link[rel="canonical"]');
    if (!canonical) {
      canonical = document.createElement("link");
      canonical.rel = "canonical";
      document.head.appendChild(canonical);
    }
    canonical.href = canonicalUrl;
  }, [pathname]);

  return null;
};
