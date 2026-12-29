# Study Resources Expansion Plan

## Goal

Bring Classes 6–10 up to a chapter-organized study experience comparable to the better-covered Class 11 subjects. Use the NCERT chapter catalog as the spine, then attach useful learning material to each chapter. Keep the current student Study Resources UI and resource types.

## What the repository has today

- `ncert_books` is seeded across Classes 1–12. Class 11 already has full-looking chapter lists for Mathematics (14), Physics (14), Chemistry (9), plus partial Biology (5) and Computer Science (11 after a follow-up migration). This is chapter navigation and textbook links, not proof that every chapter has notes or practice material.
- The Class 6–10 study-material seed adds a small set of approved resources across Mathematics, Science, Social Science, Hindi, English, Sanskrit, and AI. Most are broad `General Resources` bundles. Class 6 Maths and the AI items are among the few chapter/unit-specific entries.
- The student Study Resources screen joins `ncert_books` chapters with approved `study_materials`, then exposes Notes, Formulas, PYQs/Practice, Quick Revision, and NCERT tabs. Thus a catalog chapter can appear even when its other tabs are empty.
- Class 11 subject visibility can be narrowed by `profiles.subject_stream`; Classes 6–10 use a fixed canonical subject list. New content must preserve these behaviors and use the class/subject/chapter names the screen can match.
- The seed migration describes itself as comprehensive, but the data is better described as a starter set. Broad, mixed-chapter notes should not be counted as chapter coverage.

## Recommended scope

Start with Classes 9 and 10, then Classes 6–8. Cover the seven currently supported subjects in the existing seed: Mathematics, Science, Social Science, Hindi, English, Sanskrit, and AI. Treat Social Science as one UI subject while organizing content internally by History, Geography, Civics/Political Science, and Economics where applicable. Do not add new subjects until the existing subjects have usable chapter coverage.

For every catalogued chapter or unit, target:

1. One concise chapter lesson or short-notes resource.
2. One chapter practice set or PYQ resource with answers/explanations.
3. One quick-revision resource; add formula sheets for formula-heavy topics.
4. An NCERT link from the chapter catalog, where available.

Use the source register and verify all chapter titles, syllabus year, and textbook URLs before writing content. Mark resources with meaningful source labels/URLs and academic session. Avoid claims that sample/generated practice questions are official PYQs.

## Delivery phases

### Phase 1 — Inventory and content map

- Export the current `ncert_books` and approved `study_materials` rows from the tenant database, grouped by class, subject, chapter, and resource type.
- Compare the data with the canonical Class 6–10 subject list and current CBSE/NCERT session.
- Create a chapter coverage checklist. Count a resource only when it maps to one chapter/unit; put broad resources in a separate legacy bucket.
- Confirm class/subject enrollment conventions, especially Class 11 streams, before importing anything.

### Phase 2 — Pilot Classes 9–10

- Build chapter-level packs for Maths, Science, and Social Science first, then English, Hindi, Sanskrit, and AI.
- Reuse the existing approved resource format and supported types (`chapter_lesson`, `short_notes`, `chapter_practice`, `pyq`, `quick_revision`, `formula_sheet`, `textbook`, etc.).
- Use an idempotent migration or reviewed bulk import keyed by class, subject, chapter, type, and session. Do not delete/reseed the whole catalog.
- Keep resources pending review until a teacher/admin checks factual accuracy and age appropriateness; publish only approved rows.

### Phase 3 — Extend Classes 6–8

- Apply the same template, keeping language and question difficulty age-appropriate.
- Map the newer NCERT chapter names from the existing Class 6 catalog and validate any old syllabus entries for Classes 7–8.
- Break apart existing broad resources only when the content can be assigned reliably to a chapter; otherwise retain them as optional general revision.

### Phase 4 — Quality and release

- Check per-class/subject coverage and confirm no chapter is silently missing because of subject/chapter spelling differences.
- Verify students only see approved materials and that bookmarks, progress, reader links, and stream filtering still work.
- Review sample chapters on desktop and mobile, including empty states and long Hindi/Sanskrit text.
- Publish in batches and track remaining gaps in the same coverage checklist.

## Data and implementation guardrails

- Keep `student_class`, subject, and `chapter_title` aligned with the NCERT catalog; chapter-title normalization is used to join resources to catalog chapters.
- Keep tenant-local data: do not add `school_id` to these tables.
- Use `source_label`, `source_url`, and `academic_session` for traceability. Do not embed copied textbook passages; link to authorized NCERT material and write original explanations/questions.
- Make imports safe to rerun. Do not rely on a uniqueness key that collapses distinct books or sessions.
- Preserve Class 11 subject-stream filtering and existing Class 6–10 subject canonicalization.

## Completion measures

- Every active NCERT chapter/unit in the selected class/subject scope has a textbook link where one exists.
- Every chapter has at least one approved notes/lesson item and one practice item; target quick revision on all chapters and formula sheets where relevant.
- No chapter coverage is claimed from a `General Resources` item alone.
- All imported records are traceable to a session/source and have been reviewed before approval.

## First concrete milestone

The first batches cover Class 10 Mathematics and Science across all 27 current NCERT chapters, Grade 7 and Grade 8 Science across their current books, Grade 9 Science across all 13 chapters of *Exploration*, and Grade 6 Mathematics across all 10 chapters of *Ganita Prakash*. Class 10 drafts are in `supabase/migrations/20261229120000_class10_math_science_study_pilot.sql` and `supabase/migrations/20261229130000_class10_math_science_remaining_chapters.sql`. Grade 7 and Grade 8 Science catalog refreshes and content are in `supabase/migrations/20261229140000_class7_science_ncert_refresh_and_resources.sql` and `supabase/migrations/20261229150000_class8_science_ncert_refresh_and_resources.sql`. Grade 9 Science and Grade 6 Mathematics refreshes/content are in `supabase/migrations/20261229160000_class9_science_and_class6_math_curriculum_refresh.sql`. Each covered chapter has an original lesson and practice item. The 150 resource rows remain pending for staff review; they cite official NCERT/CBSE sources and do not copy textbook passages.

Next: refresh Grade VI-VIII Mathematics, Social Science, and language catalogs from current NCERT contents; add chapter resources for those subjects; then extend to the remaining Class 9 and Class 10 subjects after verifying current curriculum-to-book mappings. The official Grade 9 NCERT Mathematics chapter list must be checked against the CBSE 2026-27 syllabus before adding content, because the new curriculum's units and book chapter sequence may not map one-to-one.

These are local migrations only. Apply them to a tenant database through the normal migration release process, then review and approve each resource before students can see it.
