-- Class 11 Computer Science was seeded with only chapters 1, 2, 4 and 5.
-- Add the rest of the official NCERT list so every chapter has a number and a
-- textbook link. Idempotent: re-running only refreshes title/URL.
INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url) VALUES
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 3 - Emerging Trends', 3, 'https://ncert.nic.in/textbook/pdf/kecs103.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 6 - Flow of Control', 6, 'https://ncert.nic.in/textbook/pdf/kecs106.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 7 - Functions', 7, 'https://ncert.nic.in/textbook/pdf/kecs107.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 8 - Strings', 8, 'https://ncert.nic.in/textbook/pdf/kecs108.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 9 - Lists', 9, 'https://ncert.nic.in/textbook/pdf/kecs109.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 10 - Tuples and Dictionaries', 10, 'https://ncert.nic.in/textbook/pdf/kecs110.pdf'),
  ('11', 'Computer Science', 'Computer Science - Class 11', 'Chapter 11 - Societal Impacts', 11, 'https://ncert.nic.in/textbook/pdf/kecs111.pdf')
ON CONFLICT (class_number, subject, book_name, chapter_number)
DO UPDATE SET
  chapter_title = EXCLUDED.chapter_title,
  file_url = EXCLUDED.file_url;
