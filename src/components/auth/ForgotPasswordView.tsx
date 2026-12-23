// @ts-nocheck
import React, { useState, useEffect } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import {
  KeyRound,
  ArrowLeft,
  Mail,
  GraduationCap,
  Sparkles,
  CheckCircle2,
  AlertCircle,
  RefreshCw,
  ShieldCheck,
  Eye,
  EyeOff,
  Check,
  X,
  Hash,
} from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { TurnstileCaptcha } from "@/components/auth/TurnstileCaptcha";
import { supabaseFunctionErrorMessage } from "@/lib/supabaseFunctionError";

interface ForgotPasswordViewProps {
  onBackToLogin: () => void;
  onUseDefaultPassword?: (admissionNumber: string) => void;
  initialIdentifier?: string;
}

interface AccountRecoveryData {
  user_id: string;
  auth_email: string;
  first_name: string;
  last_name?: string;
  role: string;
  student_class?: string;
  admission_number?: string;
  has_personal_email: boolean;
  masked_email?: string;
  is_dummy_email: boolean;
  has_google_linked?: boolean;
  masked_google_email?: string | null;
}

const PASSWORD_RE = {
  lower: /[a-z]/,
  upper: /[A-Z]/,
  number: /[0-9]/,
  special: /[^A-Za-z0-9]/,
};

