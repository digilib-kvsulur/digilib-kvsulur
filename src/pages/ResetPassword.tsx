import { useState, useEffect, useCallback } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  BookOpen,
  KeyRound,
  Eye,
  EyeOff,
  CheckCircle2,
  AlertCircle,
  ArrowLeft,
  ShieldCheck,
  Check,
  X,
  RefreshCw,
  Hash,
  UserCheck,
} from "lucide-react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useToast } from "@/hooks/use-toast";
import { supabase } from "@/integrations/supabase/client";
import { TurnstileCaptcha } from "@/components/auth/TurnstileCaptcha";
import { LinkGoogleAccountModal } from "@/components/auth/LinkGoogleAccountModal";
import { supabaseFunctionErrorMessage } from "@/lib/supabaseFunctionError";

interface PasswordRequirement {
  id: string;
  label: string;
  met: boolean;
}

interface TargetAccountInfo {
  name: string;
  email: string;
  admissionNumber?: string | null;
  role?: string | null;
}

const ResetPassword = () => {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { toast } = useToast();

  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);

  const [isVerifying, setIsVerifying] = useState(true);
  const [sessionValid, setSessionValid] = useState(false);
  const [targetAccount, setTargetAccount] = useState<TargetAccountInfo | null>(null);
  const [unlinkedGoogleEmail, setUnlinkedGoogleEmail] = useState<string | null>(null);

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [isDone, setIsDone] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [countdown, setCountdown] = useState(3);

  // Request new link + OTP state
  const [requestIdentifier, setRequestIdentifier] = useState("");
  const [isSendingLink, setIsSendingLink] = useState(false);
  const [linkSent, setLinkSent] = useState(false);
  const [captchaToken, setCaptchaToken] = useState("");
  const [captchaResetKey, setCaptchaResetKey] = useState(0);
  const [isGoogleResetting, setIsGoogleResetting] = useState(false);

  // Inline OTP fallback state
  const [showOtpEntry, setShowOtpEntry] = useState(false);
  const [otpIdentifier, setOtpIdentifier] = useState("");
  const [otpCode, setOtpCode] = useState("");
  const [otpVerified, setOtpVerified] = useState(false);
  const [isVerifyingOtp, setIsVerifyingOtp] = useState(false);
  const [otpError, setOtpError] = useState("");
  const [otpModeReset, setOtpModeReset] = useState(false);

  const resolveActiveSessionAccount = useCallback(async (session: any): Promise<boolean> => {
    if (!session?.user?.id) return false;

    const { data: profile } = await supabase
      .from("profiles")
      .select("first_name, last_name, admission_number, role, email, google_email")
      .eq("id", session.user.id)
      .maybeSingle();

    const isRecognized =
      profile &&
      (Boolean(profile.admission_number) || profile.role === "admin" || profile.role === "teacher");

    if (!isRecognized) {
      // Unlinked Google/OAuth session — do NOT allow resetting an unlinked empty account.
      setSessionValid(false);
      setTargetAccount(null);
      setUnlinkedGoogleEmail(session.user.email || "");
      setError(
        "This Google account is not yet linked to your library ID. Link it with your Admission Number first, or use an email OTP/link."
      );
      return false;
    }

    const fullName = `${profile.first_name || ""} ${profile.last_name || ""}`.trim() || "Library Member";
    setUnlinkedGoogleEmail(null);
    setTargetAccount({
      name: fullName,
      email: profile.google_email || profile.email || session.user.email || "",
      admissionNumber: profile.admission_number,
      role: profile.role,
    });
    setSessionValid(true);
    setError(null);
    return true;
  }, []);

  const handleGoogleReset = async () => {
    setIsGoogleResetting(true);
    try {
      const { error: oauthErr } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo: `${window.location.origin}/reset-password`,
        },
      });
      if (oauthErr) throw oauthErr;
    } catch (err: any) {
      setIsGoogleResetting(false);
      toast({
        title: "Google verification failed",
        description: err.message || "Could not start Google sign-in for password reset.",
        variant: "destructive",
      });
    }
  };

  // 1. Thorough session and recovery token verification
  useEffect(() => {
    let isMounted = true;
    let timeoutId: ReturnType<typeof setTimeout> | undefined;

    const verifySession = async () => {
      try {
        setIsVerifying(true);
        setError(null);

        // A. Check URL errors first
        const tokenHash = searchParams.get("token_hash");
        const type = searchParams.get("type");
        const code = searchParams.get("code");
        const queryError = searchParams.get("error_description") || searchParams.get("error");

        if (queryError) {
          if (isMounted) {
            setError(queryError.replace(/\+/g, " ") || "The reset link is invalid or expired.");
            setIsVerifying(false);
          }
          return;
        }

        // B. Check hash fragment tokens or errors
        const hash = window.location.hash;
        if (hash) {
          const hashParams = new URLSearchParams(hash.replace(/^#/, ""));
          const errorDesc = hashParams.get("error_description");
          const errorType = hashParams.get("error");
          if (errorDesc || errorType) {
            if (isMounted) {
              setError(
                errorDesc?.replace(/\+/g, " ") ||
                  "This password reset link has expired or has already been used. Please request a new code or link below."
              );
              setIsVerifying(false);
            }
            return;
          }

          const accessToken = hashParams.get("access_token");
          const refreshToken = hashParams.get("refresh_token");
          if (accessToken) {
            try {
              const { data, error: setErr } = await supabase.auth.setSession({
                access_token: accessToken,
                refresh_token: refreshToken || "",
              });
              if (!setErr && data?.session && isMounted) {
                await resolveActiveSessionAccount(data.session);
                setIsVerifying(false);
                return;
              }
            } catch (e) {
              console.warn("setSession error:", e);
            }
          }
        }

        // C. Verify OTP token_hash (direct app link from Resend/Brevo email)
        if (tokenHash && type === "recovery") {
          const { data: otpData, error: otpErr } = await supabase.auth.verifyOtp({
            token_hash: tokenHash,
            type: "recovery",
          });
          if (otpErr) {
            console.warn("OTP token_hash verification error:", otpErr.message);
            const { data: { session: checkSession } } = await supabase.auth.getSession();
            if (checkSession && isMounted) {
              await resolveActiveSessionAccount(checkSession);
              setIsVerifying(false);
              return;
            }
            if (isMounted) {
              setError("This password reset link is invalid or has expired. Enter your 6-digit OTP code or request a new email below.");
              setIsVerifying(false);
            }
            return;
          }
          if (otpData?.session && isMounted) {
            await resolveActiveSessionAccount(otpData.session);
            setIsVerifying(false);
            return;
          }
        } else if (code) {
          const { data: codeData, error: codeError } = await supabase.auth.exchangeCodeForSession(code);
          if (codeError) {
            console.warn("Code exchange error:", codeError.message);
            const { data: { session: checkSession } } = await supabase.auth.getSession();
            if (checkSession && isMounted) {
              await resolveActiveSessionAccount(checkSession);
              setIsVerifying(false);
              return;
            }
            if (isMounted) {
              setError("This verification link is invalid or has expired. Please request a new code or link below.");
              setIsVerifying(false);
            }
            return;
          }
          if (codeData?.session && isMounted) {
            await resolveActiveSessionAccount(codeData.session);
            setIsVerifying(false);
            return;
          }
        }

        // D. Check existing active session
        const { data: { session: existingSession } } = await supabase.auth.getSession();
        if (existingSession && isMounted) {
          await resolveActiveSessionAccount(existingSession);
          setIsVerifying(false);
          return;
        }

        // E. Short grace period for auth state listener
        timeoutId = setTimeout(async () => {
          const { data: { session: retrySession } } = await supabase.auth.getSession();
          if (!isMounted) return;
          if (retrySession) {
            await resolveActiveSessionAccount(retrySession);
          } else {
            setError("Open the reset link from your email, enter your 6-digit OTP code, or verify with Google below.");
          }
          setIsVerifying(false);
        }, 1200);
      } catch (err: any) {
        if (isMounted) {
          setError(err.message || "Failed to verify reset link. Please request a new one.");
          setIsVerifying(false);
        }
      }
    };

    const { data: authListener } = supabase.auth.onAuthStateChange(async (event, session) => {
      if (event === "PASSWORD_RECOVERY" || (session && (event === "SIGNED_IN" || event === "USER_UPDATED"))) {
        if (isMounted && session) {
          await resolveActiveSessionAccount(session);
          setIsVerifying(false);
        }
      }
    });

    verifySession();

    return () => {
      isMounted = false;
      if (timeoutId) clearTimeout(timeoutId);
      authListener.subscription.unsubscribe();
    };
  }, [searchParams, resolveActiveSessionAccount]);

  // Request a new reset email (sends both OTP + link via Resend/Brevo)
  const handleRequestNewLink = async (e: React.FormEvent) => {
    e.preventDefault();
    const idValue = requestIdentifier.trim();
    if (!idValue || !captchaToken) return;
    setIsSendingLink(true);
    try {
      const { error: fnError } = await supabase.functions.invoke("send-password-reset", {
        body: {
          identifier: idValue,
          redirectTo: `${window.location.origin}/reset-password`,
          captchaToken,
          mode: "both",
        },
      });
      if (fnError) throw fnError;
      setCaptchaToken("");
      setCaptchaResetKey((key) => key + 1);
      setLinkSent(true);
      setOtpIdentifier(idValue);
      setShowOtpEntry(true);
      toast({
        title: "Reset Code & Link Sent!",
        description: "Check your inbox (and spam folder) for your 6-digit OTP code or reset link.",
      });
    } catch (err: any) {
      setCaptchaToken("");
      setCaptchaResetKey((key) => key + 1);
      const message = await supabaseFunctionErrorMessage(err, "Please check your details and try again.");
      toast({
        title: "Failed to Send Reset Email",
        description: message,
        variant: "destructive",
      });
    } finally {
      setIsSendingLink(false);
    }
  };

  // Verify 6-digit OTP directly on /reset-password
  const handleVerifyOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    const idVal = otpIdentifier.trim() || requestIdentifier.trim();
    const cleanedOtp = otpCode.replace(/\D/g, "");
    if (!idVal) {
      setOtpError("Enter your admission number or email address.");
      return;
    }
    if (cleanedOtp.length !== 6) {
      setOtpError("Enter the 6-digit verification code from your email.");
      return;
    }

    setIsVerifyingOtp(true);
    setOtpError("");
    try {
      const { data, error: fnError } = await supabase.functions.invoke("verify-password-reset-otp", {
        body: { identifier: idVal, otp: cleanedOtp, verifyOnly: true },
      });
      if (fnError) throw fnError;
      if (data?.error) throw new Error(data.error);

      setOtpVerified(true);
      setOtpModeReset(true);
      setTargetAccount({
        name: data?.firstName || "Library Member",
        email: idVal,
        admissionNumber: data?.admissionNumber || null,
      });
      setSessionValid(true);
      setError(null);
      toast({
        title: "Code Verified!",
        description: "Enter your new password below.",
      });
    } catch (err: any) {
      const message = await supabaseFunctionErrorMessage(err, "Invalid or expired verification code.");
      setOtpError(message);
    } finally {
      setIsVerifyingOtp(false);
    }
  };

  // Countdown redirect on success
  useEffect(() => {
    if (!isDone) return;
    const timer = setInterval(() => {
      setCountdown((prev) => {
        if (prev <= 1) {
          clearInterval(timer);
          navigate("/login");
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(timer);
  }, [isDone, navigate]);

  // Password Requirements & Strength
  const requirements: PasswordRequirement[] = [
    { id: "length", label: "At least 8 characters", met: password.length >= 8 },
    { id: "lower", label: "One lowercase letter (a-z)", met: /[a-z]/.test(password) },
    { id: "upper", label: "One uppercase letter (A-Z)", met: /[A-Z]/.test(password) },
    { id: "number", label: "One number (0-9)", met: /[0-9]/.test(password) },
    { id: "special", label: "One special character (!@#$%^&*)", met: /[^A-Za-z0-9]/.test(password) },
  ];

  const nonLengthMet = requirements.slice(1).filter((r) => r.met).length;
  const metCount = requirements.filter((r) => r.met).length;
  const isMatch = confirmPassword.length > 0 && password === confirmPassword;
  const isMismatch = confirmPassword.length > 0 && password !== confirmPassword;
  const isValid = password.length >= 8 && nonLengthMet >= 2 && isMatch;

  const getStrengthLabel = () => {
    if (password.length < 8 || metCount <= 2) return { text: "Weak", color: "bg-red-500", textCol: "text-red-500", width: "30%" };
    if (metCount === 3) return { text: "Fair", color: "bg-amber-500", textCol: "text-amber-500", width: "55%" };
    if (metCount === 4) return { text: "Strong", color: "bg-indigo-600", textCol: "text-indigo-500", width: "80%" };
    return { text: "Very Strong", color: "bg-emerald-600", textCol: "text-emerald-500", width: "100%" };
  };

  const strength = getStrengthLabel();

  // Save new password (either via authenticated recovery session or verified OTP)
  const handleReset = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!isValid) return;

    setIsSubmitting(true);
    setError(null);

    try {
      if (otpModeReset && otpVerified) {
        const { data, error: fnError } = await supabase.functions.invoke("verify-password-reset-otp", {
          body: {
            identifier: otpIdentifier.trim() || requestIdentifier.trim(),
            otp: otpCode.replace(/\D/g, ""),
            newPassword: password,
          },
        });
        if (fnError) throw fnError;
        if (data?.error) throw new Error(data.error);
      } else {
        const { error: updateError } = await supabase.auth.updateUser({ password });
        if (updateError) throw updateError;
      }

      setIsDone(true);
      toast({
        title: "Password Updated Successfully!",
        description: "You can now sign in with your new password.",
      });
      window.history.replaceState({}, document.title, window.location.pathname);
    } catch (err: any) {
      const message = await supabaseFunctionErrorMessage(
        err,
        err.message || "Failed to update password. Please try again or request a new code."
      );
      setError(message);
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-background py-12 px-4 sm:px-6 lg:px-8 animate-in fade-in duration-300">
      <LinkGoogleAccountModal
        open={Boolean(unlinkedGoogleEmail)}
        googleEmail={unlinkedGoogleEmail || ""}
        onSuccess={(profile) => {
          setUnlinkedGoogleEmail(null);
          if (profile) {
            setTargetAccount({
              name: `${profile.first_name || ""} ${profile.last_name || ""}`.trim() || "Student",
              email: profile.google_email || profile.email || "",
              admissionNumber: profile.admission_number,
              role: profile.role,
            });
            setSessionValid(true);
            setError(null);
          }
        }}
        onCancel={async () => {
          await supabase.auth.signOut().catch(() => {});
          setUnlinkedGoogleEmail(null);
          navigate("/login");
        }}
      />

      <div className="w-full max-w-md">
        {/* Brand Header */}
        <div className="flex flex-col items-center justify-center mb-8 text-center">
          <div className="w-14 h-14 rounded-2xl bg-gradient-to-tr from-indigo-600 to-primary flex items-center justify-center shadow-lg shadow-primary/25 mb-3">
            <BookOpen className="h-7 w-7 text-white" />
          </div>
          <h1 className="text-xl font-black tracking-tight text-foreground">PM SHRI KV AFS SULUR</h1>
          <p className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">Digital Library Security</p>
        </div>

        {/* Main Card */}
        <div className="bg-card border border-border rounded-3xl p-6 sm:p-8 shadow-xl relative overflow-hidden text-card-foreground">
          <div className="absolute top-0 left-0 right-0 h-1.5 bg-gradient-to-r from-primary via-indigo-500 to-emerald-500" />

          {isVerifying ? (
            <div className="py-12 text-center space-y-4">
              <div className="w-14 h-14 rounded-2xl bg-primary/10 border border-primary/20 flex items-center justify-center mx-auto animate-pulse">
                <RefreshCw className="h-7 w-7 text-primary animate-spin" />
              </div>
              <div>
                <h3 className="text-lg font-bold text-foreground">Verifying Security Link</h3>
                <p className="text-xs text-muted-foreground mt-1 max-w-xs mx-auto">
                  Validating your password reset session with the library server…
                </p>
              </div>
            </div>
          ) : isDone ? (
            <div className="text-center py-6 space-y-5 animate-in zoom-in-95 duration-300">
              <div className="w-16 h-16 bg-emerald-500/15 border border-emerald-500/30 rounded-2xl flex items-center justify-center mx-auto shadow-inner">
                <CheckCircle2 className="h-9 w-9 text-emerald-600 dark:text-emerald-400" />
              </div>
              <div>
                <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border border-emerald-500/20 mb-2">
                  <ShieldCheck className="h-3.5 w-3.5" /> Security Verified
                </span>
                <h2 className="text-2xl font-black text-foreground tracking-tight">Password Reset!</h2>
                <p className="text-sm text-muted-foreground mt-1.5 leading-relaxed">
                  Your new password has been saved securely. Redirecting to login in{" "}
                  <span className="font-extrabold text-primary font-mono">{countdown}</span>s…
                </p>
              </div>
              <Button
                onClick={() => navigate("/login")}
                className="w-full h-11 rounded-xl bg-primary hover:bg-primary/90 text-primary-foreground font-bold shadow-md active:scale-[0.98] transition-all"
              >
                Sign In Now
              </Button>
            </div>
          ) : !sessionValid ? (
            <div className="py-2 space-y-4">
              <div className="text-center space-y-2">
                <div className="w-12 h-12 bg-amber-500/10 border border-amber-500/20 rounded-2xl flex items-center justify-center mx-auto text-amber-600 dark:text-amber-400">
                  <AlertCircle className="h-6 w-6" />
                </div>
                <h3 className="text-xl font-bold text-foreground">Reset Your Password</h3>
                {error && (
                  <p className="text-xs text-muted-foreground leading-relaxed max-w-sm mx-auto">{error}</p>
                )}
              </div>

              {/* Google One-Click Reset */}
              <Button
                type="button"
                variant="outline"
                onClick={handleGoogleReset}
                disabled={isGoogleResetting}
                className="w-full h-11 rounded-xl border border-border bg-background text-foreground hover:bg-muted font-semibold text-xs shadow-xs transition-all flex items-center justify-center gap-2"
              >
                {isGoogleResetting ? (
                  <RefreshCw className="h-3.5 w-3.5 animate-spin mr-1.5" />
                ) : (
                  <svg className="h-4 w-4 shrink-0" viewBox="0 0 24 24">
                    <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                    <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                    <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                    <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
                  </svg>
                )}
                <span>Reset Instantly with Google</span>
              </Button>

              <div className="relative my-2 flex items-center justify-center">
                <div className="absolute inset-0 flex items-center">
                  <div className="w-full border-t border-border/60" />
                </div>
                <div className="relative bg-card px-2 text-[10px] uppercase font-semibold text-muted-foreground">
                  Or via email OTP / link
                </div>
              </div>

              {/* Request New OTP + Link */}
              <div className="p-4 bg-muted/40 rounded-2xl border border-border space-y-3">
                <div className="flex items-center gap-1.5 font-bold text-xs text-foreground">
                  <KeyRound className="h-4 w-4 text-primary" />
                  <span>Send a Fresh Code & Recovery Link</span>
                </div>
                {linkSent ? (
                  <div className="p-3 bg-emerald-500/10 border border-emerald-500/30 rounded-xl text-emerald-700 dark:text-emerald-300 text-xs font-semibold text-center">
                    ✓ Sent! Check your email for the 6-digit OTP code or reset link.
                  </div>
                ) : (
                  <form onSubmit={handleRequestNewLink} className="space-y-2.5">
                    <Input
                      type="text"
                      placeholder="Admission number, email, or username"
                      value={requestIdentifier}
                      onChange={(e) => setRequestIdentifier(e.target.value)}
                      className="h-9 text-xs bg-background"
                      required
                    />
                    <TurnstileCaptcha onToken={setCaptchaToken} resetKey={captchaResetKey} />
                    <Button
                      type="submit"
                      size="sm"
                      disabled={isSendingLink || !requestIdentifier.trim() || !captchaToken}
                      className="w-full h-9 text-xs font-bold gradient-primary text-white border-0"
                    >
                      {isSendingLink ? <RefreshCw className="h-3.5 w-3.5 animate-spin mr-1.5" /> : null}
                      Send OTP Code & Reset Link
                    </Button>
                  </form>
                )}
              </div>

              {/* Inline 6-Digit OTP Entry */}
              <div className="p-4 bg-muted/40 rounded-2xl border border-border space-y-2.5">
                <button
                  type="button"
                  onClick={() => setShowOtpEntry((v) => !v)}
                  className="w-full flex items-center justify-between text-xs font-bold text-foreground"
                >
                  <span className="flex items-center gap-1.5">
                    <Hash className="h-4 w-4 text-indigo-500" />
                    Have a 6-digit OTP code?
                  </span>
                  <span className="text-[11px] text-indigo-500">{showOtpEntry ? "Hide" : "Enter code"}</span>
                </button>

                {showOtpEntry && (
                  <form onSubmit={handleVerifyOtp} className="space-y-2.5 pt-1 animate-in fade-in">
                    <Input
                      type="text"
                      placeholder="Admission no. or email"
                      value={otpIdentifier}
                      onChange={(e) => setOtpIdentifier(e.target.value)}
                      className="h-9 text-xs bg-background"
                      required
                    />
                    <Input
                      type="text"
                      inputMode="numeric"
                      maxLength={6}
                      placeholder="000000"
                      value={otpCode}
                      onChange={(e) => {
                        setOtpCode(e.target.value.replace(/\D/g, "").slice(0, 6));
                        if (otpError) setOtpError("");
                      }}
                      className="h-11 text-center font-mono text-xl font-black tracking-[0.4em] bg-background"
                      autoComplete="one-time-code"
                      required
                    />
                    {otpError && (
                      <p className="text-[11px] text-red-600 dark:text-red-400 font-medium">{otpError}</p>
                    )}
                    <Button
                      type="submit"
                      disabled={isVerifyingOtp || otpCode.length !== 6}
                      className="w-full h-9 text-xs font-bold bg-indigo-600 hover:bg-indigo-700 text-white"
                    >
                      {isVerifyingOtp ? <RefreshCw className="h-3.5 w-3.5 animate-spin mr-1.5" /> : null}
                      Verify Code & Continue
                    </Button>
                  </form>
                )}
              </div>

              <Button
                variant="outline"
                onClick={() => navigate("/login")}
                className="w-full h-10 rounded-xl font-semibold text-xs border-border text-foreground hover:bg-muted"
              >
                <ArrowLeft className="h-3.5 w-3.5 mr-1" /> Back to Sign In
              </Button>
            </div>
          ) : (
            /* Set New Password Form */
            <>
              <div className="mb-5">
                <div className="w-11 h-11 rounded-xl bg-primary/10 border border-primary/20 flex items-center justify-center mb-3 text-primary shadow-xs">
                  <KeyRound className="h-5 w-5" />
                </div>
                <h2 className="text-xl font-black text-foreground tracking-tight">Set New Password</h2>
                <p className="text-xs text-muted-foreground mt-1">
                  Create a strong, memorable password for your KV Sulur DLMS account.
                </p>
              </div>

              {targetAccount && (
                <div className="mb-4 p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/25 flex items-center gap-2.5 text-xs">
                  <UserCheck className="h-4 w-4 text-emerald-600 dark:text-emerald-400 shrink-0" />
                  <div className="min-w-0">
                    <p className="font-bold text-foreground truncate">{targetAccount.name}</p>
                    <p className="text-[11px] text-muted-foreground truncate">
                      {targetAccount.admissionNumber ? `Adm: ${targetAccount.admissionNumber} • ` : ""}
                      {targetAccount.email}
                    </p>
                  </div>
                </div>
              )}

              {error && (
                <div className="flex items-start gap-2.5 p-3.5 rounded-xl bg-red-500/10 border border-red-500/30 text-red-700 dark:text-red-300 text-xs font-medium mb-4 animate-in fade-in">
                  <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
                  <span>{error}</span>
                </div>
              )}

              <form onSubmit={handleReset} className="space-y-4">
                <div className="space-y-1.5">
                  <Label htmlFor="newPassword" className="text-xs font-bold text-foreground uppercase tracking-wider">
                    New Password
                  </Label>
                  <div className="relative">
                    <Input
                      id="newPassword"
                      type={showPassword ? "text" : "password"}
                      placeholder="Enter new password (min. 8 characters)"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      className="h-11 rounded-xl pr-10 border-border focus-visible:ring-indigo-500"
                      required
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword(!showPassword)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors p-1"
                      tabIndex={-1}
                    >
                      {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                </div>

                {password.length > 0 && (
                  <div className="space-y-2 pt-1 animate-in fade-in">
                    <div className="flex items-center justify-between text-[11px]">
                      <span className="text-muted-foreground font-medium">Password Strength:</span>
                      <span className={`font-bold ${strength.textCol}`}>{strength.text}</span>
                    </div>
                    <div className="h-1.5 w-full bg-muted rounded-full overflow-hidden">
                      <div className={`h-full transition-all duration-300 ${strength.color}`} style={{ width: strength.width }} />
                    </div>
                    <div className="grid grid-cols-1 gap-1 pt-1">
                      {requirements.map((req) => (
                        <div key={req.id} className="flex items-center gap-2 text-[11px]">
                          {req.met ? (
                            <Check className="h-3.5 w-3.5 text-emerald-500 shrink-0" />
                          ) : (
                            <span className="w-1.5 h-1.5 rounded-full bg-muted-foreground/40 ml-1 mr-1 shrink-0" />
                          )}
                          <span className={req.met ? "text-foreground font-medium" : "text-muted-foreground"}>
                            {req.label}
                          </span>
                        </div>
                      ))}
                    </div>
                  </div>
                )}

                <div className="space-y-1.5 pt-1">
                  <Label htmlFor="confirmPassword" className="text-xs font-bold text-foreground uppercase tracking-wider">
                    Confirm New Password
                  </Label>
                  <div className="relative">
                    <Input
                      id="confirmPassword"
                      type={showConfirm ? "text" : "password"}
                      placeholder="Repeat your new password"
                      value={confirmPassword}
                      onChange={(e) => setConfirmPassword(e.target.value)}
                      className={`h-11 rounded-xl pr-10 border-border focus-visible:ring-indigo-500 ${
                        isMatch
                          ? "border-emerald-500 focus-visible:ring-emerald-500"
                          : isMismatch
                          ? "border-red-400 focus-visible:ring-red-400"
                          : ""
                      }`}
                      required
                    />
                    <button
                      type="button"
                      onClick={() => setShowConfirm(!showConfirm)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors p-1"
                      tabIndex={-1}
                    >
                      {showConfirm ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                    </button>
                  </div>
                  {confirmPassword.length > 0 && (
                    <div className="flex items-center gap-1.5 pt-1 text-[11px] font-medium">
                      {isMatch ? (
                        <span className="text-emerald-600 dark:text-emerald-400 flex items-center gap-1 font-semibold">
                          <Check className="h-3.5 w-3.5" /> Passwords match perfectly
                        </span>
                      ) : (
                        <span className="text-red-500 flex items-center gap-1">
                          <X className="h-3.5 w-3.5" /> Passwords do not match
                        </span>
                      )}
                    </div>
                  )}
                </div>

                <Button
                  type="submit"
                  disabled={isSubmitting || !isValid}
                  className="w-full h-11 mt-2 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-sm shadow-md shadow-indigo-600/20 active:scale-[0.98] transition-all disabled:opacity-50"
                >
                  {isSubmitting ? (
                    <span className="flex items-center gap-2">
                      <RefreshCw className="h-4 w-4 animate-spin" />
                      Saving Password…
                    </span>
                  ) : (
                    "Reset & Save Password"
                  )}
                </Button>
              </form>
            </>
          )}
        </div>

        <div className="text-center mt-6">
          <Button
            variant="ghost"
            className="text-xs font-semibold text-muted-foreground hover:text-foreground"
            onClick={() => navigate("/login")}
          >
            <ArrowLeft className="h-3.5 w-3.5 mr-1.5" /> Remember your password? Sign in
          </Button>
        </div>
      </div>
    </div>
  );
};

export default ResetPassword;
