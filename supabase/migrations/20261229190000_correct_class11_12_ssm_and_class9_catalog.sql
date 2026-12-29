-- Match Class XI/XII KVS SSM labels to the real uploaded files, and bring
-- Class IX Study Hub chapter links up to the current NCERT books.

-- Existing chapter copies were made from the mismatched subject assignments.
-- Remove only those generated KVS SSM copies before relinking the parents.
DELETE FROM public.study_materials AS linked
WHERE linked.student_class IN ('11', '12')
  AND linked.chapter_title IS NOT NULL
  AND linked.resource_type = 'short_notes'
  AND linked.source_label = 'KVS Student Support Material (SSM)'
  AND EXISTS (
    SELECT 1
    FROM public.study_materials AS parent
    WHERE parent.student_class = linked.student_class
      AND parent.chapter_title IS NULL
      AND parent.file_url = linked.file_url
      AND parent.subject = linked.subject
      AND parent.source_label = 'KVS Student Support Material (SSM)'
  );

-- The PDF filename, subject, and medium below were checked against the KVS
-- Google Drive files. Keep the source file URL and existing approval/uploader.
WITH ssm(class_number, file_id, subject, pdf_name, medium) AS (
  VALUES
    ('11','1YX4_iv1_79q9y1LylhDMGhYjQoJ0lqPf','Physics','CLASS XI PHYSICS SSM 2026-27.pdf',NULL),
    ('11','1i2-grSYeP3-85hqOrMR1MhqdJ6yJBimB','Economics','XI- Eco-SSM-2026-27.pdf',NULL),
    ('11','1CptUUoxO6enHF-0Dyq1XUdlQbHMaZxzk','History','HISTORY SSM (ENGLISH) XI 2026-27.pdf','English'),
    ('11','1xM4dmvLuU9PZ8ikcPCy2NKkRlFaKp9_O','Geography','Class XI Geography (Hindi).pdf','Hindi'),
    ('11','1XGxZ3aDbOVfJQc_jl4KZz8P7mfpkH2Pq','Business Studies','XI Business Studies SSM 2026.pdf',NULL),
    ('11','1LdbwvrI5n-hUd7jEMF3Vc2jIWhCGGP2Z','Chemistry','Class XI Chemistry.pdf',NULL),
    ('11','1MjiCGS0eqkus727hLoKp9nAgZ5rAKx1y','Hindi','11वीं हिन्दी अध्ययन सामग्री.pdf',NULL),
    ('11','1DnVq1X4GHpJ0eljgAIxIVM7rdC-X5nLX','Geography','Class XI Geography (Eng).pdf','English'),
    ('11','1ThneO7ziv9fWll_0HCN9w941f4QxvBwm','Computer Science','XI Computer Science.pdf',NULL),
    ('11','1RJ8bbrVIfor5l3Jj-kgRCXujBDjhrlb8','English','XI English Core.pdf',NULL),
    ('11','1-_3K1jTcEny_SFhjV1u8wKNHr47taw-_','Sociology','XI-Sociology-SSM -2026-27.pdf',NULL),
    ('11','1u9vzUYwTnk_6Pq3PriG3lXJW1jZHlRfy','Biotechnology','XI Biotechnology.pdf',NULL),
    ('11','16hAdIFjkfED1ykuIslUCPn2Yl7qYaU5L','Accountancy','XI Accountancy SSM 2026.pdf',NULL),
    ('11','1JPLk6sW_Ayn3UXr0BwMaziMAEWwPLDNL','Biology','Class XI Biology.pdf',NULL),
    ('11','1G51DfkVgjM5w5J2s8AX-bZBZEhX5N5i4','Informatics Practices','XI Informatics Practices.pdf',NULL),
    ('11','19oF9RKFpfqCjytUMp1HvW7cSdGct9YFB','History','HISTORY SSM (HINDI) XI 2026-27.pdf','Hindi'),
    ('11','1BIa1oOG_FRKnWOnGaULsfwDp8dKCc7HB','P&HE','P&HE Class XI SSM 2026-27.pdf',NULL),
    ('11','1krk3zaM3gYAvOIaqgGqHCb6KODYcJ3ZQ','Political Science','XI -Pol Sc-SSM-2026-2027.pdf',NULL),
    ('11','1dWWJNhOp9XF51pLPmTmwzN-tfpUr7j0l','Physical Activity Trainer','PHYSICAL ACTIVITY TRAINER XI 2026-27.pdf',NULL),
    ('11','12sMzPMmzZNfJOfa7GwP0czicN1y6OkNn','Mathematics','CLASS 11 - MATHEMATICS(2026 -27).pdf',NULL),
    ('12','1zrIM4JKjNAB3dJ0Yoc8B8vxAOrJ3NLVR','Accountancy','XII Accountancy SSM 2026.pdf',NULL),
    ('12','1Ma-qdB2kRuHtp10pj-05cVCCj6JIYMg6','Biology','Class XII Biology.pdf',NULL),
    ('12','1HyEzBHFtRtLu8kYFzQc-8YrnsMtXVc_a','Biotechnology','XII Biotechnology.pdf',NULL),
    ('12','1eSnpE_sENDIEpASTPOXiTJ72xlFpJ7FC','Business Studies','XII Business Studies SSM 2026.pdf',NULL),
    ('12','1vv2TqrQN7o1UNtUilKkKk_dMzthBMkzW','Chemistry','Class XII Chemistry.pdf',NULL),
    ('12','1xTpzB5ExA8H2fX2MjZOAM8uKU7yX9F3P','Computer Science','XII Computer Science.pdf',NULL),
    ('12','1kKlr5YxnlfQZ3dY579nE_vwK7aGcL1wS','Economics','XII-ECO English -SSM- 26-27.pdf','English'),
    ('12','1CmyAgxawA8m47yr_h0L8p74xuybSCrO7','English','XII English Core.pdf',NULL),
    ('12','1tp7CWBQyfrpXr-9oIQzTcFAwOCtgq3Cc','Geography','XII GEO 2026 (ENG).pdf','English'),
    ('12','1RfrDSMRshDeCkkvcgguDnt8DVPhWzIBP','Geography','Class XII Geography (Hindi).pdf','Hindi'),
    ('12','1L3OIhe_KzXzKAInuS-L0dGLvCmXLfmFS','Hindi','विद्यार्थी सहायक अध्ययन सामग्री कक्षा-12 (हिन्दी).pdf',NULL),
    ('12','1Q5LPmeydq1mLi0PWJ6EHIe3--aLrsEE_','History','HISTORY SSM (ENGLISH) XII 2026-27.pdf','English'),
    ('12','1Yz9hHl14wOHhgh3wISBA_sDQzTxRjpHz','History','HISTORY SSM (HINDI) XII 2026-27.pdf','Hindi'),
    ('12','1XtDJANoHZQ1gVkC6UbanOnm-4gSPrwNb','Informatics Practices','XII Informatics Practices .pdf',NULL),
    ('12','1OCaUZVwlXlz2vIc-je_mkF4ySAPj50GW','Mathematics','CLASS 12 - MATHEMATICS(2026-27).pdf',NULL),
    ('12','1uGsEMWAOOb9y5yNOKENL4rbV6Ae9nyMl','P&HE','P&HE Class XII SSM 2026-27.pdf',NULL),
    ('12','1d2t5CHDe_ckaa8jfqdCZZJipZr6BbEU0','Physical Activity Trainer','PHYSICAL ACTIVITY TRAINER XII 2026-27.pdf',NULL),
    ('12','15UPXjA965JBYwUQzQ3dT2IBTxgHjcdge','Physics','CLASS XII PHYSICS SSM 2026-27.pdf',NULL),
    ('12','1r89TrGkfczbRHVA-QKW2a-toAp9gck-c','Political Science','XII- Pol Sc- EnglishSSM-2026-27.pdf','English'),
    ('12','1oAfJSeq4ehlSM_-vr7xHTxK0mITCQ3Zo','Sociology','XII-Sociology English -SSM- 2026-27.docx.pdf','English')
)
UPDATE public.study_materials AS m
SET subject = s.subject,
    title = s.pdf_name,
    file_name = s.pdf_name,
    description = concat(
      'KVS Student Support Material for Class ', s.class_number,
      ' (2026-27). Subject: ', s.subject,
      CASE WHEN s.medium IS NULL THEN '.' ELSE concat('. Medium: ', s.medium, '.') END
    ),
    source_label = 'KVS Student Support Material (SSM)',
    source_url = 'https://no2korba.kvs.ac.in/en/study-materials/',
    academic_session = COALESCE(m.academic_session, '2026-27'),
    updated_at = now()
