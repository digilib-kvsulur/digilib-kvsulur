import { useEffect, useState } from "react";
import { Mail, Loader2, ShieldAlert } from "lucide-react";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { supabase } from "@/integrations/supabase/client";
import { sendEmailVerifiedEmail } from "@/lib/autoEmail";
import { ALLOWED_EMAIL_HINT, isAllowedEmail, normalizeEmail } from "@/lib/emailValidation";

interface NotificationEmailDialogProps {
  open: boolean;
  userId: string;
  currentEmail?: string | null;
  forceGmailMigration?: boolean;
  onComplete: (updatedEmail?: string) => void;
}

const isPlaceholderEmail = (email = "") => !isAllowedEmail(email);

export default function NotificationEmailDialog({
  open,
  userId,
  currentEmail,
  forceGmailMigration = false,
  onComplete,
}: NotificationEmailDialogProps) {
  const [email, setEmail] = useState("");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (open) {
      setEmail(currentEmail && !isPlaceholderEmail(currentEmail) ? currentEmail : "");
      setError("");
    }
  }, [open, currentEmail]);

  const save = async (event: React.FormEvent) => {
    event.preventDefault();
    const normalizedEmail = normalizeEmail(email);
    if (!isAllowedEmail(normalizedEmail)) {
      setError(ALLOWED_EMAIL_HINT);
      return;
    }

    setLoading(true);
    setError("");
    const confirmedAt = new Date().toISOString();
    const { error: updateError } = await supabase
      .from("profiles")
      .update({
        email: normalizedEmail,
        notification_email: normalizedEmail,
        notification_email_confirmed_at: confirmedAt,
        updated_at: confirmedAt,
      })
      .eq("id", userId);

    setLoading(false);
    if (updateError) {
      setError("We could not save your email. Please try again.");
      return;
    }

    try {
      const cached = localStorage.getItem("dlms_user_profile");
      if (cached) {
        const parsed = JSON.parse(cached);
        if (parsed?.id === userId) {
          localStorage.setItem(
            "dlms_user_profile",
            JSON.stringify({
              ...parsed,
              email: normalizedEmail,
              notification_email: normalizedEmail,
              notification_email_confirmed_at: confirmedAt,
            })
          );
        }
      }
    } catch {}

    sendEmailVerifiedEmail(userId, normalizedEmail);
    onComplete(normalizedEmail);
  };

  return (
    <Dialog open={open} onOpenChange={() => {}}>
      <DialogContent
        className="w-[calc(100vw-2rem)] max-w-md rounded-2xl [&>button]:hidden"
        onPointerDownOutside={(e) => e.preventDefault()}
        onEscapeKeyDown={(e) => e.preventDefault()}
      >
        <DialogHeader className="space-y-2 text-center">
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-amber-500/15 text-amber-600 dark:text-amber-400">
            {forceGmailMigration ? <ShieldAlert className="h-6 w-6" /> : <Mail className="h-6 w-6" />}
          </div>
          <DialogTitle>
            {forceGmailMigration ? "Gmail Address Required" : "Update your email"}
          </DialogTitle>
          <DialogDescription>
            {forceGmailMigration
              ? "Your current account email is not a Gmail address. To continue using DLMS and receive password reset OTPs, links, and library alerts, please update to your personal Gmail address."
              : "Enter your Gmail address where you would like to receive password reset codes, library news, notices, and account updates."}
          </DialogDescription>
        </DialogHeader>

        {forceGmailMigration && currentEmail && (
          <div className="rounded-xl border border-amber-500/30 bg-amber-500/10 px-3 py-2 text-xs text-amber-800 dark:text-amber-300">
            Current email: <span className="font-mono font-semibold">{currentEmail}</span> (must be replaced with{" "}
            <span className="font-semibold">@gmail.com</span>)
          </div>
        )}

        <form onSubmit={save} className="space-y-4 pt-1">
          {error && (
            <Alert variant="destructive">
              <AlertDescription>{error}</AlertDescription>
            </Alert>
          )}
          <div className="space-y-2">
            <Label htmlFor="notification-email">Gmail address</Label>
            <Input
              id="notification-email"
              type="email"
              value={email}
              onChange={(e) => {
                setEmail(e.target.value);
                if (error) setError("");
              }}
              placeholder="yourname@gmail.com"
              autoComplete="email"
              required
              autoFocus
            />
          </div>
          <p className="text-xs text-muted-foreground">{ALLOWED_EMAIL_HINT}</p>
          <Button type="submit" className="w-full" disabled={loading}>
            {loading ? (
              <>
                <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                Saving…
              </>
            ) : (
              "Save Gmail & Continue"
            )}
          </Button>
        </form>
      </DialogContent>
    </Dialog>
  );
}
