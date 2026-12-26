// @ts-nocheck
import { lazy, Suspense, useEffect, useState, ReactNode } from "react";
import { Toaster as Sonner } from "@/components/ui/sonner";
import { Analytics } from '@vercel/analytics/react';

import { TooltipProvider } from "@/components/ui/tooltip";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { BrowserRouter, HashRouter, Routes, Route, Navigate, useLocation } from "react-router-dom";
import ProtectedRoute from "@/components/auth/ProtectedRoute";
import { recoverInvalidAuthSession } from "@/lib/authCleanup";
import { supabase } from "@/integrations/supabase/client";

import { Button } from "@/components/ui/button";
import { X, DownloadCloud } from "lucide-react";
import DeveloperMessagePopup from "@/components/global/DeveloperMessagePopup";
import { Seo } from "@/components/seo/Seo";
import { GlobalNotificationsProvider } from "@/components/global/GlobalNotificationsProvider";
import { CommandPalette } from "@/components/global/CommandPalette";
import DomainMigrationBanner from "@/components/global/DomainMigrationBanner";
import MigrationInstallGuide from "@/components/global/MigrationInstallGuide";
import XpBoostTimer from "@/components/global/XpBoostTimer";
import { LibraryLoader, GlobalLibraryLoaderOverlay } from "@/components/global/LibraryLoader";

// Lean Cache Memory Configuration: 5-minute data freshness, 30-minute memory retention,
// preventing unnecessary repeated queries to Supabase when switching tabs or navigating.
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 1000 * 60 * 5,
      gcTime: 1000 * 60 * 30,
      refetchOnWindowFocus: false,
      refetchOnReconnect: false,
      retry: 1,
    },
  },
});
const Login = lazy(() => import("./pages/Login"));
const Index = lazy(() => import("./pages/Index"));
const Register = lazy(() => import("./pages/Register"));
const Catalog = lazy(() => import("./pages/Catalog"));
const StudentDashboard = lazy(() => import("./pages/StudentDashboard"));
const AdminDashboard = lazy(() => import("./pages/AdminDashboard"));
const BookDetails = lazy(() => import("./pages/BookDetails"));
const NotFound = lazy(() => import("./pages/NotFound"));
const ResetPassword = lazy(() => import("./pages/ResetPassword"));
const EmailTrackingRedirect = lazy(() => import("./pages/EmailTrackingRedirect"));
const Support = lazy(() => import("./pages/Support"));
const TeacherDashboard = lazy(() => import("./pages/TeacherDashboard"));
const PointsHistory = lazy(() => import("./pages/PointsHistory"));
const StudentPortfolio = lazy(() => import("./pages/StudentPortfolio"));

const Feedback = lazy(() => import("./pages/Feedback"));
const Download = lazy(() => import("./pages/Download"));
const Maintenance = lazy(() => import("./pages/Maintenance"));
const PlatformPause = lazy(() => import("./pages/PlatformPause"));
const SuperAdminPage = lazy(() => import("./pages/SuperAdminPage"));
const OnboardingWizard = lazy(() => import("./pages/OnboardingWizard"));
const SuspendedPage = lazy(() => import("./pages/SuspendedPage"));
const InvitePage = lazy(() => import("./pages/InvitePage"));

import { TenantProvider } from "@/context/TenantContext";
import SuperAdminGuard from "@/components/auth/SuperAdminGuard";
import SetupRedirectGuard from "@/components/auth/SetupRedirectGuard";
import ErrorBoundary from "@/components/global/ErrorBoundary";

const STUDENT_ROLES = ["student"] as const;
const ADMIN_ROLES = ["admin"] as const;
const TEACHER_ROLES = ["teacher", "admin"] as const;
const POINT_HISTORY_ROLES = ["student", "teacher", "admin"] as const;

import { isMaintenanceActive, getMaintenanceRemainingMs } from "@/config/maintenanceConfig";
import { isPauseActive, getPauseRemainingMs } from "@/config/pauseConfig";

