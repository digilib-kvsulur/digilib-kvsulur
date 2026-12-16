import { useState, useEffect, useRef } from "react";
import imageCompression from 'browser-image-compression';
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import {
  User, Edit, Save, X, Camera, Settings, Star, GraduationCap, BookOpen, Sparkles, Trophy, Flame
} from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { ALLOWED_EMAIL_HINT, isAllowedEmail, normalizeEmail } from "@/lib/emailValidation";
import { getUserLevel } from "@/lib/userLevelCache";
import { useToast } from "@/hooks/use-toast";
import * as Icons from "lucide-react";
import { RotationalWinnerBadge } from "@/components/rewards/RotationalWinnerBadge";
import ProfilePasswordResetCard from "./ProfilePasswordResetCard";
import { fetchPointsPerAvatarUpload } from "@/lib/librarySettings";
import { sendLevelUpEmail } from "@/lib/autoEmail";
import { UserConnectionsDialog } from "@/components/community/UserConnectionsDialog";
import { ProfileView } from "@/components/community/ProfileView";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from "@/components/ui/dialog";

const OTHER_STREAM = "Other subject combination";
const CLASS_11_STREAMS = [
  "PCM + Computer Science + English",
  "PCB + Informatics Practices + English",
  "PCMB + English",
  "Commerce + English",
  "Commerce + Mathematics + English",
  "Commerce + Informatics Practices + English",
  "Humanities + English",
];

interface StudentProfileProps {
  user: any;
  onProfileUpdate?: () => void;
}

