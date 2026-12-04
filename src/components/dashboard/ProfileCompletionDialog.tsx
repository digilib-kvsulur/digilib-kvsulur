import { useState } from "react";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { Loader2, Sparkles, KeyRound, Mail, Phone, GraduationCap, Hash, UserCheck, User } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { sendFirstLoginEmail, sendEmailVerifiedEmail } from "@/lib/autoEmail";
import { ALLOWED_EMAIL_HINT, isAllowedEmail } from "@/lib/emailValidation";

interface ProfileCompletionDialogProps {
  open: boolean;
  user: any;
  onComplete: () => void;
}

export default function ProfileCompletionDialog({ open, user, onComplete }: ProfileCompletionDialogProps) {
  const [firstName, setFirstName] = useState(user?.first_name || "");
  const [lastName, setLastName] = useState(user?.last_name || "");
  const [studentClass, setStudentClass] = useState(user?.student_class || "");
  const [rollNumber, setRollNumber] = useState("");
  const [phone, setPhone] = useState("");
  const [email, setEmail] = useState("");
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const [errorMsg, setErrorMsg] = useState("");
  const { toast } = useToast();

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg("");

    if (!firstName.trim() || !studentClass.trim() || !rollNumber.trim() || !phone.trim() || !email.trim() || !username.trim() || !password.trim()) {
      setErrorMsg("Please fill in all required fields.");
      return;
    }
    if (!isAllowedEmail(email)) {
      setErrorMsg(ALLOWED_EMAIL_HINT);
      return;
    }

    if (password.length < 6) {
      setErrorMsg("Password must be at least 6 characters long.");
      return;
    }

    if (password === "Welcome@123") {
      setErrorMsg("You must choose a new password different from the default one.");
      return;
    }

    if (password !== confirmPassword) {
      setErrorMsg("Passwords do not match.");
      return;
    }

    setLoading(true);
    try {
      // 0) Ensure an active auth session exists before attempting updateUser
      let { data: { session } } = await supabase.auth.getSession();
      if (!session) {
        const { data: refreshData } = await supabase.auth.refreshSession();
        session = refreshData?.session || null;
      }

      if (!session) {
        throw new Error("Your login session has expired. Please sign in again to complete your profile setup.");
      }

      const activeUserId = user?.id || session.user.id;

      // 1) Update auth password & metadata atomically in one call.
      //    The dummy auth email stays in auth.users — we do NOT change it here to avoid lockout.
      const { error: authError } = await supabase.auth.updateUser({
        password: password,
        data: { needs_profile_update: false }
      });
      if (authError) throw authError;

      // 2) Update public profiles table with real student email and profile info
      const { error: profileError } = await supabase
        .from("profiles")
        .update({
          first_name: firstName.trim(),
          last_name: lastName.trim(),
          student_class: studentClass.trim(),
          roll_number: rollNumber.trim(),
          phone: phone.trim(),
          email: email.trim(),
          notification_email: email.trim().toLowerCase(),
          notification_email_confirmed_at: new Date().toISOString(),
          username: username.trim().toLowerCase(),
          needs_profile_update: false,
          updated_at: new Date().toISOString()
        })
        .eq("id", activeUserId);

      if (profileError) {
        if (profileError.message?.toLowerCase().includes("unique") || profileError.message?.toLowerCase().includes("username")) {
          throw new Error("This username is already taken. Please choose another username.");
        }
        throw profileError;
      }

      // 3) Force the local session to refresh so checkAuth() reads the new metadata
      await supabase.auth.refreshSession();

      // Trigger welcome & email verification auto-emails
      sendFirstLoginEmail(activeUserId, `${firstName.trim()} ${lastName.trim()}`);
      if (email.trim()) {
        sendEmailVerifiedEmail(activeUserId, email.trim().toLowerCase());
      }

      toast({
        title: "Profile Setup Complete!",
        description: "Your account is now fully set up. Welcome to the library!",
      });

      onComplete();
    } catch (error: any) {
      console.error("Error setting up profile:", error);
      setErrorMsg(error.message || "An error occurred while updating your profile.");
    } finally {
      setLoading(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={() => {}}>
      <DialogContent className="w-[calc(100vw-1.5rem)] sm:w-full max-w-md max-h-[92dvh] overflow-y-auto overscroll-contain border-border/40 bg-card/95 backdrop-blur-xl shadow-2xl p-4 sm:p-6 rounded-2xl [&>button]:hidden">
        <DialogHeader className="text-center space-y-1.5">
          <div className="mx-auto w-11 h-11 bg-primary/10 rounded-2xl flex items-center justify-center text-primary mb-1">
            <Sparkles className="h-5 w-5 animate-pulse" />
          </div>
          <DialogTitle className="text-xl sm:text-2xl font-black tracking-tight text-foreground">
            Complete Your Profile
          </DialogTitle>
          <DialogDescription className="text-xs sm:text-sm text-muted-foreground">
            Welcome to Digital Library & Learning Hub! Let's complete your registration to get started.
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSave} className="space-y-3.5 mt-2">

          {errorMsg && (
            <Alert variant="destructive" className="rounded-xl border-destructive/20 bg-destructive/5 py-2">
              <AlertDescription className="text-xs">{errorMsg}</AlertDescription>
            </Alert>
          )}

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                First Name
              </Label>
              <Input
                value={firstName}
                disabled
                className="rounded-xl border-border/40 bg-muted/40 text-muted-foreground"
              />
            </div>
            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                Last Name
              </Label>
              <Input
                value={lastName}
                disabled
                className="rounded-xl border-border/40 bg-muted/40 text-muted-foreground"
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
              <Hash className="h-3 w-3 text-muted-foreground" /> Admission Number
            </Label>
            <Input
              value={user?.admission_number || ""}
              disabled
              className="rounded-xl border-border/40 bg-muted/40 text-muted-foreground font-mono"
            />
            <p className="text-[10px] text-muted-foreground leading-normal">
              Name and admission number are set by the library and cannot be edited.
            </p>
          </div>


          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                <GraduationCap className="h-3 w-3 text-muted-foreground" /> Class
              </Label>
              <Input
                value={studentClass}
                onChange={(e) => setStudentClass(e.target.value)}
                placeholder="e.g. 8"
                className="rounded-xl border-border/60"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                <Hash className="h-3 w-3 text-muted-foreground" /> Roll Number
              </Label>
              <Input
                value={rollNumber}
                onChange={(e) => setRollNumber(e.target.value)}
                placeholder="e.g. 12"
                className="rounded-xl border-border/60"
                required
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
              <User className="h-3 w-3 text-muted-foreground" /> Choose Username *
            </Label>
            <Input
              value={username}
              onChange={(e) => setUsername(e.target.value.replace(/\s+/g, "").toLowerCase())}
              placeholder="e.g. aarav123"
              className="rounded-xl border-border/60 font-mono text-sm"
              required
            />
            <p className="text-[10px] text-muted-foreground leading-normal">
              Unique handle used to login and search profiles (letters, numbers only).
            </p>
          </div>

          <div className="space-y-1.5">
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
              <Mail className="h-3 w-3 text-muted-foreground" /> Real Email Address
            </Label>
            <Input
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="e.g. aarav@example.com"
              className="rounded-xl border-border/60"
              required
            />
            <p className="text-[10px] text-muted-foreground leading-normal">
              {ALLOWED_EMAIL_HINT} Used for account recovery, library notices, and newsletter updates.
            </p>
          </div>

          <div className="space-y-1.5">
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
              <Phone className="h-3 w-3 text-muted-foreground" /> Phone Contact
            </Label>
            <Input
              type="tel"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="e.g. 9876543210"
              className="rounded-xl border-border/60"
              required
            />
          </div>

          <div className="border-t border-border/30 pt-3 space-y-3">
            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                <KeyRound className="h-3 w-3 text-muted-foreground" /> Choose New Password
              </Label>
              <Input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••"
                className="rounded-xl border-border/60"
                required
              />
            </div>

            <div className="space-y-1.5">
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                Confirm Password
              </Label>
              <Input
                type="password"
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                placeholder="••••••••"
                className="rounded-xl border-border/60"
                required
              />
            </div>
          </div>

          <Button type="submit" disabled={loading} className="w-full h-11 mt-2 rounded-xl gradient-primary border-0 text-base font-bold shadow-lg hover:shadow-xl transition-all">
            {loading ? (
              <><Loader2 className="h-4 w-4 mr-2 animate-spin" />Saving Details...</>
            ) : (
              <><UserCheck className="h-4 w-4 mr-2" />Save and Unlock Dashboard</>
            )}
          </Button>
        </form>
      </DialogContent>
    </Dialog>
  );
}
