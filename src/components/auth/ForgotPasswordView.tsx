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
}

const PASSWORD_RE = {
  lower: /[a-z]/,
  upper: /[A-Z]/,
  number: /[0-9]/,
  special: /[^A-Za-z0-9]/,
};

export const ForgotPasswordView: React.FC<ForgotPasswordViewProps> = ({
  onBackToLogin,
  initialIdentifier = "",
}) => {
  const { toast } = useToast();
  const [identifier, setIdentifier] = useState(initialIdentifier);
  const [isSearching, setIsSearching] = useState(false);
  const [accountData, setAccountData] = useState<AccountRecoveryData | null>(null);
  const [notFound, setNotFound] = useState(false);

  // Email OTP + Link state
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

  const recoveryLookupKey =
    identifier.trim() ||
    accountData?.admission_number ||
    accountData?.auth_email ||
    "";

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
          .select("first_name, last_name, role, student_class, admission_number, email, google_email, notification_email")
          .eq("id", user.id)
          .maybeSingle();

        const googleEmail = prof?.google_email?.trim().toLowerCase() || null;
        const notifEmail = prof?.notification_email && !dummyRe.test(prof.notification_email) ? prof.notification_email : null;
        const profileEmail = prof?.email && !dummyRe.test(prof.email) ? prof.email : null;
        const targetEmail = googleEmail || notifEmail || profileEmail || (!isDummy ? user.email : null);
        let masked: string | undefined;

        if (targetEmail && targetEmail.includes("@")) {
          const [u, domain] = targetEmail.split("@");
          masked = u.length <= 2 ? `${u[0]}***@${domain}` : `${u[0]}***${u[u.length - 1]}@${domain}`;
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
          is_dummy_email: isDummy && !targetEmail,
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
      }
      toast({
        title: isRateLimit ? "Please Wait Before Resending" : "Email Dispatch Failed",
        description: message,
        variant: "destructive",
      });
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
        <h3 className="text-2xl font-black text-foreground tracking-tight">Reset Password</h3>
        <p className="text-xs text-muted-foreground mt-1">
          We'll send a 6-digit OTP code and a reset link to your registered Gmail address.
        </p>
      </div>

      {/* Step 1: Account Lookup */}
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
              placeholder="e.g. 12345 or yourname@gmail.com"
              value={identifier}
              onChange={(e) => {
                setIdentifier(e.target.value);
                if (notFound) setNotFound(false);
              }}
              className="h-11 rounded-xl border-border focus-visible:ring-indigo-500 font-medium"
              required
              autoFocus
            />
          </div>

          {notFound && (
            <div className="p-3.5 bg-red-500/10 border border-red-500/30 rounded-xl text-xs text-red-700 dark:text-red-300 space-y-1 animate-in fade-in">
              <div className="flex items-center gap-2 font-bold">
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>Account Not Found</span>
              </div>
              <p className="text-[11px] opacity-90">
                No account matched "{identifier}". Double-check your admission number or email address.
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
                <RefreshCw className="h-4 w-4 animate-spin" /> Finding Account…
              </span>
            ) : (
              "Continue"
            )}
          </Button>
        </form>
      ) : (
        /* Step 2: Email OTP & Link Reset */
        <div className="space-y-4 animate-in fade-in">
          <div className="p-3.5 bg-indigo-500/10 border border-indigo-500/20 rounded-2xl flex items-center justify-between gap-3">
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="w-10 h-10 rounded-xl bg-indigo-600 text-white flex items-center justify-center font-bold text-sm shrink-0">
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
                resetOtpState();
              }}
              className="text-[11px] h-7 px-2 text-muted-foreground hover:text-foreground shrink-0"
            >
              Change
            </Button>
          </div>

          {!accountData.has_personal_email && accountData.is_dummy_email ? (
            <div className="p-4 bg-amber-500/10 border border-amber-500/30 rounded-2xl text-xs text-amber-800 dark:text-amber-300 space-y-1.5">
              <div className="flex items-center gap-2 font-bold">
                <AlertCircle className="h-4 w-4 shrink-0" />
                <span>No Personal Email Linked</span>
              </div>
              <p className="text-[11px] leading-relaxed">
                This account does not have a valid Gmail address yet. Please contact the school librarian to reset your password and add your Gmail.
              </p>
            </div>
          ) : (
            <div className="p-4 bg-muted/40 border border-border rounded-2xl space-y-3">
              <div className="flex items-center gap-2 text-foreground font-bold text-xs">
                <Mail className="h-4 w-4 text-indigo-500 shrink-0" />
                <span>Email OTP & Reset Link</span>
              </div>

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
                  <p className="text-xs font-bold text-emerald-800 dark:text-emerald-300">Sent! Check Inbox & Spam</p>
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
                  <strong>Rate limit active:</strong> Please wait for the timer before requesting another code.
                </div>
              )}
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