FROM ssm AS s
WHERE m.student_class = s.class_number
  AND m.chapter_title IS NULL
  AND m.file_url LIKE '%' || s.file_id || '%';

-- Retitle the Supabase Storage copies that already have correct filenames.
UPDATE public.study_materials
SET title = 'XI Computer Science.pdf',
    description = 'KVS Student Support Material for Class 11 (2026-27). Subject: Computer Science.',
    source_label = 'KVS Student Support Material (SSM)',
    source_url = 'https://no2korba.kvs.ac.in/en/study-materials/',
    updated_at = now()
WHERE student_class = '11' AND subject = 'Computer Science'
  AND chapter_title IS NULL AND file_name = 'XI Computer Science.pdf';

UPDATE public.study_materials
SET title = 'XII Computer Science.pdf',
    description = 'KVS Student Support Material for Class 12 (2026-27). Subject: Computer Science.',
    source_label = 'KVS Student Support Material (SSM)',
    source_url = 'https://no2korba.kvs.ac.in/en/study-materials/',
    updated_at = now()
WHERE student_class = '12' AND subject = 'Computer Science'
  AND chapter_title IS NULL AND file_name = 'XII Computer Science.pdf';

-- Replace the old Grade 9 catalog for the subjects whose NCERT books changed.
DELETE FROM public.ncert_books
WHERE class_number = '9'
  AND subject IN ('Mathematics', 'English', 'Hindi', 'Social Science');

