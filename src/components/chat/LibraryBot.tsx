import { useState, useRef, useEffect } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  MessageSquare,
  X,
  Send,
  Loader2,
  Bot,
  User,
  RefreshCw,
  Ticket,
  CheckCircle2,
  LifeBuoy,
  UserCog,
  MessageSquarePlus,
  Crown,
  Award,
  Zap,
  BookOpen,
  Clock,
  HelpCircle,
  Sparkles,
  Mic,
  MicOff,
  Volume2,
  VolumeX,
  Copy,
  Check,
  RotateCcw,
  Search,
  Calendar,
  Gamepad2,
  MapPin
} from "lucide-react";
import { toast } from "sonner";
import { supabase } from "@/integrations/supabase/client";
import { InChatTicketWidget } from "./InChatTicketWidget";
import { InChatProfileEditor } from "./InChatProfileEditor";
import { InChatFeedbackWidget } from "./InChatFeedbackWidget";
import { InChatBadgeCard } from "./InChatBadgeCard";
import { InChatCertificateCard } from "./InChatCertificateCard";
import { InChatLevelCard } from "./InChatLevelCard";

interface Message {
  role: 'user' | 'assistant';
  content: string;
}

type ActiveWidgetType = 'none' | 'ticket' | 'profile' | 'feedback' | 'badges' | 'certificates' | 'level';

const DEFAULT_PROMPTS = [
  "❔ Help Menu",
  "🔍 Find a Book",
  "📚 My Books & Due Dates",
  "📄 My Requests",
  "🔁 How to Renew a Book",
  "📅 Upcoming Events",
  "🎫 Create Support Ticket",
  "🔎 Track Support Ticket",
  "✏️ Edit My Profile",
  "💬 Send Feedback",
  "💰 My Fine Amount",
  "👑 My Badges",
  "📜 My Certificates",
  "⚡ My Level & XP",
  "📖 Study Materials",
  "🎮 Games Corner",
  "🕐 Library Timings",
  "📖 Reading Wrap",
  "🏆 Recent Championship Winners",
  "👨‍💻 About the Developer",
  "🏫 Who is the Principal?",
  "📚 Who is the Librarian?",
];

type LibraryBotContext = "home" | "login" | "library";

const getWelcomeMessage = (name: string, context: LibraryBotContext) => {
  if (context === "login") {
    return `Hi! 👋 I’m **${name}**, your sign-in helper.\n\nStudents: use your **5-digit admission number** and password. Teachers and staff can use their registered email or username. Complete the verification check before tapping **Sign In**.\n\nAsk me for the login steps, password reset help, or what to do if sign-in isn’t working.`;
  }
  if (context === "home") {
    return `Welcome! 👋 I’m **${name}**, your PM SHRI KV AFS Sulur DLMS helper.\n\nI can guide you through signing in, finding your 5-digit student admission number, resetting a password, or checking whether the service is up. Ask **“What can you help me with?”** to see all options.`;
  }
  return `Hello! 👋 I am **${name}**, your library helper for PM SHRI KV AFS Sulur Digital Library.\n\nI can help you find books, check your borrowed books and due dates, view events, create or track support tickets, edit your profile, send feedback, and check badges, certificates, and XP.\n\nHow can I help you today? Tap a prompt below, type your question, or tap 🎙️ to speak!`;
};

