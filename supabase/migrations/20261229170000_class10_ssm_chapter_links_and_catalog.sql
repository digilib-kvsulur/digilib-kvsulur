-- Class X KVS Student Support Material (SSM): descriptive labels and
-- chapter-wise Study Hub links, plus the complete English/Social Science map.
-- Existing SSM PDFs are preserved; chapter rows point to those same files.

DELETE FROM public.ncert_books
WHERE class_number = '10' AND subject IN ('English', 'Social Science');

INSERT INTO public.ncert_books
  (class_number, subject, book_name, chapter_title, chapter_number, file_url)
VALUES
  ('10','Social Science','India and the Contemporary World II – History','Chapter 1 – The Rise of Nationalism in Europe',1,'https://ncert.nic.in/textbook/pdf/jess101.pdf'),
  ('10','Social Science','India and the Contemporary World II – History','Chapter 2 – Nationalism in India',2,'https://ncert.nic.in/textbook/pdf/jess102.pdf'),
  ('10','Social Science','India and the Contemporary World II – History','Chapter 3 – The Making of a Global World',3,'https://ncert.nic.in/textbook/pdf/jess103.pdf'),
  ('10','Social Science','India and the Contemporary World II – History','Chapter 4 – The Age of Industrialisation',4,'https://ncert.nic.in/textbook/pdf/jess104.pdf'),
  ('10','Social Science','India and the Contemporary World II – History','Chapter 5 – Print Culture and the Modern World',5,'https://ncert.nic.in/textbook/pdf/jess105.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 1 – Resources and Development',1,'https://ncert.nic.in/textbook/pdf/jess201.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 2 – Forest and Wildlife Resources',2,'https://ncert.nic.in/textbook/pdf/jess202.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 3 – Water Resources',3,'https://ncert.nic.in/textbook/pdf/jess203.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 4 – Agriculture',4,'https://ncert.nic.in/textbook/pdf/jess204.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 5 – Minerals and Energy Resources',5,'https://ncert.nic.in/textbook/pdf/jess205.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 6 – Manufacturing Industries',6,'https://ncert.nic.in/textbook/pdf/jess206.pdf'),
  ('10','Social Science','Contemporary India II – Geography','Chapter 7 – Lifelines of National Economy',7,'https://ncert.nic.in/textbook/pdf/jess207.pdf'),
  ('10','Social Science','Democratic Politics II – Political Science','Chapter 1 – Power-sharing',1,'https://ncert.nic.in/textbook/pdf/jess401.pdf'),
  ('10','Social Science','Democratic Politics II – Political Science','Chapter 2 – Federalism',2,'https://ncert.nic.in/textbook/pdf/jess402.pdf'),
  ('10','Social Science','Democratic Politics II – Political Science','Chapter 3 – Gender, Religion and Caste',3,'https://ncert.nic.in/textbook/pdf/jess403.pdf'),
  ('10','Social Science','Democratic Politics II – Political Science','Chapter 4 – Political Parties',4,'https://ncert.nic.in/textbook/pdf/jess404.pdf'),
  ('10','Social Science','Democratic Politics II – Political Science','Chapter 5 – Outcomes of Democracy',5,'https://ncert.nic.in/textbook/pdf/jess405.pdf'),
  ('10','Social Science','Understanding Economic Development – Economics','Chapter 1 – Development',1,'https://ncert.nic.in/textbook/pdf/jess301.pdf'),
  ('10','Social Science','Understanding Economic Development – Economics','Chapter 2 – Sectors of the Indian Economy',2,'https://ncert.nic.in/textbook/pdf/jess302.pdf'),
  ('10','Social Science','Understanding Economic Development – Economics','Chapter 3 – Money and Credit',3,'https://ncert.nic.in/textbook/pdf/jess303.pdf'),
  ('10','Social Science','Understanding Economic Development – Economics','Chapter 4 – Globalisation and the Indian Economy',4,'https://ncert.nic.in/textbook/pdf/jess304.pdf'),
  ('10','Social Science','Understanding Economic Development – Economics','Chapter 5 – Consumer Rights',5,'https://ncert.nic.in/textbook/pdf/jess305.pdf'),
  ('10','English','First Flight – Prose','Chapter 1 – A Letter to God',1,'https://ncert.nic.in/textbook/pdf/jeff101.pdf'),
  ('10','English','First Flight – Prose','Chapter 2 – Nelson Mandela: Long Walk to Freedom',2,'https://ncert.nic.in/textbook/pdf/jeff102.pdf'),
  ('10','English','First Flight – Prose','Chapter 3 – Two Stories about Flying',3,'https://ncert.nic.in/textbook/pdf/jeff103.pdf'),
  ('10','English','First Flight – Prose','Chapter 4 – From the Diary of Anne Frank',4,'https://ncert.nic.in/textbook/pdf/jeff104.pdf'),
  ('10','English','First Flight – Prose','Chapter 5 – Glimpses of India',5,'https://ncert.nic.in/textbook/pdf/jeff105.pdf'),
  ('10','English','First Flight – Prose','Chapter 6 – Mijbil the Otter',6,'https://ncert.nic.in/textbook/pdf/jeff106.pdf'),
  ('10','English','First Flight – Prose','Chapter 7 – Madam Rides the Bus',7,'https://ncert.nic.in/textbook/pdf/jeff107.pdf'),
  ('10','English','First Flight – Prose','Chapter 8 – The Sermon at Benares',8,'https://ncert.nic.in/textbook/pdf/jeff108.pdf'),
  ('10','English','First Flight – Prose','Chapter 9 – The Proposal',9,'https://ncert.nic.in/textbook/pdf/jeff109.pdf'),
  ('10','English','First Flight – Poems','Poem – Dust of Snow',1,'https://ncert.nic.in/textbook/pdf/jeff101.pdf'),
  ('10','English','First Flight – Poems','Poem – Fire and Ice',1,'https://ncert.nic.in/textbook/pdf/jeff101.pdf'),
  ('10','English','First Flight – Poems','Poem – A Tiger in the Zoo',2,'https://ncert.nic.in/textbook/pdf/jeff102.pdf'),
  ('10','English','First Flight – Poems','Poem – How to Tell Wild Animals',3,'https://ncert.nic.in/textbook/pdf/jeff103.pdf'),
  ('10','English','First Flight – Poems','Poem – The Ball Poem',3,'https://ncert.nic.in/textbook/pdf/jeff103.pdf'),
  ('10','English','First Flight – Poems','Poem – Amanda!',4,'https://ncert.nic.in/textbook/pdf/jeff104.pdf'),
  ('10','English','First Flight – Poems','Poem – The Trees',5,'https://ncert.nic.in/textbook/pdf/jeff105.pdf'),
  ('10','English','First Flight – Poems','Poem – Fog',6,'https://ncert.nic.in/textbook/pdf/jeff106.pdf'),
  ('10','English','First Flight – Poems','Poem – The Tale of Custard the Dragon',7,'https://ncert.nic.in/textbook/pdf/jeff107.pdf'),
  ('10','English','First Flight – Poems','Poem – For Anne Gregory',8,'https://ncert.nic.in/textbook/pdf/jeff108.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 1 – A Triumph of Surgery',1,'https://ncert.nic.in/textbook/pdf/jefp101.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 2 – The Thief’s Story',2,'https://ncert.nic.in/textbook/pdf/jefp102.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 3 – The Midnight Visitor',3,'https://ncert.nic.in/textbook/pdf/jefp103.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 4 – A Question of Trust',4,'https://ncert.nic.in/textbook/pdf/jefp104.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 5 – Footprints without Feet',5,'https://ncert.nic.in/textbook/pdf/jefp105.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 6 – The Making of a Scientist',6,'https://ncert.nic.in/textbook/pdf/jefp106.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 7 – The Necklace',7,'https://ncert.nic.in/textbook/pdf/jefp107.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 8 – Bholi',8,'https://ncert.nic.in/textbook/pdf/jefp108.pdf'),
  ('10','English','Footprints Without Feet – Supplementary Reader','Chapter 9 – The Book That Saved the Earth',9,'https://ncert.nic.in/textbook/pdf/jefp109.pdf');