const PageLoader = () => {
  const [show, setShow] = useState(false);
  useEffect(() => {
    const timer = setTimeout(() => setShow(true), 150);
    return () => clearTimeout(timer);
  }, []);

  if (!show) return null;

  return <LibraryLoader fullScreen={true} />;
};

import { SplashScreen } from "@/components/global/SplashScreen";
import UpdateBanner from "@/components/global/UpdateBanner";

const isNative = navigator.userAgent.toLowerCase().includes('electron') || (window as any).Capacitor?.isNativePlatform?.();

const awardPwaInstall = async () => {
  try {
    const { data: { session } } = await supabase.auth.getSession();
    if (!session) {
      localStorage.setItem("pwa_install_pending_award", "1");
      return;
    }
    const { data, error } = await supabase.rpc("award_pwa_install");
    if (error) return;
    const row: any = Array.isArray(data) ? data[0] : data;
    localStorage.removeItem("pwa_install_pending_award");
    if (row?.points_awarded > 0) {
      const { toast } = await import("sonner");
      toast.success(`+${row.points_awarded} XP for installing the app!`);
    }
  } catch {
    /* ignore */
  }
};

const isStandalone = () =>
  window.matchMedia?.("(display-mode: standalone)")?.matches || (navigator as any).standalone === true;

const PWAInstallBanner = () => {
  const [prompt, setPrompt] = useState<any>(() => (window as any).__pwaInstallPrompt || null);
  const [dismissed, setDismissed] = useState(() => !!localStorage.getItem("pwa_install_dismissed"));

  useEffect(() => {
    const handler = (e: Event) => {
      e.preventDefault();
      setPrompt(e);
    };
    const onCustomReady = (e: CustomEvent) => {
      setPrompt(e.detail);
    };
    const installed = () => {
      localStorage.setItem("pwa_install_dismissed", "1");
      setPrompt(null);
      void awardPwaInstall();
    };
    window.addEventListener("beforeinstallprompt", handler as any);
    window.addEventListener("pwa-install-ready" as any, onCustomReady as any);
    window.addEventListener("appinstalled", installed);
    // Already-installed users (or pending award from a signed-out install)
    if (isStandalone() || localStorage.getItem("pwa_install_pending_award")) void awardPwaInstall();
    return () => {
      window.removeEventListener("beforeinstallprompt", handler as any);
      window.removeEventListener("pwa-install-ready" as any, onCustomReady as any);
      window.removeEventListener("appinstalled", installed);
    };
  }, []);

  if (!prompt || dismissed || isNative) return null;

  const install = () => {
    prompt.prompt();
    prompt.userChoice.then((choice: any) => {
      setPrompt(null);
      localStorage.setItem("pwa_install_dismissed", "1");
      if (choice?.outcome === "accepted") void awardPwaInstall();
    });
  };

  const dismiss = () => {
    localStorage.setItem("pwa_install_dismissed", "1");
    setDismissed(true);
  };

  return (
    <div className="fixed bottom-[calc(var(--bottom-nav-h)+var(--safe-bottom)+12px)] left-3 right-3 sm:right-auto sm:max-w-sm lg:bottom-4 lg:left-[17rem] z-[34] animate-in fade-in slide-in-from-bottom-4 duration-300">
      <div className="bg-card border border-border rounded-xl shadow-lg p-3.5 flex items-center gap-3">
        <DownloadCloud className="h-8 w-8 text-primary shrink-0" />
        <div className="flex-1 min-w-0">
          <p className="text-sm font-semibold">Install DigiLib App</p>
          <p className="text-xs text-muted-foreground">Add to home screen and earn 500 XP</p>
        </div>
        <div className="flex gap-1 shrink-0">
          <Button size="sm" onClick={install} className="text-xs h-8 gradient-primary border-0">Install</Button>
          <Button size="icon" variant="ghost" className="h-8 w-8" onClick={dismiss}><X className="h-3.5 w-3.5" /></Button>
        </div>
      </div>
    </div>
  );
};