export const ForgotPasswordView: React.FC<ForgotPasswordViewProps> = ({
  onBackToLogin,
  onUseDefaultPassword,
  initialIdentifier = "",
}) => {
  const { toast } = useToast();
  const [identifier, setIdentifier] = useState(initialIdentifier);
  const [isSearching, setIsSearching] = useState(false);
  const [accountData, setAccountData] = useState<AccountRecoveryData | null>(null);
  const [notFound, setNotFound] = useState(false);

  // Email link + OTP state
  const [emailSent, setEmailSent] = useState(false);
  const [isSendingEmail, setIsSendingEmail] = useState(false);
  const [cooldown, setCooldown] = useState(0);
  const [captchaToken, setCaptchaToken] = useState("");
  const [captchaResetKey, setCaptchaResetKey] = useState(0);
  const [rateLimitHit, setRateLimitHit] = useState(false);

  // OTP reset flow state
  const [showOtpForm, setShowOtpForm] = useState(false);
  const [otpCode, setOtpCode] = useState("");
  const [otpVerified, setOtpVerified] = useState(false);
  const [isVerifyingOtp, setIsVerifyingOtp] = useState(false);
  const [otpError, setOtpError] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showNewPassword, setShowNewPassword] = useState(false);
  const [showConfirmPassword, setShowConfirmPassword] = useState(false);
  const [isResettingWithOtp, setIsResettingWithOtp] = useState(false);
  const [otpResetDone, setOtpResetDone] = useState(false);

  // Librarian ticket state
  const [isSubmittingTicket, setIsSubmittingTicket] = useState(false);
  const [submittedTicketNo, setSubmittedTicketNo] = useState<string | null>(null);
  const [studentNote, setStudentNote] = useState("");
  const [isGoogleResetting, setIsGoogleResetting] = useState(false);

  const recoveryLookupKey =
    identifier.trim() ||
    accountData?.admission_number ||
    accountData?.auth_email ||
    "";

  // Password strength calculation for OTP reset
  const requirements = [
    { id: "length", label: "At least 8 characters", met: newPassword.length >= 8 },
    { id: "lower", label: "Lowercase letter (a-z)", met: PASSWORD_RE.lower.test(newPassword) },
    { id: "upper", label: "Uppercase letter (A-Z)", met: PASSWORD_RE.upper.test(newPassword) },
    { id: "number", label: "Number (0-9)", met: PASSWORD_RE.number.test(newPassword) },
    { id: "special", label: "Symbol (!@#$%^&*)", met: PASSWORD_RE.special.test(newPassword) },
  ];
  const nonLengthMet = requirements.slice(1).filter((r) => r.met).length;
  const metCount = requirements.filter((r) => r.met).length;
  const passwordsMatch = confirmPassword.length > 0 && newPassword === confirmPassword;
  const passwordsMismatch = confirmPassword.length > 0 && newPassword !== confirmPassword;
  const canSubmitOtpPassword = newPassword.length >= 8 && nonLengthMet >= 2 && passwordsMatch && !isResettingWithOtp;

  const strengthInfo = (() => {
    if (!newPassword) return { text: "", color: "bg-muted", textCol: "text-muted-foreground", width: "0%" };
    if (newPassword.length < 8 || metCount <= 2) return { text: "Weak", color: "bg-red-500", textCol: "text-red-500", width: "30%" };
    if (metCount === 3) return { text: "Fair", color: "bg-amber-500", textCol: "text-amber-500", width: "55%" };
    if (metCount === 4) return { text: "Strong", color: "bg-indigo-500", textCol: "text-indigo-500", width: "80%" };
    return { text: "Very Strong", color: "bg-emerald-500", textCol: "text-emerald-500", width: "100%" };
  })();

  const handleGoogleReset = async () => {
    setIsGoogleResetting(true);
    try {
      const { error } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo: `${window.location.origin}/reset-password`,
        },
      });
      if (error) throw error;
    } catch (err: any) {
      setIsGoogleResetting(false);
      toast({
        title: "Google verification failed",
        description: err.message || "Could not start Google sign-in for password reset.",
        variant: "destructive",
      });
    }
  };

  useEffect(() => {
    if (cooldown <= 0) return;
    const interval = setInterval(() => {
      setCooldown((prev) => Math.max(0, prev - 1));
    }, 1000);
    return () => clearInterval(interval);
  }, [cooldown]);

  useEffect(() => {
    if (initialIdentifier.trim()) {
      handleLookup(initialIdentifier.trim());
    }
  }, [initialIdentifier]);

  const resetOtpState = () => {
    setShowOtpForm(false);
    setOtpCode("");
    setOtpVerified(false);
    setOtpError("");
    setNewPassword("");
    setConfirmPassword("");
    setOtpResetDone(false);
  };

  const handleLookup = async (idToSearch?: string) => {
    const query = (idToSearch || identifier).trim();
    if (!query) {
      toast({
        title: "Input required",
        description: "Please enter your admission number, email, or username",
        variant: "destructive",
      });
      return;
    }

    setIsSearching(true);
    setNotFound(false);
    setAccountData(null);
    setEmailSent(false);
    setSubmittedTicketNo(null);
    resetOtpState();

    try {
      const { data: rpcData, error: rpcErr } = await supabase.rpc("get_account_recovery_options", {
        identifier: query,
      });

      if (!rpcErr && rpcData && rpcData.length > 0) {
        setAccountData(rpcData[0]);
        setIsSearching(false);
        return;
      }

      // Fallback to find_user_by_identifier if newer RPC not yet deployed
      const { data: legacyData, error: legacyErr } = await supabase.rpc("find_user_by_identifier", {
        identifier: query,
      });

      if (legacyErr || !legacyData || legacyData.length === 0) {
        setNotFound(true);
      } else {
        const user = legacyData[0];
        const dummyRe = /@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$/i;
        const isDummy = dummyRe.test(user.email || "");

        const { data: prof } = await supabase
          .from("profiles")
          .select("first_name, last_name, role, student_class, admission_number, email, google_email")
          .eq("id", user.id)
          .maybeSingle();

        const googleEmail = prof?.google_email?.trim().toLowerCase() || null;
        const profileEmail = prof?.email && !dummyRe.test(prof.email) ? prof.email : null;
        const targetEmail = googleEmail || profileEmail || (!isDummy ? user.email : null);
        let masked: string | undefined;
        let maskedGoogle: string | null = null;

        if (targetEmail && targetEmail.includes("@")) {
          const [u, domain] = targetEmail.split("@");
          masked = u.length <= 2 ? `${u[0]}***@${domain}` : `${u[0]}***${u[u.length - 1]}@${domain}`;
        }
        if (googleEmail && googleEmail.includes("@")) {
          const [u, domain] = googleEmail.split("@");
          maskedGoogle = `${u[0]}***@${domain}`;
        }

        setAccountData({
          user_id: user.id,
          auth_email: user.email,
          first_name: prof?.first_name || "User",
          last_name: prof?.last_name || "",
          role: prof?.role || "student",
          student_class: prof?.student_class || undefined,
          admission_number: prof?.admission_number || query,
          has_personal_email: Boolean(targetEmail),
          masked_email: masked,
          is_dummy_email: isDummy && !profileEmail && !googleEmail,
          has_google_linked: Boolean(googleEmail),
          masked_google_email: maskedGoogle,
        });
      }
    } catch (e: any) {
      console.error("Account recovery lookup error:", e);
      setNotFound(true);
    } finally {
      setIsSearching(false);
    }
  };

  const handleSendEmail = async () => {
    if (!accountData || cooldown > 0) return;
    if (!captchaToken) {
      toast({
        title: "Verification required",
        description: "Complete the security check before requesting a reset code.",
        variant: "destructive",
      });
      return;
    }

    setIsSendingEmail(true);
    try {
      const { data, error } = await supabase.functions.invoke("send-password-reset", {
        body: {
          identifier: recoveryLookupKey,
          captchaToken,
          redirectTo: `${window.location.origin}/reset-password`,
          mode: "both",
        },
      });

      if (error) throw error;

      setEmailSent(true);
      setShowOtpForm(true);
      setOtpVerified(false);
      setOtpError("");
      setCaptchaToken("");
      setCaptchaResetKey((key) => key + 1);
      setRateLimitHit(false);
      setCooldown(data?.cooldownSeconds || 60);
      toast({
        title: "Reset Code & Link Sent",
        description: `Check ${accountData.masked_email || "your registered email"} for your 6-digit OTP code or reset link.`,
      });
    } catch (err: any) {
      setCaptchaToken("");
      setCaptchaResetKey((key) => key + 1);
      const message = await supabaseFunctionErrorMessage(err, "Failed to send reset email. Please try again later.");
      const isRateLimit =
        message.toLowerCase().includes("wait") ||
        message.toLowerCase().includes("rate limit") ||
        message.toLowerCase().includes("limit reached") ||
        err.status === 429;
      if (isRateLimit) {
        setRateLimitHit(true);
        setCooldown(90);
        toast({
          title: "Please Wait Before Resending",
          description: message || "Too many requests in a short time. Use Google or the librarian reset below.",
          variant: "destructive",
        });
      } else {
        toast({
          title: "Email Dispatch Failed",
          description: message,
          variant: "destructive",
        });
      }
    } finally {
      setIsSendingEmail(false);
    }
  };

  const handleVerifyOtp = async (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    const cleaned = otpCode.replace(/\D/g, "");
    if (cleaned.length !== 6) {
      setOtpError("Enter the 6-digit code from your email.");
      return;
    }

    setIsVerifyingOtp(true);
    setOtpError("");
    try {
      const { data, error } = await supabase.functions.invoke("verify-password-reset-otp", {
        body: { identifier: recoveryLookupKey, otp: cleaned, verifyOnly: true },
      });
      if (error) throw error;
      if (data?.error) throw new Error(data.error);

      setOtpVerified(true);
      toast({
        title: "Code Verified!",
        description: "Now choose a strong new password for your account.",
      });
    } catch (err: any) {
      const message = await supabaseFunctionErrorMessage(err, "Invalid or expired verification code.");
      setOtpError(message);
    } finally {
      setIsVerifyingOtp(false);
    }
  };

  const handleResetPasswordWithOtp = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canSubmitOtpPassword) return;

    setIsResettingWithOtp(true);
    setOtpError("");
    try {
      const cleaned = otpCode.replace(/\D/g, "");
      const { data, error } = await supabase.functions.invoke("verify-password-reset-otp", {
        body: { identifier: recoveryLookupKey, otp: cleaned, newPassword },
      });
      if (error) throw error;
      if (data?.error) throw new Error(data.error);

      setOtpResetDone(true);
      toast({
        title: "Password Reset Successful!",
        description: "You can now sign in with your new password.",
      });
    } catch (err: any) {
      const message = await supabaseFunctionErrorMessage(err, "Could not reset password. Please try again.");
      setOtpError(message);
    } finally {
      setIsResettingWithOtp(false);
    }
  };

  const handleRequestLibrarianReset = async () => {
    if (!accountData) return;

    setIsSubmittingTicket(true);
    try {
      const adm = accountData.admission_number || identifier;
      const fullName = `${accountData.first_name || ""} ${accountData.last_name || ""}`.trim() || "Student";
      const studentClass = accountData.student_class || "Unspecified";

      const subject = `Password Reset Request: ${adm} (${fullName})`;
      const description = `Student requested password reset assistance for account: ${fullName} (Admission: ${adm}, Class: ${studentClass}). ${
        studentNote.trim() ? `Student Note: "${studentNote.trim()}"` : ""
      } Please reset their account to Welcome@123 or provide a temporary password.`;

      const { data, error } = await supabase.rpc("submit_public_support_ticket", {
        p_admission: adm,
        p_full_name: fullName,
        p_email: accountData.has_personal_email ? accountData.auth_email : null,
        p_student_class: studentClass,
        p_role: accountData.role || "student",
        p_category: "account",
        p_subject: subject,
        p_description: description,
        p_priority: "high",
      });

      if (error) throw error;

      const ticketNumber = Array.isArray(data) ? data[0]?.ticket_number : (data as any)?.ticket_number;
      setSubmittedTicketNo(ticketNumber || "SUBMITTED");
      toast({
        title: "Request Sent to Librarian!",
        description: `Ticket ${ticketNumber || ""} created. The library teacher will assist you shortly.`,
      });
    } catch (err: any) {
      toast({
        title: "Request Failed",
        description: err.message || "Could not submit reset request. Please visit the library desk.",
        variant: "destructive",
      });
    } finally {
      setIsSubmittingTicket(false);
    }
  };

  if (otpResetDone) {
    return (
      <div className="space-y-5 py-4 text-center animate-in zoom-in-95 duration-200">
        <div className="w-16 h-16 bg-emerald-500/15 border border-emerald-500/30 rounded-2xl flex items-center justify-center mx-auto">
          <CheckCircle2 className="h-9 w-9 text-emerald-600 dark:text-emerald-400" />
        </div>
        <div className="space-y-1.5">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-bold bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border border-emerald-500/20">
            <ShieldCheck className="h-3.5 w-3.5" /> Password Updated
          </span>
          <h3 className="text-2xl font-black text-foreground tracking-tight">All Set!</h3>
          <p className="text-xs text-muted-foreground max-w-xs mx-auto leading-relaxed">
            Your new password has been saved. Use it now to sign in to your library account.
          </p>
        </div>
        <Button
          type="button"
          onClick={onBackToLogin}
          className="w-full h-11 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-sm shadow-md"
        >
          Back to Sign In
        </Button>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-in fade-in duration-200">
      {/* Header */}
      <div>
        <h3 className="text-2xl font-black text-foreground tracking-tight">Account Recovery</h3>
        <p className="text-xs text-muted-foreground mt-1">
          Reset your password via Google, email OTP code, recovery link, or librarian request.
        </p>
      </div>

      {/* Google Fast Recovery */}
      <div className="space-y-2">
        <Button
          type="button"
          variant="outline"
          onClick={handleGoogleReset}
          disabled={isGoogleResetting}
          className="h-11 sm:h-12 w-full rounded-xl border border-border bg-card text-foreground hover:bg-muted font-semibold text-sm shadow-xs transition-all flex items-center justify-center gap-2.5 active:scale-[0.99]"
        >
          {isGoogleResetting ? (
            <RefreshCw className="h-4 w-4 animate-spin text-foreground" />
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
        <p className="text-[11px] text-center text-muted-foreground">
          Works immediately if your Google account is linked to your library ID.
        </p>
      </div>

      <div className="relative my-3 flex items-center justify-center">
        <div className="absolute inset-0 flex items-center">
          <div className="w-full border-t border-border" />
        </div>
        <div className="relative bg-card px-3 text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
          Or find account by admission no.
        </div>
      </div>

      {/* Step 1: Account Lookup Input */}
      {!accountData ? (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            handleLookup();
          }}
          className="space-y-4"
        >
          <div className="space-y-1.5">
            <Label htmlFor="recIdentifier" className="text-xs font-bold text-foreground uppercase tracking-wider">
              Admission No. / Email / Username
            </Label>
            <Input
              id="recIdentifier"
              type="text"
              placeholder="e.g. 12345 or your email"
              value={identifier}
              onChange={(e) => {
                setIdentifier(e.target.value);
                if (notFound) setNotFound(false);
              }}
              className="h-11 rounded-xl border-border focus-visible:ring-indigo-500 font-medium"
              required
              autoFocus
            />
            <p className="text-[11px] text-muted-foreground">
              Students: Enter your admission number or linked Gmail. Staff: Enter your email or username.
            </p>
          </div>

          {notFound && (
            <div className="p-3.5 bg-red-500/10 border border-red-500/30 rounded-xl text-xs text-red-700 dark:text-red-300 space-y-1.5 animate-in fade-in">
              <div className="flex items-center gap-2 font-bold">
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>Account Not Found</span>
              </div>
              <p className="text-[11px] opacity-90">
                We couldn't find an account matching "{identifier}". Double-check your admission number or contact the library teacher.
              </p>
            </div>
          )}

          <Button
            type="submit"
            disabled={isSearching || !identifier.trim()}
            className="w-full h-11 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-sm shadow-md shadow-indigo-600/20 active:scale-[0.98] transition-all"
          >
            {isSearching ? (
              <span className="flex items-center gap-2">
                <RefreshCw className="h-4 w-4 animate-spin" /> Looking Up Account…
              </span>
            ) : (
              "Find My Account"
            )}
          </Button>
        </form>
      ) : (
        /* Step 2: Smart Recovery Options */
        <div className="space-y-4 animate-in fade-in">
          {/* User Preview Badge */}
          <div className="p-3.5 bg-indigo-500/10 border border-indigo-500/20 rounded-2xl flex items-center justify-between gap-3">
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="w-10 h-10 rounded-xl bg-indigo-600 text-white flex items-center justify-center font-bold text-sm shrink-0 shadow-xs">
                {accountData.first_name[0]?.toUpperCase() || "U"}
              </div>
              <div className="min-w-0">
                <p className="text-xs font-black text-foreground truncate">
                  {accountData.first_name} {accountData.last_name || ""}
                </p>
                <div className="flex flex-wrap items-center gap-1.5 text-[10px] text-muted-foreground mt-0.5">
                  <Badge variant="outline" className="text-[9px] px-1.5 py-0 uppercase font-bold bg-background text-indigo-600 dark:text-indigo-400 border-indigo-500/30">
                    {accountData.role}
                  </Badge>
                  {accountData.student_class && <span>Class {accountData.student_class}</span>}
                  {accountData.admission_number && <span>• Adm: {accountData.admission_number}</span>}
                </div>
              </div>
            </div>

            <Button
              variant="ghost"
              size="sm"
              onClick={() => {
                setAccountData(null);
                setEmailSent(false);
                setSubmittedTicketNo(null);
                resetOtpState();
              }}
              className="text-[11px] h-7 px-2 text-muted-foreground hover:text-foreground shrink-0"
            >
              Change
            </Button>
          </div>

          {/* Google Link Status Hint */}
          {accountData.has_google_linked && (
            <div className="p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/25 flex items-center justify-between gap-2">
              <div className="flex items-center gap-2 min-w-0">
                <CheckCircle2 className="h-4 w-4 text-emerald-600 dark:text-emerald-400 shrink-0" />
                <div className="text-[11px] min-w-0">
                  <p className="font-bold text-emerald-800 dark:text-emerald-300">Google Account Linked</p>
                  <p className="text-emerald-700/80 dark:text-emerald-400/80 truncate">
                    {accountData.masked_google_email || "Click Reset Instantly with Google above"}
                  </p>
                </div>
              </div>
              <Button
                type="button"
                size="sm"
                variant="outline"
                onClick={handleGoogleReset}
                disabled={isGoogleResetting}
                className="h-7 px-2.5 text-[11px] font-bold border-emerald-500/40 text-emerald-700 dark:text-emerald-300 hover:bg-emerald-500/15 shrink-0"
              >
                Use Google
              </Button>
            </div>
          )}

          {/* Flow A: Dummy Student Email without Personal Mailbox */}
          {accountData.is_dummy_email && !accountData.has_personal_email ? (
            <div className="space-y-3.5">
              <div className="p-4 bg-amber-500/10 border border-amber-500/30 rounded-2xl space-y-2.5">
                <div className="flex items-center gap-2 text-amber-800 dark:text-amber-300 font-bold text-xs">
                  <Sparkles className="h-4 w-4 shrink-0" />
                  <span>Student Default Password</span>
                </div>
                <p className="text-xs text-amber-900/90 dark:text-amber-200/90 leading-relaxed">
                  Student accounts without a personal email start with:{" "}
                  <strong className="font-mono bg-background px-1.5 py-0.5 rounded border border-amber-400/50 text-foreground font-black">
                    Welcome@123
                  </strong>
                </p>
                {onUseDefaultPassword && (
                  <Button
                    type="button"
                    onClick={() => onUseDefaultPassword(accountData.admission_number || identifier)}
                    className="w-full h-9 rounded-xl bg-amber-600 hover:bg-amber-700 text-white font-bold text-xs shadow-xs"
                  >
                    Try Default Password Now
                  </Button>
                )}
              </div>

              <div className="p-4 bg-muted/40 border border-border rounded-2xl space-y-3">
                <div className="flex items-center gap-2 text-foreground font-bold text-xs">
                  <GraduationCap className="h-4 w-4 text-indigo-500 shrink-0" />
                  <span>Request Reset from School Librarian</span>
                </div>
                <p className="text-xs text-muted-foreground leading-relaxed">
                  No email is linked to this account. Submit a request and the librarian can reset your password right away.
                </p>

                {submittedTicketNo ? (
                  <div className="p-3 bg-emerald-500/10 border border-emerald-500/30 rounded-xl text-center space-y-1 animate-in zoom-in-95">
                    <CheckCircle2 className="h-6 w-6 text-emerald-600 dark:text-emerald-400 mx-auto" />
                    <p className="text-xs font-bold text-emerald-800 dark:text-emerald-300">Reset Request Dispatched!</p>
                    <p className="text-[11px] text-emerald-700 dark:text-emerald-400">
                      Ticket: <strong className="font-mono font-black">{submittedTicketNo}</strong>
                    </p>
                  </div>
                ) : (
                  <div className="space-y-2">
                    <Input
                      placeholder="Optional note (e.g. Class 10-A Roll 14)"
                      value={studentNote}
                      onChange={(e) => setStudentNote(e.target.value)}
                      className="h-9 text-xs rounded-xl bg-background"
                    />
                    <Button
                      type="button"
                      disabled={isSubmittingTicket}
                      onClick={handleRequestLibrarianReset}
                      className="w-full h-9 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-xs shadow-xs"
                    >
                      {isSubmittingTicket ? (
                        <span className="flex items-center gap-2">
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" /> Submitting…
                        </span>
                      ) : (
                        "Send Reset Request to Librarian"
                      )}
                    </Button>
                  </div>
                )}
              </div>
            </div>
          ) : (
            /* Flow B: Real Email Available — Sends BOTH 6-digit OTP & Recovery Link via Resend/Brevo */
            <div className="space-y-3.5">
              <div className="p-4 bg-muted/40 border border-border rounded-2xl space-y-3">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2 text-foreground font-bold text-xs">
                    <Mail className="h-4 w-4 text-indigo-500 shrink-0" />
                    <span>Email OTP & Reset Link</span>
                  </div>
                  <Badge variant="outline" className="text-[9px] font-bold bg-background text-muted-foreground">
                    Resend • Brevo
                  </Badge>
                </div>

                <p className="text-xs text-muted-foreground leading-relaxed">
                  We'll email a <strong className="text-foreground">6-digit OTP code</strong> and a direct reset link to:
                </p>
                <div className="p-2.5 bg-background border border-border rounded-xl font-mono text-xs font-bold text-foreground text-center select-all">
                  {accountData.masked_email || accountData.auth_email}
                </div>

                {!emailSent && (
                  <>
                    <TurnstileCaptcha onToken={setCaptchaToken} resetKey={captchaResetKey} />
                    <Button
                      type="button"
                      disabled={isSendingEmail || cooldown > 0 || !captchaToken}
                      onClick={handleSendEmail}
                      className="w-full h-10 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-xs shadow-md shadow-indigo-600/20 active:scale-[0.98] transition-all"
                    >
                      {isSendingEmail ? (
                        <span className="flex items-center gap-2">
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" /> Sending Code & Link…
                        </span>
                      ) : (
                        "Send OTP Code & Reset Link"
                      )}
                    </Button>
                  </>
                )}

                {emailSent && (
                  <div className="p-3 bg-emerald-500/10 border border-emerald-500/25 rounded-xl space-y-1.5 text-center animate-in zoom-in-95">
                    <CheckCircle2 className="h-5 w-5 text-emerald-600 dark:text-emerald-400 mx-auto" />
                    <p className="text-xs font-bold text-emerald-800 dark:text-emerald-300">Email Sent! Check Inbox & Spam</p>
                    <p className="text-[11px] text-emerald-700/90 dark:text-emerald-400/90">
                      Click the link in the email <strong>or</strong> enter the 6-digit OTP below.
                    </p>
                    {cooldown > 0 ? (
                      <p className="text-[10px] text-muted-foreground pt-0.5">
                        Resend available in <strong className="text-indigo-500 font-mono">{cooldown}s</strong>
                      </p>
                    ) : (
                      <div className="space-y-2 pt-1">
                        <TurnstileCaptcha onToken={setCaptchaToken} resetKey={captchaResetKey} />
                        <Button
                          variant="outline"
                          size="sm"
                          disabled={!captchaToken || isSendingEmail}
                          onClick={handleSendEmail}
                          className="h-8 text-xs font-bold border-emerald-500/40"
                        >
                          {isSendingEmail ? "Sending…" : "Resend Code & Link"}
                        </Button>
                      </div>
                    )}
                  </div>
                )}

                {!showOtpForm && (
                  <button
                    type="button"
                    onClick={() => setShowOtpForm(true)}
                    className="w-full text-center text-[11px] font-semibold text-indigo-600 dark:text-indigo-400 hover:underline pt-0.5 flex items-center justify-center gap-1"
                  >
                    <Hash className="h-3 w-3" /> Already have a 6-digit OTP code? Enter it here
                  </button>
                )}

                {/* Inline OTP Verification + New Password Form */}
                {showOtpForm && (
                  <div className="pt-3 border-t border-border space-y-3 animate-in fade-in">
                    <div className="flex items-center justify-between">
                      <p className="text-xs font-bold text-foreground flex items-center gap-1.5">
                        <KeyRound className="h-3.5 w-3.5 text-indigo-500" />
                        {otpVerified ? "Set Your New Password" : "Enter 6-Digit OTP Code"}
                      </p>
                      {otpVerified && (
                        <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border-emerald-500/30 text-[10px]">
                          Verified
                        </Badge>
                      )}
                    </div>

                    {otpError && (
                      <div className="p-2.5 bg-red-500/10 border border-red-500/30 rounded-lg text-[11px] text-red-700 dark:text-red-300 flex items-start gap-1.5">
                        <AlertCircle className="h-3.5 w-3.5 shrink-0 mt-0.5" />
                        <span>{otpError}</span>
                      </div>
                    )}

                    {!otpVerified ? (
                      <form onSubmit={handleVerifyOtp} className="space-y-2.5">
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
                          className="h-12 text-center font-mono text-2xl font-black tracking-[0.45em] rounded-xl bg-background border-border"
                          autoComplete="one-time-code"
                        />
                        <Button
                          type="submit"
                          disabled={isVerifyingOtp || otpCode.length !== 6}
                          className="w-full h-10 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white font-bold text-xs"
                        >
                          {isVerifyingOtp ? (
                            <span className="flex items-center gap-2">
                              <RefreshCw className="h-3.5 w-3.5 animate-spin" /> Verifying Code…
                            </span>
                          ) : (
                            "Verify 6-Digit Code"
                          )}
                        </Button>
                      </form>
                    ) : (
                      <form onSubmit={handleResetPasswordWithOtp} className="space-y-3">
                        <div className="space-y-1">
                          <Label className="text-[11px] font-bold text-muted-foreground uppercase">New Password</Label>
                          <div className="relative">
                            <Input
                              type={showNewPassword ? "text" : "password"}
                              placeholder="Min. 8 characters"
                              value={newPassword}
                              onChange={(e) => setNewPassword(e.target.value)}
                              className="h-10 pr-10 rounded-xl bg-background text-sm"
                              autoComplete="new-password"
                              required
                            />
                            <button
                              type="button"
                              onClick={() => setShowNewPassword((v) => !v)}
                              className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground"
                              tabIndex={-1}
                            >
                              {showNewPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                            </button>
                          </div>
                        </div>

                        {newPassword.length > 0 && (
                          <div className="space-y-1.5">
                            <div className="flex items-center justify-between text-[10px]">
                              <span className="text-muted-foreground font-medium">Strength</span>
                              <span className={`font-bold ${strengthInfo.textCol}`}>{strengthInfo.text}</span>
                            </div>
                            <div className="h-1.5 w-full bg-muted rounded-full overflow-hidden">
                              <div className={`h-full transition-all duration-300 ${strengthInfo.color}`} style={{ width: strengthInfo.width }} />
                            </div>
                            <div className="grid grid-cols-2 gap-1 pt-0.5 text-[10px]">
                              {requirements.map((r) => (
                                <div key={r.id} className="flex items-center gap-1">
                                  {r.met ? (
                                    <Check className="h-3 w-3 text-emerald-500 shrink-0" />
                                  ) : (
                                    <span className="w-1.5 h-1.5 rounded-full bg-muted-foreground/40 ml-0.5 mr-0.5 shrink-0" />
                                  )}
                                  <span className={r.met ? "text-foreground font-medium" : "text-muted-foreground"}>{r.label}</span>
                                </div>
                              ))}
                            </div>
                          </div>
                        )}

                        <div className="space-y-1">
                          <Label className="text-[11px] font-bold text-muted-foreground uppercase">Confirm Password</Label>
                          <div className="relative">
                            <Input
                              type={showConfirmPassword ? "text" : "password"}
                              placeholder="Re-enter new password"
                              value={confirmPassword}
                              onChange={(e) => setConfirmPassword(e.target.value)}
                              className={`h-10 pr-10 rounded-xl bg-background text-sm ${
                                passwordsMatch ? "border-emerald-500" : passwordsMismatch ? "border-red-400" : ""
                              }`}
                              autoComplete="new-password"
                              required
                            />
                            <button
                              type="button"
                              onClick={() => setShowConfirmPassword((v) => !v)}
                              className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground"
                              tabIndex={-1}
                            >
                              {showConfirmPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                            </button>
                          </div>
                          {confirmPassword.length > 0 && (
                            <p className={`text-[10px] font-semibold flex items-center gap-1 ${passwordsMatch ? "text-emerald-600" : "text-red-500"}`}>
                              {passwordsMatch ? <><Check className="h-3 w-3" /> Passwords match</> : <><X className="h-3 w-3" /> Passwords do not match</>}
                            </p>
                          )}
                        </div>

                        <Button
                          type="submit"
                          disabled={!canSubmitOtpPassword}
                          className="w-full h-10 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-xs shadow-sm"
                        >
                          {isResettingWithOtp ? (
                            <span className="flex items-center gap-2">
                              <RefreshCw className="h-3.5 w-3.5 animate-spin" /> Resetting Password…
                            </span>
                          ) : (
                            "Save New Password"
                          )}
                        </Button>
                      </form>
                    )}
                  </div>
                )}

                {rateLimitHit && (
                  <div className="p-3 bg-amber-500/10 border border-amber-500/30 rounded-xl text-[11px] text-amber-800 dark:text-amber-300 leading-relaxed">
                    <strong>Rate limit active:</strong> Please wait for the timer, use Google above, or submit a librarian reset ticket below.
                  </div>
                )}
              </div>

              {/* Option 2: Librarian Reset Ticket */}
              <div className="p-4 bg-muted/40 border border-border rounded-2xl space-y-3">
                <div className="flex items-center gap-2 text-foreground font-bold text-xs">
                  <GraduationCap className="h-4 w-4 text-indigo-500 shrink-0" />
                  <span>Option 2: Request Reset from School Librarian</span>
                </div>
                <p className="text-xs text-muted-foreground leading-relaxed">
                  If you can't access your email, the school librarian can reset your password directly.
                </p>

                {submittedTicketNo ? (
                  <div className="p-3 bg-emerald-500/10 border border-emerald-500/30 rounded-xl text-center space-y-1 animate-in zoom-in-95">
                    <CheckCircle2 className="h-5 w-5 text-emerald-600 dark:text-emerald-400 mx-auto" />
                    <p className="text-xs font-bold text-emerald-800 dark:text-emerald-300">Reset Request Dispatched!</p>
                    <p className="text-[11px] text-emerald-700 dark:text-emerald-400">
                      Ticket: <strong className="font-mono font-black">{submittedTicketNo}</strong>
                    </p>
                  </div>
                ) : (
                  <div className="space-y-2">
                    <Input
                      placeholder="Optional note for the librarian"
                      value={studentNote}
                      onChange={(e) => setStudentNote(e.target.value)}
                      className="h-9 text-xs rounded-xl bg-background"
                    />
                    <Button
                      type="button"
                      disabled={isSubmittingTicket}
                      onClick={handleRequestLibrarianReset}
                      className="w-full h-9 rounded-xl bg-slate-800 hover:bg-slate-900 dark:bg-slate-700 dark:hover:bg-slate-600 text-white font-bold text-xs shadow-xs"
                    >
                      {isSubmittingTicket ? (
                        <span className="flex items-center gap-2">
                          <RefreshCw className="h-3.5 w-3.5 animate-spin" /> Submitting Request…
                        </span>
                      ) : (
                        "Submit Ticket to Librarian Desk"
                      )}
                    </Button>
                  </div>
                )}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Back to Login */}
      <div className="pt-2 text-center border-t border-border">
        <Button
          variant="ghost"
          onClick={onBackToLogin}
          type="button"
          className="text-xs font-semibold text-muted-foreground hover:text-foreground"
        >
          <ArrowLeft className="h-3.5 w-3.5 mr-1" /> Back to Sign In
        </Button>
      </div>
    </div>
  );
};
