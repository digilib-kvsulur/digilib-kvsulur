// @ts-nocheck
import { useState, useEffect } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  BookOpen, AlertCircle, ArrowLeft, Star, Eye, EyeOff, Sparkles,
  Shield, Zap, Lock, User, CheckCircle2, HelpCircle, GraduationCap,
  Trophy, Flame, Compass, Rocket
} from "lucide-react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useToast } from "@/hooks/use-toast";
import { supabase } from "@/integrations/supabase/client";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { clearStoredAuthSession, isInvalidRefreshTokenError } from "@/lib/authCleanup";
import { ForgotPasswordView } from "@/components/auth/ForgotPasswordView";
import NotificationEmailDialog from "@/components/auth/NotificationEmailDialog";
import { TurnstileCaptcha } from "@/components/auth/TurnstileCaptcha";
import { LinkGoogleAccountModal } from "@/components/auth/LinkGoogleAccountModal";
import { getAvatarUrl } from "@/lib/utils";
import { needsGmailEmailUpdate } from "@/lib/emailValidation";
import { isPauseActive } from "@/config/pauseConfig";
import { fetchCatalogTitleCount } from "@/lib/libraryStats";

const isTemporaryServiceFailure = (error: any) => {
  const rawStatus = error?.status ?? error?.context?.status;
  const status = rawStatus == null ? null : Number(rawStatus);
  const code = `${error?.code || ""}`.toUpperCase();
  const message = `${error?.message || ""} ${error?.name || ""}`.toLowerCase();
  return (status !== null && (status === 0 || status === 429 || status >= 500)) ||
    /^(08|57P|PGRST000|PGRST001|PGRST002)/.test(code) ||
    /failed to fetch|network error|timed? ?out|temporarily unavailable|service unavailable|server error|connection refused|upstream error|too many requests/.test(message);
};