INSERT INTO public.ncert_books
  (class_number, subject, book_name, chapter_title, chapter_number, file_url)
VALUES
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 1 – Orienting Yourself: The Use of Coordinates',1,'https://ncert.nic.in/textbook/pdf/iemh101.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 2 – Introduction to Linear Polynomials',2,'https://ncert.nic.in/textbook/pdf/iemh102.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 3 – The World of Numbers',3,'https://ncert.nic.in/textbook/pdf/iemh103.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 4 – Exploring Algebraic Identities',4,'https://ncert.nic.in/textbook/pdf/iemh104.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 5 – I’m Up and Down, and Round and Round',5,'https://ncert.nic.in/textbook/pdf/iemh105.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 6 – Measuring Space: Perimeter and Area',6,'https://ncert.nic.in/textbook/pdf/iemh106.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 7 – The Mathematics of Maybe: Introduction to Probability',7,'https://ncert.nic.in/textbook/pdf/iemh107.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 1 (Class 9)','Chapter 8 – Predicting What Comes Next: Exploring Sequences and Progressions',8,'https://ncert.nic.in/textbook/pdf/iemh108.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 9 – Propositions and their Converses',9,'https://ncert.nic.in/textbook/pdf/iemh201.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 10 – How Quantities Combine: Understanding Data',10,'https://ncert.nic.in/textbook/pdf/iemh202.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 11 – The World of Algorithms',11,'https://ncert.nic.in/textbook/pdf/iemh203.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 12 – Quadrilaterals',12,'https://ncert.nic.in/textbook/pdf/iemh204.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 13 – Two Variables, One Line',13,'https://ncert.nic.in/textbook/pdf/iemh205.pdf'),
  ('9','Mathematics','Ganita Manjari – Part 2 (Class 9)','Chapter 14 – Math of Space: Surface Area and Volume',14,'https://ncert.nic.in/textbook/pdf/iemh206.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 1 – How I Taught My Grandmother to Read',1,'https://ncert.nic.in/textbook/pdf/iebe101.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 2 – The Pot Maker',2,'https://ncert.nic.in/textbook/pdf/iebe102.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 3 – Winds of Change',3,'https://ncert.nic.in/textbook/pdf/iebe103.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 4 – Vitamin-M',4,'https://ncert.nic.in/textbook/pdf/iebe104.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 5 – The World of Limitless Possibilities',5,'https://ncert.nic.in/textbook/pdf/iebe105.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 6 – Twin Melodies',6,'https://ncert.nic.in/textbook/pdf/iebe106.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 7 – Carrier of Words',7,'https://ncert.nic.in/textbook/pdf/iebe107.pdf'),
  ('9','English','Kaveri – English Textbook for Grade 9','Chapter 8 – Follow That Dream',8,'https://ncert.nic.in/textbook/pdf/iebe108.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 1 – दो बैलों की कथा',1,'https://ncert.nic.in/textbook/pdf/ihga101.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 2 – क्या लिखूँ?',2,'https://ncert.nic.in/textbook/pdf/ihga102.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 3 – संवादहीन',3,'https://ncert.nic.in/textbook/pdf/ihga103.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 4 – ऐसी भी बातें होती हैं',4,'https://ncert.nic.in/textbook/pdf/ihga104.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 5 – आखिरी चट्टान तक',5,'https://ncert.nic.in/textbook/pdf/ihga105.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 6 – रीढ़ की हड्डी',6,'https://ncert.nic.in/textbook/pdf/ihga106.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 7 – मैं और मेरा देश',7,'https://ncert.nic.in/textbook/pdf/ihga107.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 8 – पद (रैदास और नामदेव)',8,'https://ncert.nic.in/textbook/pdf/ihga108.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 9 – राम-लक्ष्मण-परशुराम संवाद',9,'https://ncert.nic.in/textbook/pdf/ihga109.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 10 – भारति, जय, विजयकरे!',10,'https://ncert.nic.in/textbook/pdf/ihga110.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 11 – झाँसी की रानी',11,'https://ncert.nic.in/textbook/pdf/ihga111.pdf'),
  ('9','Hindi','गंगा – कक्षा 9 हिंदी पाठ्यपुस्तक','पाठ 12 – घर की याद',12,'https://ncert.nic.in/textbook/pdf/ihga112.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 1 – Understanding Social Science',1,'https://ncert.nic.in/textbook/pdf/iest101.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 2 – Shaping of the Earth’s Surface',2,'https://ncert.nic.in/textbook/pdf/iest102.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 3 – Atmosphere and Climate',3,'https://ncert.nic.in/textbook/pdf/iest103.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 4 – Early Humans and Beginning of Civilisation',4,'https://ncert.nic.in/textbook/pdf/iest104.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 5 – State and Society up to 1000 CE',5,'https://ncert.nic.in/textbook/pdf/iest105.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 6 – Democracy',6,'https://ncert.nic.in/textbook/pdf/iest106.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 7 – Elections',7,'https://ncert.nic.in/textbook/pdf/iest107.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 8 – Building Blocks in Economics: The Problem of Choice',8,'https://ncert.nic.in/textbook/pdf/iest108.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 1','Chapter 9 – The Price Puzzle: What Drives the Market',9,'https://ncert.nic.in/textbook/pdf/iest109.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 10 – Oceans and Life',10,'https://ncert.nic.in/textbook/pdf/iest201.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 11 – Life on Earth',11,'https://ncert.nic.in/textbook/pdf/iest202.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 12 – Resistance and Resilience (1000 CE–1700 CE)',12,'https://ncert.nic.in/textbook/pdf/iest203.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 13 – India and the World-I (1900 BCE–1200 CE)',13,'https://ncert.nic.in/textbook/pdf/iest204.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 14 – Authority',14,'https://ncert.nic.in/textbook/pdf/iest205.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 15 – From Ideas to Startups',15,'https://ncert.nic.in/textbook/pdf/iest206.pdf'),
  ('9','Social Science','Understanding Society: India and Beyond – Part 2','Chapter 16 – Smart Ways to Manage Your Finances',16,'https://ncert.nic.in/textbook/pdf/iest207.pdf');

