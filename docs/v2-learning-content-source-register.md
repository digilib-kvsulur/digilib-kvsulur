# V2 learning content source register

Last checked: 2026-12-29. Recheck official source pages at the start of each academic session and record the source version on every resource.

## Priority official sources

| Source | Use in DLMS | Current reference |
|---|---|---|
| CBSE Curriculum 2026-27 | Class IX-XII curriculum, subjects, syllabus and assessment guidance | https://cbseacademic.nic.in/curriculum_2027.html |
| CBSE Class IX Mathematics 2026-27 | New Grade IX curriculum and unit scope | https://cbseacademic.nic.in/web_material/CurriculumMain27/SecPart1/Maths_SecP1IX_2026-27.pdf |
| CBSE Class IX Science 2026-27 | New Grade IX curriculum and unit scope | https://cbseacademic.nic.in/web_material/CurriculumMain27/SecPart1/ScienceSt_SecP1_2026-27.pdf |
| CBSE Class X Mathematics 2026-27 | Current assessed topics and competency guidance | https://cbseacademic.nic.in/web_material/CurriculumMain27/SecPart1/Maths_SecP1X_2026-27.pdf |
| CBSE Class X Science 2026-27 | Current assessed/formative topics and competency guidance | https://cbseacademic.nic.in/web_material/CurriculumMain27/SecPart1/Science_SecP1_2026-27.pdf |
| CBSE Class X SQP and marking schemes 2026-27 | Official sample-paper format and marking schemes; tag as sample paper, not previous-year board paper | https://cbseacademic.nic.in/sqp_classx_2026-27.html |
| CBSE Class XII SQP and marking schemes 2026-27 | Official sample-paper format and marking schemes; tag as sample paper, not previous-year board paper | https://cbseacademic.nic.in/SQP_CLASSXii_2026-27.html |
| NCERT textbook portal | Current class, subject and chapter list, with official chapter PDF links | https://ncert.nic.in/textbook.php |
| ePathshala | NCERT e-textbooks and linked digital learning resources | https://epathshala.nic.in/ |
| NCERT Grade 9 2026-27 draft syllabus announcement | Planning reference only; clearly label draft until final syllabus/textbooks are issued | https://ncert.nic.in/pdf/announcement/Syllabus_Secondary_Stage_Phase_I_Grade_9_Part_2.pdf |
| NCERT advisory on textbook rollout (17 Mar 2026) | Transition-year rule: Grades 10 and 11 retain existing textbooks in 2026-27; new textbooks expected from 2027-28 | https://ncert.nic.in/pdf/announcement/notices/Advisory_ncertbooks.pdf |
| NCERT Class X Mathematics (2026-27 reprint) | Current chapter names and chapter links; link to NCERT, do not host copies | https://ncert.nic.in/textbook/pdf/jemh1ps.pdf |
| NCERT Class X Science (2026-27 reprint) | Current chapter names and chapter links; link to NCERT, do not host copies | https://ncert.nic.in/textbook/pdf/jesc1ps.pdf |
| NCERT Textbook Catalogue 2026-27 | Current Grade VI-VIII book titles; use alongside each book's own contents page to refresh chapter catalogues | https://www.ncert.nic.in/division/pd/pdf/Ncert_Textbook_Catalogue_2026-27.pdf |
| NCERT Grade VII Science (*Curiosity*) | Current Grade VII science chapter list and official book reference | https://www.ncert.nic.in/textbook/pdf/gecu1ps.pdf |
| NCERT Grade VIII Science (*Curiosity*) | Current Grade VIII science chapter list and official book reference | https://www.ncert.nic.in/textbook/pdf/hecu1ps.pdf |

CBSE's 2026-27 curriculum is published for Classes IX-XII, and Class X sample papers and marking schemes are available. Class X Mathematics and Science curriculum documents should set assessed scope and question style; the NCERT Class X books reprinted for 2026-27 set the chapter map. For Class X Science, the curriculum labels Periodic Classification of Elements, Heredity and Evolution, and Electric Effects of Electric Current as not assessed in the year-end examination, though schools may use them formatively/for portfolios. Do not treat these topics as board-exam practice targets. NCERT's 17 March 2026 advisory says existing Grade X and XI textbooks continue in 2026-27, with new books planned for 2027-28. Grade IX is a transition year: use its published curriculum and final textbook, and treat the separate draft syllabus only as planning context. Classes VI-VIII and XI should use their official current NCERT/CBSE textbook/curriculum source pages and school-approved scope, not an assumed board SQP mapping.
Classes VI-VIII now have new NCERT textbook editions (the Grade VII Science book *Curiosity* has 12 chapters). The repository's older/incomplete `ncert_books` rows for these classes must be refreshed before chapter-wise resources are added. Class IX has a new 2026-27 CBSE curriculum and needs its catalog remapped to the published units before the older seeded chapter titles are used. Class X remains on its existing NCERT textbook in 2026-27; map study resources to that chapter list but use CBSE's current curriculum to distinguish summative and formative scope.

## Content ingestion rules

### Current chapter-map additions (checked 2026-12-29)

- Grade IX Science: NCERT *Exploration* (first edition April 2026), 13 chapters. Use the CBSE 2026-27 Class IX Science curriculum with the textbook; do not reuse the previous `iesc101`-style chapter titles from the legacy catalog.
- Grade VI Mathematics: NCERT *Ganita Prakash*, 2026-27 reprint, 10 chapters. Use its official `fegp1NN.pdf` chapter links.
- Local catalog/resource migrations: `20261229140000` and `20261229150000` refresh Grades VII-VIII Science; `20261229160000` refreshes Grade IX Science and Grade VI Mathematics and creates original lesson/practice drafts. All study-material rows stay `pending` for review.
- CBSE's 2026-27 Grade IX curriculum is final and active. NCERT's separately published draft syllabus is no longer the current authority for Grade IX planning; retain it as historical context only.

- Import bibliographic metadata and official URLs, not hosted copies of NCERT textbooks. NCERT explicitly allows downloading for textbook/reference use but prohibits republication/redistribution and says digital packages should not host copies; link to the official chapter instead.
- Store resource title, class, subject, chapter, resource type, academic session, source label, source URL, review status and last-checked date.
- Mark CBSE SQP, official board PYQ, JEE/NEET PYQ, teacher-authored notes and DLMS-authored revision sheets as distinct resource types/provenance. Never label an SQP as a PYQ.
- Use student/teacher-created short notes and formula explanations only after subject-teacher review. For equations/formulas, validate notation, symbols, units and worked examples.
- Extract no copyrighted full chapter text into the AI corpus without an explicit license. Prefer licensed sources, teacher-authored explanations, public official metadata and links.
- Keep a review/version history. When an official source page changes, flag affected chapters for review instead of silently replacing material.

## Model grounding and evaluation

The study assistant should retrieve only material tagged to the student's confirmed class and subject. It must cite the actual resource record/source, distinguish a general explanation from source-backed guidance, and never invent PYQ year, marks, syllabus mapping or source citations. Use teacher-authored evaluation questions, record versioned results, and suspend an affected subject when review finds a quality issue. Student question images are processed for a response but should not enter training data; saved history stores extracted text and answer only.