-- Give generic SSM records a clear title and provenance label. Keep the
-- original uploaded file URL and approval state intact.
UPDATE public.study_materials
SET title = format('KVS Student Support Material 2026-27 — Class %s %s', student_class, subject),
    description = concat_ws(E'\n', NULLIF(description, ''), 'KVS Student Support Material (SSM) for this class and subject.'),
    source_label = 'KVS Student Support Material (SSM)',
    source_url = COALESCE(source_url, 'https://robangalore.kvs.gov.in/en/study-support-materials/'),
    updated_at = now()
WHERE student_class IN ('10','11','12')
  AND title = 'Student Support Material 2026-27';

-- Label already-specific KVS SSM rows with a consistent source while retaining
-- their original title and URL (including earlier session-specific material).
UPDATE public.study_materials
SET source_label = COALESCE(source_label, 'KVS Student Support Material (SSM)'),
    source_url = COALESCE(source_url, 'https://robangalore.kvs.gov.in/en/study-support-materials/'),
    updated_at = now()
WHERE student_class IN ('10','11','12')
  AND title ILIKE '%support material%'
  AND (source_label IS NULL OR source_url IS NULL);

-- Make each existing subject-level SSM available inside every matching NCERT
-- chapter in Study Hub. A chapter-specific row still opens the original SSM PDF;
-- the NCERT chapter button opens the matching NCERT chapter PDF.
INSERT INTO public.study_materials (
  title, description, subject, student_class, chapter_title, resource_type,
  academic_session, exam_year, marks, source_label, source_url,
  markdown_content, file_url, file_name, file_type, uploaded_by,
  review_status, review_note, content_version
)
SELECT
  format('%s — %s', m.title, regexp_replace(n.chapter_title, '^(Chapter|Unit|Poem)\s*\d*\s*[–—-]?\s*', '')),
  concat_ws(E'\n', NULLIF(m.description, ''), 'Chapter link in Study Hub. The support PDF may contain material for multiple chapters; use the NCERT chapter button for the chapter text.'),
  m.subject, m.student_class, n.chapter_title, m.resource_type,
  m.academic_session, m.exam_year, m.marks,
  COALESCE(m.source_label, 'KVS Student Support Material (SSM)'),
  COALESCE(m.source_url, 'https://robangalore.kvs.gov.in/en/study-support-materials/'),
  m.markdown_content, m.file_url, m.file_name, m.file_type, m.uploaded_by,
  m.review_status, m.review_note, m.content_version
FROM public.study_materials m
JOIN public.ncert_books n
  ON n.class_number = m.student_class
 AND lower(trim(n.subject)) = lower(trim(m.subject))
WHERE m.student_class IN ('10','11','12')
  AND m.title ILIKE '%support material%'
  AND m.chapter_title IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.study_materials existing
    WHERE existing.student_class = m.student_class
      AND lower(trim(existing.subject)) = lower(trim(m.subject))
      AND existing.chapter_title = n.chapter_title
      AND existing.file_url = m.file_url
      AND existing.title = format('%s — %s', m.title, regexp_replace(n.chapter_title, '^(Chapter|Unit|Poem)\s*\d*\s*[–—-]?\s*', ''))
  );