const StudentProfile = ({ user, onProfileUpdate }: StudentProfileProps) => {
  const [isEditing, setIsEditing] = useState(false);
  const [loading, setLoading] = useState(false);
  const [avatarUrl, setAvatarUrl] = useState<string | null>(null);
  const [uploading, setUploading] = useState(false);
  const [social, setSocial] = useState<any>({ posts_count: 0, followers_count: 0, following_count: 0, books_read: 0, quizzes: 0, current_streak: 0 });
  const [levelInfo, setLevelInfo] = useState<any | null>(null);
  const [connectionsDialogOpen, setConnectionsDialogOpen] = useState(false);
  const [connectionsTab, setConnectionsTab] = useState<"followers" | "following">("followers");
  const [viewingProfileId, setViewingProfileId] = useState<string | null>(null);
  const [friendshipsMap, setFriendshipsMap] = useState<Record<string, any>>({});

  const [formData, setFormData] = useState({
    first_name: '', last_name: '', email: '', phone: '',
    student_class: '', subject_stream: '', custom_subject_stream: '', roll_number: '', admission_number: '',
    username: '', bio: ''
  });
  const fileRef = useRef<HTMLInputElement>(null);
  const { toast } = useToast();

  useEffect(() => {
    if (!user) return;
    setFormData({
      first_name: user.first_name || '', last_name: user.last_name || '',
      email: user.email || '', phone: user.phone || '',
      student_class: user.student_class || '',
      subject_stream: user.subject_stream && !CLASS_11_STREAMS.includes(user.subject_stream) ? OTHER_STREAM : user.subject_stream || '',
      custom_subject_stream: user.subject_stream && !CLASS_11_STREAMS.includes(user.subject_stream) ? user.subject_stream : '',
      roll_number: user.roll_number || '',
      admission_number: user.admission_number || '', username: user.username || '',
      bio: user.bio || ''
    });
    loadAvatar(user.avatar_url);
    loadSocial();
    loadUserLevel();
  }, [user]);

  const loadAvatar = async (path?: string | null) => {
    if (!path) { setAvatarUrl(null); return; }
    if (path.startsWith("http")) {
      setAvatarUrl(path);
      return;
    }
    try {
      const { data } = supabase.storage.from("avatars").getPublicUrl(path);
      setAvatarUrl(data?.publicUrl || null);
    } catch (e) {
      console.error("Error loading avatar:", e);
    }
  };

  const loadUserLevel = async () => {
    if (!user?.points && user?.points !== 0) return;
    try {
      const data = await getUserLevel(user.points);
      if (data) setLevelInfo(data);
    } catch (e) {
      console.error('Error fetching level in profile:', e);
    }
  };

  const loadSocial = async () => {
    if (!user?.id) return;
    try {
      const [{ data: full }, { data: extra }] = await Promise.all([
        supabase.rpc("get_public_profile_full", { _id: user.id }),
        supabase.rpc("get_public_profile_stats", { _id: user.id }),
      ]);
      setSocial({ ...(full?.[0] || {}), ...(extra?.[0] || {}) });
    } catch (e) {
      console.error("Error loading social profile info:", e);
    }
  };

  const uploadAvatar = async (file: File) => {
    if (!file) return;
    setUploading(true);
    try {
      const { data: { user: authUser } } = await supabase.auth.getUser();
      const uid = authUser?.id;
      if (!uid) throw new Error("Please log in to update your avatar.");

      const options = {
        maxSizeMB: 1,
        maxWidthOrHeight: 800,
        useWebWorker: true
      };
      const compressedFile = await imageCompression(file, options);

      const rawExt = file.name.split('.').pop() || 'jpg';
      const cleanExt = rawExt.toLowerCase().replace(/[^a-z0-9]/g, '') || 'jpg';
      const path = `${uid}/${Date.now()}.${cleanExt}`;
      console.log("Uploading to path:", path);
      console.log("Auth UID:", uid);
      
      const { error: upErr } = await supabase.storage.from("avatars").upload(path, compressedFile, {
        contentType: compressedFile.type || "image/jpeg",
        cacheControl: "31536000",
      });
      if (upErr) throw upErr;

      // Award points if configured and student uploaded avatar
      const isFirstAvatar = !user?.avatar_url;
      const avatarPoints = await fetchPointsPerAvatarUpload();

      let pointsAwarded = 0;
      let newTotalPoints = (user?.points || 0);

      if (isFirstAvatar && avatarPoints > 0 && user?.role === "student") {
        pointsAwarded = avatarPoints;
        newTotalPoints += pointsAwarded;

        const { error: dbErr } = await supabase.from("profiles").update({
          avatar_url: path,
          points: newTotalPoints,
        }).eq("id", uid);
        if (dbErr) throw dbErr;

        try {
          await supabase.from("notifications").insert({
            target_user_id: uid,
            sent_by: uid,
            title: `+${pointsAwarded} XP Earned! 📸`,
            message: `You earned ${pointsAwarded} points for uploading your profile picture!`,
            type: "points",
          });
        } catch (notifErr) {
          console.warn("Could not insert avatar points notification:", notifErr);
        }

        try {
          sendLevelUpEmail(uid, `+${pointsAwarded} XP for Profile Picture Upload!`, newTotalPoints);
        } catch (mailErr) {
          console.warn("Could not send email for avatar points:", mailErr);
        }
      } else {
        const { error: dbErr } = await supabase.from("profiles").update({ avatar_url: path }).eq("id", uid);
        if (dbErr) throw dbErr;
      }

      await loadAvatar(path);
      if (pointsAwarded > 0) {
        toast({
          title: `Profile picture updated! (+${pointsAwarded} XP)`,
          description: `You earned ${pointsAwarded} points for setting up your profile photo!`
        });
      } else {
        toast({ title: "Profile picture updated successfully!" });
      }
      onProfileUpdate?.();
    } catch (e: any) {
      toast({ title: "Upload failed", description: e.message, variant: "destructive" });
    } finally {
      setUploading(false);
    }
  };

  const handleSave = async () => {
    if (!formData.first_name.trim()) {
      toast({ title: "Validation Error", description: "First name is required", variant: "destructive" });
      return;
    }

    const newEmail = normalizeEmail(formData.email);
    if (!isAllowedEmail(newEmail)) {
      toast({ title: "Email not accepted", description: ALLOWED_EMAIL_HINT, variant: "destructive" });
      return;
    }

    const isClass11 = Number(String(formData.student_class).match(/\d+/)?.[0]) === 11;
    if (isClass11 && formData.subject_stream === OTHER_STREAM && !formData.custom_subject_stream.trim()) {
      toast({ title: "Enter your subjects", description: "Add the subjects in your Class 11 combination.", variant: "destructive" });
      return;
    }
    const selectedStream = formData.subject_stream === OTHER_STREAM
      ? formData.custom_subject_stream.trim()
      : formData.subject_stream.trim();

    try {
      setLoading(true);

      const oldEmail = (user.email || "").trim().toLowerCase();
      let emailNotice = "";

      // 1. If email changed, sync with Supabase Auth
      if (newEmail !== oldEmail) {
        const { error: authError } = await supabase.auth.updateUser({
          email: newEmail,
        }, { emailRedirectTo: `${window.location.origin}/login?email_changed=1` });

        if (authError) {
          throw new Error(`Failed to update auth login email: ${authError.message}`);
        }
        emailNotice = " (Confirmation link sent to your new email)";
      }

      // 2. Update profiles table
      const { error } = await supabase.from('profiles').update({
        first_name: formData.first_name.trim(),
        last_name: formData.last_name.trim(),
        email: newEmail,
        notification_email: newEmail,
        notification_email_confirmed_at: new Date().toISOString(),
        phone: formData.phone.trim(),
        student_class: formData.student_class.trim(),
        subject_stream: isClass11 ? selectedStream || null : null,
        roll_number: formData.roll_number.trim(),
        admission_number: formData.admission_number.trim(),
        username: formData.username.trim(),
        bio: formData.bio.trim(),
        updated_at: new Date().toISOString()
      }).eq('id', user.id);

      if (error) throw error;

      // Update cached local profile session if present
      try {
        const cached = localStorage.getItem("dlms_user_profile");
        if (cached) {
          const parsed = JSON.parse(cached);
          localStorage.setItem("dlms_user_profile", JSON.stringify({
            ...parsed,
            first_name: formData.first_name.trim(),
            last_name: formData.last_name.trim(),
            email: newEmail,
            notification_email: newEmail,
            phone: formData.phone.trim(),
            username: formData.username.trim(),
            student_class: formData.student_class.trim(),
            subject_stream: isClass11 ? selectedStream || null : null,
          }));
        }
      } catch {}

      toast({
        title: "Profile updated successfully!",
        description: `Your profile details have been saved.${emailNotice}`,
      });
      setIsEditing(false);
      onProfileUpdate?.();
    } catch (error: any) {
      toast({ title: "Error", description: error.message || "Failed to update", variant: "destructive" });
    } finally { setLoading(false); }
  };

  const calculateCompleteness = () => {
    const fields = [
      formData.first_name, formData.last_name, formData.username,
      formData.bio, formData.phone, formData.student_class,
      formData.roll_number, formData.admission_number, user.avatar_url
    ];
    const filled = fields.filter(f => !!f).length;
    return Math.round((filled / fields.length) * 100);
  };

  const initials = `${(user?.first_name?.[0] || '').toUpperCase()}${(user?.last_name?.[0] || '').toUpperCase()}`;
  const completeness = calculateCompleteness();
  // Safely resolve the level icon â€” fall back to Star if the DB icon name doesn't match a Lucide export
  const resolvedIcon = levelInfo?.icon_name ? (Icons as any)[levelInfo.icon_name] : null;
  const LevelIcon: React.ComponentType<any> = typeof resolvedIcon === 'function' ? resolvedIcon : Star;

  return (
    <div className="space-y-6">
      <style>{`
        .profile-gradient-mesh {
          background: linear-gradient(135deg, #6366f1 0%, #8b5cf6 40%, #ec4899 100%);
          background-size: 200% 200%;
          animation: profileMeshShimmer 12s ease infinite;
        }
        @keyframes profileMeshShimmer {
          0%   { background-position: 0% 50% }
          50%  { background-position: 100% 50% }
          100% { background-position: 0% 50% }
        }
        .avatar-glow::after {
          content: '';
          position: absolute;
          inset: -4px;
          border-radius: 9999px;
          background: linear-gradient(135deg, #a855f7, #6366f1, #ec4899);
          z-index: -1;
          opacity: 0.6;
          filter: blur(6px);
        }
      `}</style>

      {/* â”€â”€ Profile Header Card â”€â”€ */}
      <Card className="overflow-hidden border-border/40 shadow-lg bg-card">
        {/* Banner */}
        <div className="h-40 profile-gradient-mesh relative" />

        {/* Avatar + Name block â€” pushed below banner with negative margin */}
        <CardContent className="px-6 pb-6 pt-0">
          <div className="flex flex-col sm:flex-row gap-5 -mt-14 items-end sm:items-end">
            {/* Avatar */}
            <div className="relative shrink-0 z-10">
              <Avatar className="h-28 w-28 ring-4 ring-card shadow-2xl avatar-glow">
                {avatarUrl && <AvatarImage src={avatarUrl} className="object-cover" />}
                <AvatarFallback className="bg-gradient-to-br from-indigo-500 via-purple-500 to-pink-500 text-white font-extrabold text-3xl">{initials}</AvatarFallback>
              </Avatar>
              <button
                onClick={() => fileRef.current?.click()}
                disabled={uploading}
                className="absolute bottom-1 right-1 rounded-full bg-primary hover:bg-primary/90 text-primary-foreground p-2 shadow-lg hover:scale-110 active:scale-95 transition-all z-20"
                title="Change Avatar"
              >
                <Camera className="h-4 w-4" />
              </button>
              <input ref={fileRef} type="file" accept="image/*" className="hidden"
                onChange={(e) => e.target.files?.[0] && uploadAvatar(e.target.files[0])} />
            </div>

            {/* Name & bio â€” white-card-background section */}
            <div className="flex-1 pt-2 min-w-0 bg-card rounded-xl px-4 py-3 border border-border/20 shadow-sm z-10">
              <div className="flex flex-wrap items-center gap-2 mb-1">
                <h2 className="text-xl font-extrabold tracking-tight text-foreground">
                  {user?.first_name} {user?.last_name}
                </h2>
                <RotationalWinnerBadge userId={user?.id} size="sm" />
                {user?.username && (
                  <span className="text-sm font-semibold text-muted-foreground">@{user.username}</span>
                )}
                {user?.student_class && (
                  <Badge variant="outline" className="bg-indigo-500/10 text-indigo-500 border-indigo-500/30 font-bold">
                    Class {user.student_class}
                  </Badge>
                )}
                {Number(String(user?.student_class || "").match(/\d+/)?.[0]) === 11 && user?.subject_stream && (
                  <Badge className="border-0 bg-gradient-to-r from-fuchsia-600 to-indigo-600 text-white">{user.subject_stream}</Badge>
                )}
              </div>

              {user?.bio ? (
                <p className="text-sm text-foreground/80 leading-relaxed">{user.bio}</p>
              ) : (
                <p className="text-xs text-muted-foreground italic">No bio yet. Click Edit Profile below to add one!</p>
              )}

              {/* XP Progress */}
              {levelInfo && (
                <div className="mt-3 max-w-sm">
                  <div className="flex justify-between items-center text-xs font-bold text-muted-foreground mb-1">
                    <span className="flex items-center gap-1">
                      <LevelIcon className="h-3.5 w-3.5" style={{ color: levelInfo.color }} />
                      Level {levelInfo.level_number}: {levelInfo.name}
                    </span>
                    <span>{user.points || 0} XP</span>
                  </div>
                  <Progress value={levelInfo.progress_to_next || 0} className="h-2" />
                  {levelInfo.points_to_next > 0 ? (
                    <p className="text-[10px] text-muted-foreground mt-0.5">{levelInfo.points_to_next} XP to next level</p>
                  ) : (
                    <p className="text-[10px] text-emerald-500 mt-0.5 font-semibold">Max level achieved! ðŸŽ–ï¸</p>
                  )}
                </div>
              )}
            </div>
          </div>

          {/* Stats Row */}
          <div className="mt-5 grid grid-cols-3 sm:grid-cols-6 gap-3 pt-4 border-t border-border/20">
            {[
              { icon: <Trophy className="h-4 w-4 text-amber-500" />, label: "Points", value: user?.points || 0, bg: "bg-amber-500/10" },
              { icon: <Flame className="h-4 w-4 text-orange-500" />, label: "Streak", value: `${social?.current_streak || 0}d`, bg: "bg-orange-500/10" },
              { icon: <BookOpen className="h-4 w-4 text-blue-500" />, label: "Read", value: social?.books_read || 0, bg: "bg-blue-500/10" },
              { icon: <Sparkles className="h-4 w-4 text-pink-500" />, label: "Quizzes", value: social?.quizzes || 0, bg: "bg-pink-500/10" },
              {
                icon: <User className="h-4 w-4 text-indigo-500" />,
                label: "Followers",
                value: social?.followers_count || 0,
                bg: "bg-indigo-500/10",
                clickable: true,
                onClick: () => {
                  setConnectionsTab("followers");
                  setConnectionsDialogOpen(true);
                },
              },
              {
                icon: <User className="h-4 w-4 text-purple-500" />,
                label: "Following",
                value: social?.following_count || 0,
                bg: "bg-purple-500/10",
                clickable: true,
                onClick: () => {
                  setConnectionsTab("following");
                  setConnectionsDialogOpen(true);
                },
              },
            ].map((s: any, i) => (
              <div
                key={i}
                onClick={s.clickable ? s.onClick : undefined}
                className={`flex flex-col items-center gap-1 p-3 ${s.bg} rounded-xl border border-border/10 transition-all ${
                  s.clickable
                    ? "cursor-pointer hover:scale-105 active:scale-95 hover:shadow-md hover:ring-2 hover:ring-indigo-500/30 select-none"
                    : ""
                }`}
                title={s.clickable ? `Click to view ${s.label.toLowerCase()}` : undefined}
              >
                {s.icon}
                <span className="text-base font-black text-foreground leading-none">{s.value}</span>
                <span className={`text-[10px] font-bold uppercase tracking-wider ${s.clickable ? "text-indigo-600 dark:text-indigo-400 underline decoration-indigo-500/30" : "text-muted-foreground"}`}>{s.label}</span>
              </div>
            ))}
          </div>
        </CardContent>
      </Card>

      {/* â”€â”€ Edit Profile Card â”€â”€ */}
      <Card className="border-border/40 bg-card/80 backdrop-blur-md shadow-md">
        <CardHeader className="pb-3 border-b border-border/20">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
            <div>
              <CardTitle className="text-lg font-bold flex items-center gap-2 text-foreground">
                <Settings className="h-5 w-5 text-indigo-500" /> Edit Profile
              </CardTitle>
              <CardDescription className="text-xs mt-0.5">Manage your bio, student details, and contact info</CardDescription>
            </div>
            {!isEditing ? (
              <Button onClick={() => setIsEditing(true)} variant="outline" className="rounded-lg border-border/60 hover:bg-muted/40 font-bold text-xs">
                <Edit className="h-4 w-4 mr-1.5" />Edit Profile
              </Button>
            ) : (
              <div className="flex gap-2">
                <Button onClick={handleSave} disabled={loading} className="rounded-lg bg-indigo-600 hover:bg-indigo-700 shadow-md font-bold text-xs">
                  <Save className="h-4 w-4 mr-1.5" />{loading ? 'Savingâ€¦' : 'Save Details'}
                </Button>
                <Button onClick={() => setIsEditing(false)} variant="outline" disabled={loading} className="rounded-lg font-bold text-xs">
                  <X className="h-4 w-4 mr-1.5" />Cancel
                </Button>
              </div>
            )}
          </div>
        </CardHeader>
        <CardContent className="space-y-5 pt-5">
          {/* Profile completeness */}
          <div className="bg-indigo-500/5 border border-indigo-500/10 rounded-xl p-3 flex items-center justify-between">
            <div>
              <p className="text-xs font-bold text-foreground">Profile Completeness</p>
              <p className="text-[10px] text-muted-foreground font-medium mt-0.5">Fill all fields to reach 100%</p>
            </div>
            <div className="flex items-center gap-3">
              <Progress value={completeness} className="w-24 h-2 bg-border/40" />
              <span className="text-xs font-black text-indigo-500">{completeness}%</span>
            </div>
          </div>

          <div>
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Bio Description</Label>
            <Textarea
              value={formData.bio}
              onChange={(e) => setFormData(f => ({ ...f, bio: e.target.value }))}
              disabled={!isEditing}
              placeholder="Tell your classmates about your favorite book genres, interests or reading goalsâ€¦"
              maxLength={200}
              rows={3}
              className="rounded-lg mt-1 border-border/60"
            />
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">First Name</Label>
              <Input value={formData.first_name} disabled className="rounded-lg mt-1 bg-muted/40 border-border/40 text-muted-foreground" />
              <p className="text-[10px] text-muted-foreground mt-1">Locked â€” contact the librarian to change your name.</p>
            </div>
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Last Name</Label>
              <Input value={formData.last_name} disabled className="rounded-lg mt-1 bg-muted/40 border-border/40 text-muted-foreground" />
            </div>
          </div>


          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Email Address</Label>
              <Input
                type="email"
                value={formData.email}
                onChange={e => setFormData(f => ({ ...f, email: e.target.value }))}
                disabled={!isEditing}
                className={`rounded-lg mt-1 border-border/60 ${!isEditing ? "bg-muted/40 border-border/40 text-muted-foreground" : ""}`}
                placeholder="e.g. student@gmail.com"
              />
              <p className="text-[10px] text-muted-foreground mt-1">
                {isEditing ? ALLOWED_EMAIL_HINT : "Used for account sign-in & notifications."}
              </p>
            </div>
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Unique Username</Label>
              <Input value={formData.username} onChange={e => setFormData(f => ({ ...f, username: e.target.value }))} disabled={!isEditing} className="rounded-lg mt-1 border-border/60" />
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider flex items-center gap-1">
                <GraduationCap className="h-3.5 w-3.5 text-muted-foreground" /> Student Class
              </Label>
              <Input value={formData.student_class} onChange={e => setFormData(f => ({ ...f, student_class: e.target.value }))} disabled={!isEditing} className="rounded-lg mt-1 border-border/60" />
            </div>
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Roll Number</Label>
              <Input value={formData.roll_number} onChange={e => setFormData(f => ({ ...f, roll_number: e.target.value }))} disabled={!isEditing} className="rounded-lg mt-1 border-border/60" />
            </div>
            <div>
              <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Admission Number</Label>
              <Input value={formData.admission_number} disabled className="rounded-lg mt-1 bg-muted/40 border-border/40 text-muted-foreground" />
            </div>

          </div>

          {Number(String(formData.student_class || "").match(/\d+/)?.[0]) === 11 && (
            <div className="rounded-2xl border border-indigo-200/70 bg-gradient-to-r from-indigo-50/80 via-fuchsia-50/60 to-cyan-50/80 p-4 dark:border-indigo-900/60 dark:from-indigo-950/30 dark:via-fuchsia-950/20 dark:to-cyan-950/30">
              <Label htmlFor="subject-stream" className="flex items-center gap-2 text-sm font-bold text-indigo-700 dark:text-indigo-300">
                <GraduationCap className="h-4 w-4" /> Class 11 subject stream
              </Label>
              <p className="mt-1 text-xs text-muted-foreground">Choose the combination you study. You can change it later.</p>
              <select
                id="subject-stream"
                value={formData.subject_stream}
                onChange={(event) => setFormData((current) => ({ ...current, subject_stream: event.target.value }))}
                disabled={!isEditing}
                className="mt-3 min-h-11 w-full rounded-xl border border-indigo-200 bg-background px-3 text-sm font-medium shadow-sm outline-none focus-visible:ring-2 focus-visible:ring-indigo-500 disabled:opacity-70 dark:border-indigo-900"
              >
                <option value="">Select your subject combination</option>
                {CLASS_11_STREAMS.map((stream) => <option key={stream} value={stream}>{stream}</option>)}
                <option value={OTHER_STREAM}>{OTHER_STREAM}</option>
              </select>
              {formData.subject_stream === OTHER_STREAM && (
                <Input
                  value={formData.custom_subject_stream}
                  onChange={(event) => setFormData((current) => ({ ...current, custom_subject_stream: event.target.value }))}
                  disabled={!isEditing}
                  placeholder="Enter your subjects, e.g. PCM + IP + English"
                  aria-label="Enter another Class 11 subject combination"
                  className="mt-2 min-h-11 rounded-xl border-indigo-200 dark:border-indigo-900"
                />
              )}
            </div>
          )}

          <div>
            <Label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Phone Contact</Label>
            <Input value={formData.phone} onChange={e => setFormData(f => ({ ...f, phone: e.target.value }))} disabled={!isEditing} className="rounded-lg mt-1 border-border/60" />
          </div>
        </CardContent>
      </Card>

      {/* Security & Password Card */}
      <ProfilePasswordResetCard userEmail={user?.email || formData.email} googleEmail={user?.google_email} />

      {/* â”€â”€ User Connections Dialog (Followers / Following) â”€â”€ */}
      <UserConnectionsDialog
        isOpen={connectionsDialogOpen}
        onClose={() => setConnectionsDialogOpen(false)}
        userId={user?.id}
        userName={user?.first_name ? `${user.first_name}'s` : "My"}
        initialTab={connectionsTab}
        currentUserId={user?.id}
        onSelectUser={(selectedId) => setViewingProfileId(selectedId)}
        onFollowChange={loadSocial}
      />

      {/* â”€â”€ Profile View Dialog for selected users â”€â”€ */}
      <Dialog open={!!viewingProfileId} onOpenChange={(o) => !o && setViewingProfileId(null)}>
        <DialogContent className="max-w-lg p-0 overflow-hidden bg-background rounded-xl border border-border/40 shadow-xl">
          <DialogHeader className="sr-only">
            <DialogTitle>User Profile</DialogTitle>
            <DialogDescription>View user profile and network options</DialogDescription>
          </DialogHeader>
          {viewingProfileId && (
            <ProfileView
              userId={viewingProfileId}
              currentUserId={user?.id}
              friendship={friendshipsMap[viewingProfileId]}
              onSend={async (targetId) => {
                await supabase.from("friendships").insert({ requester_id: user?.id, addressee_id: targetId, status: "pending" });
                loadSocial();
              }}
              onRespond={async (targetId, status) => {
                const f = friendshipsMap[targetId];
                if (f) await supabase.from("friendships").update({ status }).eq("id", f.id);
                loadSocial();
              }}
              onRemove={async (targetId) => {
                const f = friendshipsMap[targetId];
                if (f) await supabase.from("friendships").delete().eq("id", f.id);
                loadSocial();
              }}
            />
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
};

export default StudentProfile;