const AppRouter = isNative ? HashRouter : BrowserRouter;

const DashboardRedirect = ({ isPaused }: { isPaused?: boolean }) => {
  const [redirectTo, setRedirectTo] = useState<string | null>(null);
  const location = useLocation();

  useEffect(() => {
    let mounted = true;
    const search = location.search || "";

    // Check cached profile first for instant routing and offline support
    try {
      const cached = localStorage.getItem("dlms_user_profile");
      if (cached) {
        const parsed = JSON.parse(cached);
        if (parsed?.role) {
          if (parsed.role === "admin") setRedirectTo(`/admin-dashboard${search}`);
          else if (isPaused) setRedirectTo(`/${search}`);
          else if (parsed.role === "teacher") setRedirectTo(`/teacher-dashboard${search}`);
          else setRedirectTo(`/student-dashboard${search}`);
          return;
        }
      }
    } catch {}

    supabase.auth.getSession()
      .then(({ data: { session } }) => {
        if (!mounted) return;
        if (session) {
          supabase.from("profiles").select("role").eq("id", session.user.id).single()
            .then(({ data }) => {
              if (!mounted) return;
              if (data?.role === "admin") setRedirectTo(`/admin-dashboard${search}`);
              else if (isPaused) setRedirectTo(`/${search}`);
              else if (data?.role === "teacher") setRedirectTo(`/teacher-dashboard${search}`);
              else setRedirectTo(`/student-dashboard${search}`);
            })
            .catch(() => {
              // Profile fetch failed — fall back to student dashboard
              if (mounted) setRedirectTo(isPaused ? `/${search}` : `/student-dashboard${search}`);
            });
        } else {
          const hasStoredToken = typeof window !== "undefined" && Object.keys(window.localStorage || {}).some(
            (k) => k.startsWith("sb-") && k.endsWith("-auth-token")
          );
          if (!hasStoredToken) {
            setRedirectTo(isPaused ? `/${search}` : `/login${search ? `?redirect=${encodeURIComponent(location.pathname + search)}` : ""}`);
          } else {
            setRedirectTo(isPaused ? `/${search}` : `/student-dashboard${search}`);
          }
        }
      })
      .catch(() => {
        if (mounted) setRedirectTo(isPaused ? `/${search}` : `/student-dashboard${search}`);
      });
    return () => { mounted = false; };
  }, [location.search, location.pathname, isPaused]);

  if (!redirectTo) return <PageLoader />;
  return <Navigate to={redirectTo} replace />;
};

const RootRoute = ({ isPaused }: { isPaused?: boolean }) => {
  // If platform pause is active, allow admins through to admin-dashboard, everyone else sees PlatformPause
  if (isPaused) {
    try {
      const cached = localStorage.getItem("dlms_user_profile");
      if (cached) {
        const parsed = JSON.parse(cached);
        if (parsed?.role === "admin") {
          return <Navigate to="/admin-dashboard" replace />;
        }
      }
    } catch {}
    return (
      <Suspense fallback={<PageLoader />}>
        <PlatformPause />
      </Suspense>
    );
  }
  // If running in PWA standalone or Native app, check if logged in for instant direct dashboard routing
  const isPWAOrNative = typeof window !== "undefined" && (
    window.matchMedia?.("(display-mode: standalone)")?.matches ||
    (navigator as any)?.standalone === true ||
    navigator.userAgent.toLowerCase().includes("electron") ||
    !!(window as any).Capacitor?.isNativePlatform?.() ||
    document.referrer.includes("android-app://")
  );

  if (isPWAOrNative && typeof window !== "undefined") {
    try {
      const hasStoredToken = Object.keys(window.localStorage || {}).some(
        (k) => k.startsWith("sb-") && k.endsWith("-auth-token")
      );
      const cached = localStorage.getItem("dlms_user_profile");

      if (hasStoredToken || cached) {
        let target = "/student-dashboard";
        if (cached) {
          const parsed = JSON.parse(cached);
          if (parsed?.role === "admin") target = "/admin-dashboard";
          else if (parsed?.role === "teacher") target = "/teacher-dashboard";
          else if (parsed?.role === "student") target = "/student-dashboard";
        }
        // Direct synchronous redirect - 0ms delay, no Index mount, no flashing home page!
        return <Navigate to={target} replace />;
      }
    } catch {}
  }

  return <Index />;
};