-- Attach the existing current-edition Maths solution resources to the exact
-- matching chapters. Older syllabus material remains in General Resources.
UPDATE public.study_materials AS m
SET chapter_title = matched.chapter_title,
    source_label = COALESCE(m.source_label, 'LearnCBSE – NCERT solutions'),
    source_url = COALESCE(m.source_url, m.file_url),
    updated_at = now()
FROM (VALUES
  ('Orienting Yourself: The Use of Coordinates','Chapter 1 – Orienting Yourself: The Use of Coordinates'),
  ('Introduction to Linear Polynomials','Chapter 2 – Introduction to Linear Polynomials'),
  ('The World of Numbers','Chapter 3 – The World of Numbers'),
  ('Exploring Algebraic Identities','Chapter 4 – Exploring Algebraic Identities'),
  ('I''m Up and Down and Round and Round','Chapter 5 – I’m Up and Down, and Round and Round'),
  ('Measuring Space: Perimeter and Area','Chapter 6 – Measuring Space: Perimeter and Area'),
  ('The Mathematics of Maybe: Introduction to Probability','Chapter 7 – The Mathematics of Maybe: Introduction to Probability'),
  ('Predicting What Comes Next: Sequences and Progressions','Chapter 8 – Predicting What Comes Next: Exploring Sequences and Progressions')
) AS matched(title_key, chapter_title)
WHERE m.student_class = '9'
  AND m.subject = 'Mathematics'
  AND m.chapter_title IS NULL
  AND m.title ILIKE '%' || matched.title_key || '%';

