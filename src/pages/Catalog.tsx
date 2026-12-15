import { useState, useEffect, useMemo } from "react";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Search, BookOpen, Plus, Bookmark, BookmarkCheck, Star, Clock, Library, Compass, Edit, Sparkles, SlidersHorizontal, X, ChevronRight } from "lucide-react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { useToast } from "@/hooks/use-toast";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogFooter } from "@/components/ui/dialog";
import BookRequestForm from "@/components/BookRequestForm";
import BookDetailDialog from "@/components/catalog/BookDetailDialog";
import LibraryMapExplorer from "@/components/student/LibraryMapExplorer";
import { catalogWorkKey, displayGenre, isbnCoverUrl, normalizeAuthorName, normalizeBookTitle, normalizeIsbn } from "@/lib/catalogDisplay";

const BookCoverPlaceholder = ({
  seed,
  title,
  author,
  category,
  subject,
}: {
  seed: string;
  title?: string | null;
  author?: string | null;
  category?: string | null;
  subject?: string | null;
}) => {
  const hash = Array.from(seed).reduce((value, character) => (value * 31 + character.charCodeAt(0)) >>> 0, 7);
  const genre = displayGenre(category, title || undefined, author || undefined);
  const gLower = genre.toLowerCase();
  const hue = gLower.includes("science") || gLower.includes("physics") || gLower.includes("chemistry") ? 220
    : gLower.includes("math") ? 196
    : gLower.includes("history") || gLower.includes("social") || gLower.includes("biography") ? 26
    : gLower.includes("fiction") || gLower.includes("fantasy") ? 268
    : gLower.includes("computer") ? 248
    : 222 + (hash % 48);
  const accentLabel = subject?.trim() && subject.trim().toLowerCase() !== genre.toLowerCase() ? subject.trim() : "";
  return (
    <div
      className="relative flex h-full w-full flex-col justify-between overflow-hidden p-3 text-left text-white select-none"
      style={{ backgroundImage: `linear-gradient(155deg, hsl(${hue} 64% 40%), hsl(${(hue + 28) % 360} 66% 24%))` }}
    >
      <span aria-hidden="true" className="absolute inset-y-0 left-0 w-1.5 bg-black/20" />
      <span aria-hidden="true" className="pointer-events-none absolute -right-8 -top-8 h-24 w-24 rounded-full border border-white/15" />
      <span aria-hidden="true" className="pointer-events-none absolute -bottom-8 -left-6 h-24 w-24 rounded-full border border-white/10" />
      <div className="relative z-10 pl-1">
        <span className="inline-block max-w-full truncate rounded-md bg-white/15 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-white/95">
          {genre}
        </span>
      </div>
      <div className="relative z-10 flex flex-1 items-center justify-center pl-1">
        <div className="grid h-12 w-12 place-items-center rounded-2xl border border-white/20 bg-white/10 shadow-inner">
          <BookOpen className="h-6 w-6 text-white/90" />
        </div>
      </div>
      <div className="relative z-10 pl-1 h-4">
        {accentLabel && (
          <p className="truncate text-[10px] font-semibold text-white/80">
            {accentLabel}
          </p>
        )}
      </div>
    </div>
  );
};

const BookCoverImage = ({
  book,
  failed,
  onFail,
  hoverScale = true,
}: {
  book: any;
  failed: boolean;
  onFail: () => void;
  hoverScale?: boolean;
}) => {
  const [loaded, setLoaded] = useState(false);
  const src = book.cover_url || isbnCoverUrl(book.isbn);
  const showImg = Boolean(src) && !failed;

  return (
    <div className="relative h-full w-full overflow-hidden bg-muted">
      <BookCoverPlaceholder
        seed={book.id}
        title={book.title}
        author={book.author}
        category={book.category}
        subject={book.subject}
      />
      {showImg && (
        <img
          src={src}
          alt={normalizeBookTitle(book.title)}
          loading="lazy"
          decoding="async"
          onLoad={(e) => {
            if (e.currentTarget.naturalWidth <= 2) {
              onFail();
            } else {
              setLoaded(true);
            }
          }}
          onError={onFail}
          className={`absolute inset-0 h-full w-full object-cover transition-all duration-300 ${
            loaded ? "opacity-100" : "opacity-0"
          } ${hoverScale ? "group-hover:scale-105" : ""}`}
        />
      )}
    </div>
  );
};

const allFilterLabel = (label: string) => label === "Class" ? "All Classes" : `All ${label}s`;

const featuredReason = (book: { issue_count?: number | null; available_copies?: number | null }) => {
  if ((book.issue_count || 0) >= 10) return "Popular with readers";
  if ((book.available_copies || 0) > 0) return "Available to borrow";
  return "Library pick";
};

