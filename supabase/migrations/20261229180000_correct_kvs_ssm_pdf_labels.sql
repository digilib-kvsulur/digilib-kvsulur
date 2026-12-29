-- Align KVS SSM labels with their actual Class X PDF names and preserve
-- separate English/Hindi Social Science resources in Study Hub.

UPDATE public.study_materials
SET subject = 'AI',
    title = 'AI SSM X 2026-27 FINAL (1).pdf',
    source_label = 'KVS Student Support Material (SSM)',
    source_url = 'https://robangalore.kvs.gov.in/en/academic-resources/',
    updated_at = now()
WHERE student_class = '10'
  AND subject = 'Computer Science'
  AND file_name = 'AI SSM X 2026-27 FINAL (1).pdf'
  AND chapter_title IS NULL;

UPDATE public.study_materials
SET file_name = CASE
      WHEN file_url LIKE '%1-_1Jbyccq_9vPm3BjbMoC-N8LGlls51R%' THEN 'AI SSM X 2026-27 FINAL.pdf'
      WHEN file_url LIKE '%1R0u75D0ev-JN7-Jw1u8WClEn4zwtQCxZ%' THEN 'X-Eng-SSM- 2026-27.pdf'
      WHEN file_url LIKE '%1jqwYiuvOdf2gKUVTVfX6rDioG8JsdR3d%' THEN 'CLASS 10 - MATHEMATICS(2026 - 27).pdf'
      WHEN file_url LIKE '%1keGeGhma8vaYUV5bbHC-Y1vrlFBA1r4-%' THEN 'Class X Science.pdf'
      WHEN file_url LIKE '%19D_MzRc3K4qdotVpdE_XojWZoCXwN1-G%' THEN 'Class X SoSt (Hindi).pdf'
      WHEN file_url LIKE '%1rrv72mMBGja-HtkbPFFllP_fNGFgy_EJ%' THEN 'Class X SoSt (Eng).pdf'
      WHEN file_url LIKE '%1W8kTXOGXyEtl-cR58R2mp6PM32o9-c6m%' THEN '10वीं हिन्दी अध्ययन सामग्री.pdf'
      WHEN file_url LIKE '%1Hyoys4WHEsBwo_W1fdFF9uAQ0x64h9dV%' THEN 'विद्यार्थी सहायक अध्ययन सामग्री कक्षा-10 (संस्कृत).pdf'
      ELSE file_name
    END,
    title = CASE
      WHEN file_url LIKE '%1-_1Jbyccq_9vPm3BjbMoC-N8LGlls51R%' THEN 'AI SSM X 2026-27 FINAL.pdf'
      WHEN file_url LIKE '%1R0u75D0ev-JN7-Jw1u8WClEn4zwtQCxZ%' THEN 'X-Eng-SSM- 2026-27.pdf'
      WHEN file_url LIKE '%1jqwYiuvOdf2gKUVTVfX6rDioG8JsdR3d%' THEN 'CLASS 10 - MATHEMATICS(2026 - 27).pdf'
      WHEN file_url LIKE '%1keGeGhma8vaYUV5bbHC-Y1vrlFBA1r4-%' THEN 'Class X Science.pdf'
      WHEN file_url LIKE '%19D_MzRc3K4qdotVpdE_XojWZoCXwN1-G%' THEN 'Class X SoSt (Hindi).pdf'
      WHEN file_url LIKE '%1rrv72mMBGja-HtkbPFFllP_fNGFgy_EJ%' THEN 'Class X SoSt (Eng).pdf'
      WHEN file_url LIKE '%1W8kTXOGXyEtl-cR58R2mp6PM32o9-c6m%' THEN '10वीं हिन्दी अध्ययन सामग्री.pdf'
      WHEN file_url LIKE '%1Hyoys4WHEsBwo_W1fdFF9uAQ0x64h9dV%' THEN 'विद्यार्थी सहायक अध्ययन सामग्री कक्षा-10 (संस्कृत).pdf'
      ELSE title
    END,
    source_label = 'KVS Student Support Material (SSM)',
    source_url = 'https://robangalore.kvs.gov.in/en/academic-resources/',
    updated_at = now()
WHERE student_class = '10'
  AND chapter_title IS NULL
  AND file_url LIKE 'https://drive.google.com/file/d/%';

-- Keep the original PDF filename first in each chapter resource title. The
-- per-chapter suffix describes where the PDF is surfaced in Study Hub; the
-- original full SSM PDF remains the resource that opens.
UPDATE public.study_materials AS linked
SET title = parent.title || ' — ' || regexp_replace(
      linked.chapter_title,
      '^(Chapter|Unit|Poem)\s*\d*\s*[–—-]?\s*',
      ''
    ),
    source_label = COALESCE(parent.source_label, 'KVS Student Support Material (SSM)'),
    source_url = COALESCE(parent.source_url, 'https://robangalore.kvs.gov.in/en/academic-resources/'),
    updated_at = now()
FROM public.study_materials AS parent
WHERE linked.student_class IN ('10','11','12')
  AND linked.chapter_title IS NOT NULL
  AND linked.title ILIKE '%support material%'
  AND parent.student_class = linked.student_class
  AND parent.subject = linked.subject
  AND parent.chapter_title IS NULL
  AND parent.file_url = linked.file_url;

UPDATE public.study_materials
SET source_url = 'https://robangalore.kvs.gov.in/en/academic-resources/',
    updated_at = now()
WHERE student_class IN ('10','11','12')
  AND title ILIKE '%support material%'
  AND source_url = 'https://robangalore.kvs.gov.in/en/study-support-materials/';