export const LibraryBot = ({ suggestedPrompts, context = "library" }: { suggestedPrompts?: string[]; context?: LibraryBotContext }) => {
  const contextPrompts: Record<LibraryBotContext, string[]> = {
    home: ["How do students log in?", "What is the 5-digit admission number?", "Forgot my password", "Login is not working", "Check service status", "Recent Championship Winners", "About the Developer", "Who is the Principal?", "Who is the Librarian?"],
    login: ["Show me the login steps", "I need my admission number", "Forgot my password", "Sign in is not working", "Check service status", "Recent Championship Winners", "About the Developer", "Who is the Principal?", "Who is the Librarian?"],
    library: DEFAULT_PROMPTS,
  };
  const prompts = suggestedPrompts && suggestedPrompts.length > 0 ? suggestedPrompts : contextPrompts[context];
  const [isOpen, setIsOpen] = useState(false);
  const [isEnabled, setIsEnabled] = useState(true);
  const [isScrollVisible, setIsScrollVisible] = useState(true);
  const [isKeyboardOpen, setIsKeyboardOpen] = useState(false);
  const [isSuppressed, setIsSuppressed] = useState(false);
  const [botName, setBotName] = useState("Avenyx");
  const [customBotMessages, setCustomBotMessages] = useState<any[] | null>(null);
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState("");
  const [loading, setLoading] = useState(false);
  const [currentUser, setCurrentUser] = useState<any>(null);

  // Active Interactive Card Widget State
  const [activeWidget, setActiveWidget] = useState<ActiveWidgetType>('none');
  const [ticketInitialMode, setTicketInitialMode] = useState<"create" | "track">("create");

  // Text-to-speech, speech-to-text & copy state
  const [speakingIdx, setSpeakingIdx] = useState<number | null>(null);
  const [copiedIdx, setCopiedIdx] = useState<number | null>(null);
  const [isListening, setIsListening] = useState(false);
  const recognitionRef = useRef<any>(null);

  const messagesEndRef = useRef<HTMLDivElement>(null);

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: "smooth" });
  };

  useEffect(() => {
    return () => {
      if (window.speechSynthesis) window.speechSynthesis.cancel();
      if (recognitionRef.current) {
        try { recognitionRef.current.abort(); } catch {}
      }
    };
  }, []);

  useEffect(() => {
    let lastScrollTop = 0;
    const handleScroll = (event: Event) => {
      if (isOpen) return;
      const target = event.target as Document | HTMLElement;
      const scrollTop = target instanceof HTMLElement ? target.scrollTop : window.scrollY;
      if (Math.abs(scrollTop - lastScrollTop) < 8) return;
      setIsScrollVisible(scrollTop <= lastScrollTop || scrollTop < 24);
      lastScrollTop = scrollTop;
    };
    document.addEventListener("scroll", handleScroll, true);
    return () => document.removeEventListener("scroll", handleScroll, true);
  }, [isOpen]);

  // Hide FAB when a screen mounts a sticky bottom action bar ([data-hide-fab="true"])
  useEffect(() => {
    const syncSuppressed = () => {
      setIsSuppressed(Boolean(document.querySelector('[data-hide-fab="true"]')));
    };
    syncSuppressed();
    const observer = new MutationObserver(syncSuppressed);
    observer.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ["data-hide-fab"] });
    return () => observer.disconnect();
  }, []);

  // Hide floating chat button while mobile virtual keyboard is open so inputs & submit actions stay clear
  useEffect(() => {
    const vv = window.visualViewport;
    const checkViewport = () => {
      if (!vv) return;
      const mobile = window.innerWidth < 1024;
      setIsKeyboardOpen(mobile && vv.height < window.innerHeight * 0.78);
    };
    vv?.addEventListener("resize", checkViewport);
    return () => vv?.removeEventListener("resize", checkViewport);
  }, []);

  const toggleSpeechRecognition = () => {
    const SpeechRecognition = (window as any).SpeechRecognition || (window as any).webkitSpeechRecognition;
    if (!SpeechRecognition) {
      toast.error("Voice input is not supported in this browser. Try Google Chrome or Microsoft Edge!");
      return;
    }

    if (isListening) {
      try { recognitionRef.current?.stop(); } catch {}
      setIsListening(false);
      return;
    }

    try {
      const recognition = new SpeechRecognition();
      recognition.continuous = false;
      recognition.interimResults = false;
      recognition.lang = "en-IN";

      recognition.onstart = () => {
        setIsListening(true);
        toast.info("🎙️ Listening... speak now");
      };

      recognition.onresult = (event: any) => {
        const transcript = event.results?.[0]?.[0]?.transcript;
        if (transcript) {
          setInput(transcript);
          sendMessage(transcript);
        }
        setIsListening(false);
      };

      recognition.onerror = (e: any) => {
        console.warn("Speech recognition error:", e);
        setIsListening(false);
      };

      recognition.onend = () => {
        setIsListening(false);
      };

      recognitionRef.current = recognition;
      recognition.start();
    } catch (e) {
      console.warn("Speech start failed:", e);
      setIsListening(false);
    }
  };

  const toggleTextToSpeech = (index: number, text: string) => {
    if (!("speechSynthesis" in window)) {
      toast.error("Text-to-speech is not supported in this browser.");
      return;
    }

    if (speakingIdx === index) {
      window.speechSynthesis.cancel();
      setSpeakingIdx(null);
      return;
    }

    window.speechSynthesis.cancel();
    // Clean markdown characters and bullets for clean pronunciation
    const cleanText = text
      .replace(/[*#_`~\[\]]/g, "")
      .replace(/https?:\/\/\S+/g, "")
      .replace(/•/g, " ")
      .replace(/\n+/g, ". ");

    const utterance = new SpeechSynthesisUtterance(cleanText);
    utterance.rate = 1.0;
    utterance.pitch = 1.0;

    utterance.onend = () => setSpeakingIdx(null);
    utterance.onerror = () => setSpeakingIdx(null);

    setSpeakingIdx(index);
    window.speechSynthesis.speak(utterance);
  };

  const copyToClipboard = (index: number, text: string) => {
    navigator.clipboard.writeText(text);
    setCopiedIdx(index);
    toast.success("Copied to clipboard!");
    setTimeout(() => setCopiedIdx(null), 2000);
  };

  const resetConversation = () => {
    if (window.speechSynthesis) window.speechSynthesis.cancel();
    setSpeakingIdx(null);
    setActiveWidget('none');
    setMessages([
      {
        role: 'assistant',
        content: getWelcomeMessage(botName, context)
      }
    ]);
    toast.success("Chat restarted!");
  };

  const loadUserProfile = async () => {
    try {
      const { data } = await supabase.auth.getUser();
      if (data?.user) {
        const res = await supabase.from("profiles").select("*").eq("id", data.user.id).maybeSingle();
        if (res.data) {
          setCurrentUser(res.data);
        }
      }
    } catch (e) {
      console.warn("Could not load user profile for bot:", e);
    }
  };

  useEffect(() => {
    loadUserProfile();

    supabase.from("system_settings").select("key, value").in("key", ["library_bot_visible", "library_bot_name", "library_bot_messages"])
      .then(res => {
        let activeName = "Avenyx";
        if (res.data) {
          const visibleRow = res.data.find(r => r.key === "library_bot_visible");
          if (visibleRow !== undefined) {
            const v = visibleRow.value;
            setIsEnabled(v === "true" || v === true || v === "1" || v === 1);
          }
          const nameRow = res.data.find(r => r.key === "library_bot_name");
          if (nameRow?.value) {
            activeName = String(nameRow.value).trim();
            setBotName(activeName);
          }
          const msgRow = res.data.find(r => r.key === "library_bot_messages");
          if (msgRow?.value) {
            try {
              const val = typeof msgRow.value === "string" ? msgRow.value : JSON.stringify(msgRow.value);
              const parsed = JSON.parse(val);
              if (Array.isArray(parsed) && parsed.length > 0) {
                setCustomBotMessages(parsed);
              }
            } catch {}
          }
        }
        
        // Initialize messages with dynamic botName
        setMessages([
          { 
            role: 'assistant', 
            content: getWelcomeMessage(activeName, context)
          }
        ]);
      });
  }, []);

  useEffect(() => {
    scrollToBottom();
  }, [messages, activeWidget]);

  // Widget Event Handlers
  const handleTicketCreated = (ticketInfo: { ticket_number: string; subject: string; category: string; status: string }) => {
    setActiveWidget('none');
    setMessages(prev => [
      ...prev,
      {
        role: "assistant",
        content: `🎉 **Support Ticket Created Successfully!**\n\n• **Ticket Number:** \`${ticketInfo.ticket_number}\`\n• **Category:** ${ticketInfo.category.replace("_", " ").toUpperCase()}\n• **Subject:** ${ticketInfo.subject}\n• **Status:** ${ticketInfo.status || "Open"}\n\nThe librarian has received your ticket and will respond soon. You can ask me to *'track ticket'* anytime!`
      }
    ]);
  };

  const handleProfileUpdated = (updatedUser: any) => {
    setCurrentUser(updatedUser);
    setActiveWidget('none');
    setMessages(prev => [
      ...prev,
      {
        role: "assistant",
        content: `✨ **Profile Updated Successfully!**\n\n• **Class:** ${updatedUser.student_class || "—"}\n• **Roll Number:** ${updatedUser.roll_number || "—"}\n• **Phone:** ${updatedUser.phone || "—"}\n• **Username:** @${updatedUser.username || "—"}\n• **Bio:** ${updatedUser.bio || "None"}\n\nYour public profile and library cards have been synced.`
      }
    ]);
  };

  const handleFeedbackSubmitted = (fbInfo: { rating: number; category: string; subject: string }) => {
    setActiveWidget('none');
    const stars = "⭐".repeat(fbInfo.rating);
    setMessages(prev => [
      ...prev,
      {
        role: "assistant",
        content: `💌 **Feedback Submitted!**\n\n• **Rating:** ${stars} (${fbInfo.rating}/5)\n• **Category:** ${fbInfo.category.toUpperCase()}\n• **Topic:** ${fbInfo.subject}\n\nThank you for helping us improve PM SHRI KV Sulur Digital Library! 🌟`
      }
    ]);
  };

  // Answers questions about the signed-in user's own library records & triggers widgets
  const checkPersonalAnswer = async (text: string): Promise<string | null> => {
    const t = text.toLowerCase().trim();

    // 1. Support Ticket Intent
    if (
      t.includes("ticket") || t.includes("raise ticket") || t.includes("create ticket") ||
      t.includes("support ticket") || t.includes("complaint") || t.includes("help request") ||
      t.includes("track ticket") || t.includes("ticket status") ||
      /\b(i have an? (?:issue|problem) with (?:the library|my account|my fine|my book|the app|the system|dlms))\b/.test(t) ||
      /\b(report (?:an? )?(?:issue|problem|bug)|contact (?:the )?librarian|contact support)\b/.test(t)
    ) {
      const wantsTracking = /\b(track|check|status|existing)\b/.test(t) && /ticket/.test(t);
      setTicketInitialMode(wantsTracking ? "track" : "create");
      setActiveWidget('ticket');
      return wantsTracking
        ? "🔎 I’ve opened ticket tracking. Enter the ticket number and I’ll look up its latest status."
        : "🎫 I’ve opened the Support Desk. I’ll ask a few questions one at a time to create your ticket.";
    }

    // 2. Profile Edit Intent
    if (
      t.includes("edit profile") || t.includes("update profile") || t.includes("change profile") ||
      t.includes("change bio") || t.includes("update bio") || t.includes("edit bio") ||
      t.includes("change phone") || t.includes("update phone") || t.includes("change roll") ||
      t.includes("update roll") || t.includes("change class") || t.includes("update class") ||
      t.includes("change username") || t.includes("profile edit") || t.includes("quick profile edit")
    ) {
      if (!currentUser?.id) {
        return "🔒 Please sign in to your library account to edit your bio, phone number, class, or username.";
      }
      setActiveWidget('profile');
      return "✏️ I have opened the **Quick Profile Editor** above! You can update your bio, class, roll number, phone, and username right here.";
    }

    // 3. Feedback Intent
    if (
      t.includes("feedback") || t.includes("give feedback") || t.includes("submit feedback") ||
      t.includes("rate library") || t.includes("rate the library") || t.includes("suggestion") ||
      t.includes("give rating") || t.includes("leave a review") || t.includes("compliment") ||
      t.includes("report a bug") || t.includes("app feedback")
    ) {
      setActiveWidget('feedback');
      return "💬 I have opened the **Feedback & Rating Form** above! Please share your rating (1–5 stars) and thoughts to help us improve.";
    }

    // 4. Badge Check Intent
    if (
      t.includes("badge") || t.includes("my badge") || t.includes("check badge") ||
      t.includes("rotational badge") || t.includes("best library user") || t.includes("reader of the month") ||
      t.includes("badge status") || t.includes("my achievements") || t.includes("award slip") ||
      t.includes("check my badge") || t.includes("badge check")
    ) {
      setActiveWidget('badges');
      return "👑 I have loaded your **Badge & Recognition Hub** above! Check out your rotational awards, verified cycle details, collection slips, and unlocked badges.";
    }

    // 5. Certificate Info Intent
    if (
      t.includes("certificate") || t.includes("my certificate") || t.includes("issued certificate") ||
      t.includes("certificate info") || t.includes("download certificate") || t.includes("cert info") ||
      t.includes("reading certificate") || t.includes("quiz certificate")
    ) {
      setActiveWidget('certificates');
      return "📜 I have opened your **Issued Certificates Hub** above! View all your official KV Sulur reading and event certificates.";
    }

    // 6. Level & XP Info Intent
    if (
      t.includes("level info") || t.includes("level & xp") || t.includes("my level") ||
      t.includes("what level") || t.includes("level progress") || t.includes("next level") ||
      t.includes("xp info") || t.includes("my rank") || t.includes("my xp") ||
      t.includes("how many points") || t.includes("how much xp") || t.includes("rank in class") ||
      /\b(my points?|my score|what(?:'s| is) my (?:rank|score|level|xp|points?))\b/.test(t)
    ) {
      setActiveWidget('level');
      return "⚡ I have loaded your live **Level & XP Progression Card** above! Check your current Level, XP target, and class leaderboard ranking.";
    }

    const isPersonal = /\b(my|mine|i have|do i)\b/.test(t);
    if (!isPersonal) return null;
    if (!currentUser?.id) {
      return "🔒 Please sign in to your library account and I can show your borrowed books, due dates, fines, and XP records instantly.";
    }

    try {
      // My books / due dates
      if (t.includes("book") || t.includes("due") || t.includes("borrow") || t.includes("issue") || t.includes("return")) {
        const { data } = await supabase
          .from("book_issues")
          .select("book_title, due_date, status, accession_number")
          .eq("user_id", currentUser.id)
          .eq("status", "issued")
          .order("due_date", { ascending: true });

        if (!data || data.length === 0) {
          return "📚 **Your borrowed books**\n\nYou have no books with you right now. Head to the **Catalog** and request a book — students may keep 1 book for 7 days.";
        }

        const today = new Date();
        const lines = data.map((b: any) => {
          const due = new Date(b.due_date);
          const days = Math.ceil((due.getTime() - today.getTime()) / 86400000);
          const when =
            days < 0 ? `**${Math.abs(days)} day(s) overdue** (fine ₹${Math.abs(days)})`:
            days === 0 ? "**due today**" :
            `due in **${days} day(s)**`;
          return `• ${b.book_title || "Library book"} — ${when} (${due.toLocaleDateString("en-IN")})`;
        });
        return `📚 **Your borrowed books (${data.length})**\n\n${lines.join("\n")}\n\nNeed more time? Open **My Requests** and tap *Request Renewal*.`;
      }

      // My fines
      if (t.includes("fine") || t.includes("due amount") || t.includes("pay") || t.includes("penalty")) {
        const { data } = await supabase
          .from("library_fines")
          .select("book_title, total_amount, status")
          .eq("user_id", currentUser.id)
          .neq("status", "paid");

        const total = (data || []).reduce((s: number, f: any) => s + Number(f.total_amount || 0), 0);
        if (!data || data.length === 0 || total === 0) {
          return "✅ **No pending fines**\n\nYour library account is clear. Keep returning books on time!";
        }
        const lines = data.map((f: any) => `• ${f.book_title || "Library book"} — ₹${Number(f.total_amount).toFixed(0)}`);
        return `💰 **Your pending fines: ₹${total.toFixed(0)}**\n\n${lines.join("\n")}\n\nPay at the library counter in cash or UPI to clear your account.`;
      }

      // My requests
      if (/\b(my requests?|my book request|request status|approve my|my pending)\b/.test(t)) {
        const { data } = await supabase
          .from("book_requests")
          .select("requested_title, status, created_at")
          .eq("user_id", currentUser.id)
          .order("created_at", { ascending: false })
          .limit(5);

        if (!data || data.length === 0) {
          return "📄 **Your requests**\n\nYou have not made any book requests yet. Find a book in the **Catalog** and tap *Request*.";
        }
        const lines = data.map((r: any) => `• ${r.requested_title || "Book request"} — **${r.status}**`);
        return `📄 **Your latest requests**\n\n${lines.join("\n")}`;
      }
    } catch (err) {
      console.warn("Personal answer lookup failed", err);
      return null;
    }

    return null;
  };

  const sendMessage = async (overrideText?: string | React.MouseEvent) => {
    const textToSend = typeof overrideText === 'string' ? overrideText : input;
    if (!textToSend.trim()) return;

    const userMessage: Message = { role: 'user', content: textToSend };
    const newMessages = [...messages, userMessage];
    setMessages(newMessages);
    if (!overrideText) setInput("");
    setLoading(true);

    // ─────────────────────────────────────────────────────────────
    // Predefined answers are handled locally without an external AI request.
    // ─────────────────────────────────────────────────────────────
    const checkPredefinedAnswer = (text: string): string | null => {
      const t = text.toLowerCase().trim();

      if (t.includes("help menu") || /^(help|help me|menu|what can you do|what can i do|what all can (?:you|i) do|what all can be done(?: here)?|what can be done(?: here)?|what can you help with|what do you do|show options|show me options)[?!. ]*$/.test(t)) {
        return `🧭 **Here’s what I can do in this chat**\n\n• **Find books:** search by title, author, subject, availability, or shelf location. I’ll show matching catalog results; place a request from the book’s Catalog page.\n• **Your account:** check borrowed books and due dates, outstanding fines, and recent book requests.\n• **Renewal help:** get the steps to request a renewal from My Requests.\n• **Support:** create a support ticket one question at a time, or track an existing ticket by number.\n• **Profile:** update your bio, class, roll number, phone, or username through a guided chat.\n• **Feedback:** send a rating and message one step at a time.\n• **Library info:** look up events, timings, rules, study materials, games, and reading features.\n• **Championships:** ask for the latest published championship winners.\n• **Achievements:** view your badges, certificates, level, and XP cards.\n• **People:** ask about the DLMS developer, principal, librarian, school leadership, and where to find staff information.\n\nTap a suggested prompt below, or type what you need in your own words.`;
      }

      // Check dynamic admin-configured messages first
      if (customBotMessages && customBotMessages.length > 0) {
        for (const msg of customBotMessages) {
          if (Array.isArray(msg.keywords) && msg.response) {
            if (msg.keywords.some((kw: string) => kw && t.includes(String(kw).toLowerCase().trim()))) {
              return msg.response;
            }
          }
        }
      }

      // Greetings
      if (/^(hi|hello|hey|good morning|good afternoon|good evening|namaste|greetings|sup|howdy)$/.test(t) || t === "hi there" || t === "hello there") {
        return getWelcomeMessage(botName, context);
      }

      // Developer Information (G V Tanish Vettrivel)
      if (
        /\b(who (?:developed|made|built|created|designed) (?:dlms|this app|this system|this library system|the dlms))\b/.test(t) ||
        t.includes("developer contact") || t.includes("developer phone") || t.includes("developer number") ||
        t.includes("about developer") || t.includes("tanish") || t.includes("vettrivel") ||
        t.includes("gvtanish") || t.includes("9865190190") ||
        /\bdeveloper\b/.test(t)
      ) {
        return "👨‍💻 **DLMS Developer: G V Tanish Vettrivel**\n\nThe PM SHRI KV AFS Sulur Digital Library Management System (DLMS) was architected and developed by **G V Tanish Vettrivel**, an innovative student programmer and ISRO Yuvika participant from PM SHRI Kendriya Vidyalaya AFS Sulur (Class 11).\n\n🚀 **Key Achievements:**\n• **Software Innovation:** Developed India's first student-centric Kendriya Vidyalaya DLMS featuring one-click book issues, automated barcode stickers, Reading Wrap capsules, gamified XP, and integrated NCERT/CBSE digital resources (launched July 2026).\n• **ISRO Yuvika:** Selected for ISRO's prestigious Young Scientist Programme (YUVIKA 2025) at the Vikram Sarabhai Space Centre (VSSC) in Thiruvananthapuram — chosen as 1 of only 10 students across all of Tamil Nadu.\n• **IIT Kharagpur:** Selected for a 6-week program for IIT Kharagpur's i-Kites / RISE event.\n\n📞 **Developer Contact Details:**\n• **Phone / WhatsApp:** **+91 9865190190**\n• **Social Media Handles:** **@gvtanish** (Instagram, GitHub, LinkedIn)\n• **School Channels:** `@pmshrikvsulur`· `@kvian_rocks`";
      }

      if (/\b(principal|head of school|school head|vice principal)\b/.test(t)) {
        return "🏫 **School Leadership**\n\nThe school’s official website currently lists **Shri Rakesh Kumar Mishra** as Principal. Leadership and staff postings can change, so please check the [official school website](https://sulur.kvs.ac.in/en/) for the latest details. For school matters, contact the office through the official website.";
      }

      if (/\b(librarian|library in.?charge|library teacher)\b/.test(t)) {
        return "📚 **Librarian**\n\nThe KVS librarian seniority list dated **1 January 2026** lists **V. K. Aiswaria** at Sulur AFS ([view the KVS list](https://cdnbbsr.s3waas.gov.in/s32d2ca7eedf739ef4c3800713ec482e1a/uploads/2026/03/2026030978.pdf)). Staff postings can change; please confirm current availability through the [official school website](https://sulur.kvs.ac.in/en/).";
      }

      if (/\b(teacher|teachers|staff|faculty|who works|school people|school leadership)\b/.test(t)) {
        return "👥 **School Staff and Leadership**\n\nI can help with the developer, principal, and librarian. For the current list of teachers and other staff, check the [official school website](https://sulur.kvs.ac.in/en/) or contact the school office, since staff details can change.";
      }

      // PM SHRI KV AFS Sulur School Information
      if (t.includes("kv sulur") || t.includes("about kv sulur") || t.includes("sulur.kvs.ac.in") || t.includes("school code") || t.includes("affiliation") || t.includes("about school") || t.includes("kendriya vidyalaya sulur") || t.includes("afs sulur") || t.includes("school info") || t.includes("udise") || t.includes("board result") || t.includes("topper")) {
        return "🏫 **PM SHRI Kendriya Vidyalaya AFS Sulur**\n*(पीएम श्री केन्द्रीय विद्यालय वायुसेना अवस्थान सुलूर)*\n\n• **Location:** Air Force Station Sulur, Kangayampalayam, Coimbatore, Tamil Nadu - 641401\n• **Affiliation Codes:** KV Code: **1787** | CBSE Affiliation: **1900016** | School Code: **59022** | UDISE: **33122100403**\n• **Academic Excellence:** 100% pass rate in Class 10 Board Exams & 98.55% in Class 12.\n• **Senior Secondary Streams:** Computer Science, Biology, and Commerce.\n• **Key Features:** NEP 2020 PM SHRI exemplar school, NIPUN Lakshya, Digital Language Lab, ICT E-Classrooms, BaLA (Building as Learning Aid), NCC & Scouts, and our student-built DLMS digital library!\n• **Official Website:** [sulur.kvs.ac.in](https://sulur.kvs.ac.in)";
      }

      // Reading Wrap / Memory Capsule
      if (t.includes("reading wrap") || t.includes("memory capsule") || t.includes("monthly wrap") || t.includes("reading stats")) {
        return "📖 **Reading Wrap (Memory Capsule)**\n\nThe Reading Wrap is your personalized monthly reading celebration!\n\n✨ **What it shows:**\n• 📚 Total books read & chapters completed this cycle\n• 🎯 Reading streak and consistency score\n• 🧠 Quiz scores and knowledge XP gained\n• 🏷️ Your top favorite reading genres\n\n📍 **How to open:** Go to your **Student Dashboard** and tap the **'Monthly Reading Wrap'** banner at the top!";
      }

      // Community Tagging & Mentions
      if (t.includes("tag") || t.includes("@everyone") || t.includes("mention") || t.includes("how to tag") || t.includes("tag friends")) {
        return "🏷️ **How to Tag Friends in Community**\n\n1. Go to the **Community** tab and click **'New Post'**.\n2. In the post composer, click the **'@ Tag'** button.\n3. **Students:** Search and pick from your confirmed friends.\n4. **Admins / Moderators:** Can tag any student or select **'@everyone'** for a school-wide broadcast alert.\n5. When you post, tagged students receive instant in-app sound & push notifications!";
      }

      // Student Barcode / Digital ID
      if (t.includes("barcode") || t.includes("library card") || t.includes("student id") || t.includes("scan id") || t.includes("my barcode")) {
        return "💳 **Student Library Barcode**\n\nEvery student has a unique library barcode:\n1. Open your **Student Dashboard** or **Student Portfolio**.\n2. View your digital student barcode card.\n3. Show this barcode on your phone (or carry a printout) to the librarian at the counter for 1-second instant checkout!";
      }

      // Book Clubs
      if (t.includes("book club") || t.includes("reading club") || t.includes("join club")) {
        return "👥 **Book Clubs Feature**\n\n1. Go to the **Community** tab -> **Book Clubs** sub-tab.\n2. Browse existing clubs (e.g., Sci-Fi, Mystery, Classics, CBSE Study Groups).\n3. Join any club to participate in dedicated group discussions and book sharing.\n4. You can also create your own student club and invite friends!";
      }

      // Timings / Hours
      if (t.includes("timing") || t.includes("opening hour") || t.includes("opening time") || t.includes("what time") || t.includes("when open") || t.includes("library hour") || t.includes("library time") || t.includes("open today") || t.includes("closed")) {
        return "🕐 **Library Timings**\n\nThe PM SHRI KV AFS Sulur Library is open:\n• **Monday – Friday:** 8:30 AM – 3:30 PM\n• **Saturday:** 8:30 AM – 12:00 PM (half-day)\n• **Sundays & Public Holidays:** Closed\n\nPlease note: The library may close early on exam and event days.";
      }

      // Rules & Regulations
      if ((t.includes("rule") || t.includes("regulation") || t.includes("policy") || t.includes("guideline")) && !t.includes("borrow") && !t.includes("fine")) {
        return "📋 **Library Rules & Regulations**\n\n1. Maintain silence inside the library at all times.\n2. Food and drinks are strictly not allowed.\n3. Handle books with care — do not fold pages or write in books.\n4. Return books on or before the due date.\n5. A maximum of 1 book can be issued at a time per student (5 for staff).\n6. Students must carry their ID card when borrowing books.\n7. Damaged or lost books must be reported immediately.\n8. Mobiles must be kept on silent mode inside the library.";
      }

      // Borrow / Issue a book
      if (t.includes("how to borrow") || t.includes("how to issue") || t.includes("how do i borrow") || t.includes("how do i issue") || t.includes("issue book") || t.includes("borrow book") || t.includes("get a book") || t.includes("take a book") || t.includes("checkout") || t.includes("borrowing rule")) {
        return "📚 **Borrowing & Circulation Rules**\n\n• **👨‍🎓 Students:**\n  - Loan Limit: **1 Book at a time**\n  - Loan Duration: **7 Days**\n\n• **👩‍🏫 Teachers & Staff:**\n  - Loan Limit: **Up to 5 Books**\n  - Loan Duration: **30 Days (1 Month)**\n\n**Fast Counter Issue:** Visit the library circulation counter with your Student ID barcode for instant 2-second scan & issue!";
      }

      // Return a book
      if (t.includes("how to return") || t.includes("return book") || t.includes("return a book") || t.includes("give back") || t.includes("submit book")) {
        return "🔄 **How to Return a Book**\n\n1. Visit the library counter before or on the **due date**.\n2. Hand the book to the librarian.\n3. The librarian will scan your ID and mark the return.\n4. You will receive a confirmation in your **My Requests** tab.\n\n⚠️ Late returns are charged **₹1 per day** after the due date.";
      }

      // Renew a book
      if (t.includes("renew") || t.includes("extend") || t.includes("re-issue") || t.includes("reissue")) {
        return "🔁 **How to Renew a Book**\n\n1. Go to **My Requests** tab in your dashboard.\n2. Find your active issue and click **'Request Renewal'**.\n3. The librarian will approve or deny the renewal.\n4. Renewals extend the due date by **7 more days**.\n\n⚠️ A book can only be renewed **once**. It cannot be renewed if another student has requested it.";
      }

      // Fines & overdue
      if (t.includes("fine") || t.includes("overdue") || t.includes("late fee") || t.includes("late return")) {
        return "💰 **Overdue Fines**\n\n• Fine rate: **₹1 per day** after the due date.\n• Fines can be paid at the library counter (cash or UPI).\n• Unpaid fines must be cleared before issuing new books.\n• Fines can be viewed in the **My Requests** tab.\n\n📊 Example: If a book is 10 days overdue → Fine = ₹10.";
      }

      // How to pay fine
      if (t.includes("pay fine") || t.includes("how to pay") || t.includes("upi") || t.includes("payment") || t.includes("pay dues")) {
        return "💳 **How to Pay a Fine**\n\n1. Check your fine amount in **My Requests** tab.\n2. Visit the library counter to pay in **cash** or via **UPI**.\n3. Ask the librarian for the UPI QR code if paying digitally.\n4. Your fine will be cleared and recorded after payment.\n\n🧾 Always request a receipt/confirmation after payment.";
      }

      // Lost book
      if (t.includes("lost book") || t.includes("lost the book") || t.includes("book is lost") || t.includes("cannot find") || t.includes("i lost") || t.includes("missing book")) {
        return "😟 **Lost Book Procedure**\n\n1. Report the lost book immediately to the librarian.\n2. You will need to **pay the cost of the book** (as per the book's current price).\n3. Click **🎫 Raise Support Ticket** to submit a Lost Book report.\n4. The librarian will process the report and update the records.\n\n⚠️ Delay in reporting increases the penalty. Report as soon as possible!";
      }

      // Catalog / Search books
      if (t.includes("catalog") || t.includes("search book") || t.includes("find book") || t.includes("search for a book") || t.includes("available book")) {
        return "🔍 **How to Search for Books**\n\n1. Click on **Catalog** in the navigation menu.\n2. Use the search bar to search by **Title**, **Author**, or **Subject**.\n3. Use filters to narrow by class, genre, or availability.\n4. Click on a book to view details and request it.\n\n📖 The catalog shows real-time availability — if it shows 0 copies, the book is currently issued.";
      }

      // Login-page and home-page sign-in help
      if (/\b(not working|is down|won't load|cannot open|can't open|service unavailable|site down|website down|stuck signing in)\b/.test(t) && (context !== "library" || /\b(login|sign.?in|site|website|app|page|dlms|system)\b/.test(t))) {
        return `🛠️ **DLMS isn’t working?**\n\n1. Check the [DLMS service status page](/status) for an outage or service delay.\n2. If the service is operational and sign-in still fails, email [dlms@kvsulur.in](mailto:dlms@kvsulur.in) with a short description and a screenshot of the error.\n3. For student sign-in, make sure you entered your **5-digit admission number** and completed the verification check.\n\nPlease don’t email or share your password or verification code.`;
      }

      if (/\b(admission number|admission no|adm no|student login|how (?:do|can) (?:i|we) (?:log ?in|sign in)|login steps|sign.?in steps|how to login|how to sign in)\b/.test(t)) {
        return `🔐 **How to sign in**\n\n1. Open the **Login** page.\n2. **Students:** enter your school-issued **5-digit admission number** (for example, 12345) in the first box. Don’t use your roll number there. Teachers and staff can use their registered email or username.\n3. Enter your password. If your school gave you the default student password, use **Welcome@123**; it is case-sensitive.\n4. Complete the verification challenge, then tap **Sign In**.\n\nIf you don’t know your admission number, ask your class teacher or the library office; I can’t look it up here. For a forgotten password, tap **Forgot password?** on the Login page.`;
      }

      if (t.includes("service status") || t.includes("status page") || t === "is dlms down" || t === "is the website down") {
        return `Check the [DLMS service status page](/status). If it shows the service is operational but you still can’t sign in, email [dlms@kvsulur.in](mailto:dlms@kvsulur.in) with the error message. Don’t include your password or verification code.`;
      }

      // Password reset
      if (t.includes("forgot password") || t.includes("reset password") || t.includes("change password") || t.includes("can't login") || t.includes("cannot login") || t.includes("login problem")) {
        return `🔑 **Password Help**\n\n1. On the Login page, tap **Forgot password?**\n2. Students: enter your **5-digit admission number**. Teachers and staff: use your registered email or username.\n3. Follow the on-screen account recovery steps and use the verified recovery method shown there.\n\nIf the page or sign-in service is unavailable, check the [DLMS status page](/status). If the problem continues, email [dlms@kvsulur.in](mailto:dlms@kvsulur.in). Never send your password or one-time code by email.`;
      }

      // Study materials / NCERT
      if (
        t.includes("study material") || t.includes("ncert") || t.includes("cbse resource") ||
        t.includes("study guide") || t.includes("study hub") ||
        /\b(chapter (pdf|notes|summary|resource)|ncert (pdf|notes|chapter)|cbse (notes|chapter)|download (notes|pdf))\b/.test(t)
      ) {
        return "📚 **Study Materials**\n\nDigital study materials are available in the **Study Hub** tab:\n• NCERT chapter PDFs (Class 6–12)\n• CBSE curriculum resources\n• AI-generated chapter summaries\n• Subject-wise key concept notes\n\nGo to your dashboard → **Study Hub** tab to access them.";
      }

      // Quiz
      if (
        /\b(library quiz|book quiz|generate quiz|take a quiz|start quiz|quiz feature|quiz for (a )?book|earn points? (?:from|with|via) quiz)\b/.test(t) ||
        t.includes("mcq")
      ) {
        return "📝 **Library Quizzes**\n\n1. Go to a book in the **Catalog** and open its detail page.\n2. Click **'Generate Quiz'** to create an AI quiz on that book.\n3. Answer the MCQs to earn points!\n\nYou can also find quizzes in the **Study Hub** for your NCERT chapters.";
      }

      // Book recommendation
      if (t.includes("recommend") || t.includes("suggestion") || t.includes("suggest") || t.includes("good book") || t.includes("which book") || t.includes("what should i read") || t.includes("best book")) {
        return "📖 **Book Recommendations**\n\nHere are some popular reads by level:\n\n**Class 6–8:** Ruskin Bond stories, Diary of a Wimpy Kid, Famous Five series\n**Class 9–10:** To Kill a Mockingbird, Wings of Fire (A.P.J. Abdul Kalam), Animal Farm\n**Class 11–12:** The Alchemist, Rich Dad Poor Dad, 1984 by George Orwell\n\nTell me a genre or class to narrow these suggestions. You can check availability in the **Catalog**.";
      }

      // Games Corner & Daily Limit
      if (t.includes("game") || t.includes("crossword") || t.includes("wordle") || t.includes("riddle") || t.includes("spell bee") || t.includes("word scramble") || t.includes("daily limit")) {
        return "🎮 **Library Games Corner**\n\nSharpen your vocabulary, literature knowledge, and earn XP with 9 fun educational games:\n\n• 🔤 **Word Scramble** · Unscramble authors & literary terms\n• 🪢 **Book Hangman** · Guess famous book titles\n• 🟩 **Reading Wordle** · 5-letter library & literature word puzzles\n• 🐝 **Spell Bee** · Test challenging English spellings\n• 🔎 **Word Search** · Find hidden words in the grid\n• ⚡ **Speed Typing** · Type inspiring book quotes with WPM tracking\n• 🧩 **Riddle Rounds** · Solve witty library and science riddles\n• 📰 **Mini Crossword** · Daily 5x5 themed crosswords\n• 🗺️ **Literary Places** · Explore fictional & historic book realms\n\n⏱️ **Rules:**\n• You can play up to **5 games per day** to earn bonus XP.\n• Head to your **Student Dashboard → Games Corner** to play!";
      }

      // Thank you / bye
      if (t === "thank you" || t === "thanks" || t === "thank u" || t === "thx" || t === "bye" || t === "goodbye" || t.includes("that's all") || t.includes("that is all")) {
        return "You're welcome! 😊 Feel free to ask me anything else. Happy reading! 📚";
      }

      return null;
    };

    // ─────────────────────────────────────────────────────────────
    // 1. Personalised live answers from the student's own records
    // ─────────────────────────────────────────────────────────────
    const personalAnswer = await checkPersonalAnswer(textToSend);
    if (personalAnswer) {
      setMessages([...newMessages, { role: 'assistant', content: personalAnswer }]);
      setLoading(false);
      return;
    }

    // ─────────────────────────────────────────────────────────────
    // 2. Real-time Live Book & Shelf Catalog Search
    // ─────────────────────────────────────────────────────────────
    const checkLiveCatalogSearch = async (text: string): Promise<string | null> => {
      const t = text.toLowerCase().trim();

      const isSearchIntent =
        /\b(do you have|is there|is .* available|search (?:for )?books?|find (?:a )?books?|books? (?:by|on|about|for)|where (?:is|are) (?:the )?books?|looking for|have you got|shelf of|location of)\b/i.test(t) ||
        t.startsWith("find ") || t.startsWith("search ") || t.startsWith("where is ");

      if (!isSearchIntent) return null;

      const query = t
        .replace(/\b(do you have|is there|is|available|search for books?|search books?|find a books?|find books?|books? by|books? on|books? about|books? for|where is the|where are the|where is|where are|looking for|have you got|please|can you find|in the library|shelf of|location of)\b/gi, "")
        .replace(/[\?\"\'\!\.]/g, "")
        .trim();

      if (!query || query.length < 2) return null;

      try {
        const { data, error } = await supabase
          .from("books")
          .select("id, title, author, category, subject, class_level, cupboard_number, shelf_number, available_copies, total_copies")
          .or(`title.ilike.%${query}%,author.ilike.%${query}%,subject.ilike.%${query}%,category.ilike.%${query}%`)
          .limit(4);

        if (error) throw error;

        if (!data || data.length === 0) {
          return `🔍 **Book Search: "${query}"**\n\nNo exact matches were found in our digital library for "${query}".\n\n💡 **Suggestions:**\n• Try searching by just author surname or a single keyword.\n• Explore the full **[Library Catalog](/catalog)**.\n• Need this book? Click **🎫 Raise Support Ticket** to recommend it for library purchase!`;
        }

        const lines = data.map((b) => {
          const avail = (b.available_copies ?? 0) > 0
            ? `🟢 **Available** (${b.available_copies} of ${b.total_copies ?? 1} copies)`
            : `🔴 **Currently Issued** (0 of ${b.total_copies ?? 1} available)`;
          const location = (b.cupboard_number || b.shelf_number)
            ? `📍 **Shelf Location:** Cupboard **${b.cupboard_number || 'Main'}**, Shelf **${b.shelf_number || 'General'}**`
            : `📍 **Location:** Main Circulation Stack`;
          const meta = [b.category, b.class_level ? `Class ${b.class_level}`: ""].filter(Boolean).join(" · ");

          return `• 📖 **[${b.title}](/catalog?search=${encodeURIComponent(b.title)})** by *${b.author || "Unknown"}*${meta ? `(${meta})`: ""}\n  ${avail}\n  ${location}`;
        });

        return `📚 **Found ${data.length} match(es) for "${query}":**\n\n${lines.join("\n\n")}\n\n👉 *Tap the book title to open it in Catalog, or request it with your student barcode at the counter!*`;
      } catch (err) {
        console.warn("Live book search error:", err);
        return null;
      }
    };

    const catalogAnswer = await checkLiveCatalogSearch(textToSend);
    if (catalogAnswer) {
      setMessages([...newMessages, { role: 'assistant', content: catalogAnswer }]);
      setLoading(false);
      return;
    }

    // ─────────────────────────────────────────────────────────────
    // Published winners for the most recent championship
    // ─────────────────────────────────────────────────────────────
    const checkChampionshipWinners = async (text: string): Promise<string | null> => {
      const t = text.toLowerCase().trim();
      const asksForWinners = /\b(winner|winners|champion|champions|who won|result|results)\b/.test(t);
      const asksAboutChampionship = /\b(championship|champion|tournament|competition)\b/.test(t);
      if (!asksForWinners || !asksAboutChampionship) return null;

      try {
        const { data: winnerRows, error: winnersError } = await supabase
          .from("event_winners" as any)
          .select("event_id, user_id, position, position_title, published_at")
          .eq("is_published", true)
          .order("published_at", { ascending: false })
          .limit(100);
        if (winnersError) throw winnersError;

        if (!winnerRows?.length) {
          return "🏆 **Championship Winners**\n\nThere are no published championship winners available in the DLMS yet. Please check back after the results are published.";
        }

        const eventIds = [...new Set(winnerRows.map((winner: any) => winner.event_id))];
        const { data: events, error: eventsError } = await supabase
          .from("library_events")
          .select("id, title, event_date")
          .eq("is_published", true)
          .in("id", eventIds);
        if (eventsError) throw eventsError;

        const eventMap = new Map((events || []).map((event) => [event.id, event]));
        const championshipEvents = winnerRows
          .map((winner: any) => ({ winner, event: eventMap.get(winner.event_id) }))
          .filter((entry: any) => entry.event && /championship|tournament|competition/i.test(entry.event.title));
        const latestEventId = championshipEvents[0]?.event?.id;
        const recentWinners = championshipEvents.filter((entry: any) => entry.event.id === latestEventId);

        if (!recentWinners.length) {
          return "🏆 **Championship Winners**\n\nI couldn’t find published winners for a championship yet. Ask the librarian or check the school’s latest announcements for results.";
        }

        const userIds = [...new Set(recentWinners.map((entry: any) => entry.winner.user_id))];
        const { data: profiles, error: profilesError } = await supabase
          .from("profiles")
          .select("id, first_name, last_name, student_class")
          .in("id", userIds);
        if (profilesError) throw profilesError;

        const profileMap = new Map((profiles || []).map((profile) => [profile.id, profile]));
        const event = recentWinners[0].event;
        const date = event.event_date
          ? new Date(event.event_date).toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" })
          : "date not listed";
        const rows = recentWinners.map(({ winner }: any) => {
          const profile: any = profileMap.get(winner.user_id);
          const name = `${profile?.first_name || ""} ${profile?.last_name || ""}`.trim() || "Student name unavailable";
          const studentClass = profile?.student_class ? ` · Class ${profile.student_class}` : "";
          const award = winner.position_title || (winner.position ? `Position ${winner.position}` : "Winner");
          return `• **${award}:** ${name}${studentClass}`;
        });

        return `🏆 **${event.title} — Winners**\n*${date}*\n\n${rows.join("\n")}\n\nThese are the latest results published in DLMS.`;
      } catch (error) {
        console.warn("Could not load published championship winners:", error);
        return "🏆 I couldn’t load the championship results just now. Please try again later or check with the librarian.";
      }
    };

    const championshipAnswer = await checkChampionshipWinners(textToSend);
    if (championshipAnswer) {
      setMessages([...newMessages, { role: "assistant", content: championshipAnswer }]);
      setLoading(false);
      return;
    }

    // ─────────────────────────────────────────────────────────────
    // 3. Real-time Live Upcoming Events & Competitions Search
    // ─────────────────────────────────────────────────────────────
    const checkLiveEventsSearch = async (text: string): Promise<string | null> => {
      const t = text.toLowerCase().trim();
      if (!/\b(events?|competitions?|contest|reading challenge|upcoming events?|library activities)\b/i.test(t)) {
        return null;
      }

      try {
        const today = new Date().toISOString().split("T")[0];
        const { data, error } = await supabase
          .from("library_events")
          .select("id, title, description, event_date, location")
          .eq("is_published", true)
          .gte("event_date", today)
          .order("event_date", { ascending: true })
          .limit(4);

        if (error) throw error;

        if (!data || data.length === 0) {
          return "📅 **Upcoming Library Events**\n\nThere are no upcoming scheduled events right now. Stay tuned for National Library Week, World Book Day, and Pustak Mela announcements!";
        }

        const list = data.map((ev) => {
          const dateStr = new Date(ev.event_date).toLocaleDateString("en-IN", {
            day: "numeric",
            month: "short",
            year: "numeric"
          });
          const loc = ev.location ? `· 📍 ${ev.location}`: "";
          return `• 🏆 **${ev.title}** (${dateStr}${loc})\n  ${ev.description || "Open to all students. Participate to earn XP and certificates!"}`;
        }).join("\n\n");

        return `🎉 **Upcoming Library Events & Competitions (${data.length}):**\n\n${list}\n\n✨ *Win library competitions to earn certificates and the 👑 Best Library User rotational badge!*`;
      } catch (err) {
        console.warn("Events search failed:", err);
        return null;
      }
    };

    const eventsAnswer = await checkLiveEventsSearch(textToSend);
    if (eventsAnswer) {
      setMessages([...newMessages, { role: 'assistant', content: eventsAnswer }]);
      setLoading(false);
      return;
    }

    // ─────────────────────────────────────────────────────────────
    // 4. Predefined & admin-configured local answers
    // ─────────────────────────────────────────────────────────────
    const localAnswer = checkPredefinedAnswer(textToSend);
    if (localAnswer) {
      setTimeout(() => {
        setMessages([...newMessages, { role: 'assistant', content: localAnswer }]);
        setLoading(false);
      }, 250);
      return;
    }

    const helpTopics = [
      "📚 **My library account** — ask about your books, due dates, fines, or requests.",
      "🔍 **Find a book** — say *find books by [author]* or *is [title] available?*",
      "📅 **Events** — ask about upcoming library events or competitions.",
      "📋 **Library help** — ask about borrowing, renewals, timings, rules, or study materials.",
      "🎫 **Talk to the librarian** — choose Raise Support Ticket.",
    ];
    setMessages([...newMessages, {
      role: 'assistant',
      content: `I’m a quick library helper, so I can answer these topics directly:\n\n${helpTopics.join("\n\n")}\n\nTry one of the suggested prompts below, or rephrase your question with a topic such as **book**, **fine**, **event**, or **renewal**.`
    }]);
    setLoading(false);
  };

  const handleClose = () => {
    if (window.speechSynthesis) window.speechSynthesis.cancel();
    setSpeakingIdx(null);
    if (isListening && recognitionRef.current) {
      try { recognitionRef.current.abort(); } catch {}
      setIsListening(false);
    }
    setIsOpen(false);
  };

  const renderFormattedMessage = (content: string) => {
    if (!content) return null;
    const lines = content.split('\n');
    return lines.map((line, lineIdx) => {
      const isBullet = line.trim().startsWith('•') || line.trim().startsWith('-') || line.trim().startsWith('* ');
      const isNumbered = /^\d+\.\s/.test(line.trim());
      
      const parseInline = (text: string) => {
        // Parse markdown links [text](url) and bold **text**
        const parts = text.split(/(\[[^\]]+\]\([^)]+\)|\*\*[^*]+\*\*)/g);
        return parts.map((part, partIdx) => {
          if (part.startsWith('**') && part.endsWith('**')) {
            return <strong key={partIdx} className="font-extrabold text-foreground dark:text-white">{part.slice(2, -2)}</strong>;
          }
          const linkMatch = part.match(/^\[([^\]]+)\]\(([^)]+)\)$/);
          if (linkMatch) {
            const [, linkText, linkUrl] = linkMatch;
            const isInternal = linkUrl.startsWith('/');
            return (
              <a
                key={partIdx}
                href={linkUrl}
                target={isInternal ? "_self" : "_blank"}
                rel="noopener noreferrer"
                className="text-primary font-bold underline underline-offset-2 hover:opacity-80 transition-opacity inline-flex items-center gap-0.5"
              >
                {linkText}
              </a>
            );
          }
          return part;
        });
      };

      return (
        <div key={lineIdx} className={`${isBullet || isNumbered ? 'pl-2 my-0.5' : 'my-0.5'} min-h-[1.1rem] break-words`}>
          {isBullet ? (
            <span className="flex items-start gap-1">
              <span className="text-primary font-bold">•</span>
              <span>{parseInline(line.trim().replace(/^[•\-\*]\s*/, ''))}</span>
            </span>
          ) : isNumbered ? (
            <span className="flex items-start gap-1">
              <span className="font-bold text-primary">{line.trim().match(/^\d+\./)?.[0]}</span>
              <span>{parseInline(line.trim().replace(/^\d+\.\s*/, ''))}</span>
            </span>
          ) : (
            parseInline(line)
          )}
        </div>
      );
    });
  };

  const isAuthOrQuizRoute = typeof window !== "undefined" && (
    context === "login" ||
    window.location.pathname.startsWith("/login") ||
    window.location.pathname.startsWith("/register") ||
    window.location.pathname.startsWith("/reset-password") ||
    window.location.pathname.includes("/quiz/") ||
    window.location.pathname.includes("/live-quiz")
  );

  if (!isEnabled || isAuthOrQuizRoute) return null;

  return (
    <div className={`fixed bottom-[calc(var(--bottom-nav-h)+var(--safe-bottom)+10px)] right-3 z-[var(--z-fab)] transition-all duration-150 md:bottom-5 md:right-5 ${(!isScrollVisible || isKeyboardOpen || isSuppressed) && !isOpen ? "pointer-events-none translate-y-4 opacity-0" : "translate-y-0 opacity-100"}`}>
      {isOpen ? (
        <div className="bg-background border shadow-2xl rounded-2xl w-[360px] sm:w-[400px] max-w-[calc(100vw-1.5rem)] h-[min(520px,calc(100dvh-var(--bottom-nav-h)-var(--safe-bottom)-24px))] md:h-[min(520px,calc(100dvh-40px))] flex flex-col overflow-hidden animate-in slide-in-from-bottom-5 border-border/60">

          {/* ── Gradient Header ──────────────────────────── */}
          <div className="shrink-0 bg-gradient-to-r from-primary/15 via-primary/8 to-violet-500/10 border-b border-border/50 px-4 py-3 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="relative shrink-0">
                <div className="h-9 w-9 rounded-full bg-primary flex items-center justify-center shadow-md ring-2 ring-primary/20">
                  <Bot className="h-4 w-4 text-primary-foreground" />
                </div>
                <span className="absolute -bottom-0.5 -right-0.5 h-3 w-3 rounded-full bg-emerald-500 border-2 border-background" />
              </div>
              <div>
                <h3 className="font-bold text-sm text-foreground leading-tight">{botName}</h3>
                <p className="text-[10px] text-muted-foreground flex items-center gap-1">
                  <span>KV Sulur Library Helper</span>
                  <span>·</span>
                  <span className="text-emerald-600 dark:text-emerald-400 font-medium">Online</span>
                </p>
              </div>
            </div>
            <div className="flex items-center gap-1">
              <Button
                variant="ghost"
                size="icon"
                aria-label="Restart chat"
                onClick={resetConversation}
                title="Restart conversation"
                className="h-8 w-8 rounded-full hover:bg-background/80 text-muted-foreground hover:text-foreground"
              >
                <RotateCcw className="h-3.5 w-3.5" />
              </Button>
              <Button
                variant="ghost"
                size="icon"
                aria-label="Close chat"
                onClick={handleClose}
                className="h-8 w-8 rounded-full hover:bg-background/80 text-muted-foreground hover:text-foreground"
              >
                <X className="h-4 w-4" />
              </Button>
            </div>
          </div>

          {/* ── Messages & Widget Area ────────────────────── */}
          <div className="flex-1 overflow-y-auto p-3.5 space-y-3">
            {messages.map((m, i) => (
              <div key={i} className={`flex gap-2 ${m.role === 'user' ? 'justify-end' : 'justify-start'}`}>
                {m.role === 'assistant' && (
                  <div className="h-7 w-7 rounded-full bg-primary/10 flex items-center justify-center shrink-0 mt-auto ring-1 ring-primary/15">
                    <Bot className="h-3.5 w-3.5 text-primary" />
                  </div>
                )}
                <div className="flex flex-col gap-1 max-w-[84%]">
                  <div className={`px-3.5 py-2.5 rounded-2xl text-xs leading-relaxed ${
                    m.role === 'user'
                      ? 'bg-gradient-to-br from-primary to-primary/85 text-primary-foreground rounded-tr-xs shadow-sm'
                      : 'bg-muted/60 text-foreground rounded-tl-xs border border-border/40 shadow-xs'
                  }`}>
                    {renderFormattedMessage(m.content)}
                  </div>
                  {/* Actions on Assistant Messages: Listen & Copy */}
                  {m.role === 'assistant' && (
                    <div className="flex items-center gap-1.5 pl-1 text-muted-foreground">
                      <button
                        type="button"
                        onClick={() => toggleTextToSpeech(i, m.content)}
                        title={speakingIdx === i ? "Stop speaking" : "Listen to answer"}
                        className={`p-1 rounded-md hover:bg-muted/80 transition-colors ${
                          speakingIdx === i ? "text-primary animate-pulse font-bold" : "text-muted-foreground hover:text-foreground"
                        }`}
                      >
                        {speakingIdx === i ? <VolumeX className="h-3 w-3 text-red-500" /> : <Volume2 className="h-3 w-3" />}
                      </button>
                      <button
                        type="button"
                        onClick={() => copyToClipboard(i, m.content)}
                        title="Copy response"
                        className="p-1 rounded-md hover:bg-muted/80 text-muted-foreground hover:text-foreground transition-colors"
                      >
                        {copiedIdx === i ? <Check className="h-3 w-3 text-emerald-600" /> : <Copy className="h-3 w-3" />}
                      </button>
                    </div>
                  )}
                  {m.role === 'assistant' && i === messages.length - 1 && (m.content.includes("trouble") || m.content.includes("failed")) && (
                    <Button variant="outline" size="sm" onClick={() => {
                      const lastUserMsg = [...messages].reverse().find(msg => msg.role === 'user');
                      if (lastUserMsg) { setMessages(prev => prev.slice(0, -1)); sendMessage(lastUserMsg.content); }
                    }} className="text-[10px] self-start gap-1 py-1 px-2.5 h-auto rounded-full bg-background border-red-200 text-red-600 hover:bg-red-50 hover:text-red-700">
                      <RefreshCw className="h-3 w-3" /> Retry Connection
                    </Button>
                  )}
                </div>
              </div>
            ))}

            {/* ── Animated typing dots ─────────────────────── */}
            {loading && (
              <div className="flex gap-2 justify-start">
                <div className="h-7 w-7 rounded-full bg-primary/10 flex items-center justify-center shrink-0 mt-auto ring-1 ring-primary/15">
                  <Bot className="h-3.5 w-3.5 text-primary" />
                </div>
                <div className="px-4 py-3 rounded-2xl rounded-tl-xs bg-muted/60 border border-border/40 shadow-xs flex items-center gap-1">
                  {[0, 150, 300].map((delay) => (
                    <span key={delay} className="h-1.5 w-1.5 rounded-full bg-primary/50 animate-bounce" style={{ animationDelay: `${delay}ms`, animationDuration: "900ms" }} />
                  ))}
                </div>
              </div>
            )}

            {/* ── Interactive Cards ────────────────────────── */}
      {activeWidget === 'ticket' && <InChatTicketWidget currentUser={currentUser} initialMode={ticketInitialMode} onClose={() => setActiveWidget('none')} onTicketCreated={handleTicketCreated} />}
            {activeWidget === 'profile' && <InChatProfileEditor currentUser={currentUser} onClose={() => setActiveWidget('none')} onProfileUpdated={handleProfileUpdated} />}
            {activeWidget === 'feedback' && <InChatFeedbackWidget currentUser={currentUser} onClose={() => setActiveWidget('none')} onFeedbackSubmitted={handleFeedbackSubmitted} />}
            {activeWidget === 'badges' && <InChatBadgeCard currentUser={currentUser} onClose={() => setActiveWidget('none')} />}
            {activeWidget === 'certificates' && <InChatCertificateCard currentUser={currentUser} onClose={() => setActiveWidget('none')} />}
            {activeWidget === 'level' && <InChatLevelCard currentUser={currentUser} onClose={() => setActiveWidget('none')} />}

            <div ref={messagesEndRef} />
          </div>

          {/* ── Bottom: Chip strip + Input ───────────────── */}
          <div className="shrink-0 border-t border-border/50 bg-background/95 backdrop-blur-sm">
            {prompts.length > 0 && (
              <div className="px-3 pt-2 pb-1">
                <div
                  className="flex gap-1.5 overflow-x-auto scrollbar-none"
                  style={{
                    maskImage: "linear-gradient(to right, transparent, black 12px, black calc(100% - 12px), transparent)",
                    WebkitMaskImage: "linear-gradient(to right, transparent, black 12px, black calc(100% - 12px), transparent)",
                  }}
                >
                  <div className="w-2 shrink-0" />
                  {prompts.map((p, idx) => (
                    <button key={idx} onClick={() => sendMessage(p)}
                      className="whitespace-nowrap text-[10px] px-2.5 py-1 rounded-full border border-primary/30 text-primary bg-background hover:bg-primary hover:text-primary-foreground hover:border-primary hover:shadow-xs transition-all duration-150 shrink-0 font-medium">
                      {p}
                    </button>
                  ))}
                  <div className="w-2 shrink-0" />
                </div>
              </div>
            )}
            <div className="flex gap-1.5 items-center px-3 pb-3 pt-1.5">
              <Input value={input} maxLength={4000} onChange={e => setInput(e.target.value)} onKeyDown={e => e.key === 'Enter' && !loading && sendMessage()}
                placeholder={isListening ? "Listening to your voice..." : `Ask or command ${botName}…`}
                className="bg-muted/40 text-xs h-9 rounded-full border-border/40 focus-visible:ring-primary/30 focus-visible:bg-background transition-colors placeholder:text-muted-foreground/60"
              />
              {/* Voice Speech-to-Text Button */}
              <Button
                type="button"
                variant="ghost"
                size="icon"
                aria-label="Voice input"
                title={isListening ? "Listening... click to stop" : "Speak your question (Voice Search)"}
                onClick={toggleSpeechRecognition}
                className={`h-9 w-9 rounded-full shrink-0 transition-all ${
                  isListening
                    ? "bg-red-500/20 text-red-600 animate-pulse border border-red-500/50 scale-105"
                    : "hover:bg-muted text-muted-foreground hover:text-foreground"
                }`}
              >
                {isListening ? <MicOff className="h-4 w-4" /> : <Mic className="h-4 w-4" />}
              </Button>
              <Button size="icon" aria-label="Send message" onClick={() => sendMessage()} disabled={!input.trim() || loading}
                className="h-9 w-9 rounded-full shrink-0 bg-primary hover:bg-primary/90 disabled:opacity-35 shadow-sm transition-all hover:scale-105 active:scale-95">
                <Send className="h-4 w-4" />
              </Button>
            </div>
          </div>
        </div>
      ) : (
        /* ── FAB with calm presence indicator ───────────── */
        <div className="relative">
          <Button onClick={() => setIsOpen(true)}
            aria-label="Open library assistant chat"
            className="h-11 w-11 sm:h-12 sm:w-12 rounded-full shadow-lg bg-primary/95 hover:bg-primary text-primary-foreground hover:scale-105 active:scale-95 transition-transform border border-primary-foreground/20 p-0 flex items-center justify-center backdrop-blur-sm">
            <MessageSquare className="h-5 w-5" />
          </Button>
          <span className="absolute -top-0.5 -right-0.5 h-3.5 w-3.5 rounded-full bg-emerald-500 border-2 border-background shadow-sm" />
        </div>
      )}
    </div>
  );
};