const Catalog = ({ embedded = false }: { embedded?: boolean }) => {
  const [searchParams] = useSearchParams();
  const [searchTerm, setSearchTerm] = useState(searchParams.get("q") || "");
  const [viewMode, setViewMode] = useState<"grid" | "map">("grid");
  useEffect(() => {
    const q = searchParams.get("q");
    if (q !== null) setSearchTerm(q);
  }, [searchParams]);
  const [selectedGenre, setSelectedGenre] = useState("all");
  const [selectedSubject, setSelectedSubject] = useState("all");
  const [selectedClass, setSelectedClass] = useState("all");
  const [selectedLang, setSelectedLang] = useState("all");
  const [selectedAuthor, setSelectedAuthor] = useState("all");
  const [availability, setAvailability] = useState<"all" | "available" | "new">("all");
  const [sortBy, setSortBy] = useState<"newest" | "most_borrowed" | "most_recommended" | "title_az">("newest");

  const [books, setBooks] = useState<any[]>([]);
  const [featuredBooks, setFeaturedBooks] = useState<any[]>([]);
  const [ratings, setRatings] = useState<Record<string, { avg: number; count: number }>>({});
  const [borrowCounts, setBorrowCounts] = useState<Record<string, number>>({});
  const [recommendCounts, setRecommendCounts] = useState<Record<string, number>>({});
  const [wishlist, setWishlist] = useState<Set<string>>(new Set());
  const [myReservations, setMyReservations] = useState<Set<string>>(new Set());
  const [failedImages, setFailedImages] = useState<Set<string>>(new Set());

  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState("");
  const [user, setUser] = useState<any>(null);
  const [showRequestDialog, setShowRequestDialog] = useState(false);
  const [showMobileFilters, setShowMobileFilters] = useState(false);
  const [detailBook, setDetailBook] = useState<any>(null);
  const navigate = useNavigate();
  const { toast } = useToast();

  useEffect(() => { init(); }, []);



  const [currentPage, setCurrentPage] = useState(1);
  const [pageSize] = useState(24);
  const [totalCount, setTotalCount] = useState(0);
  const [debouncedSearch, setDebouncedSearch] = useState(searchTerm);

  const [genres, setGenres] = useState<string[]>([]);
  const [subjects, setSubjects] = useState<string[]>([]);
  const [classLevels, setClassLevels] = useState<string[]>([]);
  const [languages, setLanguages] = useState<string[]>([]);
  const [authors, setAuthors] = useState<string[]>([]);

  useEffect(() => {
    const handler = setTimeout(() => {
      setDebouncedSearch(searchTerm);
    }, 400);
    return () => clearTimeout(handler);
  }, [searchTerm]);

  useEffect(() => {
    setCurrentPage(1);
  }, [selectedGenre, selectedSubject, selectedClass, selectedLang, selectedAuthor, availability, sortBy, debouncedSearch]);

  useEffect(() => {
    fetchBooks();
  }, [currentPage, debouncedSearch, selectedGenre, selectedSubject, selectedClass, selectedLang, selectedAuthor, availability, sortBy]);

  const init = async () => {
    const { data: { user } } = await supabase.auth.getUser();
    if (user) {
      const { data: profile } = await supabase.from('profiles').select('role').eq('id', user.id).single();
      setUser({ ...user, role: profile?.role });
    } else {
      setUser(null);
    }
    // Load featured popular books that actually have book covers
    void supabase
      .from("books")
      .select("id,title,author,category,subject,class_level,language,cover_url,isbn,total_copies,available_copies,issue_count")
      .gt("total_copies", 0)
      .not("cover_url", "is", null)
      .neq("cover_url", "")
      .order("issue_count", { ascending: false, nullsFirst: false })
      .limit(10)
      .then(({ data }) => {
        if (data && data.length > 0) {
          setFeaturedBooks(data.map((b: any) => ({ ...b, isbn: normalizeIsbn(b.isbn) || b.isbn || null })));
        }
      });
    await loadFilterOptions();
    if (user) {
      const [{ data: wl }, { data: rs }] = await Promise.all([
        supabase.from("book_wishlist").select("book_id").eq("user_id", user.id),
        supabase.from("book_reservations").select("book_id").eq("user_id", user.id).eq("status", "pending"),
      ]);
      setWishlist(new Set((wl || []).map((x: any) => x.book_id)));
      setMyReservations(new Set((rs || []).map((x: any) => x.book_id)));
    }
  };

  const loadFilterOptions = async () => {
    try {
      const cached = sessionStorage.getItem("kvsulur_catalog_filter_cache");
      if (cached) {
        try {
          const parsed = JSON.parse(cached);
          if (parsed && Array.isArray(parsed.categories)) {
            setGenres(parsed.categories || []);
            setSubjects(parsed.subjects || []);
            setClassLevels(parsed.class_levels || []);
            setLanguages(parsed.languages || []);
            setAuthors(parsed.authors || []);
            return;
          }
        } catch {
          // parse error, re-fetch
        }
      }

      const { data: raw, error } = await supabase.rpc("get_distinct_book_filters");
      if (error) throw error;
      const data: any = raw;
      if (data) {
        setGenres(data.categories || []);
        setSubjects(data.subjects || []);
        setClassLevels(data.class_levels || []);
        setLanguages(data.languages || []);
        setAuthors(data.authors || []);
        sessionStorage.setItem("kvsulur_catalog_filter_cache", JSON.stringify(data));
      }
    } catch (e) {
      console.error("Failed to load filter options:", e);
    }
  };

  const fetchBooks = async () => {
    setLoading(true);
    setLoadError("");
    try {
      let data: any[] | null = null;
      let count = 0;

      if (debouncedSearch.trim()) {
        // Use RPC function for Full-Text Search (Feature 18)
        const { data: searchResults, error: searchErr } = await supabase.rpc("search_books", {
          search_query: debouncedSearch.trim(),
          p_category: selectedGenre === "all" ? null : selectedGenre,
          p_subject: selectedSubject === "all" ? null : selectedSubject,
          p_class_level: selectedClass === "all" ? null : selectedClass,
          p_language: selectedLang === "all" ? null : selectedLang,
          p_author: selectedAuthor === "all" ? null : selectedAuthor,
          p_availability: availability,
          p_sort_by: sortBy === "most_recommended" ? "most_borrowed" : sortBy,
          p_limit: 1000
        });
        if (searchErr) throw searchErr;
        const arrivalCutoff = Date.now() - 14 * 86400_000;
        const matchingResults = (searchResults || [])
          .filter((book: any) => availability !== "new" || new Date(book.first_added_at || book.created_at).getTime() >= arrivalCutoff)
          .sort((a: any, b: any) => {
            const aCov = (a.cover_url && a.cover_url.trim().length > 5) ? 1 : 0;
            const bCov = (b.cover_url && b.cover_url.trim().length > 5) ? 1 : 0;
            return bCov - aCov;
          });
        count = matchingResults.length;
        const from = (currentPage - 1) * pageSize;
        const to = from + pageSize;
        data = matchingResults.slice(from, to).map((book: any) => ({ ...book, isbn: normalizeIsbn(book.isbn) || book.isbn || null }));
      } else {
        const applyFilters = (q: any) => {
          let next = q.gt("total_copies", 0);
          if (selectedGenre !== "all") next = next.eq("category", selectedGenre);
          if (selectedSubject !== "all") next = next.eq("subject", selectedSubject);
          if (selectedClass !== "all") next = next.eq("class_level", selectedClass);
          if (selectedLang !== "all") next = next.eq("language", selectedLang);
          if (selectedAuthor !== "all") next = next.eq("author", selectedAuthor);
          if (availability === "available") {
            next = next.gt("available_copies", 0);
          } else if (availability === "new") {
            const arrivalCutoffIso = new Date(Date.now() - 14 * 86400_000).toISOString();
            next = next.or(`first_added_at.gte.${arrivalCutoffIso},and(first_added_at.is.null,created_at.gte.${arrivalCutoffIso})`);
          }
          return next;
        };

        const applyOrder = (q: any) => {
          if (sortBy === "newest") {
            return q.order("created_at", { ascending: false });
          }
          if (sortBy === "most_borrowed") {
            return q.order("issue_count", { ascending: false, nullsFirst: false });
          }
          if (sortBy === "title_az") {
            return q.order("title", { ascending: true }).order("author", { ascending: true });
          }
          return q.order("issue_count", { ascending: false, nullsFirst: false }).order("title", { ascending: true });
        };

        const SELECT_FIELDS = "id,title,author,category,subject,class_level,language,cover_url,isbn,total_copies,available_copies,first_added_at,created_at,accession_number,issue_count,shelf_number,cupboard_number";
        const from = (currentPage - 1) * pageSize;
        const to = from + pageSize - 1;

        if (sortBy === "title_az") {
          const { data: dbData, count: dbCount, error } = await applyOrder(
            applyFilters(supabase.from("books").select(SELECT_FIELDS, { count: "estimated" }))
          ).range(from, to);
          if (error) throw error;
          data = dbData;
          count = dbCount || 0;
        } else {
          // Preferentially show books with book covers first while preserving full pagination across all titles.
          const [{ count: totalAll, error: totalErr }, { count: coveredTotal, error: covErr }] = await Promise.all([
            applyFilters(supabase.from("books").select("id", { count: "estimated", head: true })),
            applyFilters(supabase.from("books").select("id", { count: "exact", head: true })).not("cover_url", "is", null).neq("cover_url", ""),
          ]);
          if (totalErr) throw totalErr;
          if (covErr) throw covErr;

          count = totalAll || 0;
          const covCount = coveredTotal || 0;

          if (to < covCount) {
            const { data: covRows, error } = await applyOrder(
              applyFilters(supabase.from("books").select(SELECT_FIELDS)).not("cover_url", "is", null).neq("cover_url", "")
            ).range(from, to);
            if (error) throw error;
            data = covRows;
          } else if (from >= covCount) {
            const noCovFrom = Math.max(0, from - covCount);
            const noCovTo = Math.max(noCovFrom, to - covCount);
            const { data: plainRows, error } = await applyOrder(
              applyFilters(supabase.from("books").select(SELECT_FIELDS)).or("cover_url.is.null,cover_url.eq.")
            ).range(noCovFrom, noCovTo);
            if (error) throw error;
            data = plainRows;
          } else {
            const covNeeded = covCount - from;
            const plainNeeded = pageSize - covNeeded;
            const [covRes, plainRes] = await Promise.all([
              applyOrder(
                applyFilters(supabase.from("books").select(SELECT_FIELDS)).not("cover_url", "is", null).neq("cover_url", "")
              ).range(from, covCount - 1),
              plainNeeded > 0
                ? applyOrder(
                    applyFilters(supabase.from("books").select(SELECT_FIELDS)).or("cover_url.is.null,cover_url.eq.")
                  ).range(0, plainNeeded - 1)
                : Promise.resolve({ data: [], error: null }),
            ]);
            if (covRes.error) throw covRes.error;
            if (plainRes.error) throw plainRes.error;
            data = [...(covRes.data || []), ...(plainRes.data || [])];
          }
        }
      }

      setBooks((data || []).map((b: any) => ({ ...b, isbn: normalizeIsbn(b.isbn) || b.isbn || null })));
      setTotalCount(count);
      setLoading(false);

      // Enrich the visible page in the background (does not block rendering)
      if (data && data.length > 0) {
        const visibleSlice = data;
        const bookIds = visibleSlice.map(b => b.id);
        setBorrowCounts(Object.fromEntries(data.map((b: any) => [b.id, b.issue_count || 0])));
        void (async () => {
          const [{ data: rev }, { data: recs }] = await Promise.all([
            supabase.from("book_reviews").select("book_id, rating").in("book_id", bookIds).eq("is_approved", true),
            supabase.from("class_book_recommendations").select("book_id").in("book_id", bookIds),
          ]);
          const agg: Record<string, { sum: number; count: number }> = {};
          (rev || []).forEach((r: any) => {
            agg[r.book_id] = agg[r.book_id] || { sum: 0, count: 0 };
            agg[r.book_id].sum += r.rating; agg[r.book_id].count++;
          });
          const map: Record<string, { avg: number; count: number }> = {};
          Object.entries(agg).forEach(([k, v]) => { map[k] = { avg: v.sum / v.count, count: v.count }; });
          setRatings(map);
          const recMap: Record<string, number> = {};
          (recs || []).forEach((r: any) => { if (r.book_id) recMap[r.book_id] = (recMap[r.book_id] || 0) + 1; });
          setRecommendCounts(recMap);
        })();
      }

    } catch (e) {
      console.error(e);
      setLoadError("Could not load library catalog. Please check your connection and try again.");
      toast({ title: "Error", description: "Failed to load catalog", variant: "destructive" });
    } finally { setLoading(false); }
  };

  const oneMonthAgo = Date.now() - 14 * 86400_000;
  const displayedBooks = useMemo(() => {
    // Both database and full-text paths already return the active page in the
    // requested order. Re-slicing search results here skipped pages after page 1.
    return books;
  }, [books]);

  const sortedOptions = (options: string[]) => [...options].sort((a, b) =>
    a.localeCompare(b, undefined, { numeric: true, sensitivity: "base" }),
  );

  const showFeatured = !debouncedSearch && selectedGenre === "all" && selectedSubject === "all" && selectedClass === "all" && currentPage === 1 && (featuredBooks.length > 0 || books.length > 0);
  const withCovers = useMemo(() => {
    const source = featuredBooks.length > 0 ? featuredBooks : books;
    const valid = source.filter((b) => (b.cover_url && b.cover_url.trim().length > 5) || isbnCoverUrl(b.isbn));
    return [...valid].sort((a, b) => (b.issue_count || 0) - (a.issue_count || 0));
  }, [featuredBooks, books]);
  const featuredList = useMemo(() => (withCovers.length >= 4 ? withCovers : books).slice(0, 8), [withCovers, books]);
  const featuredIdSet = useMemo(() => new Set(featuredList.map(b => b.id)), [featuredList]);

  // Group duplicate titles/editions. Prefer ISBN when valid; otherwise group by
  // normalized title+author+language as a conservative work key.
  const deduplicatedBooks = useMemo(() => {
    const map = new Map<string, any>();
    for (const b of displayedBooks) {
      const key = catalogWorkKey(b);
      const cleanIsbn = normalizeIsbn(b.isbn);
      if (!map.has(key)) {
        map.set(key, { ...b, isbn: cleanIsbn || b.isbn, editionCount: 1, editions: [b], groupedByIsbn: Boolean(cleanIsbn) });
      } else {
        const existing = map.get(key)!;
        existing.editions = [...(existing.editions || [existing]), b];
        existing.editionCount = existing.editions.length;
        existing.available_copies = (existing.available_copies || 0) + (b.available_copies || 0);
        existing.total_copies = (existing.total_copies || 0) + (b.total_copies || 0);
        existing.issue_count = Math.max(existing.issue_count || 0, b.issue_count || 0);
        if (!existing.cover_url && b.cover_url) existing.cover_url = b.cover_url;
        if (!normalizeIsbn(existing.isbn) && cleanIsbn) existing.isbn = cleanIsbn;
        existing.groupedByIsbn = Boolean(existing.groupedByIsbn || cleanIsbn);
      }
    }
    return Array.from(map.values());
  }, [displayedBooks]);

  // Exclude featured books from the catalog grid on page 1 so the exact same books aren't repeated right below
  const catalogGridBooks = useMemo(() => {
    if (showFeatured && featuredList.length > 0) {
      const filtered = deduplicatedBooks.filter(b => !featuredIdSet.has(b.id));
      return filtered.length > 0 ? filtered : deduplicatedBooks;
    }
    return deduplicatedBooks;
  }, [showFeatured, deduplicatedBooks, featuredIdSet, featuredList.length]);

  const requireAuth = () => { if (!user) { toast({ title: "Sign in required", variant: "destructive" }); navigate("/login"); return false; } return true; };

  const handleRequestNewBook = () => {
    if (!requireAuth()) return;
    setShowRequestDialog(true);
  };

  const toggleWishlist = async (id: string) => {
    if (!requireAuth()) return;
    if (wishlist.has(id)) {
      await supabase.from("book_wishlist").delete().eq("user_id", user.id).eq("book_id", id);
      wishlist.delete(id); setWishlist(new Set(wishlist));
      toast({ title: "Removed from wishlist" });
    } else {
      const { error } = await supabase.from("book_wishlist").insert({ user_id: user.id, book_id: id });
      if (error) { toast({ title: "Error", description: error.message, variant: "destructive" }); return; }
      wishlist.add(id); setWishlist(new Set(wishlist));
      toast({ title: "Saved to wishlist" });
    }
  };

  const reserveBook = async (id: string) => {
    if (!requireAuth()) return;
    if (myReservations.has(id)) { toast({ title: "Already on waitlist" }); return; }
    const { error } = await supabase.from("book_reservations").insert({ user_id: user.id, book_id: id });
    if (error) { toast({ title: "Error", description: error.message, variant: "destructive" }); return; }
    myReservations.add(id); setMyReservations(new Set(myReservations));
    toast({ title: "Added to waitlist", description: "We'll notify you when a copy is available." });
  };

  const requestBook = async (bookId: string) => {
    if (!requireAuth()) return;
    const { data: existing } = await supabase.from("book_requests").select("id").eq("book_id", bookId).eq("user_id", user.id).eq("status", "pending").maybeSingle();
    if (existing) { toast({ title: "Already requested", description: "You already have a pending request for this title.", variant: "destructive" }); return; }

    let overwritten = false;
    let overwrittenTitle = "";

    // Try atomic RPC
    const { data: rpcRes, error: rpcErr } = await supabase.rpc("submit_book_request", {
      p_book_id: bookId
    });

    if (!rpcErr && rpcRes) {
      overwritten = (rpcRes as any).overwritten;
      overwrittenTitle = (rpcRes as any).overwritten_title;
    } else {
      // Fallback: check pending count
      const { data: pendingReqs } = await supabase
        .from("book_requests")
        .select("id, requested_title, books(title), created_at")
        .eq("user_id", user.id)
        .eq("status", "pending")
        .order("created_at", { ascending: true });

      if (pendingReqs && pendingReqs.length >= 2) {
        const oldest = pendingReqs[0];
        overwritten = true;
        overwrittenTitle = oldest.requested_title || (oldest.books as any)?.title || "Previous Request";
        await supabase.from("book_requests").delete().eq("id", oldest.id);
      }

      const { error } = await supabase.from("book_requests").insert({ book_id: bookId, user_id: user.id });
      if (error) { toast({ title: "Error", description: error.message, variant: "destructive" }); return; }
    }

    if (overwritten) {
      toast({
        title: "Request submitted (Limit: 2)",
        description: `Max 2 active requests allowed. Your oldest request ("${overwrittenTitle}") was automatically replaced.`,
      });
    } else {
      toast({ title: "Request submitted", description: "Your book borrow request was sent to the librarian." });
    }
  };

  const skeletonGrid = (
    <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 xl:grid-cols-6 gap-2.5 sm:gap-4" role="status" aria-label="Loading books">
      {Array.from({ length: 12 }).map((_, i) => (
        <div key={i} className="bg-card rounded-2xl border border-border/70 p-2.5 sm:p-3 animate-pulse flex flex-col justify-between">
          <div>
            <div className="aspect-[3/4] w-full rounded-xl bg-muted mb-2.5" />
            <div className="space-y-1.5 pb-2">
              <div className="h-3.5 rounded bg-muted" />
              <div className="h-3 w-2/3 rounded bg-muted" />
              <div className="h-4 w-1/2 rounded bg-muted/70" />
            </div>
          </div>
          <div className="pt-2 border-t border-border/40 space-y-2">
            <div className="h-3 w-1/2 rounded bg-muted/70" />
            <div className="h-10 rounded-xl bg-muted/70" />
          </div>
        </div>
      ))}
    </div>
  );


  return (
    <div className={embedded ? "min-w-0 font-sans pb-6" : "min-h-dvh min-w-0 bg-background text-foreground font-sans pb-12"}>
      {!embedded && (
        <>
          {/* Header */}
          <header className="sticky top-0 z-[var(--z-nav)] border-b border-border bg-background">
            <div className="mx-auto flex h-14 min-w-0 max-w-7xl items-center justify-between gap-2 px-3 sm:px-4">
              <button type="button" className="flex min-h-11 min-w-0 items-center gap-2 text-left" onClick={() => navigate("/dashboard")} aria-label="Back to dashboard">
                <div className="flex items-center -space-x-2 shrink-0">
                  <div className="relative w-8 h-8 rounded-full bg-slate-50 border border-border flex items-center justify-center overflow-hidden shadow-xs" title="PM SHRI Logo">
                    <img src="/logos/pm-shri.png" alt="PM SHRI" className="w-full h-full object-contain relative z-10" onError={(e) => { (e.target as HTMLElement).style.display = 'none'; (e.target as HTMLElement).nextElementSibling?.classList.remove('hidden'); }} />
                    <Sparkles className="h-4 w-4 text-amber-500 absolute hidden" />
                  </div>
                  <div className="relative w-8 h-8 rounded-full bg-slate-50 border border-border flex items-center justify-center overflow-hidden shadow-xs z-10" title="KV Logo">
                    <img src="/logos/kv.png" alt="KV" className="w-full h-full object-contain relative z-10" onError={(e) => { (e.target as HTMLElement).style.display = 'none'; (e.target as HTMLElement).nextElementSibling?.classList.remove('hidden'); }} />
                    <BookOpen className="h-4 w-4 text-primary absolute hidden" />
                  </div>
                </div>
                <div className="min-w-0">
                  <h1 className="text-sm font-black leading-tight tracking-tight text-foreground sm:text-base whitespace-nowrap">DLMS <span className="hidden xs:inline">KV Sulur</span></h1>
                  <p className="text-[10px] font-bold uppercase tracking-wider text-primary leading-none mt-0.5">Catalog</p>
                </div>
              </button>
              <div className="flex shrink-0 items-center gap-1.5 sm:gap-2">
                <Button
                  onClick={() => setViewMode(viewMode === "grid" ? "map" : "grid")}
                  variant="outline"
                  size="sm"
                  aria-label={viewMode === "grid" ? "Open library map" : "View books"}
                  className="min-h-11 rounded-xl px-2.5 sm:px-3 text-xs font-bold"
                >
                  <Compass className="h-4 w-4" />
                  <span className="hidden sm:inline ml-1.5">{viewMode === "grid" ? "Library Map" : "View Books"}</span>
                </Button>
                <Button onClick={handleRequestNewBook} variant="outline" size="sm" className="min-h-11 rounded-xl px-2.5 sm:px-3 text-xs font-bold">
                  <Plus className="h-4 w-4 mr-1" /> <span className="hidden sm:inline">Request Book</span><span className="sm:hidden">Request</span>
                </Button>
                <BookRequestForm open={showRequestDialog} onOpenChange={setShowRequestDialog} onSuccess={() => setShowRequestDialog(false)} />
                <Button onClick={() => navigate("/dashboard")} variant="ghost" size="sm" className="hidden min-h-11 rounded-xl px-3 text-xs font-bold sm:inline-flex">
                  Dashboard
                </Button>
              </div>
            </div>
          </header>
        </>
      )}
      {embedded && (
        <BookRequestForm open={showRequestDialog} onOpenChange={setShowRequestDialog} onSuccess={() => setShowRequestDialog(false)} />
      )}

      {/* Sticky Search and Filters Strip */}
      <div className={`sticky z-[var(--z-sticky)] border-b border-border bg-background mb-4 ${embedded ? "top-[var(--header-h)] lg:top-0 -mx-4 -mt-4 px-4 sm:-mx-5 sm:-mt-5 sm:px-5 lg:mx-0 lg:mt-0 lg:px-0" : "top-[var(--header-h)]"}`}>
        <div className={`${embedded ? "py-3" : "max-w-7xl mx-auto px-3 sm:px-4 py-3"} space-y-2.5`}>
          {/* Row 1: Search gets full row */}
          <div className="max-w-3xl mx-auto">
            <div className="relative w-full min-w-0">
              <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 text-muted-foreground h-4 w-4" />
              <Input
                placeholder="Search title, author, ISBN…"
                aria-label="Search library catalog"
                value={searchTerm}
                onChange={e => setSearchTerm(e.target.value)}
                className="w-full pl-10 pr-10 h-11 rounded-xl border-border bg-card text-sm focus-visible:ring-primary"
              />
              {searchTerm && (
                <button
                  type="button"
                  onClick={() => setSearchTerm("")}
                  aria-label="Clear search"
                  className="absolute right-1.5 top-1/2 -translate-y-1/2 grid h-8 w-8 place-items-center rounded-lg text-muted-foreground hover:bg-muted"
                >
                  <X className="h-4 w-4" />
                </button>
              )}
            </div>
          </div>

          {/* Row 2 (mobile/embedded): Action controls cleanly aligned without squeezing search */}
          <div className="flex items-center justify-between gap-2 max-w-3xl mx-auto lg:hidden">
            <Button
              variant="outline"
              onClick={() => setShowMobileFilters(true)}
              aria-label="Open catalog filters"
              className="rounded-xl px-3 h-10 flex-1 font-semibold text-xs"
            >
              <SlidersHorizontal className="h-4 w-4 mr-1.5" />Filters &amp; Sort
            </Button>
            {embedded && (
              <>
                <Button
                  type="button"
                  variant={viewMode === "map" ? "default" : "outline"}
                  size="icon"
                  onClick={() => setViewMode(viewMode === "grid" ? "map" : "grid")}
                  aria-label={viewMode === "grid" ? "Open library map" : "View book catalog"}
                  className="h-10 w-10 shrink-0 rounded-xl"
                >
                  <Compass className="h-4 w-4" />
                </Button>
                <Button
                  type="button"
                  variant="outline"
                  size="icon"
                  onClick={handleRequestNewBook}
                  aria-label="Request a new book"
                  className="h-10 w-10 shrink-0 rounded-xl"
                >
                  <Plus className="h-4 w-4" />
                </Button>
              </>
            )}
          </div>

          {/* Desktop Filters (Hidden on Mobile) */}
          <div className="hidden lg:flex flex-wrap justify-center gap-2">
            {[
              { val: selectedGenre, set: setSelectedGenre, lbl: "Genre", opts: genres },
              { val: selectedClass, set: setSelectedClass, lbl: "Class", opts: classLevels, format: (v: string) => `Class ${v}` },
            ].map((filter, i) => (
              <Select key={i} value={filter.val} onValueChange={filter.set}>
                <SelectTrigger className="w-36 rounded-xl border-border bg-card font-medium shadow-xs h-9 text-xs">
                  <SelectValue placeholder={filter.lbl} />
                </SelectTrigger>
                <SelectContent className="rounded-xl max-h-[300px]">
                  <SelectItem value="all" className="font-semibold text-primary">{allFilterLabel(filter.lbl)}</SelectItem>
                  {sortedOptions(filter.opts).map((opt: string) => (
                    <SelectItem key={opt} value={opt}>{filter.format ? filter.format(opt) : opt}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            ))}
            <Select value={availability} onValueChange={(v: any) => setAvailability(v)}>
              <SelectTrigger className="w-36 rounded-xl border-border bg-card font-medium shadow-xs h-9 text-xs">
                <SelectValue placeholder="Availability" />
              </SelectTrigger>
              <SelectContent className="rounded-xl">
                <SelectItem value="all">Any availability</SelectItem>
                <SelectItem value="available">Available now</SelectItem>
                <SelectItem value="new">New arrivals</SelectItem>
              </SelectContent>
            </Select>
            <Button variant="outline" onClick={() => setShowMobileFilters(true)} className="h-9 rounded-xl text-xs"><SlidersHorizontal className="mr-1.5 h-3.5 w-3.5" />More filters</Button>
            {embedded && (
              <>
                <Button type="button" variant={viewMode === "map" ? "default" : "outline"} onClick={() => setViewMode(viewMode === "grid" ? "map" : "grid")} className="h-9 rounded-xl text-xs">
                  <Compass className="mr-1.5 h-3.5 w-3.5" />{viewMode === "grid" ? "Library Map" : "View Books"}
                </Button>
                <Button type="button" variant="outline" onClick={handleRequestNewBook} className="h-9 rounded-xl text-xs">
                  <Plus className="mr-1.5 h-3.5 w-3.5" />Request Book
                </Button>
              </>
            )}
          </div>

          {/* Single-row horizontally scrollable quick filter chips with right fade + scroll hint */}
          <div className="relative flex items-center gap-1 max-w-3xl mx-auto">
            <div className="scroll-fade-x flex flex-1 items-center gap-2 overflow-x-auto no-scrollbar pb-0.5 pr-4 lg:justify-center">
              {[
                {
                  label: "Popular",
                  active: sortBy === "most_borrowed",
                  action: () => setSortBy((s) => (s === "most_borrowed" ? "newest" : "most_borrowed")),
                },
                {
                  label: "Reference",
                  active: selectedGenre === "Reference Material",
                  action: () => setSelectedGenre((g) => (g === "Reference Material" ? "all" : "Reference Material")),
                },
                {
                  label: "Available Now",
                  active: availability === "available",
                  action: () => setAvailability((a) => (a === "available" ? "all" : "available")),
                },
                {
                  label: "New Arrivals",
                  active: availability === "new",
                  action: () => setAvailability((a) => (a === "new" ? "all" : "new")),
                },
              ].map((chip) => (
                <button
                  key={chip.label}
                  type="button"
                  aria-pressed={chip.active}
                  onClick={chip.action}
                  className={`shrink-0 whitespace-nowrap rounded-full border px-3.5 py-1.5 min-h-9 text-xs font-semibold transition-colors ${
                    chip.active
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border bg-muted/40 text-foreground hover:bg-muted"
                  }`}
                >
                  {chip.label}
                </button>
              ))}
            </div>
            <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground/70 lg:hidden" aria-hidden="true" />
          </div>

          {(selectedGenre !== "all" || selectedClass !== "all" || availability !== "all" || selectedSubject !== "all" || selectedLang !== "all" || selectedAuthor !== "all" || debouncedSearch.trim()) && (
            <div className="flex items-center gap-2 overflow-x-auto no-scrollbar border-t border-border/60 pt-2 lg:justify-center" aria-label="Active catalog filters">
              <span className="shrink-0 text-xs font-semibold text-muted-foreground">Active:</span>
              {debouncedSearch.trim() && <span className="shrink-0 max-w-[14rem] truncate rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary" title={debouncedSearch}>“{debouncedSearch}”</span>}
              {selectedGenre !== "all" && <button type="button" onClick={() => setSelectedGenre("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">{selectedGenre} ×</button>}
              {selectedSubject !== "all" && <button type="button" onClick={() => setSelectedSubject("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">{selectedSubject} ×</button>}
              {selectedClass !== "all" && <button type="button" onClick={() => setSelectedClass("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">Class {selectedClass} ×</button>}
              {selectedLang !== "all" && <button type="button" onClick={() => setSelectedLang("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">{selectedLang} ×</button>}
              {selectedAuthor !== "all" && <button type="button" onClick={() => setSelectedAuthor("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">{selectedAuthor} ×</button>}
              {availability !== "all" && <button type="button" onClick={() => setAvailability("all")} className="shrink-0 rounded-full bg-primary/10 px-3 py-1 text-xs font-semibold text-primary">{availability === "available" ? "Available now" : "New arrivals"} ×</button>}
              <button type="button" onClick={() => { setSearchTerm(""); setSelectedGenre("all"); setSelectedSubject("all"); setSelectedClass("all"); setSelectedLang("all"); setSelectedAuthor("all"); setAvailability("all"); setSortBy("newest"); }} className="shrink-0 inline-flex min-h-9 items-center gap-1 px-2 text-xs font-semibold text-primary hover:underline"><X className="h-3.5 w-3.5" />Clear</button>
            </div>
          )}
        </div>
      </div>

      {/* Mobile Filters Drawer / Modal */}
      <Dialog open={showMobileFilters} onOpenChange={setShowMobileFilters}>
        <DialogContent className="catalog-filter-sheet max-w-md w-[90%] rounded-2xl p-5 gap-4">
          <DialogHeader className="flex flex-row items-center justify-between pb-2 border-b">
            <DialogTitle className="text-base font-bold flex items-center gap-2">
              <SlidersHorizontal className="h-4 w-4 text-primary" /> More filters and sorting
            </DialogTitle>
            <DialogDescription className="sr-only">Filter catalog books by genre, subject, class, language, author, availability, and sort order.</DialogDescription>
          </DialogHeader>
          <div className="space-y-4 py-2 max-h-[60vh] overflow-y-auto pr-1">
            {[
              { val: selectedGenre, set: setSelectedGenre, lbl: "Genre", opts: genres },
              { val: selectedSubject, set: setSelectedSubject, lbl: "Subject", opts: subjects },
              { val: selectedClass, set: setSelectedClass, lbl: "Class Level", opts: classLevels, format: (v: string) => `Class ${v}` },
              { val: selectedLang, set: setSelectedLang, lbl: "Language", opts: languages },
              { val: selectedAuthor, set: setSelectedAuthor, lbl: "Author", opts: authors }
            ].map((filter, i) => (
              <div key={i} className="space-y-1.5">
                <label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">{filter.lbl}</label>
                <Select value={filter.val} onValueChange={filter.set}>
                  <SelectTrigger className="w-full rounded-xl border-border bg-background font-medium shadow-xs h-11 text-sm">
                    <SelectValue placeholder={`Select ${filter.lbl}`} />
                  </SelectTrigger>
                  <SelectContent className="rounded-xl max-h-[250px]">
                    <SelectItem value="all" className="font-semibold text-primary">{allFilterLabel(filter.lbl)}</SelectItem>
                    {sortedOptions(filter.opts).map((opt: string) => (
                      <SelectItem key={opt} value={opt}>{filter.format ? filter.format(opt) : opt}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            ))}

            <div className="space-y-1.5">
              <label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Availability</label>
              <Select value={availability} onValueChange={(v: any) => setAvailability(v)}>
                <SelectTrigger className="w-full rounded-xl border-border bg-background font-medium shadow-xs h-11 text-sm">
                  <SelectValue placeholder="Availability" />
                </SelectTrigger>
                <SelectContent className="rounded-xl">
                  <SelectItem value="all">Any availability</SelectItem>
                  <SelectItem value="available">Available now</SelectItem>
                  <SelectItem value="new">New arrivals</SelectItem>
                </SelectContent>
              </Select>
            </div>

            <div className="space-y-1.5">
              <label className="text-xs font-bold text-muted-foreground uppercase tracking-wider">Sort By</label>
              <Select value={sortBy} onValueChange={(v: any) => setSortBy(v)}>
                <SelectTrigger className="w-full rounded-xl border-border bg-background font-medium shadow-xs h-11 text-sm">
                  <SelectValue placeholder="Sort by" />
                </SelectTrigger>
                <SelectContent className="rounded-xl">
                  <SelectItem value="newest">Recently added</SelectItem>
                  <SelectItem value="most_borrowed">Most borrowed</SelectItem>
                  <SelectItem value="most_recommended">Popular (most borrowed)</SelectItem>
                  <SelectItem value="title_az">Title A-Z</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </div>
          <DialogFooter className="pt-2 border-t flex flex-row gap-2 mt-2">
            <Button
              variant="outline"
              onClick={() => {
                setSearchTerm(""); setSelectedGenre("all"); setSelectedSubject("all"); setSelectedClass("all"); setSelectedLang("all"); setSelectedAuthor("all"); setAvailability("all"); setSortBy("newest");
                setShowMobileFilters(false);
              }}
              className="flex-1 min-h-11 rounded-xl text-xs font-bold"
            >
              Reset
            </Button>
            <Button
              onClick={() => setShowMobileFilters(false)}
              className="flex-1 min-h-11 rounded-xl gradient-primary border-0 text-white text-xs font-bold"
            >
              Apply Filters
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <div className={embedded ? "relative z-10" : "max-w-7xl mx-auto px-3 sm:px-6 lg:px-8 relative z-10"}>
        {viewMode === "map" ? (
          <div className="bg-card rounded-2xl p-4 sm:p-6 border border-border shadow-xs mb-8">
            <LibraryMapExplorer />
          </div>
        ) : (
          <>
            {/* Featured & Popular Books Section (flat section, no outer card-in-card) */}
            {showFeatured && featuredList.length > 0 && (
              <section aria-label="Featured and popular books" className="mb-6">
                <div className="flex items-center justify-between gap-2 mb-3">
                  <div className="min-w-0">
                    <h3 className="text-base font-bold text-foreground flex items-center gap-2">
                      <BookOpen className="h-4 w-4 text-primary shrink-0" />
                      <span className="truncate">Featured &amp; Popular</span>
                    </h3>
                  </div>
                  <Badge variant="secondary" className="shrink-0 whitespace-nowrap text-[11px] font-semibold">
                    Popular Picks
                  </Badge>
                </div>

                <div className="scroll-fade-x flex gap-3 overflow-x-auto no-scrollbar snap-x snap-mandatory pb-2 sm:gap-4">
                  {featuredList.map((b) => (
                    <div
                      key={b.id}
                      onClick={() => navigate(`/book/${b.id}`)}
                      role="link"
                      tabIndex={0}
                      onKeyDown={(event) => {
                        if (event.key === "Enter" || event.key === " ") {
                          event.preventDefault();
                          navigate(`/book/${b.id}`);
                        }
                      }}
                      className="group w-32 sm:w-40 shrink-0 snap-start cursor-pointer bg-card hover:bg-muted/30 rounded-2xl p-2.5 border border-border/80 hover:border-primary/40 transition-all duration-200 hover:shadow-md flex flex-col justify-between focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                    >
                      <div className="aspect-[3/4] w-full rounded-xl overflow-hidden mb-2 relative shadow-xs">
                        <BookCoverImage
                          book={b}
                          failed={failedImages.has(`feat-${b.id}`)}
                          onFail={() => setFailedImages((prev) => new Set(prev).add(`feat-${b.id}`))}
                        />
                      </div>
                      <div className="min-w-0">
                        <h4 className="text-xs font-bold text-foreground line-clamp-2 min-h-[2rem] group-hover:text-primary transition-colors">
                          {normalizeBookTitle(b.title)}
                        </h4>
                        <p className="text-[11px] text-muted-foreground truncate mt-0.5">
                          {normalizeAuthorName(b.author)}
                        </p>
                        <p className="mt-1 text-[11px] font-semibold text-primary truncate">{featuredReason(b)}</p>
                      </div>
                    </div>
                  ))}
                </div>
              </section>
            )}

            <div className="flex items-center justify-between gap-2 mb-3.5">
              <h2 className="text-base sm:text-lg font-bold text-foreground tracking-tight truncate">Library Catalog</h2>
              <Badge variant="outline" className="bg-card text-muted-foreground border-border font-semibold px-2.5 py-0.5 rounded-full text-xs whitespace-nowrap">
                {loading ? "Loading…" : `${totalCount.toLocaleString()} book${totalCount !== 1 ? "s" : ""}`}
              </Badge>
            </div>

            {loading ? skeletonGrid : loadError ? (
              <div className="text-center py-14 px-4 bg-card rounded-2xl border border-border max-w-xl mx-auto">
                <p role="alert" className="text-sm font-semibold text-destructive mb-3">{loadError}</p>
                <Button variant="outline" className="min-h-11 rounded-xl font-bold" onClick={() => void fetchBooks()}>
                  Try again
                </Button>
              </div>
            ) : catalogGridBooks.length > 0 ? (
              <div className="space-y-6">
                <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 xl:grid-cols-6 gap-2.5 sm:gap-4">
                  {catalogGridBooks.map(book => {
                    const issueCount = borrowCounts[book.id] ?? book.issue_count ?? 0;
                    const cleanTitle = normalizeBookTitle(book.title);
                    const cleanAuthor = normalizeAuthorName(book.author);
                    return (
                      <div
                        key={book.id}
                        onClick={() => navigate(`/book/${book.id}`)}
                        role="link"
                        tabIndex={0}
                        onKeyDown={(event) => {
                          if (event.key === "Enter" || event.key === " ") {
                            event.preventDefault();
                            navigate(`/book/${book.id}`);
                          }
                        }}
                        className="group cursor-pointer flex flex-col bg-card rounded-2xl shadow-xs hover:shadow-lg border border-border/80 hover:border-primary/40 transition-all duration-200 overflow-hidden p-2.5 sm:p-3 h-full justify-between focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2"
                      >
                        <div>
                          <div className="aspect-[3/4] w-full rounded-xl overflow-hidden relative shadow-xs mb-2.5">
                            <BookCoverImage
                              book={book}
                              failed={failedImages.has(book.id)}
                              onFail={() => setFailedImages((prev) => new Set(prev).add(book.id))}
                            />
                            {user?.role === 'admin' && (
                              <div className="absolute top-2 right-2 z-10" onClick={(e) => e.stopPropagation()}>
                                <Button
                                  size="icon"
                                  variant="secondary"
                                  aria-label={`Edit ${cleanTitle}`}
                                  className="h-8 w-8 rounded-lg bg-background/90 shadow-xs text-primary shrink-0"
                                  onClick={() => navigate('/admin-dashboard')}
                                >
                                  <Edit className="h-3.5 w-3.5" />
                                </Button>
                              </div>
                            )}
                          </div>

                          <div className="min-w-0">
                            <h4 className="text-xs sm:text-sm font-extrabold text-foreground leading-snug line-clamp-2 min-h-[2.25rem] group-hover:text-primary transition-colors mb-1">
                              {cleanTitle}
                            </h4>
                            <p className="text-[11px] text-muted-foreground truncate mb-2 font-medium">
                              by {cleanAuthor}
                            </p>

                            <div className="flex items-center gap-1 mb-2 min-w-0">
                              <span className="max-w-full truncate rounded-full border border-primary/20 bg-primary/10 px-2 py-0.5 text-[10px] font-bold text-primary">
                                {displayGenre(book.category, book.title, book.author)}
                              </span>
                            </div>
                          </div>
                        </div>

                        <div>
                          <div className="flex items-center justify-between gap-1 text-[11px] text-muted-foreground font-medium mb-2 pt-1">
                            <span className={`truncate text-[10px] px-2 py-0.5 rounded-full font-bold ${
                              book.available_copies > 0
                                ? "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300 border border-emerald-500/30"
                                : "bg-muted text-muted-foreground border border-border"
                            }`}>
                              {book.available_copies > 0 ? "Available" : "All issued"}
                            </span>
                            <span className="shrink-0 text-[10px] text-muted-foreground font-medium tabular-nums">
                              {issueCount} {issueCount === 1 ? "issue" : "issues"}
                            </span>
                          </div>

                          <div className="flex gap-1.5 pt-2 border-t border-border/60 relative z-20" onClick={(e) => e.stopPropagation()}>
                            {book.available_copies > 0 ? (
                              <Button size="sm" className="min-h-11 text-xs font-bold rounded-xl gradient-primary text-white shadow-xs border-0 flex-1 transition-all active:scale-95" onClick={() => requestBook(book.id)}>
                                Borrow
                              </Button>
                            ) : (
                              <Button size="sm" variant="secondary" className="min-h-11 text-xs font-bold rounded-xl flex-1 transition-all active:scale-95" onClick={() => reserveBook(book.id)}>
                                Waitlist
                              </Button>
                            )}
                            <Button size="icon" variant="outline" aria-label={wishlist.has(book.id) ? `Remove ${cleanTitle} from saved books` : `Save ${cleanTitle}`} className={`h-11 w-11 rounded-xl shrink-0 ${wishlist.has(book.id) ? 'bg-primary/10 text-primary border-primary/30' : ''}`} onClick={() => toggleWishlist(book.id)}>
                              {wishlist.has(book.id) ? <BookmarkCheck className="h-4 w-4 text-primary" /> : <Bookmark className="h-4 w-4" />}
                            </Button>
                          </div>
                        </div>
                      </div>
                    );
                  })}
                </div>

                {totalCount > pageSize && (
                  <div className="flex justify-center items-center gap-3 pt-6 border-t border-border/60">
                    <Button
                      variant="outline"
                      size="sm"
                      disabled={currentPage === 1}
                      onClick={() => setCurrentPage(prev => Math.max(1, prev - 1))}
                      className="rounded-xl min-h-11 px-4 font-bold"
                    >
                      Previous
                    </Button>
                    <span className="text-xs font-bold text-muted-foreground bg-muted px-3 py-2 rounded-lg border border-border">
                      Page {currentPage} of {Math.ceil(totalCount / pageSize)}
                    </span>
                    <Button
                      variant="outline"
                      size="sm"
                      disabled={currentPage >= Math.ceil(totalCount / pageSize)}
                      onClick={() => setCurrentPage(prev => Math.min(Math.ceil(totalCount / pageSize), prev + 1))}
                      className="rounded-xl min-h-11 px-4 font-bold"
                    >
                      Next
                    </Button>
                  </div>
                )}
              </div>
            ) : (
              <div className="text-center py-16 px-4 bg-card rounded-2xl border border-border max-w-2xl mx-auto">
                <div className="w-14 h-14 bg-muted rounded-2xl flex items-center justify-center mx-auto mb-4">
                  <Compass className="h-7 w-7 text-muted-foreground" />
                </div>
                <h3 className="text-lg font-black text-foreground mb-2">No books found</h3>
                <p className="text-sm text-muted-foreground mb-5 max-w-md mx-auto">We couldn't find any books matching your current filters. Try adjusting your search criteria or clearing filters.</p>
                <Button variant="outline" onClick={() => {
                  setSearchTerm(""); setSelectedGenre("all"); setSelectedSubject("all"); setSelectedClass("all"); setSelectedLang("all"); setSelectedAuthor("all"); setAvailability("all"); setSortBy("newest");
                }} className="min-h-11 rounded-xl font-bold">Clear All Filters</Button>
              </div>
            )}
          </>
        )}
      </div>

      <BookDetailDialog book={detailBook} userId={user?.id || null} open={!!detailBook} onOpenChange={o => !o && setDetailBook(null)} />
    </div>
  );
};

export default Catalog;