-- Add the current KVS Class IX SSM folder as a clearly identified aggregate
-- resource, then surface it within each chapter. The linked item opens the
-- KVS folder so students can select the matching subject PDF inside it.
DO $$
DECLARE
  v_uploader uuid;
BEGIN
  SELECT id INTO v_uploader
  FROM public.profiles
  WHERE role = 'admin'
  ORDER BY created_at ASC
  LIMIT 1;

  IF v_uploader IS NULL THEN
    RAISE NOTICE 'No admin profile found; skipping Class IX KVS SSM folder resources.';
    RETURN;
  END IF;

  INSERT INTO public.study_materials (
    title, description, subject, student_class, chapter_title, resource_type,
    academic_session, source_label, source_url, file_url, file_name, file_type,
    uploaded_by, review_status
  )
  SELECT
    format('KVS Class IX SSM 2026-27 — %s (All-subject folder)', subjects.subject),
    format('Official KVS Class IX Student Support Material folder for 2026-27. Open the folder and choose the %s PDF. This resource is a folder link, not a single PDF file.', subjects.subject),
    subjects.subject, '9', NULL, 'short_notes', '2026-27',
    'KVS Student Support Material (SSM)',
    'https://no2korba.kvs.ac.in/en/study-materials/',
    'https://drive.google.com/drive/folders/1mOKU_9eV-JEOCEtnVdPrRNLBlVitD439',
    'Class IX SSM 2026-27 (All Subjects Folder)',
    'application/vnd.google-apps.folder', v_uploader, 'approved'
  FROM (VALUES ('English'), ('Hindi'), ('Mathematics'), ('Science'), ('Social Science')) AS subjects(subject)
  WHERE NOT EXISTS (
    SELECT 1 FROM public.study_materials existing
    WHERE existing.student_class = '9'
      AND existing.subject = subjects.subject
      AND existing.chapter_title IS NULL
      AND existing.file_url = 'https://drive.google.com/drive/folders/1mOKU_9eV-JEOCEtnVdPrRNLBlVitD439'
  );
END $$;

-- Regenerate Class XI/XII chapter rows from the now-correct subject labels,
-- and make the Class IX folder resource available within each current chapter.
INSERT INTO public.study_materials (
  title, description, subject, student_class, chapter_title, resource_type,
  academic_session, exam_year, marks, source_label, source_url,
  markdown_content, file_url, file_name, file_type, uploaded_by,
  review_status, review_note, content_version
)
SELECT
  format('%s — %s', m.title, regexp_replace(n.chapter_title, '^(Chapter|पाठ)\s*\d*\s*[–—-]?\s*', '')),
  concat_ws(E'\n', NULLIF(m.description, ''),
    CASE WHEN m.student_class = '9'
      THEN 'Chapter link in Study Hub. This opens the official KVS all-subject folder; choose the matching subject PDF inside.'
      ELSE 'Chapter link in Study Hub. The KVS support PDF may cover multiple chapters; the NCERT button opens the chapter text.'
    END),
  m.subject, m.student_class, n.chapter_title, m.resource_type,
  m.academic_session, m.exam_year, m.marks,
  COALESCE(m.source_label, 'KVS Student Support Material (SSM)'),
  COALESCE(m.source_url, 'https://no2korba.kvs.ac.in/en/study-materials/'),
  m.markdown_content, m.file_url, m.file_name, m.file_type, m.uploaded_by,
  m.review_status, m.review_note, m.content_version
FROM public.study_materials AS m
JOIN public.ncert_books AS n
  ON n.class_number = m.student_class
 AND lower(trim(n.subject)) = lower(trim(m.subject))
WHERE m.student_class IN ('9', '11', '12')
  AND m.source_label = 'KVS Student Support Material (SSM)'
  AND m.chapter_title IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.study_materials existing
    WHERE existing.student_class = m.student_class
      AND lower(trim(existing.subject)) = lower(trim(m.subject))
      AND existing.chapter_title = n.chapter_title
      AND existing.file_url = m.file_url
  );