const PauseRestrictedRoute = ({
  isPaused,
  children,
}: {
  isPaused?: boolean;
  children: ReactNode;
}) => {
  if (isPaused) {
    return (
      <Suspense fallback={<PageLoader />}>
        <PlatformPause />
      </Suspense>
    );
  }
  return <>{children}</>;
};

import { backNavigation } from "@/lib/backNavigation";

const App = () => {
  const [showSplash, setShowSplash] = useState(isNative); // only show splash in native apps by default
  const [isPaused, setIsPaused] = useState(() => {
    if (typeof window !== "undefined" && (window.location.search.includes("bypass=dlms_dev") || window.location.search.includes("bypass=dlms_pause"))) {
      return false;
    }
    return isPauseActive();
  });
    const [isMaintenance, setIsMaintenance] = useState(() => {
    if (typeof window !== "undefined" && window.location.search.includes("bypass=dlms_dev")) {
      return false;
    }
    return isMaintenanceActive();
  });

  useEffect(() => {
    recoverInvalidAuthSession();
    backNavigation.init();
  }, []);

  // Lift community pause automatically once the window passes
  useEffect(() => {
    if (!isPaused) return;
    const remaining = getPauseRemainingMs();
    if (!Number.isFinite(remaining)) return;
    if (remaining <= 0) { setIsPaused(false); return; }
    const timer = setTimeout(() => setIsPaused(false), remaining);
    return () => clearTimeout(timer);
  }, [isPaused]);

  // Lift maintenance mode automatically once the window passes
  useEffect(() => {
    if (!isMaintenance) return;
    const remaining = getMaintenanceRemainingMs();
    if (remaining <= 0) { setIsMaintenance(false); return; }
    const timer = setTimeout(() => setIsMaintenance(false), remaining);
    return () => clearTimeout(timer);
  }, [isMaintenance]);

  // Check for Android updates after splash clears
  const handleSplashComplete = () => {
    setShowSplash(false);
    import('@/lib/androidUpdater').then(({ checkForAndroidUpdate }) => {
      checkForAndroidUpdate();
    });
  };

  if (showSplash) {
    return <SplashScreen onComplete={handleSplashComplete} />;
  }


  if (isMaintenance) {
    return (
      <Suspense fallback={<PageLoader />}>
        <Maintenance />
      </Suspense>
    );
  }

  return (
    <QueryClientProvider client={queryClient}>
      <TenantProvider>
        <TooltipProvider>
          <DeveloperMessagePopup />
          <Sonner position="top-right" closeButton />
          <Analytics />
          <AppRouter>
            <ErrorBoundary>
              <GlobalLibraryLoaderOverlay />
              <GlobalNotificationsProvider>
                <XpBoostTimer />
                <CommandPalette />
                <Seo />
                {!isPaused && <UpdateBanner />}
                {!isPaused && <PWAInstallBanner />}
                {!isPaused && <DomainMigrationBanner />}
                {!isPaused && <MigrationInstallGuide />}
                <Suspense fallback={<PageLoader />}>
                  <Routes>
                  {/* Standalone Multi-Tenant Routes */}
                  <Route
                    path="/super-admin"
                    element={(
                      <SuperAdminGuard>
                        <SuperAdminPage />
                      </SuperAdminGuard>
                    )}
                  />
                  <Route path="/setup" element={<OnboardingWizard />} />
                  <Route path="/onboard" element={<OnboardingWizard />} />
                  <Route path="/suspended" element={<SuspendedPage />} />

                  {/* Normal DLMS routes wrapped with SetupRedirectGuard */}
                  <Route path="/" element={<SetupRedirectGuard><RootRoute isPaused={isPaused} /></SetupRedirectGuard>} />
                  <Route path="/dashboard" element={<SetupRedirectGuard><DashboardRedirect isPaused={isPaused} /></SetupRedirectGuard>} />
                  <Route path="/community" element={<SetupRedirectGuard><DashboardRedirect isPaused={isPaused} /></SetupRedirectGuard>} />
                  <Route path="/reels" element={<SetupRedirectGuard><DashboardRedirect isPaused={isPaused} /></SetupRedirectGuard>} />
                  <Route path="/login" element={<SetupRedirectGuard><Login /></SetupRedirectGuard>} />
                  <Route path="/register" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><Register /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/catalog" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><Catalog /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/support" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><Support /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/feedback" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><Feedback /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/download" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><Download /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/invite" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><InvitePage /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/invite/:code" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><InvitePage /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/i/:code" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><InvitePage /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route
                    path="/student-dashboard"
                    element={(
                      <SetupRedirectGuard>
                        <PauseRestrictedRoute isPaused={isPaused}>
                          <ProtectedRoute allowedRoles={STUDENT_ROLES}>
                            <StudentDashboard />
                          </ProtectedRoute>
                        </PauseRestrictedRoute>
                      </SetupRedirectGuard>
                    )}
                  />
                  <Route
                    path="/admin-dashboard"
                    element={(
                      <SetupRedirectGuard>
                        <ProtectedRoute allowedRoles={ADMIN_ROLES} requireApproval={false}>
                          <AdminDashboard />
                        </ProtectedRoute>
                      </SetupRedirectGuard>
                    )}
                  />
                  <Route
                    path="/points-history"
                    element={(
                      <SetupRedirectGuard>
                        <PauseRestrictedRoute isPaused={isPaused}>
                        <ProtectedRoute allowedRoles={POINT_HISTORY_ROLES}>
                          <PointsHistory />
                        </ProtectedRoute>
                      </PauseRestrictedRoute>
                      </SetupRedirectGuard>
                    )}
                  />
                  <Route
                    path="/student-portfolio"
                    element={(
                      <SetupRedirectGuard>
                        <PauseRestrictedRoute isPaused={isPaused}>
                          <ProtectedRoute allowedRoles={STUDENT_ROLES}>
                            <Navigate to="/student-dashboard?tab=portfolio" replace />
                          </ProtectedRoute>
                        </PauseRestrictedRoute>
                      </SetupRedirectGuard>
                    )}
                  />
                  <Route path="/portfolio/:username" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><StudentPortfolio embedded={false} /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route
                    path="/teacher-dashboard"
                    element={(
                      <SetupRedirectGuard>
                        <PauseRestrictedRoute isPaused={isPaused}>
                        <ProtectedRoute allowedRoles={TEACHER_ROLES}>
                          <TeacherDashboard />
                        </ProtectedRoute>
                      </PauseRestrictedRoute>
                      </SetupRedirectGuard>
                    )}
                  />
                  <Route path="/book/:id" element={<SetupRedirectGuard><PauseRestrictedRoute isPaused={isPaused}><BookDetails /></PauseRestrictedRoute></SetupRedirectGuard>} />
                  <Route path="/reset-password" element={<SetupRedirectGuard><ResetPassword /></SetupRedirectGuard>} />
                  <Route path="/CL0/*" element={<EmailTrackingRedirect />} />
                  <Route path="/CL1/*" element={<EmailTrackingRedirect />} />
                  <Route path="/cl0/*" element={<EmailTrackingRedirect />} />
                  <Route path="/cl1/*" element={<EmailTrackingRedirect />} />
                  {/* ADD ALL CUSTOM ROUTES ABOVE THE CATCH-ALL "*" ROUTE */}
                  <Route path="*" element={<NotFound />} />
                </Routes>
              </Suspense>
            </GlobalNotificationsProvider>
          </ErrorBoundary>
        </AppRouter>
        </TooltipProvider>
      </TenantProvider>
    </QueryClientProvider>
  );
};

export default App;