const Login = () => {
  const [searchParams] = useSearchParams();
  const [identifier, setIdentifier] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [captchaToken, setCaptchaToken] = useState("");
  const [captchaResetKey, setCaptchaResetKey] = useState(0);
  const [awaitingCaptchaSubmit, setAwaitingCaptchaSubmit] = useState(false);
  const [captchaErrorMsg, setCaptchaErrorMsg] = useState("");
  const [showForgotPassword, setShowForgotPassword] = useState(false);
  const [showRegistrationNotice, setShowRegistrationNotice] = useState(false);
  const [resetEmail, setResetEmail] = useState("");
  const navigate = useNavigate();
  const { toast } = useToast();
  const [recentUsers, setRecentUsers] = useState<{ name: string; initials: string; avatar_url?: string | null; color: string }[]>([]);
  const [activeUsersCount, setActiveUsersCount] = useState<number | null>(null);
  const [catalogTitleCount, setCatalogTitleCount] = useState<number | null>(null);
  const [fieldErrors, setFieldErrors] = useState({ identifier: "", password: "" });
  const [pendingNotificationEmail, setPendingNotificationEmail] = useState<{ id: string; email?: string | null; role?: string; forceGmailMigration?: boolean } | null>(null);
  const [authUnavailable, setAuthUnavailable] = useState(false);
  const [unlinkedGoogleSession, setUnlinkedGoogleSession] = useState<{ email: string; id: string } | null>(null);
  const [isGoogleLoading, setIsGoogleLoading] = useState(false);

  useEffect(() => {
    let mounted = true;

    const checkSession = async (session: any) => {
      if (!session?.user?.id || !mounted) return;

      try {
        const { data: profile, error } = await supabase
          .from("profiles")
          .select("*")
          .eq("id", session.user.id)
          .maybeSingle();

        if (error && isTemporaryServiceFailure(error)) {
          setAuthUnavailable(true);
          return;
        }

        // Account is recognized if profile exists AND either has an admission number or is teacher/admin
        const isRecognized = profile && (Boolean(profile.admission_number) || profile.role === "admin" || profile.role === "teacher");

        if (isRecognized) {
          try {
            localStorage.setItem("dlms_user_profile", JSON.stringify(profile));
          } catch {}

          const mustChangeEmail = needsGmailEmailUpdate(profile, session.user.email);
          if (!profile?.needs_profile_update && (mustChangeEmail || !profile?.notification_email_confirmed_at)) {
            setPendingNotificationEmail({
              id: session.user.id,
              email: profile?.notification_email || profile?.email || session.user.email,
              role: profile?.role,
              forceGmailMigration: mustChangeEmail,
            });
            return;
          }

          if (profile.role === "admin") {
            navigate("/admin-dashboard", { replace: true });
          } else if (isPauseActive()) {
            toast({
              title: "DLMS 2.0 has launched 🎉",
              description: "Access is open for a first group of students and teachers. Everyone gets in before 15 December — try again then.",
            });
            navigate("/", { replace: true });
          } else if (profile.role === "teacher") {
            navigate("/teacher-dashboard", { replace: true });
          } else {
            navigate("/student-dashboard", { replace: true });
          }
        } else {
          // Google/OAuth session detected but not linked with a student admission number!
          const userEmail = session.user.email;
          if (userEmail) {
            setUnlinkedGoogleSession({ email: userEmail, id: session.user.id });
          }
        }
      } catch (err: any) {
        if (isTemporaryServiceFailure(err)) setAuthUnavailable(true);
      }
    };

    // 1. Mobile & PWA: Check URL search for PKCE auth code
    const urlParams = new URLSearchParams(window.location.search);
    const authCode = urlParams.get("code");
    if (authCode) {
      supabase.auth.exchangeCodeForSession(authCode).then(({ data, error }) => {
        if (data?.session) {
          checkSession(data.session);
        }
      }).catch((err) => {
        console.warn("PKCE code exchange error:", err);
      });
    }

    // 2. Initial session check
    supabase.auth.getSession().then(({ data: { session } }) => {
      if (session) checkSession(session);
    }).catch((error) => {
      if (isTemporaryServiceFailure(error)) setAuthUnavailable(true);
    });

    // 3. Listen to auth state changes (SIGNED_IN, INITIAL_SESSION, TOKEN_REFRESHED)
    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, session) => {
      if ((event === "SIGNED_IN" || event === "INITIAL_SESSION" || event === "TOKEN_REFRESHED") && session) {
        checkSession(session);
      }
    });

    return () => {
      mounted = false;
      subscription.unsubscribe();
    };
  }, [navigate]);

  useEffect(() => {
    const urlRef = searchParams.get("ref");
    if (urlRef) {
      try { localStorage.setItem("dlms_invite_ref", urlRef); } catch {}
    }
    if (searchParams.get("forgot") === "true") {
      setShowForgotPassword(true);
      const idParam = searchParams.get("identifier");
      if (idParam) setResetEmail(idParam);
    }
  }, [searchParams]);

  useEffect(() => {
    const loadRecentUsers = async () => {
      const CACHE_KEY = "dlms_social_proof_cache_v2";
      const CACHE_TTL = 6 * 60 * 60 * 1000; // 6-hour TTL (virtually zero DB usage on revisits)

      // 1. Check local cache first
      try {
        const cached = localStorage.getItem(CACHE_KEY);
        if (cached) {
          const parsed = JSON.parse(cached);
          if (parsed && Date.now() - parsed.timestamp < CACHE_TTL && Array.isArray(parsed.users) && parsed.users.length > 0) {
            setRecentUsers(parsed.users);
            if (parsed.count) setActiveUsersCount(parsed.count);
            return;
          }
        }
      } catch {}

      // 2. Fetch fresh data if cache is missing or expired
      try {
        const palette = ["bg-indigo-500", "bg-violet-500", "bg-pink-500", "bg-sky-500", "bg-emerald-500", "bg-amber-500"];

        // Lightweight query for the latest 5 approved profiles
        const { data: profiles } = await supabase
          .from("profiles")
          .select("first_name, last_name, avatar_url")
          .eq("is_approved", true)
          .order("created_at", { ascending: false })
          .limit(5);

        // Highly optimized HEAD query for total count (0 rows returned over the wire)
        const { count } = await supabase
          .from("profiles")
          .select("id", { count: "exact", head: true })
          .eq("is_approved", true);

        const users = (profiles || []).map((u: any, i: number) => {
          const firstName = (u.first_name || "").trim();
          const lastName = (u.last_name || "").trim();
          const fullName = `${firstName} ${lastName}`.trim() || "Scholar";
          const initials = `${(firstName || "?")[0] || ""}${(lastName || "")[0] || ""}`.toUpperCase() || "S";
          return {
            name: fullName,
            initials,
            avatar_url: u.avatar_url || null,
            color: palette[i % palette.length],
          };
        });

        const finalCount = count || 1200;
        setRecentUsers(users);
        setActiveUsersCount(finalCount);

        // Save to cache
        try {
          localStorage.setItem(
            CACHE_KEY,
            JSON.stringify({
              timestamp: Date.now(),
              users,
              count: finalCount,
            })
          );
        } catch {}
      } catch (err) {
        console.warn("Could not load social proof:", err);
      }
    };
    loadRecentUsers();
    fetchCatalogTitleCount().then((count) => {
      if (count) setCatalogTitleCount(count);
    }).catch(() => {});
  }, []);

  const handleGoogleSignIn = async () => {
    setIsGoogleLoading(true);
    setAuthUnavailable(false);
    try {
      const { error } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo: `${window.location.origin}/login`,
        },
      });
      if (error) {
        if (isTemporaryServiceFailure(error)) {
          setAuthUnavailable(true);
        } else {
          toast({
            title: "Google Sign-In Failed",
            description: error.message || "Failed to initialize Google sign-in.",
            variant: "destructive",
          });
        }
      }
    } catch (err: any) {
      console.error("Google sign-in error:", err);
      toast({
        title: "Google Sign-In Failed",
        description: err.message || "Could not connect to Google sign-in.",
        variant: "destructive",
      });
    } finally {
      setIsGoogleLoading(false);
    }
  };

  const performLogin = async (tokenToUse: string) => {
    setIsLoading(true);
    try {
      const { data: userData, error: userError } = await supabase.rpc('find_user_by_identifier', { identifier });
      if (userError && isTemporaryServiceFailure(userError)) {
        setAuthUnavailable(true);
        setIsLoading(false);
        return;
      }
      if (userError || !userData || userData.length === 0) {
        toast({ title: "Login Failed", description: "Invalid credentials. Please check your email/username/phone and password.", variant: "destructive" });
        setIsLoading(false);
        return;
      }
      const user = userData[0];
      if (!user.is_approved) {
        const isPolicyDeactivated = Boolean(user.community_warn_count && user.community_warn_count >= 3);
        toast({
          title: isPolicyDeactivated ? "Account Deactivated" : "Account Not Approved",
          description: isPolicyDeactivated
            ? "Your DLMS account has been deactivated due to repeated policy violations. Please contact the library administrator."
            : "Your account is pending admin approval.",
          variant: "destructive",
        });
        setIsLoading(false);
        return;
      }
      const { data, error } = await supabase.auth.signInWithPassword({
        email: user.email,
        password,
        options: { captchaToken: tokenToUse },
      });
      if (error) {
        setCaptchaToken("");
        setCaptchaResetKey((key) => key + 1);
        if (isInvalidRefreshTokenError(error)) clearStoredAuthSession();
        const authMessage = error.message?.toLowerCase() || "";
        if (isTemporaryServiceFailure(error)) {
          setAuthUnavailable(true);
          setIsLoading(false);
          return;
        }
        const description = authMessage.includes("captcha")
          ? "Verification could not be confirmed. Please retry. If this continues, check that Turnstile is enabled for this Supabase project and its secret key matches this site key."
          : authMessage.includes("email not confirmed")
            ? "Please confirm your email address before signing in."
            : "Invalid credentials. Please check your email/username/phone and password.";
        toast({ title: "Login Failed", description, variant: "destructive" });
        setIsLoading(false);
        return;
      }
      let { data: profile } = await supabase.from('profiles').select('*').eq('id', data.user.id).single();
      if (profile) {
        try { localStorage.setItem("dlms_user_profile", JSON.stringify(profile)); } catch {}
      }

      // --- Invite reward: claim +250 XP for BOTH user and inviter on first login ---
      let refCode = searchParams.get("ref");
      if (!refCode) {
        try { refCode = localStorage.getItem("dlms_invite_ref"); } catch {}
      }

      if (refCode && profile?.role === "student" && !(profile as any)?.invite_reward_claimed) {
        if (Number(profile.points || 0) > 0) {
          try { localStorage.removeItem("dlms_invite_ref"); } catch {}
        } else {
          try {
            const { data: claimResult, error: claimErr } = await supabase.rpc("claim_invite_reward", { p_code: refCode });
            if (!claimErr && claimResult && (claimResult as any).success) {
              try { localStorage.removeItem("dlms_invite_ref"); } catch {}
              const inviterName = (claimResult as any).inviter_name;
              toast({
                title: "🎉 +250 XP Welcome Bonus!",
                description: inviterName
                  ? `${inviterName} invited you — both of you earned 250 XP!`
                  : "You and your classmate both earned 250 XP!",
              });
              const { data: updatedProf } = await supabase.from('profiles').select('*').eq('id', data.user.id).single();
              if (updatedProf) {
                profile = updatedProf;
                try { localStorage.setItem("dlms_user_profile", JSON.stringify(updatedProf)); } catch {}
              }
            } else if (!claimErr && claimResult?.reason) {
              const reason = (claimResult as any).reason;
              if (reason === "already_claimed") {
                try { localStorage.removeItem("dlms_invite_ref"); } catch {}
              } else if (reason === "self_invite" || reason === "invalid_code") {
                try { localStorage.removeItem("dlms_invite_ref"); } catch {}
                toast({
                  title: "Invite could not be applied",
                  description: reason === "self_invite"
                    ? "You cannot claim a reward using your own invite link."
                    : "The invite link could not be matched to a student account. Ask your friend to share a fresh link.",
                  variant: "destructive",
                });
              }
            } else if (claimErr) {
              const { data: inviterRows } = await supabase.rpc("resolve_invite_code", { p_code: refCode });
              if (inviterRows && inviterRows.length > 0) {
                const inviterId = inviterRows[0].inviter_id;
                const { data: fallbackResult } = await supabase.rpc("claim_invite_reward", { p_inviter_id: inviterId });
                if (fallbackResult && (fallbackResult as any).success) {
                  try { localStorage.removeItem("dlms_invite_ref"); } catch {}
                  toast({
                    title: "🎉 +250 XP Welcome Bonus!",
                    description: "Invite reward credited successfully!",
                  });
                }
              }
            }
          } catch (inviteErr) {
            console.error("Invite claim error (non-fatal):", inviteErr);
          }
        }
      }

      const continueToDashboard = () => {
        if (profile?.role === "admin") {
          navigate("/admin-dashboard", { replace: true });
        } else if (isPauseActive()) {
          toast({
            title: "DLMS 2.0 has launched 🎉",
            description: "Access is open for a first group of students and teachers. Everyone gets in before 15 December — try again then.",
          });
          navigate("/", { replace: true });
        } else {
          switch (profile?.role) {
            case "teacher": navigate("/teacher-dashboard", { replace: true }); break;
            case "student": navigate("/student-dashboard", { replace: true }); break;
            default: navigate("/", { replace: true });
          }
        }
      };
      toast({ title: "Login Successful", description: "Welcome back!" });
      const mustChangeEmail = needsGmailEmailUpdate(profile, data.user.email);
      if (!profile?.needs_profile_update && (mustChangeEmail || !profile?.notification_email_confirmed_at)) {
        setPendingNotificationEmail({
          id: data.user.id,
          email: profile?.notification_email || profile?.email || data.user.email,
          role: profile?.role,
          forceGmailMigration: mustChangeEmail,
        });
      } else {
        setTimeout(continueToDashboard, 100);
      }
    } catch (error) {
      setCaptchaToken("");
      setCaptchaResetKey((key) => key + 1);
      console.error('Login error:', error);
      if (isTemporaryServiceFailure(error)) {
        setAuthUnavailable(true);
        setIsLoading(false);
        return;
      }
      toast({ title: "Login Failed", description: "An unexpected error occurred", variant: "destructive" });
    }
    setIsLoading(false);
  };

  useEffect(() => {
    if (awaitingCaptchaSubmit && captchaToken && !isLoading) {
      setAwaitingCaptchaSubmit(false);
      setCaptchaErrorMsg("");
      void performLogin(captchaToken);
    }
  }, [awaitingCaptchaSubmit, captchaToken, isLoading]);

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    setAuthUnavailable(false);
    setCaptchaErrorMsg("");
    const nextErrors = {
      identifier: identifier.trim() ? "" : "Enter your admission number, email, or phone.",
      password: password ? "" : "Enter your password.",
    };
    setFieldErrors(nextErrors);
    if (nextErrors.identifier || nextErrors.password) {
      return;
    }
    if (!captchaToken) {
      setAwaitingCaptchaSubmit(true);
      setCaptchaErrorMsg("Completing security check — you'll sign in automatically once verified.");
      return;
    }
    await performLogin(captchaToken);
  };

  return (
    <div className="flex min-h-dvh w-full overflow-x-hidden bg-background">
      {/* Left Panel - Premium Brand Showcase (Desktop >= lg) */}
      <div className="hidden lg:flex lg:w-[48%] xl:w-[50%] lg:min-h-dvh lg:self-stretch lg:overflow-hidden relative bg-gradient-to-br from-slate-950 via-indigo-950 to-slate-900 text-white select-none">
        {/* Subtle grid texture & glowing mesh background */}
        <div className="absolute inset-0 bg-[linear-gradient(to_right,#80808012_1px,transparent_1px),linear-gradient(to_bottom,#80808012_1px,transparent_1px)] bg-[size:32px_32px] opacity-40" />
        <div className="absolute -top-24 -left-24 w-96 h-96 rounded-full bg-indigo-500/20 blur-3xl pointer-events-none" />
        <div className="absolute -bottom-24 -right-24 w-96 h-96 rounded-full bg-purple-500/20 blur-3xl pointer-events-none" />
        <div className="absolute top-1/2 left-1/3 w-80 h-80 rounded-full bg-sky-500/10 blur-3xl pointer-events-none" />

        <div className="relative z-10 flex h-full flex-col justify-center gap-8 p-8 xl:p-12 2xl:p-14 w-full max-w-xl mx-auto">
          {/* School Header & Dual Logos */}
          <div className="flex items-center gap-3.5">
            <div className="flex shrink-0 items-center gap-2 rounded-2xl border border-white/15 bg-white/10 p-2 shadow-lg backdrop-blur-md">
              <div className="relative flex h-10 w-10 xl:h-11 xl:w-11 items-center justify-center overflow-hidden rounded-xl bg-white p-1 shadow-xs" title="PM SHRI Logo">
                <img
                  src="/logos/pm-shri.png"
                  alt="PM SHRI"
                  className="h-full w-full object-contain"
                  onError={(e) => {
                    (e.target as HTMLElement).style.display = "none";
                    (e.target as HTMLElement).nextElementSibling?.classList.remove("hidden");
                  }}
                />
                <Sparkles className="absolute hidden h-5 w-5 text-amber-500" />
              </div>
              <div className="relative flex h-10 w-10 xl:h-11 xl:w-11 items-center justify-center overflow-hidden rounded-xl bg-white p-1 shadow-xs" title="KV Logo">
                <img
                  src="/logos/kv.png"
                  alt="KV"
                  className="h-full w-full object-contain"
                  onError={(e) => {
                    (e.target as HTMLElement).style.display = "none";
                    (e.target as HTMLElement).nextElementSibling?.classList.remove("hidden");
                  }}
                />
                <BookOpen className="absolute hidden h-5 w-5 text-indigo-600" />
              </div>
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h1 className="text-sm xl:text-base font-black tracking-wider uppercase text-white">PM SHRI KV AFS SULUR</h1>
                <span className="text-[10px] font-black bg-indigo-500/30 text-indigo-300 border border-indigo-500/40 px-2 py-0.5 rounded-full">
                  DLMS
                </span>
              </div>
              <p className="text-xs xl:text-sm text-white/70">Digital Library Management System</p>
            </div>
          </div>

          {/* Core Visual Value Pitch */}
          <div className="space-y-6 py-2">
            <div className="space-y-3">
              <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full text-xs font-semibold bg-white/10 text-indigo-200 border border-white/15 backdrop-blur-md">
                <Sparkles className="h-3.5 w-3.5 text-amber-400" />
                <span>Next-Gen Academic Super-App</span>
              </div>
              <h2 className="text-3xl xl:text-4xl 2xl:text-5xl font-black text-white tracking-tight leading-[1.15]">
                Read. Compete.<br />
                <span className="bg-gradient-to-r from-amber-300 via-indigo-200 to-sky-300 bg-clip-text text-transparent">
                  Earn Prestige.
                </span>
              </h2>
              <p className="text-white/80 text-sm xl:text-base leading-relaxed">
                Connect your admission credentials to log reading hours, earn streak multipliers, and join school-wide quiz leagues.
              </p>
            </div>

            {/* Feature Highlights Grid */}
            <div className="space-y-3 pt-1">
              {[
                {
                  icon: Flame,
                  title: "Daily Login Streaks",
                  desc: "Claim daily XP bonuses and maintain your reading streak",
                  color: "text-amber-400 bg-amber-400/15 border-amber-400/30",
                },
                {
                  icon: BookOpen,
                  title: catalogTitleCount ? `${catalogTitleCount.toLocaleString()} Books & NCERT E-Books` : "6,850+ Books & NCERT E-Books",
                  desc: "Full library search, issue history, and curriculum textbooks",
                  color: "text-sky-400 bg-sky-400/15 border-sky-400/30",
                },
                {
                  icon: Trophy,
                  title: "Live Quiz Leagues & Rewards",
                  desc: "Test your skills, unlock badge vault honors, and climb rank",
                  color: "text-purple-400 bg-purple-400/15 border-purple-400/30",
                },
              ].map((feat, i) => {
                const Icon = feat.icon;
                return (
                  <div
                    key={i}
                    className="flex items-center gap-3.5 p-3.5 xl:p-4 rounded-2xl bg-white/[0.06] border border-white/10 backdrop-blur-sm hover:bg-white/[0.10] transition-colors"
                  >
                    <div className={`w-11 h-11 rounded-xl border flex items-center justify-center shrink-0 ${feat.color}`}>
                      <Icon className="h-5 w-5" />
                    </div>
                    <div>
                      <h3 className="text-sm xl:text-base font-bold text-white">{feat.title}</h3>
                      <p className="text-xs xl:text-sm text-white/70 leading-normal">{feat.desc}</p>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          {/* Social Proof Footer */}
          <div className="pt-4 border-t border-white/10 text-left">
            <p className="text-xs xl:text-sm text-white/90 font-medium">
              Join <strong className="text-white font-bold">{activeUsersCount ? `${activeUsersCount.toLocaleString()}+ students & staff` : "1,607+ students and staff"}</strong> active on DLMS
            </p>
          </div>
        </div>
      </div>

      {/* Right Panel - Sign In Form */}
      <div className="flex-1 flex flex-col justify-center items-center px-4 py-4 sm:px-8 sm:py-6 relative min-h-dvh overflow-y-auto select-none bg-background sm:bg-slate-50/70 dark:sm:bg-slate-950/80">
        {/* Subtle decorative radial glow behind form (desktop/tablet) */}
        <div className="hidden sm:block absolute top-1/3 right-1/4 w-80 h-80 rounded-full bg-indigo-500/10 blur-3xl pointer-events-none" />

        <div className="w-full max-w-[440px] space-y-3 sm:space-y-4 my-auto">
          {/* Compact Mobile Header (Hidden on lg) */}
          <div className="flex items-center justify-center gap-2.5 lg:hidden">
            <div className="flex items-center -space-x-1.5 shrink-0">
              <div className="h-8 w-8 p-0.5 rounded-xl bg-white border border-border flex items-center justify-center overflow-hidden shadow-xs">
                <img src="/logos/pm-shri.png" alt="PM SHRI" className="h-full w-full object-contain" onError={(e) => { (e.target as HTMLElement).style.display = 'none'; }} />
              </div>
              <div className="h-8 w-8 p-0.5 rounded-xl bg-white border border-border flex items-center justify-center overflow-hidden shadow-xs">
                <img src="/logos/kv.png" alt="KV" className="h-full w-full object-contain" onError={(e) => { (e.target as HTMLElement).style.display = 'none'; }} />
              </div>
            </div>
            <div className="text-left min-w-0">
              <h2 className="text-xs font-black text-foreground uppercase tracking-tight truncate">PM SHRI KV AFS SULUR</h2>
              <p className="text-[11px] text-muted-foreground truncate">Digital Library Management System</p>
            </div>
          </div>

          {/* Flat on mobile (no card-inside-card); elevated card on sm+ */}
          <div className="sm:rounded-3xl sm:border sm:border-border/80 sm:bg-card sm:p-8 xl:p-9 sm:shadow-xl sm:shadow-slate-900/5 dark:sm:shadow-black/20">
            {isPauseActive() && (
              <div className="mb-4 p-3 rounded-2xl bg-emerald-500/10 border border-emerald-500/25 flex items-start gap-2.5">
                <div className="p-1 rounded-lg bg-emerald-500/20 text-emerald-600 dark:text-emerald-400 shrink-0 mt-0.5">
                  <Rocket className="w-3.5 h-3.5" />
                </div>
                <div className="text-xs leading-snug">
                  <p className="font-bold text-foreground">DLMS 2.0 has launched 🎉</p>
                  <p className="text-[11px] text-muted-foreground mt-0.5">
                    Early access is open for a first group of students and teachers. Everyone gets in
                    before 15 December — sign in with your usual credentials.
                  </p>
                </div>
              </div>
            )}
            {!showForgotPassword && (
              <div className="mb-3 sm:mb-5 space-y-0.5">
                <h2 className="text-xl sm:text-3xl font-black tracking-tight text-foreground">
                  Sign In
                </h2>
                <p className="hidden sm:block text-sm text-muted-foreground">
                  Enter your credentials to access your library dashboard.
                </p>
              </div>
            )}

            {showForgotPassword ? (
              <ForgotPasswordView
                initialIdentifier={resetEmail || identifier}
                onBackToLogin={() => setShowForgotPassword(false)}
                onUseDefaultPassword={(adm) => {
                  setIdentifier(adm);
                  setPassword("Welcome@123");
                  setShowForgotPassword(false);
                  toast({
                    title: "Default Password Loaded",
                    description: "Your admission number and default password Welcome@123 have been prefilled. Click Sign In to log in.",
                  });
                }}
              />
            ) : (
              <div className="space-y-3.5">
                {/* Google Sign-in Option */}
                <Button
                  type="button"
                  variant="outline"
                  onClick={handleGoogleSignIn}
                  disabled={isLoading || isGoogleLoading}
                  className="h-10.5 sm:h-11 w-full rounded-xl border border-border/80 bg-background hover:bg-muted font-bold text-xs sm:text-sm shadow-xs transition-all flex items-center justify-center gap-2.5 active:scale-[0.99]"
                >
                  {isGoogleLoading ? (
                    <span className="flex items-center gap-2 text-foreground">
                      <span className="w-4 h-4 border-2 border-foreground border-t-transparent rounded-full animate-spin" />
                      Connecting Google...
                    </span>
                  ) : (
                    <>
                      <svg className="h-4.5 w-4.5 shrink-0" viewBox="0 0 24 24">
                        <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                        <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                        <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                        <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                      </svg>
                      <span className="text-foreground">Continue with Google</span>
                    </>
                  )}
                </Button>

                {/* Divider */}
                <div className="relative my-2.5 flex items-center justify-center">
                  <div className="absolute inset-0 flex items-center">
                    <div className="w-full border-t border-border/70" />
                  </div>
                  <div className="relative bg-card px-3 text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
                    Or sign in with ID
                  </div>
                </div>

                <form onSubmit={handleLogin} noValidate className="space-y-2.5 sm:space-y-3">
                  {authUnavailable && (
                    <Alert className="border-amber-500/40 bg-amber-500/10 text-amber-800 dark:text-amber-200 rounded-xl py-2 px-3">
                      <AlertCircle className="h-4 w-4 text-amber-500" />
                      <AlertDescription className="text-xs leading-relaxed">
                        Sign-in service is busy. Please wait a minute and retry.
                      </AlertDescription>
                    </Alert>
                  )}

                  {/* Admission / Identifier Field */}
                  <div className="space-y-1">
                    <Label htmlFor="identifier" className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                      <User className="h-3.5 w-3.5 text-muted-foreground" />
                      <span>Admission No. / Email / Phone</span>
                    </Label>
                    <div className="relative">
                      <Input
                        id="identifier"
                        name="username"
                        type="text"
                        autoComplete="username"
                        autoCapitalize="none"
                        autoCorrect="off"
                        spellCheck={false}
                        placeholder="5-digit Admission No. (e.g. 13412)"
                        value={identifier}
                        onChange={(e) => {
                          setIdentifier(e.target.value);
                          if (fieldErrors.identifier) setFieldErrors((prev) => ({ ...prev, identifier: "" }));
                        }}
                        onBlur={() => {
                          if (!identifier.trim()) {
                            setFieldErrors((prev) => ({ ...prev, identifier: "Enter your admission number, email, or phone." }));
                          }
                        }}
                        aria-invalid={Boolean(fieldErrors.identifier)}
                        aria-describedby={fieldErrors.identifier ? "identifier-error" : undefined}
                        className={`h-11 rounded-xl bg-background border-border/80 text-sm focus-visible:ring-primary shadow-xs pl-3.5 ${fieldErrors.identifier ? "border-destructive focus-visible:ring-destructive" : ""}`}
                        required
                      />
                    </div>
                    {fieldErrors.identifier && (
                      <p id="identifier-error" role="alert" className="text-xs text-destructive mt-1 font-medium">{fieldErrors.identifier}</p>
                    )}
                  </div>

                  {/* Password Field */}
                  <div className="space-y-1">
                    <div className="flex items-center justify-between">
                      <Label htmlFor="password" className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                        <Lock className="h-3.5 w-3.5 text-muted-foreground" />
                        <span>Password</span>
                      </Label>
                      <button
                        type="button"
                        onClick={() => setShowForgotPassword(true)}
                        className="min-h-8 px-1 text-xs font-semibold text-primary hover:underline"
                      >
                        Forgot password?
                      </button>
                    </div>
                    <div className="relative">
                      <Input
                        id="password"
                        name="password"
                        type={showPassword ? "text" : "password"}
                        autoComplete="current-password"
                        placeholder="Enter your password"
                        value={password}
                        onChange={(e) => {
                          setPassword(e.target.value);
                          if (fieldErrors.password) setFieldErrors((prev) => ({ ...prev, password: "" }));
                        }}
                        onBlur={() => {
                          if (!password) {
                            setFieldErrors((prev) => ({ ...prev, password: "Enter your password." }));
                          }
                        }}
                        aria-invalid={Boolean(fieldErrors.password)}
                        aria-describedby={fieldErrors.password ? "password-error" : undefined}
                        className={`h-11 rounded-xl bg-background border-border/80 pr-12 text-sm focus-visible:ring-primary shadow-xs pl-3.5 ${fieldErrors.password ? "border-destructive focus-visible:ring-destructive" : ""}`}
                        required
                      />
                      <button
                        type="button"
                        onClick={() => setShowPassword(!showPassword)}
                        className="absolute right-0.5 top-1/2 -translate-y-1/2 grid h-11 w-11 place-items-center rounded-xl text-muted-foreground hover:text-foreground transition-colors"
                        aria-label={showPassword ? "Hide password" : "Show password"}
                        aria-pressed={showPassword}
                      >
                        {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                      </button>
                    </div>
                    {fieldErrors.password && (
                      <p id="password-error" role="alert" className="text-xs text-destructive mt-1 font-medium">{fieldErrors.password}</p>
                    )}
                  </div>

                  {/* Turnstile Captcha */}
                  <div className="py-0.5 flex flex-col items-center">
                    <TurnstileCaptcha
                      onToken={(token) => {
                        setCaptchaToken(token);
                        if (token) setCaptchaErrorMsg("");
                      }}
                      onError={(msg) => {
                        setAwaitingCaptchaSubmit(false);
                        setCaptchaErrorMsg(msg);
                      }}
                      resetKey={captchaResetKey}
                    />
                    {captchaErrorMsg && (
                      <p className="mt-1 text-[11px] font-medium text-muted-foreground text-center">
                        {captchaErrorMsg}
                      </p>
                    )}
                  </div>

                  {/* Submit Button */}
                  <Button
                    type="submit"
                    className="h-11 sm:h-11.5 w-full rounded-xl gradient-primary border-0 text-sm sm:text-base font-bold shadow-md hover:shadow-lg transition-all active:scale-[0.99] text-white disabled:opacity-80"
                    disabled={isLoading || awaitingCaptchaSubmit}
                  >
                    {isLoading ? (
                      <span className="flex items-center justify-center gap-2">
                        <span className="w-4 h-4 border-2 border-white border-t-transparent rounded-full animate-spin" />
                        Signing in...
                      </span>
                    ) : awaitingCaptchaSubmit ? (
                      <span className="flex items-center justify-center gap-2">
                        <span className="w-4 h-4 border-2 border-white/80 border-t-transparent rounded-full animate-spin" />
                        Verifying & signing in…
                      </span>
                    ) : (
                      "Sign In to DLMS →"
                    )}
                  </Button>
                </form>
              </div>
            )}

            {/* Bottom Account Links */}
            <div className="mt-3 pt-3 border-t border-border/60 text-center space-y-1">
              <p className="text-xs text-muted-foreground">
                Don't have an account?{" "}
                <button
                  type="button"
                  onClick={() => setShowRegistrationNotice(true)}
                  className="font-bold text-primary hover:underline ml-0.5 py-1"
                >
                  Create Account
                </button>
              </p>
              <div>
                <Button
                  variant="ghost"
                  size="sm"
                  onClick={() => navigate("/")}
                  className="min-h-10 text-xs text-muted-foreground hover:text-foreground hover:bg-muted/80 rounded-lg"
                >
                  <ArrowLeft className="h-3.5 w-3.5 mr-1" /> Back to Home
                </Button>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Student Registration Notice Modal */}
      {showRegistrationNotice && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 backdrop-blur-sm p-4 animate-in fade-in duration-200" role="dialog" aria-modal="true" aria-labelledby="registration-notice-title" aria-describedby="registration-notice-desc">
          <div className="w-full max-w-md rounded-3xl bg-card border border-border p-6 sm:p-7 text-center shadow-2xl space-y-4">
            <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-primary/10 text-primary shadow-xs">
              <GraduationCap className="h-6 w-6" />
            </div>
            <div>
              <h2 id="registration-notice-title" className="text-lg font-black text-foreground">
                Student Accounts Pre-Created
              </h2>
              <p id="registration-notice-desc" className="mt-2 text-xs sm:text-sm text-muted-foreground leading-relaxed">
                All student library accounts are already active. Simply log in with your <strong>5-digit admission number</strong> and default password <strong>Welcome@123</strong>.
              </p>
            </div>
            <div className="flex gap-2.5 pt-2">
              <Button
                variant="outline"
                className="flex-1 rounded-2xl font-bold h-10"
                onClick={() => setShowRegistrationNotice(false)}
              >
                Got It
              </Button>
              <Button
                className="flex-1 rounded-2xl font-bold h-10 bg-primary hover:bg-primary/90 text-white"
                onClick={() => navigate("/register")}
              >
                Register Other
              </Button>
            </div>
          </div>
        </div>
      )}

      {/* Pending Notification Email Dialog */}
      {pendingNotificationEmail && (
        <NotificationEmailDialog
          open
          userId={pendingNotificationEmail.id}
          currentEmail={pendingNotificationEmail.email}
          forceGmailMigration={pendingNotificationEmail.forceGmailMigration}
          onComplete={() => {
            const role = pendingNotificationEmail.role;
            setPendingNotificationEmail(null);
            if (role === "admin") {
              navigate("/admin-dashboard", { replace: true });
            } else if (isPauseActive()) {
              navigate("/", { replace: true });
            } else if (role === "teacher") {
              navigate("/teacher-dashboard", { replace: true });
            } else if (role === "student") {
              navigate("/student-dashboard", { replace: true });
            } else {
              navigate("/", { replace: true });
            }
          }}
        />
      )}

      {/* Google Account Linking Modal */}
      {unlinkedGoogleSession && (
        <LinkGoogleAccountModal
          open={Boolean(unlinkedGoogleSession)}
          googleEmail={unlinkedGoogleSession.email}
          onSuccess={(studentProfile) => {
            setUnlinkedGoogleSession(null);
            const role = studentProfile?.role || "student";
            if (role === "admin") {
              navigate("/admin-dashboard", { replace: true });
            } else if (isPauseActive()) {
              navigate("/", { replace: true });
            } else if (role === "teacher") {
              navigate("/teacher-dashboard", { replace: true });
            } else {
              navigate("/student-dashboard", { replace: true });
            }
          }}
          onCancel={async () => {
            try {
              await supabase.auth.signOut();
            } catch {}
            setUnlinkedGoogleSession(null);
          }}
        />
      )}
    </div>
  );
};

export default Login;
