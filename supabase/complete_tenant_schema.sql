-- =============================================================================
-- DLMS COMPLETE TENANT DATABASE SCHEMA
-- Generated for PM SHRI KVS Digital Library Management System
-- Run this in your new Supabase project SQL Editor for all 67 tables and RPCs
-- =============================================================================

-- >>> FILE: 20250618015810_34c252eb-1c0c-4639-8f6a-bef1673a0418.sql

-- Create user profiles table
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  email TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('student', 'teacher', 'admin')),
  student_class TEXT,
  roll_number TEXT,
  points INTEGER DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create books table
CREATE TABLE public.books (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  author TEXT NOT NULL,
  isbn TEXT,
  category TEXT,
  description TEXT,
  total_copies INTEGER DEFAULT 1,
  available_copies INTEGER DEFAULT 1,
  cover_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create book issues table
CREATE TABLE public.book_issues (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  book_id UUID REFERENCES public.books(id) ON DELETE CASCADE NOT NULL,
  issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
  due_date DATE NOT NULL,
  return_date DATE,
  status TEXT NOT NULL DEFAULT 'issued' CHECK (status IN ('issued', 'returned', 'overdue')),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create quizzes table (for teachers to create)
CREATE TABLE public.quizzes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  description TEXT,
  subject TEXT NOT NULL,
  difficulty TEXT NOT NULL CHECK (difficulty IN ('easy', 'medium', 'hard')),
  questions JSONB NOT NULL,
  time_limit INTEGER NOT NULL,
  points_reward INTEGER NOT NULL,
  is_active BOOLEAN DEFAULT true,
  created_by UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create quiz results table
CREATE TABLE public.quiz_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  quiz_id UUID REFERENCES public.quizzes(id) ON DELETE CASCADE NOT NULL,
  score INTEGER NOT NULL,
  points_earned INTEGER NOT NULL,
  answers JSONB NOT NULL,
  completed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable Row Level Security
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_results ENABLE ROW LEVEL SECURITY;

-- RLS Policies for profiles
CREATE POLICY "Users can view their own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Users can update their own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

-- RLS Policies for books (public read access)
CREATE POLICY "Anyone can view books" ON public.books
  FOR SELECT TO public USING (true);

CREATE POLICY "Teachers and admins can manage books" ON public.books
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role IN ('teacher', 'admin')
    )
  );

-- RLS Policies for book issues
CREATE POLICY "Users can view their own book issues" ON public.book_issues
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Teachers and admins can view all book issues" ON public.book_issues
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role IN ('teacher', 'admin')
    )
  );

CREATE POLICY "System can insert book issues" ON public.book_issues
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- RLS Policies for quizzes
CREATE POLICY "Everyone can view active quizzes" ON public.quizzes
  FOR SELECT USING (is_active = true);

CREATE POLICY "Teachers can manage their quizzes" ON public.quizzes
  FOR ALL USING (auth.uid() = created_by);

-- RLS Policies for quiz results
CREATE POLICY "Users can view their own quiz results" ON public.quiz_results
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own quiz results" ON public.quiz_results
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Teachers can view all quiz results" ON public.quiz_results
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role IN ('teacher', 'admin')
    )
  );

-- Function to handle new user registration
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, first_name, last_name, email, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'first_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'last_name', ''),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'role', 'student')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to automatically create profile on user signup
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Insert some sample books
INSERT INTO public.books (title, author, category, description) VALUES
('The Alchemist', 'Paulo Coelho', 'Fiction', 'A philosophical story about following your dreams'),
('Harry Potter and the Philosopher''s Stone', 'J.K. Rowling', 'Fantasy', 'The first book in the Harry Potter series'),
('To Kill a Mockingbird', 'Harper Lee', 'Classic Literature', 'A story of moral courage in the American South'),
('The Science of Everything', 'National Geographic', 'Science', 'Comprehensive guide to scientific concepts'),
('Mathematics for Class X', 'R.D. Sharma', 'Mathematics', 'Complete mathematics textbook for Class 10');


-- >>> FILE: 20250619020305_5a228303-aa2e-4b71-9544-2913a97dc7d4.sql

-- Add username and phone fields to profiles table
ALTER TABLE public.profiles 
ADD COLUMN username TEXT UNIQUE,
ADD COLUMN phone TEXT UNIQUE,
ADD COLUMN is_approved BOOLEAN DEFAULT false,
ADD COLUMN approved_by UUID REFERENCES auth.users(id),
ADD COLUMN approved_at TIMESTAMP WITH TIME ZONE;

-- Update the handle_new_user function to include the new fields
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, first_name, last_name, email, role, student_class, roll_number, username, phone)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'first_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'last_name', ''),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'role', 'student'),
    COALESCE(NEW.raw_user_meta_data->>'student_class', ''),
    COALESCE(NEW.raw_user_meta_data->>'roll_number', ''),
    COALESCE(NEW.raw_user_meta_data->>'username', ''),
    COALESCE(NEW.raw_user_meta_data->>'phone', '')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create a function to find user by email, username, or phone
CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier TEXT)
RETURNS TABLE(user_id UUID, email TEXT, username TEXT, phone TEXT, is_approved BOOLEAN) AS $$
BEGIN
  RETURN QUERY
  SELECT p.id, p.email, p.username, p.phone, p.is_approved
  FROM public.profiles p
  WHERE p.email = identifier 
     OR p.username = identifier 
     OR p.phone = identifier;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Update RLS policies to check approval status
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
CREATE POLICY "Users can view their own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

-- Allow admins to view and approve all profiles
CREATE POLICY "Admins can view all profiles" ON public.profiles
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

CREATE POLICY "Admins can update all profiles" ON public.profiles
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );


-- >>> FILE: 20250619021733_4fc5ec10-367f-49e2-94c0-91a5e3229930.sql

-- First, let's drop any existing problematic policies (using IF EXISTS to avoid errors)
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Admins can view all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can update all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;

-- Create a security definer function to get the current user's role safely
CREATE OR REPLACE FUNCTION public.get_current_user_role()
RETURNS TEXT AS $$
BEGIN
  -- This function runs with elevated privileges to avoid recursion
  RETURN (SELECT role FROM public.profiles WHERE id = auth.uid() LIMIT 1);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- Create simple, non-recursive RLS policies
CREATE POLICY "Users can view own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Users can update own profile" ON public.profiles  
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile" ON public.profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- Allow admins to view all profiles using the security definer function
CREATE POLICY "Admins can view all profiles" ON public.profiles
  FOR SELECT USING (public.get_current_user_role() = 'admin');

-- Allow admins to update all profiles
CREATE POLICY "Admins can update all profiles" ON public.profiles
  FOR UPDATE USING (public.get_current_user_role() = 'admin');


-- >>> FILE: 20250620014028_499314f5-0a4c-4bbc-a7e0-396640185b5f.sql

-- Enable RLS on existing tables that don't have it (using IF NOT EXISTS where possible)
DO $$ 
BEGIN
    -- Enable RLS on tables if not already enabled
    IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'quizzes' AND rowsecurity = true) THEN
        ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'quiz_results' AND rowsecurity = true) THEN
        ALTER TABLE public.quiz_results ENABLE ROW LEVEL SECURITY;
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'book_issues' AND rowsecurity = true) THEN
        ALTER TABLE public.book_issues ENABLE ROW LEVEL SECURITY;
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'books' AND rowsecurity = true) THEN
        ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
    END IF;
END $$;

-- Drop existing policies if they exist, then recreate them
DROP POLICY IF EXISTS "Anyone can view active quizzes" ON public.quizzes;
DROP POLICY IF EXISTS "Admins can manage quizzes" ON public.quizzes;
DROP POLICY IF EXISTS "Users can view own quiz results" ON public.quiz_results;
DROP POLICY IF EXISTS "Users can insert own quiz results" ON public.quiz_results;
DROP POLICY IF EXISTS "Admins can view all quiz results" ON public.quiz_results;
DROP POLICY IF EXISTS "Anyone can view books" ON public.books;
DROP POLICY IF EXISTS "Admins can manage books" ON public.books;
DROP POLICY IF EXISTS "Users can view own book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Users can insert own book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Admins can manage all book issues" ON public.book_issues;

-- Create RLS policies for quizzes
CREATE POLICY "Anyone can view active quizzes" ON public.quizzes
  FOR SELECT USING (is_active = true);

CREATE POLICY "Admins can manage quizzes" ON public.quizzes
  FOR ALL USING (public.get_current_user_role() = 'admin');

-- Create RLS policies for quiz_results
CREATE POLICY "Users can view own quiz results" ON public.quiz_results
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own quiz results" ON public.quiz_results
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can view all quiz results" ON public.quiz_results
  FOR SELECT USING (public.get_current_user_role() = 'admin');

-- Create RLS policies for books
CREATE POLICY "Anyone can view books" ON public.books
  FOR SELECT USING (true);

CREATE POLICY "Admins can manage books" ON public.books
  FOR ALL USING (public.get_current_user_role() = 'admin');

-- Create RLS policies for book_issues
CREATE POLICY "Users can view own book issues" ON public.book_issues
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own book issues" ON public.book_issues
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can manage all book issues" ON public.book_issues
  FOR ALL USING (public.get_current_user_role() = 'admin');

-- Create challenges table (only if it doesn't exist)
CREATE TABLE IF NOT EXISTS public.challenges (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('books_read', 'quiz_completed', 'points_earned')),
  target_value INTEGER NOT NULL,
  reward_points INTEGER NOT NULL,
  deadline DATE,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  created_by UUID NOT NULL
);

-- Enable RLS on challenges
ALTER TABLE public.challenges ENABLE ROW LEVEL SECURITY;

-- Drop and recreate challenge policies
DROP POLICY IF EXISTS "Anyone can view active challenges" ON public.challenges;
DROP POLICY IF EXISTS "Admins can manage challenges" ON public.challenges;

CREATE POLICY "Anyone can view active challenges" ON public.challenges
  FOR SELECT USING (is_active = true);

CREATE POLICY "Admins can manage challenges" ON public.challenges
  FOR ALL USING (public.get_current_user_role() = 'admin');

-- Create challenge_progress table (only if it doesn't exist)
CREATE TABLE IF NOT EXISTS public.challenge_progress (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  challenge_id UUID NOT NULL REFERENCES public.challenges(id) ON DELETE CASCADE,
  user_id UUID NOT NULL,
  current_progress INTEGER DEFAULT 0,
  is_completed BOOLEAN DEFAULT false,
  completed_at TIMESTAMP WITH TIME ZONE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  UNIQUE(challenge_id, user_id)
);

-- Enable RLS on challenge_progress
ALTER TABLE public.challenge_progress ENABLE ROW LEVEL SECURITY;

-- Drop and recreate challenge_progress policies
DROP POLICY IF EXISTS "Users can view own progress" ON public.challenge_progress;
DROP POLICY IF EXISTS "Users can update own progress" ON public.challenge_progress;
DROP POLICY IF EXISTS "System can insert progress" ON public.challenge_progress;
DROP POLICY IF EXISTS "Admins can view all progress" ON public.challenge_progress;

CREATE POLICY "Users can view own progress" ON public.challenge_progress
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can update own progress" ON public.challenge_progress
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "System can insert progress" ON public.challenge_progress
  FOR INSERT WITH CHECK (true);

CREATE POLICY "Admins can view all progress" ON public.challenge_progress
  FOR SELECT USING (public.get_current_user_role() = 'admin');

-- Create functions to get real statistics
CREATE OR REPLACE FUNCTION public.get_total_books_count()
RETURNS INTEGER AS $$
BEGIN
  RETURN (SELECT COUNT(*) FROM public.books);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.get_active_users_count()
RETURNS INTEGER AS $$
BEGIN
  RETURN (SELECT COUNT(*) FROM public.profiles WHERE is_approved = true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.get_books_issued_count()
RETURNS INTEGER AS $$
BEGIN
  RETURN (SELECT COUNT(*) FROM public.book_issues WHERE status = 'issued');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.get_active_quizzes_count()
RETURNS INTEGER AS $$
BEGIN
  RETURN (SELECT COUNT(*) FROM public.quizzes WHERE is_active = true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.get_user_class_rank(user_class TEXT, user_points INTEGER)
RETURNS INTEGER AS $$
BEGIN
  RETURN (
    SELECT COUNT(*) + 1 
    FROM public.profiles 
    WHERE student_class = user_class 
    AND points > user_points 
    AND is_approved = true
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to update challenge progress
CREATE OR REPLACE FUNCTION public.update_challenge_progress(
  p_user_id UUID,
  p_challenge_type TEXT,
  p_increment INTEGER DEFAULT 1
)
RETURNS VOID AS $$
DECLARE
  challenge_record RECORD;
  current_prog INTEGER;
BEGIN
  -- Loop through all active challenges of the specified type
  FOR challenge_record IN 
    SELECT id, target_value, reward_points 
    FROM public.challenges 
    WHERE type = p_challenge_type AND is_active = true
  LOOP
    -- Insert or update progress
    INSERT INTO public.challenge_progress (challenge_id, user_id, current_progress)
    VALUES (challenge_record.id, p_user_id, p_increment)
    ON CONFLICT (challenge_id, user_id)
    DO UPDATE SET 
      current_progress = challenge_progress.current_progress + p_increment,
      is_completed = CASE 
        WHEN challenge_progress.current_progress + p_increment >= challenge_record.target_value 
        THEN true 
        ELSE challenge_progress.is_completed 
      END,
      completed_at = CASE 
        WHEN challenge_progress.current_progress + p_increment >= challenge_record.target_value AND challenge_progress.completed_at IS NULL
        THEN now()
        ELSE challenge_progress.completed_at
      END;
    
    -- Award points if challenge is completed
    SELECT current_progress INTO current_prog
    FROM public.challenge_progress
    WHERE challenge_id = challenge_record.id AND user_id = p_user_id;
    
    IF current_prog >= challenge_record.target_value THEN
      UPDATE public.profiles 
      SET points = points + challenge_record.reward_points
      WHERE id = p_user_id AND id NOT IN (
        SELECT user_id FROM public.challenge_progress 
        WHERE challenge_id = challenge_record.id 
        AND user_id = p_user_id 
        AND completed_at < now() - INTERVAL '1 second'
      );
    END IF;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- >>> FILE: 20250621101649_47422862-c3be-4357-adab-c78819033983.sql

-- Create reading_history table for students to track their completed books
CREATE TABLE public.reading_history (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  book_title TEXT NOT NULL,
  book_author TEXT NOT NULL,
  completed_date DATE NOT NULL,
  rating INTEGER CHECK (rating >= 1 AND rating <= 5),
  points_earned INTEGER NOT NULL DEFAULT 20,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS for reading_history
ALTER TABLE public.reading_history ENABLE ROW LEVEL SECURITY;

-- Create policies for reading_history
CREATE POLICY "Users can view their own reading history" 
  ON public.reading_history 
  FOR SELECT 
  USING (auth.uid() = user_id);

CREATE POLICY "Users can create their own reading history entries" 
  ON public.reading_history 
  FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own reading history entries" 
  ON public.reading_history 
  FOR UPDATE 
  USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own reading history entries" 
  ON public.reading_history 
  FOR DELETE 
  USING (auth.uid() = user_id);

-- Add index for better performance
CREATE INDEX reading_history_user_id_idx ON public.reading_history(user_id);
CREATE INDEX reading_history_completed_date_idx ON public.reading_history(completed_date DESC);

-- Update challenge_progress table to include points earned from challenges
ALTER TABLE public.challenge_progress 
ADD COLUMN points_earned INTEGER DEFAULT 0;

-- Create function to update reading history progress for challenges
CREATE OR REPLACE FUNCTION public.update_reading_challenge_progress()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Update challenge progress for books_read type challenges
  PERFORM public.update_challenge_progress(NEW.user_id, 'books_read', 1);
  
  -- Update user points
  UPDATE public.profiles 
  SET points = COALESCE(points, 0) + NEW.points_earned
  WHERE id = NEW.user_id;
  
  RETURN NEW;
END;
$$;

-- Create trigger for reading history
CREATE TRIGGER on_reading_history_insert
  AFTER INSERT ON public.reading_history
  FOR EACH ROW EXECUTE FUNCTION public.update_reading_challenge_progress();


-- >>> FILE: 20250621104246_a72d32a9-40f7-4322-8cb1-afa6d5cb0513.sql

-- Add admission_number column to profiles table (make it required for students)
ALTER TABLE public.profiles 
ADD COLUMN admission_number TEXT;

-- We'll make it required through application logic rather than database constraints
-- to avoid issues with existing admin users who don't need admission numbers


-- >>> FILE: 20250622042335_a447a135-e5ba-4623-a5bd-f11abb5de2a2.sql

-- Create book_requests table for handling student book requests
CREATE TABLE public.book_requests (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  book_id UUID NOT NULL REFERENCES public.books(id),
  user_id UUID NOT NULL,
  requested_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  status TEXT NOT NULL DEFAULT 'pending',
  admin_notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- Add Row Level Security
ALTER TABLE public.book_requests ENABLE ROW LEVEL SECURITY;

-- Policy for users to view their own requests
CREATE POLICY "Users can view their own book requests"
  ON public.book_requests
  FOR SELECT
  USING (auth.uid() = user_id);

-- Policy for users to create their own requests
CREATE POLICY "Users can create book requests"
  ON public.book_requests
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Policy for admins to view all requests
CREATE POLICY "Admins can view all book requests"
  ON public.book_requests
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- Policy for admins to update requests
CREATE POLICY "Admins can update book requests"
  ON public.book_requests
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );


-- >>> FILE: 20250705044500_update-handle-new-user-function.sql

-- Update the handle_new_user function to include admission_number
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (
    id, 
    first_name, 
    last_name, 
    email, 
    role, 
    student_class, 
    roll_number, 
    admission_number,
    username, 
    phone
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'first_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'last_name', ''),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'role', 'student'),
    COALESCE(NEW.raw_user_meta_data->>'student_class', ''),
    COALESCE(NEW.raw_user_meta_data->>'roll_number', ''),
    COALESCE(NEW.raw_user_meta_data->>'admission_number', ''),
    COALESCE(NEW.raw_user_meta_data->>'username', ''),
    COALESCE(NEW.raw_user_meta_data->>'phone', '')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- >>> FILE: 20250717073658_9eae4a1a-9144-489d-bbcc-25c90a580c5f.sql

-- Create levels table to store level definitions
CREATE TABLE public.levels (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  level_number INTEGER NOT NULL UNIQUE,
  name TEXT NOT NULL,
  min_points INTEGER NOT NULL,
  max_points INTEGER,
  icon_name TEXT NOT NULL DEFAULT 'star',
  color TEXT NOT NULL DEFAULT '#3b82f6',
  description TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Insert default levels
INSERT INTO public.levels (level_number, name, min_points, max_points, icon_name, color, description) VALUES
(1, 'Novice Reader', 0, 99, 'book-open', '#6b7280', 'Starting your reading journey'),
(2, 'Eager Learner', 100, 199, 'graduation-cap', '#10b981', 'Building reading habits'),
(3, 'Knowledge Seeker', 200, 299, 'search', '#3b82f6', 'Actively exploring new topics'),
(4, 'Book Explorer', 300, 399, 'compass', '#8b5cf6', 'Discovering diverse genres'),
(5, 'Scholar', 400, 499, 'award', '#f59e0b', 'Developing deep understanding'),
(6, 'Master Reader', 500, 999, 'crown', '#ef4444', 'Expert level comprehension'),
(7, 'Reading Champion', 1000, 1999, 'trophy', '#dc2626', 'Exceptional reading achievements'),
(8, 'Literature Legend', 2000, null, 'sparkles', '#7c3aed', 'Ultimate reading mastery');

-- Enable RLS
ALTER TABLE public.levels ENABLE ROW LEVEL SECURITY;

-- Create policies for levels table
CREATE POLICY "Anyone can view levels" 
  ON public.levels 
  FOR SELECT 
  TO public
  USING (true);

CREATE POLICY "Only admins can manage levels" 
  ON public.levels 
  FOR ALL 
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE profiles.id = auth.uid() 
      AND profiles.role = 'admin' 
      AND profiles.is_approved = true
    )
  );

-- Create function to get user level based on points
CREATE OR REPLACE FUNCTION public.get_user_level(user_points integer)
RETURNS TABLE(
  level_number integer,
  name text,
  min_points integer,
  max_points integer,
  icon_name text,
  color text,
  description text,
  progress_to_next integer,
  points_to_next integer
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  current_level RECORD;
  next_level RECORD;
BEGIN
  -- Get current level
  SELECT * INTO current_level
  FROM public.levels
  WHERE user_points >= min_points 
    AND (max_points IS NULL OR user_points <= max_points)
  ORDER BY level_number DESC
  LIMIT 1;
  
  -- Get next level
  SELECT * INTO next_level
  FROM public.levels
  WHERE level_number = current_level.level_number + 1
  LIMIT 1;
  
  -- Return level info with progress
  RETURN QUERY SELECT 
    current_level.level_number,
    current_level.name,
    current_level.min_points,
    current_level.max_points,
    current_level.icon_name,
    current_level.color,
    current_level.description,
    CASE 
      WHEN next_level.min_points IS NOT NULL THEN
        ROUND(((user_points - current_level.min_points)::float / (next_level.min_points - current_level.min_points)::float) * 100)::integer
      ELSE 100
    END as progress_to_next,
    CASE 
      WHEN next_level.min_points IS NOT NULL THEN
        next_level.min_points - user_points
      ELSE 0
    END as points_to_next;
END;
$$;


-- >>> FILE: 20250801053213_fb56ae2d-f43c-4420-b746-49b29b195cd7.sql
-- Fix the ambiguous column reference in get_user_level function
CREATE OR REPLACE FUNCTION public.get_user_level(user_points integer)
 RETURNS TABLE(level_number integer, name text, min_points integer, max_points integer, icon_name text, color text, description text, progress_to_next integer, points_to_next integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  current_level RECORD;
  next_level RECORD;
BEGIN
  -- Get current level (qualify column names with table name)
  SELECT * INTO current_level
  FROM public.levels
  WHERE user_points >= levels.min_points 
    AND (levels.max_points IS NULL OR user_points <= levels.max_points)
  ORDER BY levels.level_number DESC
  LIMIT 1;
  
  -- Get next level
  SELECT * INTO next_level
  FROM public.levels
  WHERE levels.level_number = current_level.level_number + 1
  LIMIT 1;
  
  -- Return level info with progress
  RETURN QUERY SELECT 
    current_level.level_number,
    current_level.name,
    current_level.min_points,
    current_level.max_points,
    current_level.icon_name,
    current_level.color,
    current_level.description,
    CASE 
      WHEN next_level.min_points IS NOT NULL THEN
        ROUND(((user_points - current_level.min_points)::float / (next_level.min_points - current_level.min_points)::float) * 100)::integer
      ELSE 100
    END as progress_to_next,
    CASE 
      WHEN next_level.min_points IS NOT NULL THEN
        next_level.min_points - user_points
      ELSE 0
    END as points_to_next;
END;
$function$

-- >>> FILE: 20250801053931_615320fd-b937-473a-84fe-ccb90091381e.sql
-- Modify book_requests table to allow null book_id for purchase requests
ALTER TABLE public.book_requests 
ALTER COLUMN book_id DROP NOT NULL;

-- Add additional columns to store book information directly in requests
ALTER TABLE public.book_requests 
ADD COLUMN IF NOT EXISTS requested_title TEXT,
ADD COLUMN IF NOT EXISTS requested_author TEXT,
ADD COLUMN IF NOT EXISTS requested_isbn TEXT,
ADD COLUMN IF NOT EXISTS requested_description TEXT;

-- >>> FILE: 20250804100943_fb77c36c-b677-44e5-abbe-729fa43abbbc.sql
-- Fix the book_issues table foreign key relationships
-- Add proper foreign key constraints to ensure data integrity

-- Add foreign key constraint for book_id in book_issues table
ALTER TABLE public.book_issues 
ADD CONSTRAINT book_issues_book_id_fkey 
FOREIGN KEY (book_id) REFERENCES public.books(id) ON DELETE SET NULL;

-- Add foreign key constraint for user_id in book_issues table
ALTER TABLE public.book_issues 
ADD CONSTRAINT book_issues_user_id_fkey 
FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

-- >>> FILE: 20250808034414_77dfb090-8850-48b8-b200-f840b99aab52.sql
-- Create a policy that allows students to view other students' basic information for leaderboards
CREATE POLICY "Students can view other students for leaderboards" 
ON public.profiles 
FOR SELECT 
USING (
  role = 'student' 
  AND is_approved = true 
  AND (
    auth.uid() = id 
    OR EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = auth.uid() 
      AND role = 'student' 
      AND is_approved = true
    )
  )
);

-- >>> FILE: 20250912055342_d79f9053-4ccb-49f8-80fa-326823e8819f.sql
-- Fix RLS policy recursion issue for profiles table
-- Drop existing problematic policies
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Students can view each other's profiles" ON public.profiles;

-- Create simple, non-recursive policies
CREATE POLICY "Users can view their own profile" 
ON public.profiles 
FOR SELECT 
USING (auth.uid() = id);

CREATE POLICY "Users can update their own profile" 
ON public.profiles 
FOR UPDATE 
USING (auth.uid() = id);

CREATE POLICY "Students can view approved profiles for leaderboard" 
ON public.profiles 
FOR SELECT 
USING (is_approved = true AND role = 'student');

-- >>> FILE: 20250912055720_d64d9085-c8bd-4404-83fe-d7f71f500e93.sql
-- Fix the remaining recursive policy issue
-- Drop all existing policies that could cause recursion
DROP POLICY IF EXISTS "Students can view other students for leaderboards" ON public.profiles;

-- Create a simple policy that allows students to view approved student profiles
-- without any recursive table queries
CREATE POLICY "Students can view approved profiles" 
ON public.profiles 
FOR SELECT 
USING (
  -- Users can always view their own profile
  auth.uid() = id 
  OR 
  -- Or if they are a student, they can view other approved students
  (
    is_approved = true 
    AND role = 'student' 
    AND EXISTS (
      SELECT 1 FROM auth.users 
      WHERE auth.users.id = auth.uid()
    )
  )
);

-- >>> FILE: 20250912055806_cf727503-a98c-4fb6-97f3-9d9a38784dfd.sql
-- Remove all complex policies that could cause recursion
DROP POLICY IF EXISTS "Students can view approved profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can update all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can view all profiles" ON public.profiles;

-- Create simple, non-recursive policies
-- Users can always view and update their own profile
CREATE POLICY "Users can view own profile" 
ON public.profiles 
FOR SELECT 
USING (auth.uid() = id);

CREATE POLICY "Users can update own profile" 
ON public.profiles 
FOR UPDATE 
USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile" 
ON public.profiles 
FOR INSERT 
WITH CHECK (auth.uid() = id);

-- Allow viewing of approved profiles for public features (no role-based restrictions)
CREATE POLICY "Public can view approved profiles" 
ON public.profiles 
FOR SELECT 
USING (is_approved = true);

-- >>> FILE: 20250912055852_b052ebc9-6a00-49d1-bdde-cebeead55acc.sql
-- Drop ALL existing policies on profiles table
DROP POLICY IF EXISTS "Users can view their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
DROP POLICY IF EXISTS "Students can view approved profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can update all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Admins can view all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Public can view approved profiles" ON public.profiles;

-- Create clean, simple policies
CREATE POLICY "view_own_profile" 
ON public.profiles 
FOR SELECT 
USING (auth.uid() = id);

CREATE POLICY "update_own_profile" 
ON public.profiles 
FOR UPDATE 
USING (auth.uid() = id);

CREATE POLICY "insert_own_profile" 
ON public.profiles 
FOR INSERT 
WITH CHECK (auth.uid() = id);

CREATE POLICY "view_approved_profiles" 
ON public.profiles 
FOR SELECT 
USING (is_approved = true);

-- >>> FILE: 20250914054622_ec91ace9-0896-4ebc-a74e-7d85f31452e9.sql
-- Fix security issue: Restrict profile access and create safe leaderboard view

-- First, drop the overly permissive policies
DROP POLICY IF EXISTS "Students can view approved profiles for leaderboard" ON public.profiles;
DROP POLICY IF EXISTS "view_approved_profiles" ON public.profiles;

-- Create a secure leaderboard view that only exposes non-sensitive data
CREATE OR REPLACE VIEW public.leaderboard_profiles AS
SELECT 
    id,
    first_name,
    student_class,
    points,
    is_approved,
    role
FROM public.profiles 
WHERE is_approved = true AND role = 'student';

-- Enable RLS on the view
ALTER VIEW public.leaderboard_profiles SET (security_barrier = true);

-- Create restrictive policies for the leaderboard view
CREATE POLICY "Anyone can view leaderboard data" 
ON public.leaderboard_profiles 
FOR SELECT 
TO authenticated 
USING (true);

-- Create policy for admins and teachers to view full profiles for management purposes
CREATE POLICY "Staff can view student profiles for management" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM public.profiles staff 
        WHERE staff.id = auth.uid() 
        AND staff.role IN ('admin', 'teacher') 
        AND staff.is_approved = true
    )
);

-- Allow students to view only their classmates' basic info for class rankings
CREATE POLICY "Students can view classmates basic info" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM public.profiles viewer 
        WHERE viewer.id = auth.uid() 
        AND viewer.role = 'student' 
        AND viewer.is_approved = true
        AND viewer.student_class = public.profiles.student_class
    )
    AND public.profiles.is_approved = true 
    AND public.profiles.role = 'student'
);

-- >>> FILE: 20250914054701_58a9612f-1841-4573-8212-e602ffd3fe3a.sql
-- Fix security issue: Restrict profile access and create safe leaderboard function

-- First, drop the overly permissive policies
DROP POLICY IF EXISTS "Students can view approved profiles for leaderboard" ON public.profiles;
DROP POLICY IF EXISTS "view_approved_profiles" ON public.profiles;

-- Create a secure function to get leaderboard data that only exposes non-sensitive information
CREATE OR REPLACE FUNCTION public.get_leaderboard_data(class_filter text DEFAULT NULL)
RETURNS TABLE (
    id uuid,
    first_name text,
    student_class text,
    points integer
) 
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id,
        p.first_name,
        p.student_class,
        p.points
    FROM public.profiles p
    WHERE p.is_approved = true 
    AND p.role = 'student'
    AND (class_filter IS NULL OR p.student_class = class_filter)
    ORDER BY p.points DESC;
END;
$$;

-- Create policy for admins and teachers to view full profiles for management purposes
CREATE POLICY "Staff can view student profiles for management" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (
    get_current_user_role() IN ('admin', 'teacher')
);

-- Allow students to view only their classmates' basic info (first name, class, points) for class rankings
-- This is more restrictive than before - no email, phone, etc.
CREATE POLICY "Students can view basic classmate info" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM public.profiles viewer 
        WHERE viewer.id = auth.uid() 
        AND viewer.role = 'student' 
        AND viewer.is_approved = true
        AND viewer.student_class = public.profiles.student_class
    )
    AND public.profiles.is_approved = true 
    AND public.profiles.role = 'student'
);

-- >>> FILE: 20250914055044_c9dfe875-3af6-4747-b837-b1a4df4dab13.sql
-- Fix infinite recursion in RLS policies by using security definer functions

-- First, drop the problematic policies
DROP POLICY IF EXISTS "Students can view basic classmate info" ON public.profiles;
DROP POLICY IF EXISTS "Staff can view student profiles for management" ON public.profiles;

-- Create a security definer function to check if user is staff
CREATE OR REPLACE FUNCTION public.is_user_staff()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.profiles 
    WHERE id = auth.uid() 
    AND role IN ('admin', 'teacher') 
    AND is_approved = true
  );
END;
$$;

-- Create a security definer function to check if user can view classmate
CREATE OR REPLACE FUNCTION public.can_view_classmate(target_user_id uuid, target_class text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  viewer_class text;
BEGIN
  -- Get viewer's class
  SELECT student_class INTO viewer_class 
  FROM public.profiles 
  WHERE id = auth.uid() 
  AND role = 'student' 
  AND is_approved = true;
  
  -- Return true if same class and target is approved student
  RETURN viewer_class IS NOT NULL 
    AND viewer_class = target_class
    AND EXISTS (
      SELECT 1 FROM public.profiles 
      WHERE id = target_user_id 
      AND role = 'student' 
      AND is_approved = true
    );
END;
$$;

-- Create new safe policies using the functions
CREATE POLICY "Staff can view student profiles" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (is_user_staff());

CREATE POLICY "Students can view approved classmates" 
ON public.profiles 
FOR SELECT 
TO authenticated
USING (
  role = 'student' 
  AND is_approved = true 
  AND can_view_classmate(id, student_class)
);

-- >>> FILE: 20250915105910_eeb66255-7adf-4f62-8012-f1e4fc80f7d8.sql
-- Fix admin permissions and foreign key issues

-- Create proper foreign key between book_requests and profiles
ALTER TABLE public.book_requests 
ADD CONSTRAINT fk_book_requests_user_id 
FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

-- Allow admins to update all student profiles (for points awarding)
CREATE POLICY "Admins can manage all student profiles" 
ON public.profiles 
FOR UPDATE 
TO authenticated
USING (
  get_current_user_role() = 'admin'
);

-- >>> FILE: 20250915110501_c98aa285-6222-4ba1-83be-e7434ba97e96.sql
-- Create triggers to automatically update challenge progress

-- First, create a trigger for reading history completion
CREATE OR REPLACE FUNCTION public.update_challenge_progress_on_reading()
RETURNS TRIGGER AS $$
BEGIN
  -- Update progress for books_read type challenges
  PERFORM update_challenge_progress(NEW.user_id, 'books_read', 1);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Create trigger for quiz completion  
CREATE OR REPLACE FUNCTION public.update_challenge_progress_on_quiz()
RETURNS TRIGGER AS $$
BEGIN
  -- Update progress for quiz_completed type challenges
  PERFORM update_challenge_progress(NEW.user_id, 'quiz_completed', 1);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Add triggers to tables
DROP TRIGGER IF EXISTS trigger_reading_challenge_progress ON public.reading_history;
CREATE TRIGGER trigger_reading_challenge_progress
  AFTER INSERT ON public.reading_history
  FOR EACH ROW
  EXECUTE FUNCTION public.update_challenge_progress_on_reading();

DROP TRIGGER IF EXISTS trigger_quiz_challenge_progress ON public.quiz_results;  
CREATE TRIGGER trigger_quiz_challenge_progress
  AFTER INSERT ON public.quiz_results
  FOR EACH ROW
  EXECUTE FUNCTION public.update_challenge_progress_on_quiz();

-- Fix existing challenge progress that should be completed
UPDATE public.challenge_progress 
SET 
  is_completed = true,
  completed_at = COALESCE(completed_at, now())
WHERE 
  current_progress >= (
    SELECT target_value 
    FROM public.challenges 
    WHERE challenges.id = challenge_progress.challenge_id
  )
  AND is_completed = false;

-- >>> FILE: 20250916102032_2e69d470-fffd-4475-9296-b7f24514a662.sql
-- Add claim functionality to challenge progress
ALTER TABLE public.challenge_progress 
ADD COLUMN is_claimed BOOLEAN DEFAULT false;

-- Update existing completed challenges to be unclaimed (so users can claim them)
UPDATE public.challenge_progress 
SET is_claimed = false 
WHERE is_completed = true;

-- >>> FILE: 20260408145913_01533835-f7b4-4957-a090-7061467d58b2.sql

-- 1. Profiles table
CREATE TABLE public.profiles (
  id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  first_name TEXT,
  last_name TEXT,
  email TEXT,
  role TEXT NOT NULL DEFAULT 'student',
  student_class TEXT,
  roll_number TEXT,
  admission_number TEXT,
  username TEXT UNIQUE,
  phone TEXT UNIQUE,
  points INTEGER NOT NULL DEFAULT 0,
  is_approved BOOLEAN NOT NULL DEFAULT false,
  approved_at TIMESTAMP WITH TIME ZONE,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 2. Books table
CREATE TABLE public.books (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  author TEXT NOT NULL,
  isbn TEXT,
  category TEXT,
  description TEXT,
  cover_url TEXT,
  total_copies INTEGER NOT NULL DEFAULT 1,
  available_copies INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 3. Book issues table
CREATE TABLE public.book_issues (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  book_id UUID NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
  due_date DATE NOT NULL,
  return_date DATE,
  status TEXT NOT NULL DEFAULT 'issued',
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 4. Book requests table
CREATE TABLE public.book_requests (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  book_id UUID REFERENCES public.books(id) ON DELETE SET NULL,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  requested_title TEXT,
  requested_author TEXT,
  requested_isbn TEXT,
  requested_description TEXT,
  status TEXT NOT NULL DEFAULT 'pending',
  admin_notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 5. Levels table
CREATE TABLE public.levels (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  level_number INTEGER NOT NULL UNIQUE,
  name TEXT NOT NULL,
  min_points INTEGER NOT NULL DEFAULT 0,
  max_points INTEGER,
  icon_name TEXT NOT NULL DEFAULT 'star',
  color TEXT NOT NULL DEFAULT '#3b82f6',
  description TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 6. Challenges table
CREATE TABLE public.challenges (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'books_read',
  target_value INTEGER NOT NULL DEFAULT 1,
  reward_points INTEGER NOT NULL DEFAULT 10,
  deadline TIMESTAMP WITH TIME ZONE,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 7. Challenge progress table
CREATE TABLE public.challenge_progress (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  challenge_id UUID NOT NULL REFERENCES public.challenges(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  current_progress INTEGER NOT NULL DEFAULT 0,
  is_completed BOOLEAN NOT NULL DEFAULT false,
  completed_at TIMESTAMP WITH TIME ZONE,
  points_earned INTEGER NOT NULL DEFAULT 0,
  is_claimed BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(challenge_id, user_id)
);

-- 8. Quizzes table
CREATE TABLE public.quizzes (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  subject TEXT NOT NULL DEFAULT 'general',
  difficulty TEXT NOT NULL DEFAULT 'medium',
  questions JSONB NOT NULL DEFAULT '[]'::jsonb,
  time_limit INTEGER NOT NULL DEFAULT 30,
  points_reward INTEGER NOT NULL DEFAULT 10,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 9. Quiz results table
CREATE TABLE public.quiz_results (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  quiz_id UUID NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  score INTEGER NOT NULL DEFAULT 0,
  points_earned INTEGER NOT NULL DEFAULT 0,
  answers JSONB,
  completed_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 10. Reading history table
CREATE TABLE public.reading_history (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  book_title TEXT NOT NULL,
  book_author TEXT NOT NULL,
  completed_date DATE NOT NULL DEFAULT CURRENT_DATE,
  rating INTEGER DEFAULT 5,
  points_earned INTEGER NOT NULL DEFAULT 0,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- 11. User roles table for admin security
CREATE TYPE public.app_role AS ENUM ('admin', 'moderator', 'user');

CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  role app_role NOT NULL,
  UNIQUE (user_id, role)
);

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

-- Security definer function for role checks
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role
  )
$$;

-- Security definer function to get user role from profiles (avoids RLS recursion)
CREATE OR REPLACE FUNCTION public.get_profile_role(_user_id UUID)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE id = _user_id
$$;

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.levels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.challenge_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reading_history ENABLE ROW LEVEL SECURITY;

-- RLS Policies

-- Profiles: users can read all approved profiles, update own
CREATE POLICY "Anyone can view profiles" ON public.profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE TO authenticated USING (id = auth.uid());
CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT TO authenticated WITH CHECK (id = auth.uid());
CREATE POLICY "Admins can update any profile" ON public.profiles FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can delete profiles" ON public.profiles FOR DELETE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Books: everyone can read, admins can manage
CREATE POLICY "Anyone can view books" ON public.books FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins can insert books" ON public.books FOR INSERT TO authenticated WITH CHECK (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can update books" ON public.books FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can delete books" ON public.books FOR DELETE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Book issues: users see own, admins see all
CREATE POLICY "Users can view own issues" ON public.book_issues FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can insert issues" ON public.book_issues FOR INSERT TO authenticated WITH CHECK (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can update issues" ON public.book_issues FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Book requests: users see own, admins see all
CREATE POLICY "Users can view own requests" ON public.book_requests FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Users can insert requests" ON public.book_requests FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Admins can update requests" ON public.book_requests FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Levels: everyone can read, admins can manage
CREATE POLICY "Anyone can view levels" ON public.levels FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins can insert levels" ON public.levels FOR INSERT TO authenticated WITH CHECK (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can update levels" ON public.levels FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can delete levels" ON public.levels FOR DELETE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Challenges: everyone can read, admins can manage
CREATE POLICY "Anyone can view challenges" ON public.challenges FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins can insert challenges" ON public.challenges FOR INSERT TO authenticated WITH CHECK (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can update challenges" ON public.challenges FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can delete challenges" ON public.challenges FOR DELETE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Challenge progress: users see own, admins see all
CREATE POLICY "Users can view own progress" ON public.challenge_progress FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Users can insert own progress" ON public.challenge_progress FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can update own progress" ON public.challenge_progress FOR UPDATE TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');

-- Quizzes: everyone can read active, admins can manage
CREATE POLICY "Anyone can view quizzes" ON public.quizzes FOR SELECT TO authenticated USING (true);
CREATE POLICY "Admins can insert quizzes" ON public.quizzes FOR INSERT TO authenticated WITH CHECK (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can update quizzes" ON public.quizzes FOR UPDATE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Admins can delete quizzes" ON public.quizzes FOR DELETE TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Quiz results: users see own, admins see all
CREATE POLICY "Users can view own results" ON public.quiz_results FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Users can insert own results" ON public.quiz_results FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

-- Reading history: users see own, admins see all
CREATE POLICY "Users can view own history" ON public.reading_history FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');
CREATE POLICY "Users can insert own history" ON public.reading_history FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can update own history" ON public.reading_history FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "Users can delete own history" ON public.reading_history FOR DELETE TO authenticated USING (user_id = auth.uid());

-- Database functions

-- get_user_level function
CREATE OR REPLACE FUNCTION public.get_user_level(user_points INTEGER)
RETURNS TABLE(
  level_number INTEGER,
  name TEXT,
  min_points INTEGER,
  max_points INTEGER,
  icon_name TEXT,
  color TEXT,
  description TEXT,
  progress_to_next NUMERIC,
  points_to_next INTEGER
)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  current_level RECORD;
  next_level RECORD;
BEGIN
  SELECT l.* INTO current_level FROM public.levels l
    WHERE l.min_points <= user_points
    ORDER BY l.min_points DESC LIMIT 1;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  SELECT l.* INTO next_level FROM public.levels l
    WHERE l.level_number = current_level.level_number + 1;

  RETURN QUERY SELECT
    current_level.level_number,
    current_level.name,
    current_level.min_points,
    current_level.max_points,
    current_level.icon_name,
    current_level.color,
    current_level.description,
    CASE
      WHEN next_level IS NULL THEN 100::NUMERIC
      ELSE ROUND(((user_points - current_level.min_points)::NUMERIC / NULLIF(next_level.min_points - current_level.min_points, 0)) * 100, 1)
    END,
    CASE
      WHEN next_level IS NULL THEN 0
      ELSE next_level.min_points - user_points
    END;
END;
$$;

-- get_user_class_rank function
CREATE OR REPLACE FUNCTION public.get_user_class_rank(user_class TEXT, user_points INTEGER)
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
  SELECT COUNT(*)::INTEGER + 1
  FROM public.profiles
  WHERE student_class = user_class
    AND is_approved = true
    AND points > user_points;
$$;

-- find_user_by_identifier function (for login)
CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier TEXT)
RETURNS TABLE(id UUID, email TEXT, is_approved BOOLEAN)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.email, p.is_approved
  FROM public.profiles p
  WHERE p.email = identifier
    OR p.username = identifier
    OR p.phone = identifier
  LIMIT 1;
$$;

-- get_leaderboard_data function
CREATE OR REPLACE FUNCTION public.get_leaderboard_data(class_filter TEXT DEFAULT NULL)
RETURNS TABLE(id UUID, first_name TEXT, student_class TEXT, points INTEGER)
LANGUAGE sql
STABLE
AS $$
  SELECT p.id, p.first_name, p.student_class, p.points
  FROM public.profiles p
  WHERE p.role = 'student'
    AND p.is_approved = true
    AND (class_filter IS NULL OR p.student_class = class_filter)
  ORDER BY p.points DESC;
$$;

-- Admin stats functions
CREATE OR REPLACE FUNCTION public.get_active_users_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
  SELECT COUNT(*)::INTEGER FROM public.profiles WHERE is_approved = true;
$$;

CREATE OR REPLACE FUNCTION public.get_total_books_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
  SELECT COUNT(*)::INTEGER FROM public.books;
$$;

CREATE OR REPLACE FUNCTION public.get_books_issued_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
  SELECT COUNT(*)::INTEGER FROM public.book_issues WHERE status = 'issued';
$$;

CREATE OR REPLACE FUNCTION public.get_active_quizzes_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
  SELECT COUNT(*)::INTEGER FROM public.quizzes WHERE is_active = true;
$$;

-- Trigger to create profile on user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, first_name, last_name, role, student_class, roll_number, admission_number, username, phone)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'first_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'last_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'role', 'student'),
    NEW.raw_user_meta_data->>'student_class',
    NEW.raw_user_meta_data->>'roll_number',
    NEW.raw_user_meta_data->>'admission_number',
    NEW.raw_user_meta_data->>'username',
    NEW.raw_user_meta_data->>'phone'
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- Insert default levels
INSERT INTO public.levels (level_number, name, min_points, max_points, icon_name, color, description) VALUES
  (1, 'Beginner Reader', 0, 99, 'book-open', '#6b7280', 'Just starting your reading journey'),
  (2, 'Page Turner', 100, 249, 'search', '#10b981', 'Developing a reading habit'),
  (3, 'Bookworm', 250, 499, 'compass', '#3b82f6', 'A dedicated reader'),
  (4, 'Scholar', 500, 999, 'graduation-cap', '#8b5cf6', 'Knowledge seeker'),
  (5, 'Master Reader', 1000, 1999, 'award', '#f59e0b', 'Expert level reader'),
  (6, 'Library Champion', 2000, NULL, 'crown', '#ef4444', 'The ultimate reading champion');


-- >>> FILE: 20260408150029_f45dd83f-b9b8-41d7-831e-1dd09671ec42.sql

-- Add approved_by column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS approved_by UUID REFERENCES auth.users(id);

-- Add RLS policy on user_roles
CREATE POLICY "Admins can manage roles" ON public.user_roles FOR ALL TO authenticated USING (public.has_role(auth.uid(), 'admin'));
CREATE POLICY "Users can view own roles" ON public.user_roles FOR SELECT TO authenticated USING (user_id = auth.uid());

-- Fix search_path on functions
CREATE OR REPLACE FUNCTION public.get_user_level(user_points INTEGER)
RETURNS TABLE(
  level_number INTEGER,
  name TEXT,
  min_points INTEGER,
  max_points INTEGER,
  icon_name TEXT,
  color TEXT,
  description TEXT,
  progress_to_next NUMERIC,
  points_to_next INTEGER
)
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  current_level RECORD;
  next_level RECORD;
BEGIN
  SELECT l.* INTO current_level FROM public.levels l
    WHERE l.min_points <= user_points
    ORDER BY l.min_points DESC LIMIT 1;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  SELECT l.* INTO next_level FROM public.levels l
    WHERE l.level_number = current_level.level_number + 1;

  RETURN QUERY SELECT
    current_level.level_number,
    current_level.name,
    current_level.min_points,
    current_level.max_points,
    current_level.icon_name,
    current_level.color,
    current_level.description,
    CASE
      WHEN next_level IS NULL THEN 100::NUMERIC
      ELSE ROUND(((user_points - current_level.min_points)::NUMERIC / NULLIF(next_level.min_points - current_level.min_points, 0)) * 100, 1)
    END,
    CASE
      WHEN next_level IS NULL THEN 0
      ELSE next_level.min_points - user_points
    END;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_user_class_rank(user_class TEXT, user_points INTEGER)
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER + 1
  FROM public.profiles
  WHERE student_class = user_class
    AND is_approved = true
    AND points > user_points;
$$;

CREATE OR REPLACE FUNCTION public.get_leaderboard_data(class_filter TEXT DEFAULT NULL)
RETURNS TABLE(id UUID, first_name TEXT, student_class TEXT, points INTEGER)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.student_class, p.points
  FROM public.profiles p
  WHERE p.role = 'student'
    AND p.is_approved = true
    AND (class_filter IS NULL OR p.student_class = class_filter)
  ORDER BY p.points DESC;
$$;

CREATE OR REPLACE FUNCTION public.get_active_users_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.profiles WHERE is_approved = true;
$$;

CREATE OR REPLACE FUNCTION public.get_total_books_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.books;
$$;

CREATE OR REPLACE FUNCTION public.get_books_issued_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.book_issues WHERE status = 'issued';
$$;

CREATE OR REPLACE FUNCTION public.get_active_quizzes_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.quizzes WHERE is_active = true;
$$;


-- >>> FILE: 20260409052324_f1dc94b4-2a1e-4a05-8cce-a40d8e49d17d.sql

-- Add DELETE policy for book_requests so admins can delete
CREATE POLICY "Admins can delete requests"
ON public.book_requests FOR DELETE
TO authenticated
USING (get_profile_role(auth.uid()) = 'admin');

-- Create login_streaks table
CREATE TABLE public.login_streaks (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL UNIQUE,
  current_streak INTEGER NOT NULL DEFAULT 0,
  longest_streak INTEGER NOT NULL DEFAULT 0,
  last_login_date DATE,
  total_login_days INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

ALTER TABLE public.login_streaks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own streaks"
ON public.login_streaks FOR SELECT
TO authenticated
USING (user_id = auth.uid() OR get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Users can insert own streaks"
ON public.login_streaks FOR INSERT
TO authenticated
WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can update own streaks"
ON public.login_streaks FOR UPDATE
TO authenticated
USING (user_id = auth.uid());

-- Function to record a login and update streak
CREATE OR REPLACE FUNCTION public.record_login_streak(p_user_id UUID)
RETURNS TABLE(current_streak INTEGER, longest_streak INTEGER, total_login_days INTEGER)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_last_login DATE;
  v_today DATE := CURRENT_DATE;
  v_current_streak INTEGER;
  v_longest_streak INTEGER;
  v_total_days INTEGER;
BEGIN
  -- Get existing streak data
  SELECT ls.last_login_date, ls.current_streak, ls.longest_streak, ls.total_login_days
  INTO v_last_login, v_current_streak, v_longest_streak, v_total_days
  FROM public.login_streaks ls
  WHERE ls.user_id = p_user_id;

  IF NOT FOUND THEN
    -- First login ever
    INSERT INTO public.login_streaks (user_id, current_streak, longest_streak, last_login_date, total_login_days)
    VALUES (p_user_id, 1, 1, v_today, 1);
    RETURN QUERY SELECT 1, 1, 1;
    RETURN;
  END IF;

  -- Already logged in today
  IF v_last_login = v_today THEN
    RETURN QUERY SELECT v_current_streak, v_longest_streak, v_total_days;
    RETURN;
  END IF;

  -- Check if consecutive day
  IF v_last_login = v_today - 1 THEN
    v_current_streak := v_current_streak + 1;
  ELSE
    v_current_streak := 1;
  END IF;

  IF v_current_streak > v_longest_streak THEN
    v_longest_streak := v_current_streak;
  END IF;

  v_total_days := v_total_days + 1;

  UPDATE public.login_streaks
  SET current_streak = v_current_streak,
      longest_streak = v_longest_streak,
      last_login_date = v_today,
      total_login_days = v_total_days,
      updated_at = now()
  WHERE login_streaks.user_id = p_user_id;

  RETURN QUERY SELECT v_current_streak, v_longest_streak, v_total_days;
END;
$$;


-- >>> FILE: 20260414155931_346945be-1e12-4cf6-b479-6ae829469ebb.sql

CREATE TABLE public.notifications (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'info',
  target_user_id UUID,
  sent_by UUID NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admins can insert notifications"
ON public.notifications FOR INSERT
TO authenticated
WITH CHECK (get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can delete notifications"
ON public.notifications FOR DELETE
TO authenticated
USING (get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Users can view their notifications"
ON public.notifications FOR SELECT
TO authenticated
USING (
  target_user_id = auth.uid() 
  OR target_user_id IS NULL 
  OR get_profile_role(auth.uid()) = 'admin'
);

CREATE POLICY "Users can mark notifications as read"
ON public.notifications FOR UPDATE
TO authenticated
USING (target_user_id = auth.uid() OR target_user_id IS NULL)
WITH CHECK (target_user_id = auth.uid() OR target_user_id IS NULL);


-- >>> FILE: 20260506095424_3b77d9e9-7ce9-43d1-a1f7-785592927e9d.sql

-- 1) Profiles: drop overly broad SELECT policy and replace with owner/admin-only
DROP POLICY IF EXISTS "Anyone can view profiles" ON public.profiles;
DROP POLICY IF EXISTS "Students can view approved classmates" ON public.profiles;
DROP POLICY IF EXISTS "Students can view classmates" ON public.profiles;

CREATE POLICY "Users can view own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');

-- 2) Quiz results: restrict to owner, quiz creator, or admin
DROP POLICY IF EXISTS "Users can view own results" ON public.quiz_results;
DROP POLICY IF EXISTS "Teachers can view all quiz results" ON public.quiz_results;

CREATE POLICY "Users can view relevant quiz results"
ON public.quiz_results
FOR SELECT
TO authenticated
USING (
  user_id = auth.uid()
  OR public.get_profile_role(auth.uid()) = 'admin'
  OR EXISTS (
    SELECT 1 FROM public.quizzes q
    WHERE q.id = quiz_results.quiz_id AND q.created_by = auth.uid()
  )
);


-- >>> FILE: 20260506100559_f254cd77-6a83-4349-82fa-2da937534b6a.sql

-- Notes table
CREATE TABLE public.notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  title TEXT NOT NULL DEFAULT 'Untitled',
  content TEXT NOT NULL DEFAULT '',
  color TEXT NOT NULL DEFAULT 'yellow',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users view own notes" ON public.notes FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "Users insert own notes" ON public.notes FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users update own notes" ON public.notes FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "Users delete own notes" ON public.notes FOR DELETE TO authenticated USING (user_id = auth.uid());

-- Posts table
CREATE TABLE public.posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone view posts" ON public.posts FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users create own posts" ON public.posts FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users edit own posts" ON public.posts FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "Users/admins delete posts" ON public.posts FOR DELETE TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');

-- Post likes
CREATE TABLE public.post_likes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id UUID NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone view likes" ON public.post_likes FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users like" ON public.post_likes FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users unlike" ON public.post_likes FOR DELETE TO authenticated USING (user_id = auth.uid());

-- Post comments
CREATE TABLE public.post_comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id UUID NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.post_comments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone view comments" ON public.post_comments FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users add own comments" ON public.post_comments FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users edit own comments" ON public.post_comments FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "Users/admins delete comments" ON public.post_comments FOR DELETE TO authenticated USING (user_id = auth.uid() OR public.get_profile_role(auth.uid()) = 'admin');

-- Triggers for updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$;
CREATE TRIGGER notes_set_updated_at BEFORE UPDATE ON public.notes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER posts_set_updated_at BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


-- >>> FILE: 20260507090613_1f99fec6-f390-4413-a695-3b3e42845e44.sql
-- Study materials table
CREATE TABLE public.study_materials (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  subject TEXT,
  student_class TEXT,
  file_url TEXT NOT NULL,
  file_name TEXT,
  file_type TEXT,
  uploaded_by UUID NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.study_materials ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone authenticated can view study materials"
ON public.study_materials FOR SELECT TO authenticated USING (true);

CREATE POLICY "Admins can insert study materials"
ON public.study_materials FOR INSERT TO authenticated
WITH CHECK (get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can update study materials"
ON public.study_materials FOR UPDATE TO authenticated
USING (get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can delete study materials"
ON public.study_materials FOR DELETE TO authenticated
USING (get_profile_role(auth.uid()) = 'admin');

CREATE TRIGGER update_study_materials_updated_at
BEFORE UPDATE ON public.study_materials
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Storage bucket for study materials
INSERT INTO storage.buckets (id, name, public)
VALUES ('study-materials', 'study-materials', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Anyone can view study material files"
ON storage.objects FOR SELECT
USING (bucket_id = 'study-materials');

CREATE POLICY "Admins can upload study material files"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can update study material files"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can delete study material files"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) = 'admin');

-- >>> FILE: 20260630064231_b1deb9c4-7f6b-4b1e-8cc4-a6dff76a3775.sql

-- helper
CREATE OR REPLACE FUNCTION public.is_staff_or_admin(_uid uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = _uid AND role IN ('admin','staff','librarian')
  )
$$;

CREATE TABLE public.book_reservations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  note text,
  fulfilled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_reservations TO authenticated;
GRANT ALL ON public.book_reservations TO service_role;

ALTER TABLE public.book_reservations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "students see own reservations"
ON public.book_reservations FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE POLICY "students create own reservations"
ON public.book_reservations FOR INSERT TO authenticated
WITH CHECK (user_id = auth.uid());

CREATE POLICY "staff update reservations"
ON public.book_reservations FOR UPDATE TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE POLICY "owner or staff delete"
ON public.book_reservations FOR DELETE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE TRIGGER trg_book_reservations_updated
BEFORE UPDATE ON public.book_reservations
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX idx_book_reservations_book ON public.book_reservations(book_id);
CREATE INDEX idx_book_reservations_user ON public.book_reservations(user_id);
CREATE INDEX idx_book_reservations_status ON public.book_reservations(status);


-- >>> FILE: 20260630064330_e648bf89-8f47-40df-a9ce-76d961f53414.sql

CREATE POLICY "auth can view book covers"
ON storage.objects FOR SELECT TO authenticated
USING (bucket_id = 'book-covers');

CREATE POLICY "staff upload book covers"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'book-covers' AND public.is_staff_or_admin(auth.uid()));

CREATE POLICY "staff update book covers"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'book-covers' AND public.is_staff_or_admin(auth.uid()));

CREATE POLICY "staff delete book covers"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'book-covers' AND public.is_staff_or_admin(auth.uid()));


-- >>> FILE: 20260704133303_162d636c-efbd-4987-bc36-74d88cf525bd.sql
-- 1. Extend books
ALTER TABLE public.books
  ADD COLUMN IF NOT EXISTS language text DEFAULT 'English',
  ADD COLUMN IF NOT EXISTS subject text,
  ADD COLUMN IF NOT EXISTS class_level text,
  ADD COLUMN IF NOT EXISTS first_added_at timestamptz DEFAULT now();

-- 2. Extend book_issues
ALTER TABLE public.book_issues
  ADD COLUMN IF NOT EXISTS renewal_count integer NOT NULL DEFAULT 0;

-- 3. book_wishlist
CREATE TABLE IF NOT EXISTS public.book_wishlist (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id, book_id)
);
GRANT SELECT, INSERT, DELETE ON public.book_wishlist TO authenticated;
GRANT ALL ON public.book_wishlist TO service_role;
ALTER TABLE public.book_wishlist ENABLE ROW LEVEL SECURITY;
CREATE POLICY "wishlist own select" ON public.book_wishlist FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "wishlist own insert" ON public.book_wishlist FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());
CREATE POLICY "wishlist own delete" ON public.book_wishlist FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

-- 4. book_reviews
CREATE TABLE IF NOT EXISTS public.book_reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  rating integer NOT NULL CHECK (rating BETWEEN 1 AND 5),
  review_text text,
  is_hidden boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(book_id, user_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_reviews TO authenticated;
GRANT SELECT ON public.book_reviews TO anon;
GRANT ALL ON public.book_reviews TO service_role;
ALTER TABLE public.book_reviews ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reviews public select" ON public.book_reviews FOR SELECT
  USING (is_hidden = false OR user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "reviews own insert" ON public.book_reviews FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());
CREATE POLICY "reviews own update" ON public.book_reviews FOR UPDATE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
  WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "reviews own delete" ON public.book_reviews FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE TRIGGER trg_book_reviews_updated BEFORE UPDATE ON public.book_reviews
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 5. book_renewals
CREATE TABLE IF NOT EXISTS public.book_renewals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_issue_id uuid NOT NULL REFERENCES public.book_issues(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  requested_days integer NOT NULL DEFAULT 7 CHECK (requested_days BETWEEN 1 AND 30),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  student_note text,
  admin_note text,
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.book_renewals TO authenticated;
GRANT ALL ON public.book_renewals TO service_role;
ALTER TABLE public.book_renewals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "renewals own select" ON public.book_renewals FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "renewals own insert" ON public.book_renewals FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());
CREATE POLICY "renewals staff update" ON public.book_renewals FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE TRIGGER trg_book_renewals_updated BEFORE UPDATE ON public.book_renewals
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 6. library_events
CREATE TABLE IF NOT EXISTS public.library_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  event_date timestamptz NOT NULL,
  location text,
  capacity integer,
  is_published boolean NOT NULL DEFAULT true,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.library_events TO authenticated, anon;
GRANT INSERT, UPDATE, DELETE ON public.library_events TO authenticated;
GRANT ALL ON public.library_events TO service_role;
ALTER TABLE public.library_events ENABLE ROW LEVEL SECURITY;
CREATE POLICY "events public read" ON public.library_events FOR SELECT
  USING (is_published = true OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "events staff insert" ON public.library_events FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "events staff update" ON public.library_events FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "events staff delete" ON public.library_events FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));
CREATE TRIGGER trg_library_events_updated BEFORE UPDATE ON public.library_events
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 7. event_registrations
CREATE TABLE IF NOT EXISTS public.event_registrations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid NOT NULL REFERENCES public.library_events(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(event_id, user_id)
);
GRANT SELECT, INSERT, DELETE ON public.event_registrations TO authenticated;
GRANT ALL ON public.event_registrations TO service_role;
ALTER TABLE public.event_registrations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reg own select" ON public.event_registrations FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "reg own insert" ON public.event_registrations FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());
CREATE POLICY "reg own delete" ON public.event_registrations FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE INDEX IF NOT EXISTS idx_book_wishlist_user ON public.book_wishlist(user_id);
CREATE INDEX IF NOT EXISTS idx_book_wishlist_book ON public.book_wishlist(book_id);
CREATE INDEX IF NOT EXISTS idx_book_reviews_book ON public.book_reviews(book_id);
CREATE INDEX IF NOT EXISTS idx_book_renewals_issue ON public.book_renewals(book_issue_id);
CREATE INDEX IF NOT EXISTS idx_book_renewals_status ON public.book_renewals(status);
CREATE INDEX IF NOT EXISTS idx_event_reg_event ON public.event_registrations(event_id);
CREATE INDEX IF NOT EXISTS idx_library_events_date ON public.library_events(event_date);

-- >>> FILE: 20260704143000_library_upgrades.sql
-- 1. Extend book_issues with accession_number
ALTER TABLE public.book_issues
  ADD COLUMN IF NOT EXISTS accession_number text;

-- 2. Extend challenges with class_level
ALTER TABLE public.challenges
  ADD COLUMN IF NOT EXISTS class_level text;

-- 3. Create class_reading_lists table
CREATE TABLE IF NOT EXISTS public.class_reading_lists (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  class_level text NOT NULL,
  title text NOT NULL,
  description text,
  books jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.class_reading_lists TO authenticated;
GRANT ALL ON public.class_reading_lists TO service_role;
ALTER TABLE public.class_reading_lists ENABLE ROW LEVEL SECURITY;

CREATE POLICY "reading_lists select" ON public.class_reading_lists FOR SELECT TO authenticated
  USING (true);
CREATE POLICY "reading_lists staff insert" ON public.class_reading_lists FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "reading_lists staff update" ON public.class_reading_lists FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "reading_lists staff delete" ON public.class_reading_lists FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- 4. Create class_book_recommendations table
CREATE TABLE IF NOT EXISTS public.class_book_recommendations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  class_level text NOT NULL,
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  teacher_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(class_level, book_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.class_book_recommendations TO authenticated;
GRANT ALL ON public.class_book_recommendations TO service_role;
ALTER TABLE public.class_book_recommendations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "recs select" ON public.class_book_recommendations FOR SELECT TO authenticated
  USING (true);
CREATE POLICY "recs staff insert" ON public.class_book_recommendations FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "recs staff update" ON public.class_book_recommendations FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "recs staff delete" ON public.class_book_recommendations FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- 5. Create book_audit_logs table
CREATE TABLE IF NOT EXISTS public.book_audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  accession_number text,
  status text NOT NULL CHECK (status IN ('verified', 'missing', 'damaged', 'withdrawn')),
  verified_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  notes text,
  audited_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_audit_logs TO authenticated;
GRANT ALL ON public.book_audit_logs TO service_role;
ALTER TABLE public.book_audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "audits staff select" ON public.book_audit_logs FOR SELECT TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "audits staff insert" ON public.book_audit_logs FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- 6. Create monthly_reading_goals table
CREATE TABLE IF NOT EXISTS public.monthly_reading_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  month_year text NOT NULL,
  target_books integer NOT NULL CHECK (target_books > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id, month_year)
);

GRANT SELECT, INSERT, UPDATE ON public.monthly_reading_goals TO authenticated;
GRANT ALL ON public.monthly_reading_goals TO service_role;
ALTER TABLE public.monthly_reading_goals ENABLE ROW LEVEL SECURITY;

CREATE POLICY "goals own select" ON public.monthly_reading_goals FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "goals own insert" ON public.monthly_reading_goals FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());
CREATE POLICY "goals own update" ON public.monthly_reading_goals FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE INDEX IF NOT EXISTS idx_reading_lists_class ON public.class_reading_lists(class_level);
CREATE INDEX IF NOT EXISTS idx_recs_class ON public.class_book_recommendations(class_level);
CREATE INDEX IF NOT EXISTS idx_audit_book ON public.book_audit_logs(book_id);
CREATE INDEX IF NOT EXISTS idx_goals_user ON public.monthly_reading_goals(user_id);


-- >>> FILE: 20260705150132_100ed67d-95ee-4d5d-ae21-2d6d9f32cf18.sql

-- 1. Prevent self role escalation on profiles
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile"
ON public.profiles
FOR UPDATE
TO authenticated
USING (id = auth.uid())
WITH CHECK (
  id = auth.uid()
  AND role = (SELECT role FROM public.profiles WHERE id = auth.uid())
  AND is_approved = (SELECT is_approved FROM public.profiles WHERE id = auth.uid())
);

-- 2. Lock down SECURITY DEFINER function execute perms
REVOKE EXECUTE ON FUNCTION public.get_active_users_count() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_books_issued_count() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_active_quizzes_count() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_total_books_count() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_leaderboard_data(text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_user_level(integer) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.record_login_streak(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.find_user_by_identifier(text) FROM PUBLIC, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_profile_role(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon;

-- 3. Restrict study-materials bucket viewing to signed-in users only
DROP POLICY IF EXISTS "Anyone can view study material files" ON storage.objects;
CREATE POLICY "Authenticated users can view study material files"
ON storage.objects
FOR SELECT
TO authenticated
USING (bucket_id = 'study-materials');


-- >>> FILE: 20260705150339_e0495062-6c33-419a-8ebc-bf3f0d751104.sql

-- 1. accession_number columns
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS accession_number text;
ALTER TABLE public.book_issues ADD COLUMN IF NOT EXISTS accession_number text;

-- 2. challenges.class_level
ALTER TABLE public.challenges ADD COLUMN IF NOT EXISTS class_level text;

-- 3. book_audit_logs
CREATE TABLE IF NOT EXISTS public.book_audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  accession_number text,
  status text NOT NULL DEFAULT 'verified',
  notes text,
  verified_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  audited_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_audit_logs TO authenticated;
GRANT ALL ON public.book_audit_logs TO service_role;
ALTER TABLE public.book_audit_logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone signed-in can view audit logs" ON public.book_audit_logs
  FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff can insert audit logs" ON public.book_audit_logs
  FOR INSERT TO authenticated WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "Staff can update audit logs" ON public.book_audit_logs
  FOR UPDATE TO authenticated USING (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "Staff can delete audit logs" ON public.book_audit_logs
  FOR DELETE TO authenticated USING (public.is_staff_or_admin(auth.uid()));

-- 4. monthly_reading_goals
CREATE TABLE IF NOT EXISTS public.monthly_reading_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  month_year text NOT NULL,
  target_books integer NOT NULL DEFAULT 3,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, month_year)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.monthly_reading_goals TO authenticated;
GRANT ALL ON public.monthly_reading_goals TO service_role;
ALTER TABLE public.monthly_reading_goals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users manage own goals" ON public.monthly_reading_goals
  FOR ALL TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
  WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE TRIGGER trg_monthly_goals_updated
  BEFORE UPDATE ON public.monthly_reading_goals
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 5. class_book_recommendations
CREATE TABLE IF NOT EXISTS public.class_book_recommendations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  class_level text NOT NULL,
  book_id uuid NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
  teacher_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (class_level, book_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.class_book_recommendations TO authenticated;
GRANT ALL ON public.class_book_recommendations TO service_role;
ALTER TABLE public.class_book_recommendations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone signed-in can view class recs" ON public.class_book_recommendations
  FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff can manage class recs" ON public.class_book_recommendations
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- 6. class_reading_lists
CREATE TABLE IF NOT EXISTS public.class_reading_lists (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  class_level text NOT NULL,
  title text NOT NULL,
  description text,
  books jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.class_reading_lists TO authenticated;
GRANT ALL ON public.class_reading_lists TO service_role;
ALTER TABLE public.class_reading_lists ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone signed-in can view reading lists" ON public.class_reading_lists
  FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff can manage reading lists" ON public.class_reading_lists
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE TRIGGER trg_class_reading_lists_updated
  BEFORE UPDATE ON public.class_reading_lists
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


-- >>> FILE: 20260705150919_dfb21c2c-163d-4a2f-9da4-871fc52b9d86.sql

-- Restore EXECUTE for authenticated on functions required by RLS policies and dashboard queries.
-- These functions are SECURITY DEFINER and only expose non-sensitive derived data.
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_active_users_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_books_issued_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_active_quizzes_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_total_books_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_data(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_level(integer) TO authenticated;

-- Login-identifier lookup: also needs authenticated (users may retry while a stale session exists).
GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO authenticated;


-- >>> FILE: 20260705151422_9dd09905-7394-4d90-9ef0-b8fbcc508bdb.sql
-- Restore app-visible grants after function/table execute privileges were over-tightened.
-- No anonymous grants are added here.

GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.books TO authenticated;
GRANT ALL ON public.books TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_issues TO authenticated;
GRANT ALL ON public.book_issues TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_requests TO authenticated;
GRANT ALL ON public.book_requests TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_renewals TO authenticated;
GRANT ALL ON public.book_renewals TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_reservations TO authenticated;
GRANT ALL ON public.book_reservations TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.monthly_reading_goals TO authenticated;
GRANT ALL ON public.monthly_reading_goals TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.login_streaks TO authenticated;
GRANT ALL ON public.login_streaks TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_audit_logs TO authenticated;
GRANT ALL ON public.book_audit_logs TO service_role;

GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_total_books_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_active_users_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_books_issued_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_active_quizzes_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_level(integer) TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'book_issues_user_id_fkey'
      AND conrelid = 'public.book_issues'::regclass
  ) THEN
    ALTER TABLE public.book_issues
      ADD CONSTRAINT book_issues_user_id_fkey
      FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
  END IF;
END $$;

-- >>> FILE: 20260707032157_17349228-446f-4acb-aaa1-84cf42fdae5c.sql

-- 1) Restore EXECUTE grants (were revoked by earlier security migration)
GRANT EXECUTE ON FUNCTION public.get_active_users_count() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_total_books_count() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_books_issued_count() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_active_quizzes_count() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, app_role) TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_level(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_data(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated;

-- 2) Allow admission_number as login identifier
CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier text)
RETURNS TABLE(id uuid, email text, is_approved boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT p.id, p.email, p.is_approved
  FROM public.profiles p
  WHERE p.email = identifier
     OR p.username = identifier
     OR p.phone = identifier
     OR p.admission_number = identifier
  LIMIT 1;
$$;
GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;

-- 3) Add profiles FKs so PostgREST can embed profiles:user_id(...) on admin views
DO $$ BEGIN
  ALTER TABLE public.book_issues
    ADD CONSTRAINT book_issues_user_profile_fkey
    FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE public.book_reviews
    ADD CONSTRAINT book_reviews_user_profile_fkey
    FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE public.book_renewals
    ADD CONSTRAINT book_renewals_user_profile_fkey
    FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE public.book_audit_logs
    ADD CONSTRAINT book_audit_logs_verified_profile_fkey
    FOREIGN KEY (verified_by) REFERENCES public.profiles(id) ON DELETE SET NULL;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;


-- >>> FILE: 20260716135711_f7482b36-180a-4dd0-9e92-1396d0638167.sql

-- Restrict book_audit_logs SELECT to staff/admin
DROP POLICY IF EXISTS "Anyone signed-in can view audit logs" ON public.book_audit_logs;
CREATE POLICY "Staff and admin can view audit logs"
ON public.book_audit_logs FOR SELECT
TO authenticated
USING (public.is_staff_or_admin(auth.uid()));

-- Lock down SECURITY DEFINER function execution
-- find_user_by_identifier: used pre-auth on login screen; allow anon + authenticated
REVOKE EXECUTE ON FUNCTION public.find_user_by_identifier(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;

-- get_profile_role, has_role, is_staff_or_admin: used by RLS/authenticated flows
REVOKE EXECUTE ON FUNCTION public.get_profile_role(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated, service_role;

-- record_login_streak: called by signed-in students
REVOKE EXECUTE ON FUNCTION public.record_login_streak(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated, service_role;

-- handle_new_user: trigger function, no direct API callers
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;


-- >>> FILE: 20260716141551_7b01b032-2a57-4528-8346-664f17880677.sql

-- BADGES catalog
CREATE TABLE public.badges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  icon_name TEXT DEFAULT 'Award',
  color TEXT DEFAULT 'text-primary',
  points INTEGER NOT NULL DEFAULT 0,
  criteria_type TEXT,  -- 'points','books_read','quizzes_completed','login_streak','manual'
  criteria_value INTEGER DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.badges TO authenticated;
GRANT ALL ON public.badges TO service_role;
ALTER TABLE public.badges ENABLE ROW LEVEL SECURITY;
CREATE POLICY "view badges" ON public.badges FOR SELECT TO authenticated USING (true);
CREATE POLICY "staff manage badges" ON public.badges FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- BADGE AWARDS
CREATE TABLE public.badge_awards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  badge_id UUID NOT NULL REFERENCES public.badges(id) ON DELETE CASCADE,
  awarded_by UUID,
  award_type TEXT NOT NULL DEFAULT 'auto', -- 'auto' | 'manual'
  note TEXT,
  awarded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, badge_id)
);
GRANT SELECT, INSERT, DELETE ON public.badge_awards TO authenticated;
GRANT ALL ON public.badge_awards TO service_role;
ALTER TABLE public.badge_awards ENABLE ROW LEVEL SECURITY;
CREATE POLICY "view badge awards" ON public.badge_awards FOR SELECT TO authenticated USING (true);
CREATE POLICY "staff award badges" ON public.badge_awards FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "staff remove badges" ON public.badge_awards FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- FRIENDSHIPS (mutual follow)
CREATE TABLE public.friendships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id UUID NOT NULL,
  addressee_id UUID NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending', -- 'pending','accepted','rejected'
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (requester_id <> addressee_id),
  UNIQUE (requester_id, addressee_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friendships TO authenticated;
GRANT ALL ON public.friendships TO service_role;
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;
CREATE POLICY "view own friendships" ON public.friendships FOR SELECT TO authenticated
  USING (auth.uid() = requester_id OR auth.uid() = addressee_id);
CREATE POLICY "send friend request" ON public.friendships FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = requester_id AND status = 'pending');
CREATE POLICY "respond to request" ON public.friendships FOR UPDATE TO authenticated
  USING (auth.uid() = addressee_id OR auth.uid() = requester_id)
  WITH CHECK (auth.uid() = addressee_id OR auth.uid() = requester_id);
CREATE POLICY "remove own friendship" ON public.friendships FOR DELETE TO authenticated
  USING (auth.uid() = requester_id OR auth.uid() = addressee_id);

-- Seed a few default badges (safe if none exist)
INSERT INTO public.badges (name, description, icon_name, color, points, criteria_type, criteria_value) VALUES
  ('First Steps', 'Log in to the library for the first time', 'Sparkles', 'text-blue-500', 10, 'login_streak', 1),
  ('Bookworm', 'Read 5 books', 'BookOpen', 'text-green-600', 50, 'books_read', 5),
  ('Quiz Master', 'Complete 10 quizzes', 'Brain', 'text-purple-600', 75, 'quizzes_completed', 10),
  ('Streak Star', 'Maintain a 7 day login streak', 'Flame', 'text-orange-500', 100, 'login_streak', 7),
  ('Century Club', 'Earn 100 points', 'Trophy', 'text-yellow-500', 25, 'points', 100)
ON CONFLICT DO NOTHING;

-- Trigger to keep updated_at fresh
CREATE TRIGGER trg_badges_updated_at BEFORE UPDATE ON public.badges
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_friendships_updated_at BEFORE UPDATE ON public.friendships
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


-- >>> FILE: 20260717012738_82fdc7cc-4d23-4377-b721-45d4c8a6e685.sql

-- 1) Leaderboard: run as definer so RLS on profiles doesn't block it
ALTER FUNCTION public.get_leaderboard_data(text) SECURITY DEFINER;

-- 2) Fetch safe public profile fields for a list of users
CREATE OR REPLACE FUNCTION public.get_public_profiles(_ids uuid[])
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, points integer, role text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.points, p.role
  FROM public.profiles p
  WHERE p.id = ANY(_ids);
$$;

-- 3) Stats for the profile popover (books/quizzes/streaks)
CREATE OR REPLACE FUNCTION public.get_public_profile_stats(_id uuid)
RETURNS TABLE(books_read integer, quizzes integer, current_streak integer, longest_streak integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    (SELECT COUNT(*)::int FROM public.reading_history WHERE user_id = _id),
    (SELECT COUNT(*)::int FROM public.quiz_results
      WHERE user_id = _id AND answers ->> 'league' IS DISTINCT FROM 'true'),
    COALESCE((SELECT current_streak FROM public.login_streaks WHERE user_id = _id), 0),
    COALESCE((SELECT longest_streak FROM public.login_streaks WHERE user_id = _id), 0);
$$;

-- 4) Search other users by name/username (definer to bypass profile RLS)
CREATE OR REPLACE FUNCTION public.search_public_profiles(_q text, _exclude uuid)
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, role text, points integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.role, p.points
  FROM public.profiles p
  WHERE p.id <> _exclude
    AND p.is_approved = true
    AND (
      p.username ILIKE '%' || _q || '%'
      OR p.first_name ILIKE '%' || _q || '%'
      OR p.last_name ILIKE '%' || _q || '%'
    )
  ORDER BY p.first_name
  LIMIT 25;
$$;

REVOKE ALL ON FUNCTION public.get_public_profiles(uuid[]) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_public_profile_stats(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.search_public_profiles(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_public_profiles(uuid[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_public_profile_stats(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.search_public_profiles(text, uuid) TO authenticated;


-- >>> FILE: 20260718122316_6a1a7176-db60-440c-b42c-3625799ba86a.sql

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url text,
  ADD COLUMN IF NOT EXISTS bio text;

DROP FUNCTION IF EXISTS public.get_public_profiles(uuid[]);
CREATE FUNCTION public.get_public_profiles(_ids uuid[])
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, points integer, role text, avatar_url text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.points, p.role, p.avatar_url
  FROM public.profiles p WHERE p.id = ANY(_ids);
$$;
REVOKE ALL ON FUNCTION public.get_public_profiles(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_profiles(uuid[]) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_public_profile_full(_id uuid)
RETURNS TABLE(
  id uuid, first_name text, last_name text, username text,
  student_class text, role text, points integer,
  avatar_url text, bio text,
  friends_count integer, posts_count integer,
  followers_count integer, following_count integer
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT
    p.id, p.first_name, p.last_name, p.username,
    p.student_class, p.role, p.points, p.avatar_url, p.bio,
    (SELECT COUNT(*)::int FROM public.friendships f
      WHERE f.status = 'accepted' AND (f.requester_id = _id OR f.addressee_id = _id)),
    (SELECT COUNT(*)::int FROM public.posts WHERE user_id = _id),
    (SELECT COUNT(*)::int FROM public.friendships f
      WHERE f.status = 'accepted' AND (f.requester_id = _id OR f.addressee_id = _id)),
    (SELECT COUNT(*)::int FROM public.friendships f
      WHERE f.status = 'accepted' AND (f.requester_id = _id OR f.addressee_id = _id))
  FROM public.profiles p WHERE p.id = _id;
$$;
REVOKE ALL ON FUNCTION public.get_public_profile_full(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_profile_full(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_public_posts_by_user(_id uuid, _limit integer DEFAULT 20)
RETURNS TABLE(id uuid, title text, content text, created_at timestamptz, likes_count integer, comments_count integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.title, p.content, p.created_at,
    (SELECT COUNT(*)::int FROM public.post_likes WHERE post_id = p.id),
    (SELECT COUNT(*)::int FROM public.post_comments WHERE post_id = p.id)
  FROM public.posts p WHERE p.user_id = _id
  ORDER BY p.created_at DESC LIMIT COALESCE(_limit, 20);
$$;
REVOKE ALL ON FUNCTION public.get_public_posts_by_user(uuid, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_posts_by_user(uuid, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_class_league()
RETURNS TABLE(student_class text, total_points bigint, student_count bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.student_class, COALESCE(SUM(p.points),0)::bigint, COUNT(*)::bigint
  FROM public.profiles p
  WHERE p.role = 'student' AND p.is_approved = true AND p.student_class IS NOT NULL
  GROUP BY p.student_class ORDER BY 2 DESC;
$$;
REVOKE ALL ON FUNCTION public.get_class_league() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_class_league() TO authenticated;

DROP POLICY IF EXISTS "Avatars viewable by authenticated" ON storage.objects;
CREATE POLICY "Avatars viewable by authenticated"
ON storage.objects FOR SELECT TO authenticated
USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS "Users upload own avatar" ON storage.objects;
CREATE POLICY "Users upload own avatar"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);

DROP POLICY IF EXISTS "Users update own avatar" ON storage.objects;
CREATE POLICY "Users update own avatar"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);

DROP POLICY IF EXISTS "Users delete own avatar" ON storage.objects;
CREATE POLICY "Users delete own avatar"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);


-- >>> FILE: 20260721110000_bulk_import_and_profile_updates.sql
-- Migration: Add needs_profile_update and update handle_new_user trigger

-- 1) Add needs_profile_update column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS needs_profile_update BOOLEAN DEFAULT false;

-- 2) Update trigger function to handle needs_profile_update safely
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (
    id, email, first_name, last_name, role, student_class, 
    roll_number, admission_number, username, phone, needs_profile_update
  )
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'first_name', 'Student'),
    COALESCE(NEW.raw_user_meta_data->>'last_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'role', 'student'),
    COALESCE(NEW.raw_user_meta_data->>'student_class', ''),
    NEW.raw_user_meta_data->>'roll_number',
    NEW.raw_user_meta_data->>'admission_number',
    COALESCE(NEW.raw_user_meta_data->>'username', NEW.raw_user_meta_data->>'admission_number', NEW.email),
    NULLIF(NEW.raw_user_meta_data->>'phone', ''),
    COALESCE((NEW.raw_user_meta_data->>'needs_profile_update')::boolean, false)
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    first_name = EXCLUDED.first_name,
    last_name = EXCLUDED.last_name,
    student_class = EXCLUDED.student_class,
    roll_number = EXCLUDED.roll_number,
    admission_number = EXCLUDED.admission_number,
    username = EXCLUDED.username,
    phone = EXCLUDED.phone,
    needs_profile_update = EXCLUDED.needs_profile_update;
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW; -- Ensure trigger errors never fail Auth creation
END;
$$;

-- 3) Robust cursor loop PL/pgSQL function to sync all auth.users safely without unique conflicts
CREATE OR REPLACE FUNCTION public.sync_missing_auth_profiles()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  u record;
  synced_count integer := 0;
  uid text;
  username_val text;
  phone_val text;
  email_lower text;
BEGIN
  FOR u IN SELECT * FROM auth.users LOOP
    BEGIN
      uid := COALESCE(u.raw_user_meta_data->>'admission_number', SPLIT_PART(u.email, '@', 1));
      email_lower := LOWER(u.email);
      username_val := COALESCE(u.raw_user_meta_data->>'username', uid, email_lower);
      phone_val := NULLIF(COALESCE(u.raw_user_meta_data->>'phone', ''), '');

      -- Check if id already exists
      IF EXISTS (SELECT 1 FROM public.profiles WHERE id = u.id) THEN
        UPDATE public.profiles SET
          email = email_lower,
          first_name = COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          last_name = COALESCE(u.raw_user_meta_data->>'last_name', ''),
          student_class = COALESCE(u.raw_user_meta_data->>'student_class', ''),
          roll_number = COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          admission_number = uid,
          username = username_val,
          phone = phone_val,
          is_approved = true,
          updated_at = NOW()
        WHERE id = u.id;
        synced_count := synced_count + 1;
      -- Check if admission_number, username, or email exists to avoid unique key conflicts
      ELSIF EXISTS (SELECT 1 FROM public.profiles WHERE admission_number = uid OR email = email_lower OR username = username_val) THEN
        UPDATE public.profiles SET
          id = u.id,
          email = email_lower,
          first_name = COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          last_name = COALESCE(u.raw_user_meta_data->>'last_name', ''),
          student_class = COALESCE(u.raw_user_meta_data->>'student_class', ''),
          roll_number = COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          phone = phone_val,
          is_approved = true,
          updated_at = NOW()
        WHERE admission_number = uid OR email = email_lower OR username = username_val;
        synced_count := synced_count + 1;
      ELSE
        -- Safe Insert
        INSERT INTO public.profiles (
          id,
          email,
          first_name,
          last_name,
          role,
          student_class,
          roll_number,
          admission_number,
          username,
          phone,
          is_approved,
          needs_profile_update,
          updated_at
        ) VALUES (
          u.id,
          email_lower,
          COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          COALESCE(u.raw_user_meta_data->>'last_name', ''),
          COALESCE(u.raw_user_meta_data->>'role', 'student'),
          COALESCE(u.raw_user_meta_data->>'student_class', ''),
          COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          uid,
          username_val,
          phone_val,
          true,
          true,
          NOW()
        );
        synced_count := synced_count + 1;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      -- Proceed to next user in case of any unhandled conflict
    END;
  END LOOP;
  RETURN synced_count;
END;
$$;


-- >>> FILE: 20260721140000_fix_leaderboard_last_name.sql
-- Fix get_leaderboard_data to also return last_name
-- Must drop first because the return type signature is changing
DROP FUNCTION IF EXISTS public.get_leaderboard_data(text);

CREATE OR REPLACE FUNCTION public.get_leaderboard_data(class_filter TEXT DEFAULT NULL)
RETURNS TABLE(id UUID, first_name TEXT, last_name TEXT, student_class TEXT, points INTEGER)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.student_class, p.points
  FROM public.profiles p
  WHERE p.role = 'student'
    AND p.is_approved = true
    AND (class_filter IS NULL OR p.student_class = class_filter)
  ORDER BY p.points DESC;
$$;


-- >>> FILE: 20260721151500_add_event_images.sql
-- Migration: Add image_url to library_events and create event-images bucket

ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS image_url text;

-- Create event-images bucket if not exists
INSERT INTO storage.buckets (id, name, public)
VALUES ('event-images', 'event-images', true)
ON CONFLICT (id) DO NOTHING;

-- RLS policies for event-images
CREATE POLICY "Anyone can view event images"
ON storage.objects FOR SELECT
USING (bucket_id = 'event-images');

CREATE POLICY "Admins can upload event images"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'event-images' AND public.get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can update event images"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'event-images' AND public.get_profile_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can delete event images"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'event-images' AND public.get_profile_role(auth.uid()) = 'admin');


-- >>> FILE: 20260721152000_make_stats_functions_security_definer.sql
-- Migration: Make statistics helper functions SECURITY DEFINER so anonymous homepage visitors can see real counts

CREATE OR REPLACE FUNCTION public.get_active_users_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.profiles WHERE is_approved = true;
$$;

CREATE OR REPLACE FUNCTION public.get_total_books_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.books;
$$;

CREATE OR REPLACE FUNCTION public.get_books_issued_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.book_issues WHERE status = 'issued';
$$;


-- >>> FILE: 20260721155000_fix_find_user_by_identifier_auth_email.sql
-- Fix find_user_by_identifier to return the actual auth.users.email
-- instead of profiles.email, so login always works even after the student
-- updates profiles.email to their real email during first-login profile setup.
-- The JOIN ensures signInWithPassword always uses the correct auth credential.

CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier text)
RETURNS TABLE(id uuid, email text, is_approved boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT p.id, u.email AS email, p.is_approved
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE p.email = identifier         -- real email stored in profile
     OR u.email = identifier         -- also match dummy auth email directly
     OR p.username = identifier      -- username login
     OR p.phone = identifier         -- phone login
     OR p.admission_number = identifier  -- admission number login
  LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;


-- >>> FILE: 20260722160000_community_and_points_settings.sql
-- Migration: Community and Points settings upgrades

-- 1. Create system_settings table
CREATE TABLE IF NOT EXISTS public.system_settings (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  updated_at timestamptz DEFAULT now()
);

-- Grant select, insert, update on system_settings
GRANT SELECT ON public.system_settings TO anon, authenticated;
GRANT ALL ON public.system_settings TO service_role;
GRANT INSERT, UPDATE, DELETE ON public.system_settings TO authenticated;

-- Enable RLS for system_settings
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read system settings" ON public.system_settings
  FOR SELECT USING (true);

CREATE POLICY "Admins can manage system settings" ON public.system_settings
  FOR ALL TO authenticated USING (public.get_profile_role(auth.uid()) = 'admin');

-- Seed settings
INSERT INTO public.system_settings(key, value) VALUES
  ('points_per_book_read', '25'::jsonb),
  ('points_per_quiz_passed', '50'::jsonb),
  ('points_per_daily_streak', '10'::jsonb),
  ('points_per_review', '15'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- 2. Update reading_history table to support status approval
ALTER TABLE public.reading_history ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'pending';

-- Update trigger function for awarding points on reading history
CREATE OR REPLACE FUNCTION public.update_reading_challenge_progress()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- If status goes from not approved to approved (or inserted as approved directly)
  IF (TG_OP = 'INSERT' AND NEW.status = 'approved') OR 
     (TG_OP = 'UPDATE' AND OLD.status != 'approved' AND NEW.status = 'approved') THEN
     
    -- Update user points
    UPDATE public.profiles 
    SET points = COALESCE(points, 0) + NEW.points_earned
    WHERE id = NEW.user_id;
    
  END IF;
  
  RETURN NEW;
END;
$$;

-- Change points trigger to run on INSERT and UPDATE
DROP TRIGGER IF EXISTS on_reading_history_insert ON public.reading_history;
CREATE TRIGGER on_reading_history_insert
  AFTER INSERT OR UPDATE ON public.reading_history
  FOR EACH ROW EXECUTE FUNCTION public.update_reading_challenge_progress();

-- Update challenge progress trigger function for reading history
CREATE OR REPLACE FUNCTION public.update_challenge_progress_on_reading()
RETURNS TRIGGER AS $$
BEGIN
  IF (TG_OP = 'INSERT' AND NEW.status = 'approved') OR 
     (TG_OP = 'UPDATE' AND OLD.status != 'approved' AND NEW.status = 'approved') THEN
    PERFORM update_challenge_progress(NEW.user_id, 'books_read', 1);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Change challenge progress trigger to run on INSERT and UPDATE
DROP TRIGGER IF EXISTS trigger_reading_challenge_progress ON public.reading_history;
CREATE TRIGGER trigger_reading_challenge_progress
  AFTER INSERT OR UPDATE ON public.reading_history
  FOR EACH ROW
  EXECUTE FUNCTION public.update_challenge_progress_on_reading();

-- 3. Define get_school_leaderboard_stats() RPC
CREATE OR REPLACE FUNCTION public.get_school_leaderboard_stats()
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric)
LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public
AS $$
  SELECT 
    COUNT(*)::bigint AS total_students,
    SUM(COALESCE(points, 0))::bigint AS total_points,
    ROUND(AVG(COALESCE(points, 0)))::numeric AS average_points
  FROM public.profiles
  WHERE role = 'student' AND is_approved = true;
$$;

GRANT EXECUTE ON FUNCTION public.get_school_leaderboard_stats() TO anon, authenticated;

-- 4. Define get_book_borrow_counts() RPC
CREATE OR REPLACE FUNCTION public.get_book_borrow_counts()
RETURNS TABLE(book_id uuid, borrow_count bigint)
LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public
AS $$
  SELECT b.book_id, COUNT(*)::bigint
  FROM public.book_issues b
  GROUP BY b.book_id;
$$;

GRANT EXECUTE ON FUNCTION public.get_book_borrow_counts() TO anon, authenticated;

-- 5. Open books table SELECT policy to public
DROP POLICY IF EXISTS "Anyone can view books" ON public.books;
CREATE POLICY "Anyone can view books" ON public.books FOR SELECT USING (true);

-- 6. Open class_book_recommendations SELECT policy to public
GRANT SELECT ON public.class_book_recommendations TO anon;
DROP POLICY IF EXISTS "Anyone signed-in can view class recs" ON public.class_book_recommendations;
CREATE POLICY "Anyone signed-in can view class recs" ON public.class_book_recommendations FOR SELECT USING (true);


-- >>> FILE: 20260723200000_add_streak_last_claimed.sql
-- Migration: Add streak_last_claimed to profiles and seed quiz_completion_bonus setting

-- 1. Add streak_last_claimed column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS streak_last_claimed date;

-- 2. Seed quiz_completion_bonus setting in system_settings
INSERT INTO public.system_settings(key, value) VALUES
  ('quiz_completion_bonus', '10'::jsonb)
ON CONFLICT (key) DO NOTHING;


-- >>> FILE: 20260724180000_gallery_and_event_orientation.sql
-- Add image_orientation to library_events if it doesn't exist
ALTER TABLE library_events ADD COLUMN IF NOT EXISTS image_orientation TEXT DEFAULT 'horizontal';

-- Create gallery_images table
CREATE TABLE IF NOT EXISTS gallery_images (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    image_url TEXT NOT NULL,
    caption TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable Row Level Security
ALTER TABLE gallery_images ENABLE ROW LEVEL SECURITY;

-- Drop policies if they exist to prevent duplicates
DROP POLICY IF EXISTS "Allow public read access" ON gallery_images;
DROP POLICY IF EXISTS "Allow admin full control" ON gallery_images;

-- Create Policies
CREATE POLICY "Allow public read access" ON gallery_images 
    FOR SELECT USING (true);

CREATE POLICY "Allow admin full control" ON gallery_images 
    FOR ALL USING (
        EXISTS (
            SELECT 1 FROM profiles
            WHERE id = auth.uid()
            AND role = 'admin'
        )
    );


-- >>> FILE: 20260725161500_allow_teachers_study_materials.sql
-- Update policies on study_materials to allow teachers
DROP POLICY IF EXISTS "Admins can insert study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Admins can update study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Admins can delete study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Admins and teachers can insert study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Admins and teachers can update study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Admins and teachers can delete study materials" ON public.study_materials;

CREATE POLICY "Admins and teachers can insert study materials"
ON public.study_materials FOR INSERT TO authenticated
WITH CHECK (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can update study materials"
ON public.study_materials FOR UPDATE TO authenticated
USING (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can delete study materials"
ON public.study_materials FOR DELETE TO authenticated
USING (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

-- Update storage policies for study-materials bucket to allow teachers
DROP POLICY IF EXISTS "Admins can upload study material files" ON storage.objects;
DROP POLICY IF EXISTS "Admins can update study material files" ON storage.objects;
DROP POLICY IF EXISTS "Admins can delete study material files" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can upload study material files" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can update study material files" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can delete study material files" ON storage.objects;

CREATE POLICY "Admins and teachers can upload study material files"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can update study material files"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can delete study material files"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'study-materials' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));


-- >>> FILE: 20260725162000_ncert_books_table.sql
-- Create NCERT Books table
CREATE TABLE public.ncert_books (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  class_number TEXT NOT NULL,
  subject TEXT NOT NULL,
  book_name TEXT NOT NULL,
  chapter_title TEXT NOT NULL,
  chapter_number INT,
  file_url TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.ncert_books ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone authenticated can view ncert books"
ON public.ncert_books FOR SELECT TO authenticated USING (true);

CREATE POLICY "Admins and teachers can insert ncert books"
ON public.ncert_books FOR INSERT TO authenticated
WITH CHECK (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can update ncert books"
ON public.ncert_books FOR UPDATE TO authenticated
USING (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can delete ncert books"
ON public.ncert_books FOR DELETE TO authenticated
USING (get_profile_role(auth.uid()) IN ('admin', 'teacher'));

-- Seed some initial NCERT Book chapters
INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url) VALUES
('6', 'Mathematics', 'Mathematics – Class 6', 'Chapter 1 – Knowing Our Numbers', 1, 'https://ncert.nic.in/textbook/pdf/femh101.pdf'),
('6', 'Mathematics', 'Mathematics – Class 6', 'Chapter 2 – Whole Numbers', 2, 'https://ncert.nic.in/textbook/pdf/femh102.pdf'),
('6', 'Science', 'Science – Class 6', 'Chapter 1 – Food: Where Does It Come From?', 1, 'https://ncert.nic.in/textbook/pdf/fesc101.pdf'),
('6', 'Science', 'Science – Class 6', 'Chapter 2 – Components of Food', 2, 'https://ncert.nic.in/textbook/pdf/fesc102.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 1 – Integers', 1, 'https://ncert.nic.in/textbook/pdf/gemh101.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 1 – Nutrition in Plants', 1, 'https://ncert.nic.in/textbook/pdf/gesc101.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 1 – Rational Numbers', 1, 'https://ncert.nic.in/textbook/pdf/hemh101.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 1 – Crop Production and Management', 1, 'https://ncert.nic.in/textbook/pdf/hesc101.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 1 – Number Systems', 1, 'https://ncert.nic.in/textbook/pdf/iemh101.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 1 – Matter in Our Surroundings', 1, 'https://ncert.nic.in/textbook/pdf/iesc101.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 1 – Real Numbers', 1, 'https://ncert.nic.in/textbook/pdf/jemh101.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 1 – Chemical Reactions and Equations', 1, 'https://ncert.nic.in/textbook/pdf/jesc101.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 1 – Sets', 1, 'https://ncert.nic.in/textbook/pdf/kemh101.pdf'),
('11', 'Physics', 'Physics Part I & II – Class 11', 'Chapter 1 – Physical World', 1, 'https://ncert.nic.in/textbook/pdf/keph101.pdf'),
('12', 'Mathematics', 'Mathematics Part I & II – Class 12', 'Chapter 1 – Relations and Functions', 1, 'https://ncert.nic.in/textbook/pdf/lemh101.pdf'),
('12', 'Physics', 'Physics Part I & II – Class 12', 'Chapter 1 – Electric Charges and Fields', 1, 'https://ncert.nic.in/textbook/pdf/leph101.pdf');


-- >>> FILE: 20260725162500_gallery_images_bucket.sql
-- Create gallery-images storage bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('gallery-images', 'gallery-images', true)
ON CONFLICT (id) DO NOTHING;

-- Policies for gallery-images bucket
DROP POLICY IF EXISTS "Anyone can view gallery images" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can upload gallery images" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can update gallery images" ON storage.objects;
DROP POLICY IF EXISTS "Admins and teachers can delete gallery images" ON storage.objects;

CREATE POLICY "Anyone can view gallery images"
ON storage.objects FOR SELECT
USING (bucket_id = 'gallery-images');

CREATE POLICY "Admins and teachers can upload gallery images"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'gallery-images' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can update gallery images"
ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id = 'gallery-images' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));

CREATE POLICY "Admins and teachers can delete gallery images"
ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'gallery-images' AND get_profile_role(auth.uid()) IN ('admin', 'teacher'));


-- >>> FILE: 20260725194000_create_cbse_curriculum.sql
-- Create cbse_curriculum table for admin-managed CBSE resources
CREATE TABLE IF NOT EXISTS public.cbse_curriculum (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  category text NOT NULL DEFAULT 'CBSE Curriculum',
  chapter_title text NOT NULL,
  chapter_number integer,
  file_url text NOT NULL,
  description text,
  created_at timestamptz DEFAULT now() NOT NULL
);

-- Enable RLS
ALTER TABLE public.cbse_curriculum ENABLE ROW LEVEL SECURITY;

-- Anyone can view CBSE curriculum
CREATE POLICY "Anyone can view cbse curriculum"
  ON public.cbse_curriculum FOR SELECT
  USING (true);

-- Only admins can insert/update/delete
CREATE POLICY "Admins can manage cbse curriculum"
  ON public.cbse_curriculum FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'admin'
    )
  );


-- >>> FILE: 20260725205500_update_cbse_curriculum.sql
-- Add class_number and subject columns to cbse_curriculum table to allow filtering
ALTER TABLE public.cbse_curriculum
ADD COLUMN IF NOT EXISTS class_number text DEFAULT 'All',
ADD COLUMN IF NOT EXISTS subject text DEFAULT 'General';


-- >>> FILE: 20260725210500_community_media_bucket.sql
-- Create community-media storage bucket
INSERT INTO storage.buckets (id, name, public) 
VALUES ('community-media', 'community-media', true)
ON CONFLICT (id) DO NOTHING;

-- Storage policies for community-media
CREATE POLICY "Public Access" ON storage.objects FOR SELECT USING (bucket_id = 'community-media');
CREATE POLICY "Authenticated users can upload" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id = 'community-media');
CREATE POLICY "Users can update their own uploads" ON storage.objects FOR UPDATE TO authenticated USING (bucket_id = 'community-media' AND auth.uid() = owner);
CREATE POLICY "Users can delete their own uploads" ON storage.objects FOR DELETE TO authenticated USING (bucket_id = 'community-media' AND auth.uid() = owner);


-- >>> FILE: 20260725211000_posts_media.sql
-- Add media_url and media_type columns to posts table
ALTER TABLE public.posts
ADD COLUMN IF NOT EXISTS media_url text DEFAULT NULL,
ADD COLUMN IF NOT EXISTS media_type text DEFAULT NULL; -- 'image', 'video', 'pdf'


-- >>> FILE: 20260726203000_event_additions.sql
ALTER TABLE library_events ADD COLUMN IF NOT EXISTS schedule_files TEXT;
ALTER TABLE library_events ADD COLUMN IF NOT EXISTS end_date TIMESTAMP WITH TIME ZONE;


-- >>> FILE: 20260726210000_ncert_unique_constraint.sql
-- Add unique constraint to prevent NCERT book duplication on refetch
ALTER TABLE public.ncert_books
  ADD CONSTRAINT ncert_books_unique_chapter
  UNIQUE (class_number, subject, chapter_number);


-- >>> FILE: 20260728163900_fix_class_rank_function.sql
-- Fix get_user_class_rank to only count students (role = 'student'), 
-- not teachers/admins that may also be in the profiles table
CREATE OR REPLACE FUNCTION public.get_user_class_rank(user_class TEXT, user_points INTEGER)
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER + 1
  FROM public.profiles
  WHERE student_class = user_class
    AND is_approved = true
    AND role = 'student'
    AND points > user_points;
$$;

GRANT EXECUTE ON FUNCTION public.get_user_class_rank(text, integer) TO authenticated;


-- >>> FILE: 20260728213000_cbse_unique_constraint.sql
-- Add unique constraint to cbse_curriculum to allow upsert operations
-- This prevents duplicate entries during bulk imports
-- Retain the earliest row for records that were imported before this rule.
DELETE FROM public.cbse_curriculum newer
USING public.cbse_curriculum older
WHERE newer.id > older.id
  AND newer.class_number = older.class_number
  AND newer.subject = older.subject
  AND newer.chapter_title = older.chapter_title;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'cbse_curriculum_unique_entry'
      AND conrelid = 'public.cbse_curriculum'::regclass
  ) THEN
    ALTER TABLE public.cbse_curriculum
      ADD CONSTRAINT cbse_curriculum_unique_entry
      UNIQUE (class_number, subject, chapter_title);
  END IF;
END $$;


-- >>> FILE: 20260729120000_admin_workflow_fixes.sql
-- Award a badge's XP exactly once, when the award record is created.
CREATE OR REPLACE FUNCTION public.add_badge_award_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  badge_points integer;
BEGIN
  SELECT points INTO badge_points FROM public.badges WHERE id = NEW.badge_id;
  UPDATE public.profiles
  SET points = COALESCE(points, 0) + COALESCE(badge_points, 0)
  WHERE id = NEW.user_id;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_add_badge_award_points ON public.badge_awards;
CREATE TRIGGER trg_add_badge_award_points
  AFTER INSERT ON public.badge_awards
  FOR EACH ROW EXECUTE FUNCTION public.add_badge_award_points();

-- Issue a requested book in one transaction. This prevents partial approvals,
-- double issuing, and negative inventory when admins act at the same time.
CREATE OR REPLACE FUNCTION public.approve_book_request(
  p_request_id uuid,
  p_admin_notes text,
  p_due_date date
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  request_row public.book_requests%ROWTYPE;
  book_row public.books%ROWTYPE;
  borrower_role text;
  issue_id uuid;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Only staff can approve book requests';
  END IF;

  SELECT * INTO request_row FROM public.book_requests
  WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Book request not found'; END IF;
  IF request_row.status <> 'pending' THEN RAISE EXCEPTION 'This request has already been processed'; END IF;
  IF request_row.book_id IS NULL THEN RAISE EXCEPTION 'Purchase suggestions cannot be issued'; END IF;
  SELECT role INTO borrower_role FROM public.profiles WHERE id = request_row.user_id;
  IF borrower_role NOT IN ('student', 'teacher') THEN RAISE EXCEPTION 'Borrower is not an active student or teacher'; END IF;
  IF borrower_role = 'student' AND EXISTS (SELECT 1 FROM public.book_issues WHERE user_id = request_row.user_id AND status = 'issued') THEN
    RAISE EXCEPTION 'Students may only have one active book issue';
  END IF;

  SELECT * INTO book_row FROM public.books WHERE id = request_row.book_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'The requested book no longer exists'; END IF;
  IF book_row.available_copies <= 0 THEN RAISE EXCEPTION 'Book is not available'; END IF;

  INSERT INTO public.book_issues (user_id, book_id, accession_number, due_date)
  VALUES (request_row.user_id, request_row.book_id, book_row.accession_number,
    CURRENT_DATE + CASE WHEN borrower_role = 'teacher' THEN 30 ELSE 7 END)
  RETURNING id INTO issue_id;

  UPDATE public.books SET available_copies = available_copies - 1 WHERE id = book_row.id;
  UPDATE public.book_requests SET status = 'approved', admin_notes = p_admin_notes WHERE id = request_row.id;
  RETURN issue_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.approve_book_request(uuid, text, date) TO authenticated;


-- >>> FILE: 20260730090000_circulation_and_rewards_fixes.sql
-- Approving a reading entry is one operation: it cannot remain pending or
-- credit points twice.
ALTER TABLE public.reading_history ADD COLUMN IF NOT EXISTS points_awarded boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.award_approved_reading_points()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'approved' AND NOT NEW.points_awarded AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM 'approved') THEN
    UPDATE public.profiles SET points = COALESCE(points, 0) + COALESCE(NEW.points_earned, 0) WHERE id = NEW.user_id;
    UPDATE public.reading_history SET points_awarded = true WHERE id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS on_reading_history_insert ON public.reading_history;
CREATE TRIGGER on_reading_history_insert AFTER INSERT OR UPDATE OF status ON public.reading_history
FOR EACH ROW EXECUTE FUNCTION public.award_approved_reading_points();

CREATE OR REPLACE FUNCTION public.approve_reading_entry(p_reading_id uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE entry public.reading_history%ROWTYPE;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Only staff can approve reading entries'; END IF;
  SELECT * INTO entry FROM public.reading_history WHERE id = p_reading_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Reading entry not found'; END IF;
  IF entry.status <> 'pending' THEN RAISE EXCEPTION 'This reading entry has already been processed'; END IF;
  UPDATE public.reading_history SET status = 'approved' WHERE id = entry.id;
  -- The existing approval trigger awards points. Return the amount for UI feedback.
  RETURN COALESCE(entry.points_earned, 0);
END;
$$;
GRANT EXECUTE ON FUNCTION public.approve_reading_entry(uuid) TO authenticated;

-- Award the daily base amount for every active streak day, once per day.
CREATE OR REPLACE FUNCTION public.claim_streak_points()
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE streak_days integer; base_points integer; earned integer; last_claimed date;
BEGIN
  SELECT streak_last_claimed INTO last_claimed FROM public.profiles WHERE id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile not found'; END IF;
  IF last_claimed = CURRENT_DATE THEN RAISE EXCEPTION 'Today''s streak reward has already been claimed'; END IF;
  SELECT COALESCE(ls.current_streak, 0) INTO streak_days FROM public.login_streaks ls WHERE ls.user_id = auth.uid();
  IF COALESCE(streak_days, 0) < 1 THEN RAISE EXCEPTION 'No active streak to claim'; END IF;
  SELECT COALESCE((value #>> '{}')::integer, 10) INTO base_points FROM public.system_settings WHERE key = 'points_per_daily_streak';
  earned := COALESCE(base_points, 10) * streak_days;
  UPDATE public.profiles SET points = COALESCE(points, 0) + earned, streak_last_claimed = CURRENT_DATE WHERE id = auth.uid();
  RETURN earned;
END;
$$;
GRANT EXECUTE ON FUNCTION public.claim_streak_points() TO authenticated;

-- Centralised circulation rules: teachers have 30-day unlimited loans;
-- students have one active 7-day loan.
CREATE OR REPLACE FUNCTION public.issue_book_to_user(p_book_id uuid, p_user_id uuid, p_issue_date date DEFAULT CURRENT_DATE)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE borrower public.profiles%ROWTYPE; book_row public.books%ROWTYPE; issue_id uuid; due_on date;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Only staff can issue books'; END IF;
  SELECT * INTO borrower FROM public.profiles WHERE id = p_user_id FOR UPDATE;
  IF NOT FOUND OR NOT borrower.is_approved OR borrower.role NOT IN ('student', 'teacher') THEN RAISE EXCEPTION 'Select an approved student or teacher'; END IF;
  IF borrower.role = 'student' AND EXISTS (SELECT 1 FROM public.book_issues WHERE user_id = p_user_id AND status = 'issued') THEN
    RAISE EXCEPTION 'Students may only have one active book issue';
  END IF;
  SELECT * INTO book_row FROM public.books WHERE id = p_book_id FOR UPDATE;
  IF NOT FOUND OR book_row.available_copies < 1 THEN RAISE EXCEPTION 'Book is not available'; END IF;
  due_on := p_issue_date + CASE WHEN borrower.role = 'teacher' THEN 30 ELSE 7 END;
  INSERT INTO public.book_issues (book_id, user_id, issue_date, due_date, status, accession_number)
  VALUES (p_book_id, p_user_id, p_issue_date, due_on, 'issued', book_row.accession_number) RETURNING id INTO issue_id;
  UPDATE public.books SET available_copies = available_copies - 1 WHERE id = p_book_id;
  RETURN issue_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.issue_book_to_user(uuid, uuid, date) TO authenticated;

-- Repair NCERT records on deployment and ensure displayed titles never remain blank.
UPDATE public.ncert_books
SET chapter_title = 'Chapter ' || COALESCE(chapter_number::text, 'Untitled')
WHERE COALESCE(btrim(chapter_title), '') = '';

DELETE FROM public.ncert_books a
USING public.ncert_books b
WHERE a.id > b.id
  AND a.class_number = b.class_number
  AND lower(a.subject) = lower(b.subject)
  AND COALESCE(a.chapter_number, -1) = COALESCE(b.chapter_number, -1)
  AND lower(a.chapter_title) = lower(b.chapter_title);

-- Teachers can reliably load their assigned class even when profile RLS is
-- tightened for student privacy.
CREATE OR REPLACE FUNCTION public.get_teacher_class_students(p_class text)
RETURNS TABLE(id uuid, first_name text, last_name text, roll_number text, points integer, student_class text, is_approved boolean, avatar_url text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE caller_class text;
BEGIN
  SELECT student_class INTO caller_class FROM public.profiles WHERE id = auth.uid();
  IF public.get_profile_role(auth.uid()) NOT IN ('teacher', 'admin') THEN RAISE EXCEPTION 'Only teachers and admins can view class lists'; END IF;
  IF public.get_profile_role(auth.uid()) = 'teacher' AND caller_class IS DISTINCT FROM p_class THEN RAISE EXCEPTION 'Teachers may only view their assigned class'; END IF;
  RETURN QUERY SELECT p.id, p.first_name, p.last_name, p.roll_number, p.points, p.student_class, p.is_approved, p.avatar_url
  FROM public.profiles p WHERE p.role = 'student' AND p.student_class = p_class ORDER BY p.points DESC;
END;
$$;
GRANT EXECUTE ON FUNCTION public.get_teacher_class_students(text) TO authenticated;

-- Include profile pictures in network cards without exposing private profile data.
DROP FUNCTION IF EXISTS public.get_public_profiles(uuid[]);
CREATE FUNCTION public.get_public_profiles(_ids uuid[])
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, points integer, role text, avatar_url text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.points, p.role, p.avatar_url
  FROM public.profiles p WHERE p.id = ANY(_ids);
$$;
GRANT EXECUTE ON FUNCTION public.get_public_profiles(uuid[]) TO authenticated;


-- >>> FILE: 20260730093000_fix_streak_claim_ambiguity.sql
-- Avoid shadowing login_streaks.current_streak with a PL/pgSQL variable.
CREATE OR REPLACE FUNCTION public.claim_streak_points()
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE streak_days integer; base_points integer; earned integer; last_claimed date;
BEGIN
  SELECT p.streak_last_claimed INTO last_claimed
  FROM public.profiles p WHERE p.id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile not found'; END IF;
  IF last_claimed = CURRENT_DATE THEN RAISE EXCEPTION 'Today''s streak reward has already been claimed'; END IF;

  SELECT COALESCE(ls.current_streak, 0) INTO streak_days
  FROM public.login_streaks ls WHERE ls.user_id = auth.uid();
  IF COALESCE(streak_days, 0) < 1 THEN RAISE EXCEPTION 'No active streak to claim'; END IF;

  SELECT COALESCE((s.value #>> '{}')::integer, 10) INTO base_points
  FROM public.system_settings s WHERE s.key = 'points_per_daily_streak';
  earned := COALESCE(base_points, 10) * streak_days;
  UPDATE public.profiles
  SET points = COALESCE(points, 0) + earned, streak_last_claimed = CURRENT_DATE
  WHERE id = auth.uid();
  RETURN earned;
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_streak_points() TO authenticated;


-- >>> FILE: 20260801005255_23cbcbb7-1d0f-43f0-ba2a-477332c5b309.sql
-- ============ 1. COLUMN ADDITIONS ============
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS needs_profile_update boolean NOT NULL DEFAULT false;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS streak_last_claimed date;

ALTER TABLE public.notifications ALTER COLUMN sent_by DROP NOT NULL;

ALTER TABLE public.reading_history ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'approved';

ALTER TABLE public.library_events
  ADD COLUMN IF NOT EXISTS end_date timestamptz,
  ADD COLUMN IF NOT EXISTS image_url text,
  ADD COLUMN IF NOT EXISTS image_orientation text DEFAULT 'landscape',
  ADD COLUMN IF NOT EXISTS schedule_files text;

ALTER TABLE public.books ADD COLUMN IF NOT EXISTS condemned_copies integer NOT NULL DEFAULT 0;

-- ============ 2. NEW TABLES ============
CREATE TABLE IF NOT EXISTS public.system_settings (
  key text PRIMARY KEY,
  value jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.system_settings TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.system_settings TO authenticated;
GRANT ALL ON public.system_settings TO service_role;
ALTER TABLE public.system_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "settings readable" ON public.system_settings FOR SELECT USING (true);
CREATE POLICY "staff manage settings" ON public.system_settings FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.gallery_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  image_url text NOT NULL,
  caption text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.gallery_images TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.gallery_images TO authenticated;
GRANT ALL ON public.gallery_images TO service_role;
ALTER TABLE public.gallery_images ENABLE ROW LEVEL SECURITY;
CREATE POLICY "gallery public read" ON public.gallery_images FOR SELECT USING (true);
CREATE POLICY "staff manage gallery" ON public.gallery_images FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.ncert_books (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  class_number text NOT NULL,
  subject text NOT NULL,
  book_name text NOT NULL DEFAULT '',
  chapter_title text NOT NULL DEFAULT '',
  chapter_number integer,
  file_url text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS ncert_books_unique_chapter
  ON public.ncert_books (class_number, subject, chapter_number);
GRANT SELECT ON public.ncert_books TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.ncert_books TO authenticated;
GRANT ALL ON public.ncert_books TO service_role;
ALTER TABLE public.ncert_books ENABLE ROW LEVEL SECURITY;
CREATE POLICY "ncert public read" ON public.ncert_books FOR SELECT USING (true);
CREATE POLICY "staff manage ncert" ON public.ncert_books FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.cbse_curriculum (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  category text NOT NULL DEFAULT 'General',
  class_number text NOT NULL DEFAULT 'All',
  subject text NOT NULL DEFAULT 'General',
  chapter_title text NOT NULL DEFAULT '',
  chapter_number integer,
  file_url text NOT NULL DEFAULT '',
  description text,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.cbse_curriculum TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.cbse_curriculum TO authenticated;
GRANT ALL ON public.cbse_curriculum TO service_role;
ALTER TABLE public.cbse_curriculum ENABLE ROW LEVEL SECURITY;
CREATE POLICY "cbse public read" ON public.cbse_curriculum FOR SELECT USING (true);
CREATE POLICY "staff manage cbse" ON public.cbse_curriculum FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.book_condemnations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id uuid REFERENCES public.books(id) ON DELETE SET NULL,
  accession_number text,
  book_title text NOT NULL DEFAULT '',
  copies integer NOT NULL DEFAULT 1,
  reason text NOT NULL DEFAULT 'damaged',
  book_condition text,
  notes text,
  condemned_by uuid,
  condemned_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_condemnations TO authenticated;
GRANT ALL ON public.book_condemnations TO service_role;
ALTER TABLE public.book_condemnations ENABLE ROW LEVEL SECURITY;
CREATE POLICY "staff read condemnations" ON public.book_condemnations FOR SELECT TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "staff manage condemnations" ON public.book_condemnations FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ 3. NOTIFICATION HELPER + TRIGGERS ============
CREATE OR REPLACE FUNCTION public.notify_user(_user_id uuid, _title text, _message text, _type text DEFAULT 'info')
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF _user_id IS NULL THEN RETURN; END IF;
  INSERT INTO public.notifications (title, message, type, target_user_id, sent_by, is_read)
  VALUES (_title, _message, COALESCE(_type,'info'), _user_id, NULL, false);
END; $$;
REVOKE EXECUTE ON FUNCTION public.notify_user(uuid, text, text, text) FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.tg_notify_book_issue()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_title text;
BEGIN
  SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;
  PERFORM public.notify_user(NEW.user_id, 'Book issued',
    'You have borrowed "' || COALESCE(v_title,'a book') || '". Please return it by ' || NEW.due_date || '.', 'success');
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_book_issue ON public.book_issues;
CREATE TRIGGER notify_book_issue AFTER INSERT ON public.book_issues
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_book_issue();

CREATE OR REPLACE FUNCTION public.tg_notify_book_return()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_title text;
BEGIN
  IF NEW.status = 'returned' AND COALESCE(OLD.status,'') <> 'returned' THEN
    SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;
    PERFORM public.notify_user(NEW.user_id, 'Book returned',
      'Thanks! "' || COALESCE(v_title,'Your book') || '" has been returned successfully.', 'success');
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_book_return ON public.book_issues;
CREATE TRIGGER notify_book_return AFTER UPDATE ON public.book_issues
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_book_return();

CREATE OR REPLACE FUNCTION public.tg_notify_badge_award()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_name text; v_points integer;
BEGIN
  SELECT name, points INTO v_name, v_points FROM public.badges WHERE id = NEW.badge_id;
  PERFORM public.notify_user(NEW.user_id, 'New badge unlocked!',
    'You earned the "' || COALESCE(v_name,'New') || '" badge (+' || COALESCE(v_points,0) || ' XP).', 'success');
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_badge_award ON public.badge_awards;
CREATE TRIGGER notify_badge_award AFTER INSERT ON public.badge_awards
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_badge_award();

CREATE OR REPLACE FUNCTION public.tg_notify_friendship()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_name text;
BEGIN
  IF TG_OP = 'INSERT' THEN
    SELECT TRIM(COALESCE(first_name,'') || ' ' || COALESCE(last_name,'')) INTO v_name FROM public.profiles WHERE id = NEW.requester_id;
    PERFORM public.notify_user(NEW.addressee_id, 'New friend request',
      COALESCE(NULLIF(v_name,''),'Someone') || ' sent you a friend request.', 'info');
  ELSIF TG_OP = 'UPDATE' AND NEW.status = 'accepted' AND COALESCE(OLD.status,'') <> 'accepted' THEN
    SELECT TRIM(COALESCE(first_name,'') || ' ' || COALESCE(last_name,'')) INTO v_name FROM public.profiles WHERE id = NEW.addressee_id;
    PERFORM public.notify_user(NEW.requester_id, 'New friend',
      COALESCE(NULLIF(v_name,''),'Someone') || ' accepted your friend request.', 'success');
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_friendship ON public.friendships;
CREATE TRIGGER notify_friendship AFTER INSERT OR UPDATE ON public.friendships
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_friendship();

CREATE OR REPLACE FUNCTION public.tg_notify_post_comment()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_owner uuid; v_name text; v_title text;
BEGIN
  SELECT user_id, title INTO v_owner, v_title FROM public.posts WHERE id = NEW.post_id;
  IF v_owner IS NOT NULL AND v_owner <> NEW.user_id THEN
    SELECT TRIM(COALESCE(first_name,'') || ' ' || COALESCE(last_name,'')) INTO v_name FROM public.profiles WHERE id = NEW.user_id;
    PERFORM public.notify_user(v_owner, 'New reply on your post',
      COALESCE(NULLIF(v_name,''),'Someone') || ' replied to "' || COALESCE(v_title,'your post') || '".', 'info');
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_post_comment ON public.post_comments;
CREATE TRIGGER notify_post_comment AFTER INSERT ON public.post_comments
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_post_comment();

CREATE OR REPLACE FUNCTION public.tg_notify_post_like()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_owner uuid; v_name text; v_title text;
BEGIN
  SELECT user_id, title INTO v_owner, v_title FROM public.posts WHERE id = NEW.post_id;
  IF v_owner IS NOT NULL AND v_owner <> NEW.user_id THEN
    SELECT TRIM(COALESCE(first_name,'') || ' ' || COALESCE(last_name,'')) INTO v_name FROM public.profiles WHERE id = NEW.user_id;
    PERFORM public.notify_user(v_owner, 'New like on your post',
      COALESCE(NULLIF(v_name,''),'Someone') || ' liked "' || COALESCE(v_title,'your post') || '".', 'info');
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_post_like ON public.post_likes;
CREATE TRIGGER notify_post_like AFTER INSERT ON public.post_likes
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_post_like();

CREATE OR REPLACE FUNCTION public.tg_notify_level_up()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE old_level integer; new_level integer; new_name text;
BEGIN
  IF NEW.points IS DISTINCT FROM OLD.points THEN
    SELECT level_number INTO old_level FROM public.levels WHERE min_points <= COALESCE(OLD.points,0) ORDER BY min_points DESC LIMIT 1;
    SELECT level_number, name INTO new_level, new_name FROM public.levels WHERE min_points <= COALESCE(NEW.points,0) ORDER BY min_points DESC LIMIT 1;
    IF new_level IS NOT NULL AND COALESCE(new_level,0) > COALESCE(old_level,0) THEN
      PERFORM public.notify_user(NEW.id, 'Level up!',
        'Congratulations! You reached Level ' || new_level || ' — ' || COALESCE(new_name,'') || '.', 'success');
    END IF;
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS notify_level_up ON public.profiles;
CREATE TRIGGER notify_level_up AFTER UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.tg_notify_level_up();

-- ============ 4. BORROW LIMITS ============
CREATE OR REPLACE FUNCTION public.tg_enforce_issue_limits()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_role text; v_active integer; v_limit integer; v_days integer;
BEGIN
  SELECT role INTO v_role FROM public.profiles WHERE id = NEW.user_id;
  IF v_role IN ('teacher','staff','librarian','admin') THEN
    v_limit := 5; v_days := 30;
  ELSE
    v_limit := 1; v_days := 7;
  END IF;

  SELECT COUNT(*) INTO v_active FROM public.book_issues
    WHERE user_id = NEW.user_id AND status = 'issued';
  IF v_active >= v_limit THEN
    RAISE EXCEPTION 'Borrow limit reached: % may hold only % book(s) at a time.',
      COALESCE(v_role,'student'), v_limit;
  END IF;

  NEW.issue_date := COALESCE(NEW.issue_date, CURRENT_DATE);
  NEW.due_date := NEW.issue_date + v_days;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS enforce_issue_limits ON public.book_issues;
CREATE TRIGGER enforce_issue_limits BEFORE INSERT ON public.book_issues
FOR EACH ROW EXECUTE FUNCTION public.tg_enforce_issue_limits();

-- ============ 5. RPCs USED BY THE APP ============
CREATE OR REPLACE FUNCTION public.issue_book_to_user(p_book_id uuid, p_user_id uuid, p_issue_date date DEFAULT CURRENT_DATE)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id uuid; v_acc text; v_avail integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  SELECT accession_number, available_copies INTO v_acc, v_avail FROM public.books WHERE id = p_book_id FOR UPDATE;
  IF v_avail IS NULL OR v_avail < 1 THEN RAISE EXCEPTION 'No copies available'; END IF;

  INSERT INTO public.book_issues (book_id, user_id, issue_date, due_date, status, accession_number)
  VALUES (p_book_id, p_user_id, p_issue_date, p_issue_date, 'issued', v_acc)
  RETURNING id INTO v_id;

  UPDATE public.books SET available_copies = GREATEST(available_copies - 1, 0) WHERE id = p_book_id;
  RETURN v_id;
END; $$;
REVOKE EXECUTE ON FUNCTION public.issue_book_to_user(uuid, uuid, date) FROM anon;
GRANT EXECUTE ON FUNCTION public.issue_book_to_user(uuid, uuid, date) TO authenticated;

CREATE OR REPLACE FUNCTION public.approve_book_request(p_request_id uuid, p_admin_notes text DEFAULT NULL, p_due_date date DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; v_issue uuid;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  SELECT * INTO r FROM public.book_requests WHERE id = p_request_id;
  IF r IS NULL THEN RAISE EXCEPTION 'Request not found'; END IF;

  UPDATE public.book_requests SET status = 'approved', admin_notes = COALESCE(p_admin_notes, admin_notes) WHERE id = p_request_id;
  IF r.book_id IS NOT NULL THEN
    v_issue := public.issue_book_to_user(r.book_id, r.user_id, CURRENT_DATE);
  END IF;
  RETURN v_issue;
END; $$;
REVOKE EXECUTE ON FUNCTION public.approve_book_request(uuid, text, date) FROM anon;
GRANT EXECUTE ON FUNCTION public.approve_book_request(uuid, text, date) TO authenticated;

CREATE OR REPLACE FUNCTION public.condemn_book(p_book_id uuid, p_copies integer, p_reason text, p_condition text DEFAULT NULL, p_notes text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id uuid; b record; n integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  SELECT * INTO b FROM public.books WHERE id = p_book_id FOR UPDATE;
  IF b IS NULL THEN RAISE EXCEPTION 'Book not found'; END IF;
  n := GREATEST(COALESCE(p_copies,1), 1);
  IF n > COALESCE(b.total_copies,0) THEN RAISE EXCEPTION 'Cannot condemn more copies than exist'; END IF;

  INSERT INTO public.book_condemnations (book_id, accession_number, book_title, copies, reason, book_condition, notes, condemned_by)
  VALUES (p_book_id, b.accession_number, b.title, n, COALESCE(p_reason,'damaged'), p_condition, p_notes, auth.uid())
  RETURNING id INTO v_id;

  UPDATE public.books
    SET total_copies = GREATEST(total_copies - n, 0),
        available_copies = GREATEST(available_copies - n, 0),
        condemned_copies = condemned_copies + n,
        updated_at = now()
  WHERE id = p_book_id;
  RETURN v_id;
END; $$;
REVOKE EXECUTE ON FUNCTION public.condemn_book(uuid, integer, text, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.condemn_book(uuid, integer, text, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.approve_reading_entry(p_reading_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; v_pts integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  SELECT * INTO r FROM public.reading_history WHERE id = p_reading_id;
  IF r IS NULL THEN RAISE EXCEPTION 'Entry not found'; END IF;
  IF r.status = 'approved' THEN RETURN 0; END IF;

  v_pts := COALESCE(r.points_earned, 0);
  IF v_pts = 0 THEN
    SELECT COALESCE((value)::text::integer, 25) INTO v_pts FROM public.system_settings WHERE key = 'points_per_book_read';
    v_pts := COALESCE(v_pts, 25);
  END IF;

  UPDATE public.reading_history SET status = 'approved', points_earned = v_pts WHERE id = p_reading_id;
  UPDATE public.profiles SET points = COALESCE(points,0) + v_pts WHERE id = r.user_id;
  PERFORM public.notify_user(r.user_id, 'Reading approved',
    'Your reading entry "' || COALESCE(r.book_title,'') || '" was approved (+' || v_pts || ' points).', 'success');
  RETURN v_pts;
END; $$;
REVOKE EXECUTE ON FUNCTION public.approve_reading_entry(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.approve_reading_entry(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_streak_points()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_pts integer; v_last date; v_streak integer;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT streak_last_claimed INTO v_last FROM public.profiles WHERE id = v_uid;
  IF v_last = CURRENT_DATE THEN RETURN 0; END IF;
  SELECT current_streak INTO v_streak FROM public.login_streaks WHERE user_id = v_uid;
  IF COALESCE(v_streak,0) < 1 THEN RETURN 0; END IF;

  SELECT COALESCE((value)::text::integer, 10) INTO v_pts FROM public.system_settings WHERE key = 'points_per_daily_streak';
  v_pts := COALESCE(v_pts, 10);

  UPDATE public.profiles
    SET points = COALESCE(points,0) + v_pts, streak_last_claimed = CURRENT_DATE
  WHERE id = v_uid;
  RETURN v_pts;
END; $$;
REVOKE EXECUTE ON FUNCTION public.claim_streak_points() FROM anon;
GRANT EXECUTE ON FUNCTION public.claim_streak_points() TO authenticated;

CREATE OR REPLACE FUNCTION public.get_book_borrow_counts()
RETURNS TABLE(book_id uuid, borrow_count bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT bi.book_id, COUNT(*)::bigint FROM public.book_issues bi GROUP BY bi.book_id;
$$;
GRANT EXECUTE ON FUNCTION public.get_book_borrow_counts() TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_school_leaderboard_stats()
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COUNT(*)::bigint, COALESCE(SUM(points),0)::bigint,
         COALESCE(AVG(points),0)::numeric
  FROM public.profiles WHERE role = 'student' AND is_approved = true;
$$;
REVOKE EXECUTE ON FUNCTION public.get_school_leaderboard_stats() FROM anon;
GRANT EXECUTE ON FUNCTION public.get_school_leaderboard_stats() TO authenticated;

DROP FUNCTION IF EXISTS public.get_teacher_class_students(text);
CREATE OR REPLACE FUNCTION public.get_teacher_class_students(p_class text)
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, admission_number text, points integer, avatar_url text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.admission_number, p.points, p.avatar_url
  FROM public.profiles p
  WHERE p.role = 'student' AND p.is_approved = true AND p.student_class = p_class
  ORDER BY p.first_name;
$$;
REVOKE EXECUTE ON FUNCTION public.get_teacher_class_students(text) FROM anon;
GRANT EXECUTE ON FUNCTION public.get_teacher_class_students(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.sync_missing_auth_profiles()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  INSERT INTO public.profiles (id, email, first_name, last_name, role, student_class, roll_number, admission_number, username, phone, is_approved, needs_profile_update)
  SELECT u.id, u.email,
    COALESCE(u.raw_user_meta_data->>'first_name',''),
    COALESCE(u.raw_user_meta_data->>'last_name',''),
    COALESCE(u.raw_user_meta_data->>'role','student'),
    u.raw_user_meta_data->>'student_class',
    u.raw_user_meta_data->>'roll_number',
    u.raw_user_meta_data->>'admission_number',
    COALESCE(u.raw_user_meta_data->>'username', u.raw_user_meta_data->>'admission_number'),
    u.raw_user_meta_data->>'phone',
    true, true
  FROM auth.users u
  LEFT JOIN public.profiles p ON p.id = u.id
  WHERE p.id IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END; $$;
REVOKE EXECUTE ON FUNCTION public.sync_missing_auth_profiles() FROM anon;
GRANT EXECUTE ON FUNCTION public.sync_missing_auth_profiles() TO authenticated;

-- ============ 6. COMMUNITY / SOCIAL BADGE STATS ============
CREATE OR REPLACE FUNCTION public.get_user_activity_stats(_user_id uuid)
RETURNS TABLE(posts_count integer, comments_count integer, friends_count integer, books_issued integer, reviews_count integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    (SELECT COUNT(*)::int FROM public.posts WHERE user_id = _user_id),
    (SELECT COUNT(*)::int FROM public.post_comments WHERE user_id = _user_id),
    (SELECT COUNT(*)::int FROM public.friendships f WHERE f.status = 'accepted' AND (f.requester_id = _user_id OR f.addressee_id = _user_id)),
    (SELECT COUNT(*)::int FROM public.book_issues WHERE user_id = _user_id),
    (SELECT COUNT(*)::int FROM public.book_reviews WHERE user_id = _user_id);
$$;
REVOKE EXECUTE ON FUNCTION public.get_user_activity_stats(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.get_user_activity_stats(uuid) TO authenticated;

-- ============ 7. SEED SETTINGS + BADGES ============
INSERT INTO public.system_settings (key, value) VALUES
  ('points_per_daily_streak', '10'::jsonb),
  ('points_per_book_read', '25'::jsonb),
  ('points_per_quiz_passed', '20'::jsonb),
  ('points_per_review', '5'::jsonb)
ON CONFLICT (key) DO NOTHING;

INSERT INTO public.badges (name, description, icon_name, color, points, criteria_type, criteria_value, is_active)
SELECT v.name, v.description, v.icon_name, v.color, v.points, v.criteria_type, v.criteria_value, true
FROM (VALUES
  ('First Post', 'Share your first post in the community', 'MessageSquare', 'blue', 10, 'posts_count', 1),
  ('Community Voice', 'Publish 10 community posts', 'Megaphone', 'blue', 40, 'posts_count', 10),
  ('Story Teller', 'Publish 25 community posts', 'PenLine', 'indigo', 80, 'posts_count', 25),
  ('Helpful Reply', 'Post your first reply', 'MessageCircle', 'green', 10, 'comments_count', 1),
  ('Conversation Starter', 'Post 25 replies in the community', 'MessagesSquare', 'green', 50, 'comments_count', 25),
  ('Discussion Master', 'Post 100 replies in the community', 'Users', 'emerald', 120, 'comments_count', 100),
  ('First Friend', 'Make your first friend', 'UserPlus', 'pink', 10, 'friends_count', 1),
  ('Well Connected', 'Make 10 friends', 'Users2', 'pink', 50, 'friends_count', 10),
  ('Social Star', 'Make 25 friends', 'Sparkles', 'purple', 100, 'friends_count', 25),
  ('Borrower', 'Borrow your first library book', 'BookOpen', 'amber', 10, 'books_issued', 1),
  ('Frequent Borrower', 'Borrow 10 library books', 'Library', 'amber', 60, 'books_issued', 10),
  ('Book Critic', 'Write 5 book reviews', 'Star', 'yellow', 40, 'reviews_count', 5)
) AS v(name, description, icon_name, color, points, criteria_type, criteria_value)
WHERE NOT EXISTS (SELECT 1 FROM public.badges b WHERE b.name = v.name);

-- >>> FILE: 20260801005406_b0143397-54c2-438d-b7b7-e194db7dfaaa.sql
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS media_url text,
  ADD COLUMN IF NOT EXISTS media_type text;

DROP POLICY IF EXISTS "community media read" ON storage.objects;
CREATE POLICY "community media read" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'community-media');

DROP POLICY IF EXISTS "community media own insert" ON storage.objects;
CREATE POLICY "community media own insert" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'community-media' AND (storage.foldername(name))[1] = auth.uid()::text);

DROP POLICY IF EXISTS "community media own update" ON storage.objects;
CREATE POLICY "community media own update" ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'community-media' AND (storage.foldername(name))[1] = auth.uid()::text);

DROP POLICY IF EXISTS "community media own delete" ON storage.objects;
CREATE POLICY "community media own delete" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'community-media' AND (storage.foldername(name))[1] = auth.uid()::text);

-- >>> FILE: 20260801191000_distinct_filters_and_catalog.sql
-- 1. Create a function to get distinct values for catalog filters efficiently
CREATE OR REPLACE FUNCTION public.get_distinct_book_filters()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  res json;
BEGIN
  SELECT json_build_object(
    'categories', (SELECT coalesce(json_agg(distinct category), '[]'::json) FROM public.books WHERE category IS NOT NULL AND category <> ''),
    'subjects', (SELECT coalesce(json_agg(distinct subject), '[]'::json) FROM public.books WHERE subject IS NOT NULL AND subject <> ''),
    'class_levels', (SELECT coalesce(json_agg(distinct class_level), '[]'::json) FROM public.books WHERE class_level IS NOT NULL AND class_level <> ''),
    'languages', (SELECT coalesce(json_agg(distinct language), '[]'::json) FROM public.books WHERE language IS NOT NULL AND language <> ''),
    'authors', (SELECT coalesce(json_agg(distinct author), '[]'::json) FROM public.books WHERE author IS NOT NULL AND author <> '')
  ) INTO res;
  RETURN res;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_distinct_book_filters() TO authenticated;

-- 2. Make avatars bucket public so getPublicUrl works instantly and synchronously
UPDATE storage.buckets
SET public = true
WHERE id = 'avatars';


-- >>> FILE: 20260801191500_update_leaderboard_avatar.sql
-- Drop first because signature (return columns) is changing
DROP FUNCTION IF EXISTS public.get_leaderboard_data(text);

CREATE OR REPLACE FUNCTION public.get_leaderboard_data(class_filter TEXT DEFAULT NULL)
RETURNS TABLE(id UUID, first_name TEXT, last_name TEXT, student_class TEXT, points INTEGER, avatar_url TEXT)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.first_name, p.last_name, p.student_class, p.points, p.avatar_url
  FROM public.profiles p
  WHERE p.role = 'student'
    AND p.is_approved = true
    AND (class_filter IS NULL OR p.student_class = class_filter)
  ORDER BY p.points DESC;
$$;


-- >>> FILE: 20260801193000_teacher_rls_and_approval_fixes.sql
-- 1. Redefine is_staff_or_admin to include 'teacher' role so they pass RLS checks
CREATE OR REPLACE FUNCTION public.is_staff_or_admin(_uid uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = _uid AND role IN ('admin','staff','librarian','teacher')
  )
$$;

-- 2. Redefine update_challenge_progress with search_path = public to fix reading approval trigger error
CREATE OR REPLACE FUNCTION public.update_challenge_progress(
  p_user_id UUID,
  p_challenge_type TEXT,
  p_increment INTEGER DEFAULT 1
)
RETURNS VOID AS $$
DECLARE
  challenge_record RECORD;
  current_prog INTEGER;
BEGIN
  -- Loop through all active challenges of the specified type
  FOR challenge_record IN 
    SELECT id, target_value, reward_points 
    FROM public.challenges 
    WHERE type = p_challenge_type AND is_active = true
  LOOP
    -- Insert or update progress
    INSERT INTO public.challenge_progress (challenge_id, user_id, current_progress)
    VALUES (challenge_record.id, p_user_id, p_increment)
    ON CONFLICT (challenge_id, user_id)
    DO UPDATE SET 
      current_progress = challenge_progress.current_progress + p_increment,
      is_completed = CASE 
        WHEN challenge_progress.current_progress + p_increment >= challenge_record.target_value 
        THEN true 
        ELSE challenge_progress.is_completed 
      END,
      completed_at = CASE 
        WHEN challenge_progress.current_progress + p_increment >= challenge_record.target_value AND challenge_progress.completed_at IS NULL
        THEN now()
        ELSE challenge_progress.completed_at
      END;
    
    -- Award points if challenge is completed
    SELECT current_progress INTO current_prog
    FROM public.challenge_progress
    WHERE challenge_id = challenge_record.id AND user_id = p_user_id;
    
    IF current_prog >= challenge_record.target_value THEN
      UPDATE public.profiles 
      SET points = points + challenge_record.reward_points
      WHERE id = p_user_id AND id NOT IN (
        SELECT user_id FROM public.challenge_progress 
        WHERE challenge_id = challenge_record.id 
        AND user_id = p_user_id 
        AND completed_at < now() - INTERVAL '1 second'
      );
    END IF;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 3. Redefine get_teacher_class_students to return is_approved and include pending students
DROP FUNCTION IF EXISTS public.get_teacher_class_students(text);
CREATE OR REPLACE FUNCTION public.get_teacher_class_students(p_class text)
RETURNS TABLE(id uuid, first_name text, last_name text, username text, student_class text, admission_number text, points integer, avatar_url text, is_approved boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.first_name, p.last_name, p.username, p.student_class, p.admission_number, p.points, p.avatar_url, p.is_approved
  FROM public.profiles p
  WHERE p.role = 'student' AND p.student_class = p_class
  ORDER BY p.first_name;
$$;
GRANT EXECUTE ON FUNCTION public.get_teacher_class_students(text) TO authenticated;


-- >>> FILE: 20260801194000_multi_accession_books.sql
-- ============================================================
-- MULTI-ACCESSION & POPULARITY TRACKING MIGRATION
-- ============================================================

-- 1. Add accession_numbers array column to books
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS accession_numbers text[] DEFAULT '{}';

-- 2. Add issue_count column for catalog popularity sorting
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS issue_count integer NOT NULL DEFAULT 0;

-- 3. Migrate existing single accession_number into the array
UPDATE public.books
SET accession_numbers = ARRAY[accession_number]
WHERE accession_number IS NOT NULL
  AND accession_number != ''
  AND (accession_numbers IS NULL OR accession_numbers = '{}' OR array_length(accession_numbers, 1) IS NULL);

-- 4. Back-fill issue_count from existing book_issues records
UPDATE public.books b
SET issue_count = (
  SELECT COUNT(*)
  FROM public.book_issues bi
  WHERE bi.book_id = b.id
);

-- 5. Function to keep issue_count in sync
CREATE OR REPLACE FUNCTION public.update_book_issue_count()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE public.books SET issue_count = issue_count + 1 WHERE id = NEW.book_id;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE public.books SET issue_count = GREATEST(issue_count - 1, 0) WHERE id = OLD.book_id;
  END IF;
  RETURN NULL;
END;
$$;

-- 6. Trigger on book_issues to keep issue_count updated
DROP TRIGGER IF EXISTS trg_update_book_issue_count ON public.book_issues;
CREATE TRIGGER trg_update_book_issue_count
  AFTER INSERT OR DELETE ON public.book_issues
  FOR EACH ROW EXECUTE FUNCTION public.update_book_issue_count();

-- 7. Helper: get available accession numbers for a book
CREATE OR REPLACE FUNCTION public.get_available_accessions(p_book_id uuid)
RETURNS text[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE(
    ARRAY(
      SELECT unnest(b.accession_numbers)
      EXCEPT
      SELECT bi.accession_number
      FROM public.book_issues bi
      WHERE bi.book_id = p_book_id
        AND bi.status = 'issued'
        AND bi.accession_number IS NOT NULL
    ),
    b.accession_numbers
  )
  FROM public.books b
  WHERE b.id = p_book_id;
$$;

GRANT EXECUTE ON FUNCTION public.get_available_accessions(uuid) TO authenticated;

-- 8. Redefine issue_book_to_user to support explicit physical copy accession number selection
DROP FUNCTION IF EXISTS public.issue_book_to_user(uuid, uuid, date);
CREATE OR REPLACE FUNCTION public.issue_book_to_user(
  p_book_id uuid,
  p_user_id uuid,
  p_issue_date date DEFAULT CURRENT_DATE,
  p_accession_number text DEFAULT NULL
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE 
  v_id uuid; 
  v_acc text; 
  v_avail integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  SELECT available_copies INTO v_avail FROM public.books WHERE id = p_book_id FOR UPDATE;
  IF v_avail IS NULL OR v_avail < 1 THEN RAISE EXCEPTION 'No copies available'; END IF;

  -- Resolve accession number to use
  IF p_accession_number IS NOT NULL AND p_accession_number != '' THEN
    v_acc := p_accession_number;
  ELSE
    -- Fetch the first available accession number that is not currently checked out
    SELECT unnest(available_accs) INTO v_acc
    FROM (
      SELECT public.get_available_accessions(p_book_id) AS available_accs
    ) sub
    LIMIT 1;
    
    -- Fallback to the default single accession_number column if no array matches
    IF v_acc IS NULL THEN
      SELECT accession_number INTO v_acc FROM public.books WHERE id = p_book_id;
    END IF;
  END IF;

  INSERT INTO public.book_issues (book_id, user_id, issue_date, due_date, status, accession_number)
  VALUES (p_book_id, p_user_id, p_issue_date, p_issue_date, 'issued', v_acc)
  RETURNING id INTO v_id;

  UPDATE public.books SET available_copies = GREATEST(available_copies - 1, 0) WHERE id = p_book_id;
  RETURN v_id;
END; $$;

GRANT EXECUTE ON FUNCTION public.issue_book_to_user(uuid, uuid, date, text) TO authenticated;

-- 9. Add employee_code to profiles for teachers (mirrors student admission_number for display)
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS employee_code TEXT;


-- >>> FILE: 20260802023543_3edfd7e4-49b0-4b05-a71a-b15a25b108d2.sql
ALTER TABLE public.books
  ADD COLUMN IF NOT EXISTS shelf_number text,
  ADD COLUMN IF NOT EXISTS cupboard_number text,
  ADD COLUMN IF NOT EXISTS accession_numbers text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS issue_count integer NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS books_title_lower_idx ON public.books (lower(title));
CREATE INDEX IF NOT EXISTS books_author_lower_idx ON public.books (lower(author));
CREATE INDEX IF NOT EXISTS books_accession_idx ON public.books (accession_number);
CREATE INDEX IF NOT EXISTS books_issue_count_idx ON public.books (issue_count DESC);

DROP FUNCTION IF EXISTS public.get_distinct_book_filters();

CREATE OR REPLACE FUNCTION public.get_distinct_book_filters()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT jsonb_build_object(
    'categories', (SELECT coalesce(jsonb_agg(DISTINCT category ORDER BY category), '[]'::jsonb) FROM public.books WHERE category IS NOT NULL AND category <> ''),
    'subjects', (SELECT coalesce(jsonb_agg(DISTINCT subject ORDER BY subject), '[]'::jsonb) FROM public.books WHERE subject IS NOT NULL AND subject <> ''),
    'class_levels', (SELECT coalesce(jsonb_agg(DISTINCT class_level ORDER BY class_level), '[]'::jsonb) FROM public.books WHERE class_level IS NOT NULL AND class_level <> ''),
    'languages', (SELECT coalesce(jsonb_agg(DISTINCT language ORDER BY language), '[]'::jsonb) FROM public.books WHERE language IS NOT NULL AND language <> ''),
    'authors', (SELECT coalesce(jsonb_agg(DISTINCT author ORDER BY author), '[]'::jsonb) FROM public.books WHERE author IS NOT NULL AND author <> '')
  );
$$;

REVOKE ALL ON FUNCTION public.get_distinct_book_filters() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_distinct_book_filters() TO anon, authenticated;

UPDATE public.books b
SET issue_count = c.cnt
FROM (SELECT book_id, count(*) cnt FROM public.book_issues GROUP BY book_id) c
WHERE c.book_id = b.id AND b.issue_count = 0;

-- >>> FILE: 20260802023704_5ae4d14a-5da4-4278-bbae-9a133560ab31.sql
CREATE OR REPLACE FUNCTION public.get_available_accessions(p_book_id uuid)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce(array_agg(a ORDER BY a), '{}')
  FROM (
    SELECT unnest(
      CASE WHEN coalesce(array_length(b.accession_numbers, 1), 0) > 0
           THEN b.accession_numbers
           ELSE array_remove(ARRAY[b.accession_number], NULL)
      END
    ) AS a
    FROM public.books b
    WHERE b.id = p_book_id
  ) s
  WHERE a IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM public.book_issues i
      WHERE i.book_id = p_book_id
        AND i.accession_number = s.a
        AND i.status <> 'returned'
    );
$$;

REVOKE ALL ON FUNCTION public.get_available_accessions(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_available_accessions(uuid) TO authenticated;

-- >>> FILE: 20260802052800_add_notification_fields.sql
ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS action_link TEXT;


-- >>> FILE: 20260802054200_create_push_subscriptions.sql
CREATE TABLE IF NOT EXISTS public.push_subscriptions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  subscription_object JSONB NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE public.push_subscriptions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage their own push subscriptions"
  ON public.push_subscriptions
  FOR ALL
  USING (auth.uid() = user_id);


-- >>> FILE: 20260802055500_push_subscriptions_unique.sql
ALTER TABLE public.push_subscriptions
  ADD CONSTRAINT push_subscriptions_user_id_key UNIQUE (user_id);


-- >>> FILE: 20260804000000_event_submissions.sql

-- Add submission configuration columns to library_events
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS allow_submissions BOOLEAN DEFAULT false;
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS submission_types TEXT[] DEFAULT ARRAY['image', 'pdf']::TEXT[];
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS max_submission_days INTEGER DEFAULT 1;

-- Create event_submissions table
CREATE TABLE IF NOT EXISTS public.event_submissions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id uuid NOT NULL REFERENCES public.library_events(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    day_number integer NOT NULL,
    file_url text NOT NULL,
    file_type text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(event_id, user_id, day_number)
);

-- RLS policies for event_submissions
ALTER TABLE public.event_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "submissions own read" ON public.event_submissions;
CREATE POLICY "submissions own read" ON public.event_submissions FOR SELECT TO authenticated
    USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "submissions own insert" ON public.event_submissions;
CREATE POLICY "submissions own insert" ON public.event_submissions FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "submissions own update" ON public.event_submissions;
CREATE POLICY "submissions own update" ON public.event_submissions FOR UPDATE TO authenticated
    USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "submissions own delete" ON public.event_submissions;
CREATE POLICY "submissions own delete" ON public.event_submissions FOR DELETE TO authenticated
    USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

-- Add storage bucket for event submissions if not exists
INSERT INTO storage.buckets (id, name, public)
VALUES ('event-submissions', 'event-submissions', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public Access" ON storage.objects;
CREATE POLICY "Public Access" ON storage.objects FOR SELECT
USING ( bucket_id = 'event-submissions' );

DROP POLICY IF EXISTS "Auth Insert" ON storage.objects;
CREATE POLICY "Auth Insert" ON storage.objects FOR INSERT TO authenticated
WITH CHECK ( bucket_id = 'event-submissions' );

DROP POLICY IF EXISTS "Auth Update" ON storage.objects;
CREATE POLICY "Auth Update" ON storage.objects FOR UPDATE TO authenticated
USING ( bucket_id = 'event-submissions' );

DROP POLICY IF EXISTS "Auth Delete" ON storage.objects;
CREATE POLICY "Auth Delete" ON storage.objects FOR DELETE TO authenticated
USING ( bucket_id = 'event-submissions' );




-- >>> FILE: 20260804000001_badge_triggers.sql

-- Database function to check and award badges
CREATE OR REPLACE FUNCTION public.check_and_award_badges(p_user_id uuid)
RETURNS void AS $$
DECLARE
  v_badge RECORD;
  v_val INTEGER;
  v_books_read INTEGER;
  v_quizzes_completed INTEGER;
  v_current_streak INTEGER;
  v_posts_count INTEGER;
  v_comments_count INTEGER;
  v_friends_count INTEGER;
  v_books_issued INTEGER;
  v_reviews_count INTEGER;
  v_points INTEGER;
BEGIN
  -- Fetch current stats
  SELECT COALESCE(points, 0) INTO v_points FROM public.profiles WHERE id = p_user_id;
  
  SELECT COUNT(*)::integer INTO v_books_read FROM public.reading_history WHERE user_id = p_user_id AND status = 'approved';
  SELECT COUNT(*)::integer INTO v_quizzes_completed FROM public.quiz_results WHERE user_id = p_user_id;
  SELECT COALESCE(current_streak, 0) INTO v_current_streak FROM public.login_streaks WHERE user_id = p_user_id;
  SELECT COUNT(*)::integer INTO v_posts_count FROM public.posts WHERE user_id = p_user_id;
  SELECT COUNT(*)::integer INTO v_comments_count FROM public.post_comments WHERE user_id = p_user_id;
  
  SELECT COUNT(*)::integer INTO v_friends_count FROM public.friendships 
  WHERE (requester_id = p_user_id OR addressee_id = p_user_id) AND status = 'accepted';
  
  SELECT COUNT(*)::integer INTO v_books_issued FROM public.book_issues WHERE user_id = p_user_id;
  SELECT COUNT(*)::integer INTO v_reviews_count FROM public.book_reviews WHERE user_id = p_user_id;

  -- Loop through active auto-badges
  FOR v_badge IN 
    SELECT * FROM public.badges WHERE is_active = true AND criteria_type IS NOT NULL AND criteria_type <> 'manual'
  LOOP
    -- Get metric value
    CASE v_badge.criteria_type
      WHEN 'points' THEN v_val := v_points;
      WHEN 'books_read' THEN v_val := v_books_read;
      WHEN 'quizzes_completed' THEN v_val := v_quizzes_completed;
      WHEN 'login_streak' THEN v_val := v_current_streak;
      WHEN 'posts_count' THEN v_val := v_posts_count;
      WHEN 'comments_count' THEN v_val := v_comments_count;
      WHEN 'friends_count' THEN v_val := v_friends_count;
      WHEN 'books_issued' THEN v_val := v_books_issued;
      WHEN 'reviews_count' THEN v_val := v_reviews_count;
      ELSE v_val := 0;
    END CASE;

    -- Award if qualifies and not already awarded
    IF v_val >= COALESCE(v_badge.criteria_value, 0) THEN
      INSERT INTO public.badge_awards (user_id, badge_id, award_type)
      VALUES (p_user_id, v_badge.id, 'auto')
      ON CONFLICT (user_id, badge_id) DO NOTHING;
    END IF;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Expose function as RPC for frontend calls
GRANT EXECUTE ON FUNCTION public.check_and_award_badges(uuid) TO authenticated;

-- Trigger function for tables that have a user_id column
CREATE OR REPLACE FUNCTION public.tg_check_user_badges()
RETURNS trigger AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM public.check_and_award_badges(OLD.user_id);
    RETURN OLD;
  END IF;
  PERFORM public.check_and_award_badges(NEW.user_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Separate trigger function for the profiles table (PK is "id", not "user_id")
CREATE OR REPLACE FUNCTION public.tg_check_profile_badges()
RETURNS trigger AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM public.check_and_award_badges(OLD.id);
    RETURN OLD;
  END IF;
  PERFORM public.check_and_award_badges(NEW.id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Triggers for various tables
DROP TRIGGER IF EXISTS trg_profile_points_badge ON public.profiles;
CREATE TRIGGER trg_profile_points_badge
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.tg_check_profile_badges();


DROP TRIGGER IF EXISTS trg_reading_badge ON public.reading_history;
CREATE TRIGGER trg_reading_badge
  AFTER INSERT OR UPDATE ON public.reading_history
  FOR EACH ROW
  EXECUTE FUNCTION public.tg_check_user_badges();

DROP TRIGGER IF EXISTS trg_quiz_badge ON public.quiz_results;
CREATE TRIGGER trg_quiz_badge
  AFTER INSERT ON public.quiz_results
  FOR EACH ROW
  EXECUTE FUNCTION public.tg_check_user_badges();

DROP TRIGGER IF EXISTS trg_streak_badge ON public.login_streaks;
CREATE TRIGGER trg_streak_badge
  AFTER INSERT OR UPDATE ON public.login_streaks
  FOR EACH ROW
  EXECUTE FUNCTION public.tg_check_user_badges();



-- >>> FILE: 20260804100000_condemnation_simplified.sql
-- Simplified Condemnation Module Migration

-- Create Condemnation Batches table to group entries for reports
CREATE TABLE IF NOT EXISTS public.condemnation_batches (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    batch_number text NOT NULL,
    fund_source text NOT NULL DEFAULT 'SCHOOL_FUND',
    created_by uuid REFERENCES public.profiles(id),
    created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.condemnation_batches TO authenticated;
GRANT ALL ON public.condemnation_batches TO service_role;
ALTER TABLE public.condemnation_batches ENABLE ROW LEVEL SECURITY;
CREATE POLICY "staff manage condemnation_batches" ON public.condemnation_batches FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));


-- Modify book_condemnations to add the new fields
ALTER TABLE public.book_condemnations
    ADD COLUMN IF NOT EXISTS batch_id uuid REFERENCES public.condemnation_batches(id) ON DELETE CASCADE,
    ADD COLUMN IF NOT EXISTS cost numeric(10,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS discount_pct numeric(5,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS year_of_purchase integer,
    ADD COLUMN IF NOT EXISTS date_became_unserviceable date,
    ADD COLUMN IF NOT EXISTS other_reason_note text,
    ADD COLUMN IF NOT EXISTS fund_source text DEFAULT 'SCHOOL_FUND';

ALTER TABLE public.book_condemnations
    ADD COLUMN IF NOT EXISTS discount_amount numeric(10,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS rate numeric(10,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS depreciation_amount numeric(10,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS net_value numeric(10,2) DEFAULT 0,
    ADD COLUMN IF NOT EXISTS years_in_use integer DEFAULT 0;

CREATE OR REPLACE FUNCTION public.calculate_condemnation_financials()
RETURNS TRIGGER AS $$
DECLARE
    depreciation_rate numeric := 0.95;
BEGIN
    NEW.discount_amount := COALESCE(NEW.cost, 0) * (COALESCE(NEW.discount_pct, 0) / 100.0);
    NEW.rate := COALESCE(NEW.cost, 0) - NEW.discount_amount;
    NEW.depreciation_amount := NEW.rate * depreciation_rate;
    NEW.net_value := NEW.rate - NEW.depreciation_amount;
    
    IF NEW.year_of_purchase IS NOT NULL AND NEW.date_became_unserviceable IS NOT NULL THEN
        NEW.years_in_use := EXTRACT(YEAR FROM NEW.date_became_unserviceable) - NEW.year_of_purchase;
    ELSE
        NEW.years_in_use := 0;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_condemnation_financials ON public.book_condemnations;
CREATE TRIGGER trg_condemnation_financials
BEFORE INSERT OR UPDATE ON public.book_condemnations
FOR EACH ROW EXECUTE FUNCTION public.calculate_condemnation_financials();

-- Update RPC to support batch_id and financials
CREATE OR REPLACE FUNCTION public.condemn_book_v2(
    p_batch_id uuid,
    p_book_id uuid,
    p_accession_number text,
    p_title text,
    p_year integer,
    p_cost numeric,
    p_reason text,
    p_fund text DEFAULT 'SCHOOL_FUND'
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
    v_id uuid;
    v_batch_id uuid := p_batch_id;
BEGIN
    IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
    
    IF v_batch_id IS NULL THEN
        INSERT INTO public.condemnation_batches (batch_number, fund_source, created_by)
        VALUES ('COND-' || to_char(now(), 'YYYYMMDD-HH24MISS'), p_fund, auth.uid())
        RETURNING id INTO v_batch_id;
    END IF;

    INSERT INTO public.book_condemnations (
        batch_id, book_id, accession_number, book_title,
        year_of_purchase, cost, reason, date_became_unserviceable, condemned_by, fund_source
    ) VALUES (
        v_batch_id, p_book_id, p_accession_number, p_title,
        p_year, p_cost, p_reason, CURRENT_DATE, auth.uid(), p_fund
    ) RETURNING id INTO v_id;
    
    -- update books if book_id is provided
    IF p_book_id IS NOT NULL THEN
        UPDATE public.books
        SET total_copies = GREATEST(total_copies - 1, 0),
            available_copies = GREATEST(available_copies - 1, 0),
            condemned_copies = condemned_copies + 1,
            updated_at = now()
        WHERE id = p_book_id;
    END IF;

    RETURN v_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.condemn_book_v2(uuid, uuid, text, text, integer, numeric, text, text) TO authenticated;


-- >>> FILE: 20260805025803_30c83808-ab3f-4c39-979a-9e18af6d580f.sql
CREATE TABLE IF NOT EXISTS public.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid,
  admission_number text,
  full_name text NOT NULL,
  email text,
  student_class text,
  role text,
  category text NOT NULL DEFAULT 'general',
  subject text NOT NULL,
  description text NOT NULL,
  priority text NOT NULL DEFAULT 'normal',
  status text NOT NULL DEFAULT 'open',
  admin_response text,
  assigned_to uuid,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.support_tickets TO authenticated;
GRANT INSERT ON public.support_tickets TO anon;
GRANT ALL ON public.support_tickets TO service_role;

ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can submit a ticket" ON public.support_tickets;
CREATE POLICY "Anyone can submit a ticket" ON public.support_tickets FOR INSERT TO anon, authenticated WITH CHECK (true);
DROP POLICY IF EXISTS "Users view own tickets, staff view all" ON public.support_tickets;
CREATE POLICY "Users view own tickets, staff view all" ON public.support_tickets FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff update tickets" ON public.support_tickets;
CREATE POLICY "Staff update tickets" ON public.support_tickets FOR UPDATE TO authenticated USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff delete tickets" ON public.support_tickets;
CREATE POLICY "Staff delete tickets" ON public.support_tickets FOR DELETE TO authenticated USING (public.is_staff_or_admin(auth.uid()));

DROP TRIGGER IF EXISTS trg_support_tickets_updated ON public.support_tickets;
CREATE TRIGGER trg_support_tickets_updated BEFORE UPDATE ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE INDEX IF NOT EXISTS idx_support_tickets_user ON public.support_tickets(user_id);
CREATE INDEX IF NOT EXISTS idx_support_tickets_status ON public.support_tickets(status);

CREATE TABLE IF NOT EXISTS public.support_ticket_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  sender_id uuid,
  sender_name text,
  is_staff boolean NOT NULL DEFAULT false,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT ON public.support_ticket_messages TO authenticated;
GRANT ALL ON public.support_ticket_messages TO service_role;

ALTER TABLE public.support_ticket_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "View messages on visible tickets" ON public.support_ticket_messages;
CREATE POLICY "View messages on visible tickets" ON public.support_ticket_messages FOR SELECT TO authenticated
USING (EXISTS (SELECT 1 FROM public.support_tickets t WHERE t.id = ticket_id AND (t.user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))));
DROP POLICY IF EXISTS "Reply on visible tickets" ON public.support_ticket_messages;
CREATE POLICY "Reply on visible tickets" ON public.support_ticket_messages FOR INSERT TO authenticated
WITH CHECK (sender_id = auth.uid() AND EXISTS (SELECT 1 FROM public.support_tickets t WHERE t.id = ticket_id AND (t.user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))));

DROP TRIGGER IF EXISTS trg_ticket_messages_updated ON public.support_ticket_messages;
CREATE INDEX IF NOT EXISTS idx_ticket_messages_ticket ON public.support_ticket_messages(ticket_id);

-- Lookup for the public support form (no email/contact exposure)
CREATE OR REPLACE FUNCTION public.lookup_member_by_admission(p_admission text)
RETURNS TABLE(full_name text, student_class text, role text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT TRIM(COALESCE(p.first_name,'') || ' ' || COALESCE(p.last_name,'')), p.student_class, p.role
  FROM public.profiles p
  WHERE p.admission_number = p_admission AND p.is_approved = true
  LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.lookup_member_by_admission(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.lookup_member_by_admission(text) TO anon, authenticated;

-- Notify staff-free helper: notify ticket owner when admin responds
CREATE OR REPLACE FUNCTION public.tg_notify_ticket_update()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.user_id IS NOT NULL AND (NEW.status IS DISTINCT FROM OLD.status OR NEW.admin_response IS DISTINCT FROM OLD.admin_response) THEN
    PERFORM public.notify_user(NEW.user_id, 'Support ticket updated',
      'Your ticket "' || COALESCE(NEW.subject,'') || '" is now ' || COALESCE(NEW.status,'open') || '.',
      CASE WHEN NEW.status = 'resolved' THEN 'success' ELSE 'info' END);
  END IF;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS notify_ticket_update ON public.support_tickets;
CREATE TRIGGER notify_ticket_update AFTER UPDATE ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.tg_notify_ticket_update();

-- >>> FILE: 20260805025921_6de7cea6-ff30-45ba-918f-41a2d6641cee.sql
-- Notifications: rich content
ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS image_url text;
ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS action_link text;

-- Library events: multi-day activity submissions
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS allow_submissions boolean NOT NULL DEFAULT false;
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS submission_types text[] NOT NULL DEFAULT ARRAY['image','pdf'];
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS max_submission_days integer NOT NULL DEFAULT 1;

CREATE TABLE IF NOT EXISTS public.event_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid NOT NULL REFERENCES public.library_events(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  day_number integer NOT NULL DEFAULT 1,
  file_url text,
  file_type text,
  note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (event_id, user_id, day_number)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.event_submissions TO authenticated;
GRANT ALL ON public.event_submissions TO service_role;
ALTER TABLE public.event_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Own or staff view submissions" ON public.event_submissions;
CREATE POLICY "Own or staff view submissions" ON public.event_submissions FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Users add own submissions" ON public.event_submissions;
CREATE POLICY "Users add own submissions" ON public.event_submissions FOR INSERT TO authenticated
WITH CHECK (user_id = auth.uid());
DROP POLICY IF EXISTS "Users update own submissions" ON public.event_submissions;
CREATE POLICY "Users update own submissions" ON public.event_submissions FOR UPDATE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Users delete own submissions" ON public.event_submissions;
CREATE POLICY "Users delete own submissions" ON public.event_submissions FOR DELETE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP TRIGGER IF EXISTS trg_event_submissions_updated ON public.event_submissions;
CREATE TRIGGER trg_event_submissions_updated BEFORE UPDATE ON public.event_submissions
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Web push subscriptions
CREATE TABLE IF NOT EXISTS public.push_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE,
  subscription_object jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.push_subscriptions TO authenticated;
GRANT ALL ON public.push_subscriptions TO service_role;
ALTER TABLE public.push_subscriptions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users manage own push subscription" ON public.push_subscriptions;
CREATE POLICY "Users manage own push subscription" ON public.push_subscriptions FOR ALL TO authenticated
USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

DROP TRIGGER IF EXISTS trg_push_subscriptions_updated ON public.push_subscriptions;
CREATE TRIGGER trg_push_subscriptions_updated BEFORE UPDATE ON public.push_subscriptions
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Condemnation batches + richer condemnation entries
CREATE TABLE IF NOT EXISTS public.condemnation_batches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_number text NOT NULL,
  fund_source text NOT NULL DEFAULT 'VVN',
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.condemnation_batches TO authenticated;
GRANT ALL ON public.condemnation_batches TO service_role;
ALTER TABLE public.condemnation_batches ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff view batches" ON public.condemnation_batches;
CREATE POLICY "Staff view batches" ON public.condemnation_batches FOR SELECT TO authenticated
USING (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff manage batches" ON public.condemnation_batches;
CREATE POLICY "Staff manage batches" ON public.condemnation_batches FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS batch_id uuid REFERENCES public.condemnation_batches(id) ON DELETE CASCADE;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS cost numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS discount_pct numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS discount_amount numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS rate numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS depreciation_amount numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS net_value numeric NOT NULL DEFAULT 0;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS year_of_purchase integer;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS date_became_unserviceable date DEFAULT CURRENT_DATE;
ALTER TABLE public.book_condemnations ADD COLUMN IF NOT EXISTS fund_source text;

DROP FUNCTION IF EXISTS public.condemn_book_v2(uuid, uuid, text, text, integer, numeric, text, text);
CREATE OR REPLACE FUNCTION public.condemn_book_v2(
  p_batch_id uuid,
  p_book_id uuid,
  p_accession_number text,
  p_title text,
  p_year integer,
  p_cost numeric,
  p_reason text,
  p_fund text
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_id uuid;
  v_years integer;
  v_rate numeric;
  v_dep numeric;
  v_net numeric;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;

  v_years := GREATEST(EXTRACT(YEAR FROM CURRENT_DATE)::int - COALESCE(p_year, EXTRACT(YEAR FROM CURRENT_DATE)::int), 0);
  v_rate := LEAST(v_years * 10, 90);
  v_dep := ROUND(COALESCE(p_cost,0) * v_rate / 100.0, 2);
  v_net := GREATEST(COALESCE(p_cost,0) - v_dep, 0);

  INSERT INTO public.book_condemnations (
    book_id, accession_number, book_title, copies, reason, condemned_by,
    batch_id, cost, rate, depreciation_amount, net_value, year_of_purchase,
    date_became_unserviceable, fund_source
  ) VALUES (
    p_book_id, p_accession_number, p_title, 1, COALESCE(p_reason,'damaged'), auth.uid(),
    p_batch_id, COALESCE(p_cost,0), v_rate, v_dep, v_net, p_year,
    CURRENT_DATE, p_fund
  ) RETURNING id INTO v_id;

  IF p_book_id IS NOT NULL THEN
    UPDATE public.books
      SET total_copies = GREATEST(total_copies - 1, 0),
          available_copies = GREATEST(available_copies - 1, 0),
          condemned_copies = condemned_copies + 1,
          updated_at = now()
    WHERE id = p_book_id;
  END IF;

  RETURN v_id;
END; $$;

REVOKE ALL ON FUNCTION public.condemn_book_v2(uuid, uuid, text, text, integer, numeric, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.condemn_book_v2(uuid, uuid, text, text, integer, numeric, text, text) TO authenticated;

-- >>> FILE: 20260805030007_ab84f595-448e-4a4b-b7e3-ad011fc39f80.sql
-- Drop old version first (return type changed from void to integer)
DROP FUNCTION IF EXISTS public.check_and_award_badges(uuid);
CREATE OR REPLACE FUNCTION public.check_and_award_badges(p_user_id uuid)
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  b record;
  v_val integer;
  v_awarded integer := 0;
BEGIN
  IF p_user_id IS NULL THEN RETURN 0; END IF;
  IF auth.uid() IS DISTINCT FROM p_user_id AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  FOR b IN SELECT * FROM public.badges WHERE is_active = true AND criteria_type IS NOT NULL AND criteria_value IS NOT NULL LOOP
    IF EXISTS (SELECT 1 FROM public.badge_awards WHERE user_id = p_user_id AND badge_id = b.id) THEN
      CONTINUE;
    END IF;

    v_val := CASE b.criteria_type
      WHEN 'books_read' THEN (SELECT COUNT(*)::int FROM public.reading_history WHERE user_id = p_user_id AND status = 'approved')
      WHEN 'books_issued' THEN (SELECT COUNT(*)::int FROM public.book_issues WHERE user_id = p_user_id)
      WHEN 'quizzes_completed' THEN (SELECT COUNT(*)::int FROM public.quiz_results WHERE user_id = p_user_id)
      WHEN 'login_streak' THEN COALESCE((SELECT current_streak FROM public.login_streaks WHERE user_id = p_user_id), 0)
      WHEN 'points' THEN COALESCE((SELECT points FROM public.profiles WHERE id = p_user_id), 0)
      WHEN 'posts_count' THEN (SELECT COUNT(*)::int FROM public.posts WHERE user_id = p_user_id)
      WHEN 'comments_count' THEN (SELECT COUNT(*)::int FROM public.post_comments WHERE user_id = p_user_id)
      WHEN 'reviews_count' THEN (SELECT COUNT(*)::int FROM public.book_reviews WHERE user_id = p_user_id)
      WHEN 'friends_count' THEN (SELECT COUNT(*)::int FROM public.friendships WHERE status = 'accepted' AND (requester_id = p_user_id OR addressee_id = p_user_id))
      ELSE 0
    END;

    IF v_val >= b.criteria_value THEN
      INSERT INTO public.badge_awards (user_id, badge_id, award_type, note)
      VALUES (p_user_id, b.id, 'auto', 'Automatically awarded')
      ON CONFLICT DO NOTHING;
      v_awarded := v_awarded + 1;
    END IF;
  END LOOP;

  RETURN v_awarded;
END; $$;

REVOKE ALL ON FUNCTION public.check_and_award_badges(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_and_award_badges(uuid) TO authenticated;

-- >>> FILE: 20260805040000_fines_certificates_goals.sql
-- Library fines (UPI), school-wide reading goal, and certificates

-- 1. Seed / upsert library settings
INSERT INTO public.system_settings (key, value) VALUES
  ('fine_per_day', '1'::jsonb),
  ('upi_id', '""'::jsonb),
  ('upi_payee_name', '"PM SHRI KV AFS Sulur Library"'::jsonb),
  ('monthly_reading_goal', '3'::jsonb),
  ('certificate_template_url', 'null'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- 2. Issued certificates
CREATE TABLE IF NOT EXISTS public.issued_certificates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  description text,
  event_id uuid REFERENCES public.library_events(id) ON DELETE SET NULL,
  template_url text,
  issued_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  issued_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_issued_certificates_user ON public.issued_certificates(user_id);
CREATE INDEX IF NOT EXISTS idx_issued_certificates_issued_at ON public.issued_certificates(issued_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.issued_certificates TO authenticated;
GRANT ALL ON public.issued_certificates TO service_role;

ALTER TABLE public.issued_certificates ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "certificates own read" ON public.issued_certificates;
CREATE POLICY "certificates own read" ON public.issued_certificates
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "certificates staff insert" ON public.issued_certificates;
CREATE POLICY "certificates staff insert" ON public.issued_certificates
  FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "certificates staff update" ON public.issued_certificates;
CREATE POLICY "certificates staff update" ON public.issued_certificates
  FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "certificates staff delete" ON public.issued_certificates;
CREATE POLICY "certificates staff delete" ON public.issued_certificates
  FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- 3. Allow staff to manage school-wide goals via monthly_reading_goals (optional sync)
DROP POLICY IF EXISTS "goals staff insert" ON public.monthly_reading_goals;
CREATE POLICY "goals staff insert" ON public.monthly_reading_goals
  FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "goals staff update" ON public.monthly_reading_goals;
CREATE POLICY "goals staff update" ON public.monthly_reading_goals
  FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- 4. Certificates storage bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('certificates', 'certificates', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "certificates public read" ON storage.objects;
CREATE POLICY "certificates public read" ON storage.objects
  FOR SELECT USING (bucket_id = 'certificates');

DROP POLICY IF EXISTS "certificates staff insert" ON storage.objects;
CREATE POLICY "certificates staff insert" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'certificates' AND public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "certificates staff update" ON storage.objects;
CREATE POLICY "certificates staff update" ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'certificates' AND public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "certificates staff delete" ON storage.objects;
CREATE POLICY "certificates staff delete" ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'certificates' AND public.is_staff_or_admin(auth.uid()));


-- >>> FILE: 20260805100000_reading_history_limits.sql
-- Phase 1: Reading history anti-abuse (server-side)

-- Allow suspicious status
ALTER TABLE public.reading_history DROP CONSTRAINT IF EXISTS reading_history_status_check;
ALTER TABLE public.reading_history
  ADD CONSTRAINT reading_history_status_check
  CHECK (status IN ('pending', 'approved', 'rejected', 'suspicious'));

-- Optional book_id for future catalog-linked reads
ALTER TABLE public.reading_history
  ADD COLUMN IF NOT EXISTS book_id uuid REFERENCES public.books(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_reading_history_user_day
  ON public.reading_history (user_id, completed_date);

CREATE INDEX IF NOT EXISTS idx_reading_history_user_title
  ON public.reading_history (user_id, lower(trim(book_title)));

-- Enforce daily rate limit + 7-day same-book cooldown + auto-flag
CREATE OR REPLACE FUNCTION public.enforce_reading_history_limits()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  today_count integer;
  recent_same integer;
BEGIN
  -- Count entries for this user today (any status)
  SELECT COUNT(*) INTO today_count
  FROM public.reading_history
  WHERE user_id = NEW.user_id
    AND completed_date = CURRENT_DATE
    AND (TG_OP = 'INSERT' OR id IS DISTINCT FROM NEW.id);

  -- Hard rate limit: reject 3rd+ entry today (≥ 2 already exist)
  IF today_count >= 2 THEN
    RAISE EXCEPTION 'Daily reading limit reached: maximum 2 entries per day.'
      USING ERRCODE = 'P0001';
  END IF;

  -- Cooldown: same book title (or book_id) within last 7 days
  SELECT COUNT(*) INTO recent_same
  FROM public.reading_history
  WHERE user_id = NEW.user_id
    AND created_at >= (now() - interval '7 days')
    AND (TG_OP = 'INSERT' OR id IS DISTINCT FROM NEW.id)
    AND (
      (NEW.book_id IS NOT NULL AND book_id = NEW.book_id)
      OR lower(trim(book_title)) = lower(trim(NEW.book_title))
    );

  IF recent_same > 0 THEN
    RAISE EXCEPTION 'Cooldown active: you already logged this book within the last 7 days.'
      USING ERRCODE = 'P0001';
  END IF;

  -- Auto-flag: if already 1 entry today, mark this (2nd) as suspicious
  IF today_count >= 1 AND COALESCE(NEW.status, 'pending') = 'pending' THEN
    NEW.status := 'suspicious';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_reading_history_limits ON public.reading_history;
CREATE TRIGGER trg_enforce_reading_history_limits
  BEFORE INSERT ON public.reading_history
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_reading_history_limits();


-- >>> FILE: 20260805101000_fines.sql
-- Phase 2: Fine management

CREATE TABLE IF NOT EXISTS public.fine_settings (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  rate_per_day numeric(10,2) NOT NULL DEFAULT 1,
  grace_period_days integer NOT NULL DEFAULT 0,
  upi_id text DEFAULT '',
  upi_payee_name text DEFAULT 'PM SHRI KV AFS Sulur Library',
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.fine_settings (id, rate_per_day, grace_period_days)
VALUES (1, 1, 0)
ON CONFLICT (id) DO NOTHING;

-- Sync from existing system_settings if present
UPDATE public.fine_settings fs SET
  rate_per_day = COALESCE(
    (SELECT CASE
       WHEN jsonb_typeof(value) = 'number' THEN (value)::text::numeric
       ELSE NULLIF(trim(both '"' from value::text), '')::numeric
     END FROM public.system_settings WHERE key = 'fine_per_day'),
    fs.rate_per_day
  ),
  upi_id = COALESCE(
    (SELECT NULLIF(trim(both '"' from value::text), '') FROM public.system_settings WHERE key = 'upi_id'),
    fs.upi_id
  ),
  upi_payee_name = COALESCE(
    (SELECT NULLIF(trim(both '"' from value::text), '') FROM public.system_settings WHERE key = 'upi_payee_name'),
    fs.upi_payee_name
  )
WHERE fs.id = 1;

GRANT SELECT ON public.fine_settings TO anon, authenticated;
GRANT ALL ON public.fine_settings TO service_role;
GRANT UPDATE, INSERT ON public.fine_settings TO authenticated;

ALTER TABLE public.fine_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "fine_settings read" ON public.fine_settings;
CREATE POLICY "fine_settings read" ON public.fine_settings
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "fine_settings staff write" ON public.fine_settings;
CREATE POLICY "fine_settings staff write" ON public.fine_settings
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.library_fines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  book_issue_id uuid REFERENCES public.book_issues(id) ON DELETE SET NULL,
  days_overdue integer NOT NULL DEFAULT 0,
  rate_per_day numeric(10,2) NOT NULL DEFAULT 1,
  total_amount numeric(10,2) NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'waived')),
  payment_method text,
  payment_ref text,
  paid_at timestamptz,
  book_title text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_library_fines_user ON public.library_fines(user_id);
CREATE INDEX IF NOT EXISTS idx_library_fines_status ON public.library_fines(status);
CREATE UNIQUE INDEX IF NOT EXISTS idx_library_fines_issue_unique
  ON public.library_fines(book_issue_id) WHERE book_issue_id IS NOT NULL;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.library_fines TO authenticated;
GRANT ALL ON public.library_fines TO service_role;

ALTER TABLE public.library_fines ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "fines own read" ON public.library_fines;
CREATE POLICY "fines own read" ON public.library_fines
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "fines staff write" ON public.library_fines;
CREATE POLICY "fines staff write" ON public.library_fines
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- Allow students to set payment_ref / mark pending confirmation (payment_method only)
DROP POLICY IF EXISTS "fines student pay update" ON public.library_fines;
CREATE POLICY "fines student pay update" ON public.library_fines
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.calculate_fine(p_issue_id uuid)
RETURNS numeric
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_due date;
  v_status text;
  v_rate numeric;
  v_grace integer;
  v_days integer;
BEGIN
  SELECT due_date::date, status INTO v_due, v_status
  FROM public.book_issues WHERE id = p_issue_id;

  IF NOT FOUND THEN
    RETURN 0;
  END IF;

  SELECT rate_per_day, grace_period_days INTO v_rate, v_grace
  FROM public.fine_settings WHERE id = 1;

  v_rate := COALESCE(v_rate, 1);
  v_grace := COALESCE(v_grace, 0);

  v_days := GREATEST(0, (CURRENT_DATE - v_due) - v_grace);
  RETURN v_days * v_rate;
END;
$$;

GRANT EXECUTE ON FUNCTION public.calculate_fine(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_fine_on_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rate numeric;
  v_grace integer;
  v_days integer;
  v_amount numeric;
  v_title text;
BEGIN
  IF NEW.status = 'returned' AND (OLD.status IS DISTINCT FROM 'returned') THEN
    SELECT rate_per_day, grace_period_days INTO v_rate, v_grace
    FROM public.fine_settings WHERE id = 1;
    v_rate := COALESCE(v_rate, 1);
    v_grace := COALESCE(v_grace, 0);

    v_days := GREATEST(0, (COALESCE(NEW.return_date::date, CURRENT_DATE) - NEW.due_date::date) - v_grace);
    v_amount := v_days * v_rate;

    IF v_days > 0 AND v_amount > 0 THEN
      SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;
      IF NOT EXISTS (SELECT 1 FROM public.library_fines WHERE book_issue_id = NEW.id) THEN
        INSERT INTO public.library_fines (
          user_id, book_issue_id, days_overdue, rate_per_day, total_amount,
          status, book_title
        ) VALUES (
          NEW.user_id, NEW.id, v_days, v_rate, v_amount, 'pending', v_title
        );
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_create_fine_on_return ON public.book_issues;
CREATE TRIGGER trg_create_fine_on_return
  AFTER UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.create_fine_on_return();


-- >>> FILE: 20260805102000_reservations.sql
-- Phase 3: Reservation queue enhancements

-- Max 3 active (pending) reservations per student
CREATE OR REPLACE FUNCTION public.enforce_max_reservations()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  active_count integer;
BEGIN
  IF NEW.status = 'pending' THEN
    SELECT COUNT(*) INTO active_count
    FROM public.book_reservations
    WHERE user_id = NEW.user_id
      AND status = 'pending'
      AND (TG_OP = 'INSERT' OR id IS DISTINCT FROM NEW.id);

    IF active_count >= 3 THEN
      RAISE EXCEPTION 'Maximum 3 active reservations allowed.'
        USING ERRCODE = 'P0001';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_max_reservations ON public.book_reservations;
CREATE TRIGGER trg_enforce_max_reservations
  BEFORE INSERT OR UPDATE ON public.book_reservations
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_max_reservations();

-- On return: notify first pending reservation in queue
CREATE OR REPLACE FUNCTION public.notify_reservation_on_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_res record;
  v_title text;
BEGIN
  IF NEW.status = 'returned' AND (OLD.status IS DISTINCT FROM 'returned') THEN
    SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;

    SELECT * INTO v_res
    FROM public.book_reservations
    WHERE book_id = NEW.book_id AND status = 'pending'
    ORDER BY created_at ASC
    LIMIT 1;

    IF FOUND THEN
      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      VALUES (
        'Book available',
        format('"%s" you reserved is now available. Visit the library to borrow it.', COALESCE(v_title, 'A book')),
        'success',
        v_res.user_id,
        NEW.user_id
      );
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_reservation_on_return ON public.book_issues;
CREATE TRIGGER trg_notify_reservation_on_return
  AFTER UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_reservation_on_return();


-- >>> FILE: 20260805103000_suggestions_and_lost.sql
-- Phase 4: Book suggestions + lost book reports

CREATE TABLE IF NOT EXISTS public.book_suggestions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  author text,
  reason text,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected')),
  admin_note text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_book_suggestions_status ON public.book_suggestions(status);
CREATE INDEX IF NOT EXISTS idx_book_suggestions_user ON public.book_suggestions(user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_suggestions TO authenticated;
GRANT ALL ON public.book_suggestions TO service_role;
ALTER TABLE public.book_suggestions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "suggestions own read" ON public.book_suggestions;
CREATE POLICY "suggestions own read" ON public.book_suggestions
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "suggestions own insert" ON public.book_suggestions;
CREATE POLICY "suggestions own insert" ON public.book_suggestions
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "suggestions staff update" ON public.book_suggestions;
CREATE POLICY "suggestions staff update" ON public.book_suggestions
  FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "suggestions staff delete" ON public.book_suggestions;
CREATE POLICY "suggestions staff delete" ON public.book_suggestions
  FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.lost_book_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  book_issue_id uuid REFERENCES public.book_issues(id) ON DELETE SET NULL,
  book_title text NOT NULL,
  accession_number text,
  reported_at timestamptz NOT NULL DEFAULT now(),
  replacement_cost numeric(10,2) NOT NULL DEFAULT 300,
  status text NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'settled')),
  admin_note text,
  settled_at timestamptz
);

CREATE INDEX IF NOT EXISTS idx_lost_book_reports_status ON public.lost_book_reports(status);
CREATE INDEX IF NOT EXISTS idx_lost_book_reports_user ON public.lost_book_reports(user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.lost_book_reports TO authenticated;
GRANT ALL ON public.lost_book_reports TO service_role;
ALTER TABLE public.lost_book_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "lost own read" ON public.lost_book_reports;
CREATE POLICY "lost own read" ON public.lost_book_reports
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "lost own insert" ON public.lost_book_reports;
CREATE POLICY "lost own insert" ON public.lost_book_reports
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "lost staff update" ON public.lost_book_reports;
CREATE POLICY "lost staff update" ON public.lost_book_reports
  FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "lost staff delete" ON public.lost_book_reports;
CREATE POLICY "lost staff delete" ON public.lost_book_reports
  FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

CREATE OR REPLACE FUNCTION public.calculate_replacement_cost(p_book_id uuid)
RETURNS numeric
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- books table has no price column; default ₹300
  IF EXISTS (SELECT 1 FROM public.books WHERE id = p_book_id) THEN
    RETURN 300;
  END IF;
  RETURN 300;
END;
$$;

GRANT EXECUTE ON FUNCTION public.calculate_replacement_cost(uuid) TO authenticated;


-- >>> FILE: 20260805104000_periodicals_goals_clubs.sql
-- Phase 5: Periodicals + reading goals + book clubs

CREATE TABLE IF NOT EXISTS public.periodicals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  type text NOT NULL DEFAULT 'magazine'
    CHECK (type IN ('newspaper', 'magazine', 'journal')),
  frequency text,
  publisher text,
  cover_url text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.periodical_issues (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  periodical_id uuid NOT NULL REFERENCES public.periodicals(id) ON DELETE CASCADE,
  issue_date date NOT NULL,
  volume text,
  issue_number text,
  notes text,
  on_shelf boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_periodical_issues_periodical ON public.periodical_issues(periodical_id);

GRANT SELECT ON public.periodicals TO anon, authenticated;
GRANT SELECT ON public.periodical_issues TO anon, authenticated;
GRANT ALL ON public.periodicals TO authenticated;
GRANT ALL ON public.periodical_issues TO authenticated;
GRANT ALL ON public.periodicals TO service_role;
GRANT ALL ON public.periodical_issues TO service_role;

ALTER TABLE public.periodicals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.periodical_issues ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "periodicals read" ON public.periodicals;
CREATE POLICY "periodicals read" ON public.periodicals FOR SELECT USING (true);
DROP POLICY IF EXISTS "periodicals staff write" ON public.periodicals;
CREATE POLICY "periodicals staff write" ON public.periodicals
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "periodical_issues read" ON public.periodical_issues;
CREATE POLICY "periodical_issues read" ON public.periodical_issues FOR SELECT USING (true);
DROP POLICY IF EXISTS "periodical_issues staff write" ON public.periodical_issues;
CREATE POLICY "periodical_issues staff write" ON public.periodical_issues
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- School-wide / per-user reading goals (admin sets school target via system_settings;
-- this table stores optional per-user overrides or snapshots)
CREATE TABLE IF NOT EXISTS public.reading_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
  month text NOT NULL, -- YYYY-MM
  target_books integer NOT NULL CHECK (target_books > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, month)
);

-- School-wide row: user_id IS NULL
CREATE UNIQUE INDEX IF NOT EXISTS idx_reading_goals_school_month
  ON public.reading_goals (month) WHERE user_id IS NULL;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.reading_goals TO authenticated;
GRANT ALL ON public.reading_goals TO service_role;
ALTER TABLE public.reading_goals ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "reading_goals read" ON public.reading_goals;
CREATE POLICY "reading_goals read" ON public.reading_goals
  FOR SELECT TO authenticated
  USING (user_id IS NULL OR user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "reading_goals staff write" ON public.reading_goals;
CREATE POLICY "reading_goals staff write" ON public.reading_goals
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE OR REPLACE FUNCTION public.get_reading_goal_progress(p_user_id uuid, p_month text)
RETURNS TABLE(target_books integer, books_read integer)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target integer;
  v_start date;
  v_end date;
BEGIN
  -- Prefer user-specific, then school-wide, then system_settings
  SELECT rg.target_books INTO v_target
  FROM public.reading_goals rg
  WHERE rg.month = p_month AND rg.user_id = p_user_id
  LIMIT 1;

  IF v_target IS NULL THEN
    SELECT rg.target_books INTO v_target
    FROM public.reading_goals rg
    WHERE rg.month = p_month AND rg.user_id IS NULL
    LIMIT 1;
  END IF;

  IF v_target IS NULL THEN
    SELECT COALESCE(
      CASE WHEN jsonb_typeof(value) = 'number' THEN (value)::text::integer
           ELSE NULLIF(trim(both '"' from value::text), '')::integer END,
      3
    ) INTO v_target
    FROM public.system_settings WHERE key = 'monthly_reading_goal';
  END IF;

  v_target := COALESCE(v_target, 3);
  v_start := (p_month || '-01')::date;
  v_end := (v_start + interval '1 month')::date;

  RETURN QUERY
  SELECT v_target,
    (SELECT COUNT(*)::integer FROM public.reading_history rh
     WHERE rh.user_id = p_user_id
       AND rh.status = 'approved'
       AND rh.completed_date >= v_start
       AND rh.completed_date < v_end);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_reading_goal_progress(uuid, text) TO authenticated;

-- Book clubs
CREATE TABLE IF NOT EXISTS public.book_clubs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  book_id uuid REFERENCES public.books(id) ON DELETE SET NULL,
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  is_active boolean NOT NULL DEFAULT true,
  cover_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.book_club_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  club_id uuid NOT NULL REFERENCES public.book_clubs(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (club_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.book_club_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  club_id uuid NOT NULL REFERENCES public.book_clubs(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_club_messages_club ON public.book_club_messages(club_id, created_at);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_clubs TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_club_members TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_club_messages TO authenticated;
GRANT ALL ON public.book_clubs TO service_role;
GRANT ALL ON public.book_club_members TO service_role;
GRANT ALL ON public.book_club_messages TO service_role;

ALTER TABLE public.book_clubs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_club_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_club_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "clubs read" ON public.book_clubs;
CREATE POLICY "clubs read" ON public.book_clubs FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "clubs staff write" ON public.book_clubs;
CREATE POLICY "clubs staff write" ON public.book_clubs
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "club members read" ON public.book_club_members;
CREATE POLICY "club members read" ON public.book_club_members FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "club members join" ON public.book_club_members;
CREATE POLICY "club members join" ON public.book_club_members
  FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
DROP POLICY IF EXISTS "club members leave" ON public.book_club_members;
CREATE POLICY "club members leave" ON public.book_club_members
  FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "club messages member read" ON public.book_club_messages;
CREATE POLICY "club messages member read" ON public.book_club_messages
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.book_club_members m
      WHERE m.club_id = book_club_messages.club_id AND m.user_id = auth.uid()
    )
    OR public.is_staff_or_admin(auth.uid())
  );

DROP POLICY IF EXISTS "club messages member insert" ON public.book_club_messages;
CREATE POLICY "club messages member insert" ON public.book_club_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.book_club_members m
      WHERE m.club_id = book_club_messages.club_id AND m.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "club messages staff delete" ON public.book_club_messages;
CREATE POLICY "club messages staff delete" ON public.book_club_messages
  FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));


-- >>> FILE: 20260805107000_notification_triggers.sql
-- Phase 7: Automated notification triggers

-- Return confirmation notification
CREATE OR REPLACE FUNCTION public.notify_on_book_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_title text;
BEGIN
  IF NEW.status = 'returned' AND (OLD.status IS DISTINCT FROM 'returned') THEN
    SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;
    INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
    VALUES (
      'Book returned',
      format('"%s" has been marked as returned. Thank you!', COALESCE(v_title, 'Your book')),
      'success',
      NEW.user_id,
      NEW.user_id
    );
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_on_book_return ON public.book_issues;
CREATE TRIGGER trg_notify_on_book_return
  AFTER UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_on_book_return();

-- New arrival / availability alert for wishlist when copies go from 0 to >0
CREATE OR REPLACE FUNCTION public.notify_wishlist_on_availability()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
BEGIN
  IF COALESCE(OLD.available_copies, 0) = 0 AND COALESCE(NEW.available_copies, 0) > 0 THEN
    FOR r IN
      SELECT user_id FROM public.book_wishlist WHERE book_id = NEW.id
    LOOP
      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      VALUES (
        'Wishlist book available',
        format('"%s" from your wishlist is now available to borrow.', NEW.title),
        'info',
        r.user_id,
        r.user_id
      );
    END LOOP;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_wishlist_on_availability ON public.books;
CREATE TRIGGER trg_notify_wishlist_on_availability
  AFTER UPDATE ON public.books
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_wishlist_on_availability();

-- Admin-triggerable due-soon reminders (free-tier safe RPC)
CREATE OR REPLACE FUNCTION public.send_due_soon_reminders(p_days integer DEFAULT 2)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
  v_count integer := 0;
  v_title text;
  v_admin uuid;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Only staff can send due reminders';
  END IF;

  v_admin := auth.uid();

  FOR r IN
    SELECT bi.id, bi.user_id, bi.due_date, bi.book_id
    FROM public.book_issues bi
    WHERE bi.status = 'issued'
      AND bi.due_date::date BETWEEN CURRENT_DATE AND (CURRENT_DATE + p_days)
  LOOP
    SELECT title INTO v_title FROM public.books WHERE id = r.book_id;
    INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
    VALUES (
      'Book due soon',
      format('"%s" is due on %s. Please return or renew on time.', COALESCE(v_title, 'Your book'), r.due_date::date),
      'warning',
      r.user_id,
      v_admin
    );
    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.send_due_soon_reminders(integer) TO authenticated;


-- >>> FILE: 20260805108000_support_ticket_numbers.sql
-- Ticket numbers, public status lookup, auto-link by admission

CREATE SEQUENCE IF NOT EXISTS public.support_ticket_seq START 1001;

ALTER TABLE public.support_tickets
  ADD COLUMN IF NOT EXISTS ticket_number text;

CREATE UNIQUE INDEX IF NOT EXISTS idx_support_tickets_number
  ON public.support_tickets(ticket_number) WHERE ticket_number IS NOT NULL;

-- Backfill existing rows
UPDATE public.support_tickets
SET ticket_number = 'TKT-' || nextval('public.support_ticket_seq')::text
WHERE ticket_number IS NULL;

ALTER TABLE public.support_tickets
  ALTER COLUMN ticket_number SET NOT NULL;

CREATE OR REPLACE FUNCTION public.assign_ticket_number_and_link()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid;
BEGIN
  IF NEW.ticket_number IS NULL OR NEW.ticket_number = '' THEN
    NEW.ticket_number := 'TKT-' || nextval('public.support_ticket_seq')::text;
  END IF;

  -- Link guest tickets to profile when admission matches
  IF NEW.user_id IS NULL AND NEW.admission_number IS NOT NULL AND trim(NEW.admission_number) <> '' THEN
    SELECT p.id INTO v_uid
    FROM public.profiles p
    WHERE lower(trim(p.admission_number)) = lower(trim(NEW.admission_number))
      AND p.is_approved = true
    LIMIT 1;
    IF v_uid IS NOT NULL THEN
      NEW.user_id := v_uid;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_assign_ticket_number ON public.support_tickets;
CREATE TRIGGER trg_assign_ticket_number
  BEFORE INSERT ON public.support_tickets
  FOR EACH ROW
  EXECUTE FUNCTION public.assign_ticket_number_and_link();

-- Logged-in user claims orphan tickets matching their admission number
CREATE OR REPLACE FUNCTION public.link_my_support_tickets()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adm text;
  v_count integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN 0;
  END IF;

  SELECT admission_number INTO v_adm FROM public.profiles WHERE id = auth.uid();
  IF v_adm IS NULL OR trim(v_adm) = '' THEN
    RETURN 0;
  END IF;

  UPDATE public.support_tickets
  SET user_id = auth.uid(), updated_at = now()
  WHERE user_id IS NULL
    AND lower(trim(admission_number)) = lower(trim(v_adm));

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.link_my_support_tickets() TO authenticated;

-- Public status lookup (ticket number + admission). Limited fields only.
CREATE OR REPLACE FUNCTION public.lookup_ticket_status(p_ticket_number text, p_admission text)
RETURNS TABLE (
  ticket_number text,
  subject text,
  status text,
  category text,
  priority text,
  admin_response text,
  created_at timestamptz,
  updated_at timestamptz,
  full_name text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    t.ticket_number,
    t.subject,
    t.status,
    t.category,
    t.priority,
    t.admin_response,
    t.created_at,
    t.updated_at,
    t.full_name
  FROM public.support_tickets t
  WHERE upper(trim(t.ticket_number)) = upper(trim(p_ticket_number))
    AND lower(trim(COALESCE(t.admission_number, ''))) = lower(trim(COALESCE(p_admission, '')))
  LIMIT 1;
END;
$$;

REVOKE ALL ON FUNCTION public.lookup_ticket_status(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.lookup_ticket_status(text, text) TO anon, authenticated;

CREATE INDEX IF NOT EXISTS idx_support_tickets_admission
  ON public.support_tickets (lower(trim(admission_number)));

-- Public submit that returns ticket_number (anon cannot SELECT after insert via RLS)
CREATE OR REPLACE FUNCTION public.submit_public_support_ticket(
  p_admission text,
  p_full_name text,
  p_email text,
  p_student_class text,
  p_role text,
  p_category text,
  p_priority text,
  p_subject text,
  p_description text
)
RETURNS TABLE (id uuid, ticket_number text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id uuid;
  v_num text;
BEGIN
  IF trim(COALESCE(p_admission, '')) = '' OR trim(COALESCE(p_full_name, '')) = ''
     OR trim(COALESCE(p_subject, '')) = '' OR trim(COALESCE(p_description, '')) = '' THEN
    RAISE EXCEPTION 'Missing required fields';
  END IF;

  INSERT INTO public.support_tickets (
    admission_number, full_name, email, student_class, role,
    category, priority, subject, description
  ) VALUES (
    trim(p_admission),
    trim(p_full_name),
    NULLIF(trim(COALESCE(p_email, '')), ''),
    NULLIF(trim(COALESCE(p_student_class, '')), ''),
    NULLIF(trim(COALESCE(p_role, '')), ''),
    COALESCE(NULLIF(trim(p_category), ''), 'general'),
    COALESCE(NULLIF(trim(p_priority), ''), 'normal'),
    left(trim(p_subject), 150),
    left(trim(p_description), 2000)
  )
  RETURNING support_tickets.id, support_tickets.ticket_number INTO v_id, v_num;

  RETURN QUERY SELECT v_id, v_num;
END;
$$;

REVOKE ALL ON FUNCTION public.submit_public_support_ticket(text, text, text, text, text, text, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_support_ticket(text, text, text, text, text, text, text, text, text) TO anon, authenticated;


-- >>> FILE: 20260805109000_reservation_to_book_request.sql
-- When a book is returned, convert the first pending reservation into a book_request
-- so admin fulfills it from Book Requests (no separate Reservations page).

CREATE OR REPLACE FUNCTION public.notify_reservation_on_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_res record;
  v_title text;
  v_request_id uuid;
BEGIN
  IF NEW.status = 'returned' AND (OLD.status IS DISTINCT FROM 'returned') THEN
    SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;

    SELECT * INTO v_res
    FROM public.book_reservations
    WHERE book_id = NEW.book_id AND status = 'pending'
    ORDER BY created_at ASC
    LIMIT 1;

    IF FOUND THEN
      -- Reuse existing pending borrow request if present
      SELECT id INTO v_request_id
      FROM public.book_requests
      WHERE user_id = v_res.user_id
        AND book_id = NEW.book_id
        AND status = 'pending'
      LIMIT 1;

      IF v_request_id IS NULL THEN
        INSERT INTO public.book_requests (user_id, book_id, status, admin_notes)
        VALUES (
          v_res.user_id,
          NEW.book_id,
          'pending',
          'Waitlist: book returned and now available'
        )
        RETURNING id INTO v_request_id;
      END IF;

      UPDATE public.book_reservations
      SET status = 'fulfilled', fulfilled_at = now(), updated_at = now()
      WHERE id = v_res.id;

      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      VALUES (
        'Book available',
        format(
          '"%s" you reserved is now available. A borrow request was created for you — visit the library to collect it.',
          COALESCE(v_title, 'A book')
        ),
        'success',
        v_res.user_id,
        NEW.user_id
      );
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_reservation_on_return ON public.book_issues;
CREATE TRIGGER trg_notify_reservation_on_return
  AFTER UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_reservation_on_return();

-- When a borrow request is approved, mark any matching pending/fulfilled reservation as fulfilled
CREATE OR REPLACE FUNCTION public.fulfill_reservation_on_request_approve()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'approved' AND (OLD.status IS DISTINCT FROM 'approved') AND NEW.book_id IS NOT NULL THEN
    UPDATE public.book_reservations
    SET status = 'fulfilled',
        fulfilled_at = COALESCE(fulfilled_at, now()),
        updated_at = now()
    WHERE user_id = NEW.user_id
      AND book_id = NEW.book_id
      AND status IN ('pending', 'fulfilled');
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fulfill_reservation_on_request_approve ON public.book_requests;
CREATE TRIGGER trg_fulfill_reservation_on_request_approve
  AFTER UPDATE ON public.book_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.fulfill_reservation_on_request_approve();


-- >>> FILE: 20260805110000_scrap_reading_and_cert_layout.sql
-- Scrap / revoke reading points (suspicious or wrongly approved)

CREATE OR REPLACE FUNCTION public.scrap_reading_entry(p_reading_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
  v_pts integer := 0;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  SELECT * INTO r FROM public.reading_history WHERE id = p_reading_id;
  IF r IS NULL THEN
    RAISE EXCEPTION 'Entry not found';
  END IF;

  IF r.status = 'rejected' THEN
    RETURN 0;
  END IF;

  -- Deduct points if they were awarded (approved entries)
  IF r.status = 'approved' AND COALESCE(r.points_earned, 0) > 0 THEN
    v_pts := r.points_earned;
    UPDATE public.profiles
    SET points = GREATEST(0, COALESCE(points, 0) - v_pts)
    WHERE id = r.user_id;
  END IF;

  UPDATE public.reading_history
  SET status = 'rejected',
      points_awarded = false
  WHERE id = p_reading_id;

  PERFORM public.notify_user(
    r.user_id,
    'Reading entry discarded',
    format(
      'Your reading entry "%s" was discarded by the librarian%s.',
      COALESCE(r.book_title, ''),
      CASE WHEN v_pts > 0 THEN format(' (−%s points)', v_pts) ELSE '' END
    ),
    'warning'
  );

  RETURN v_pts;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.scrap_reading_entry(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.scrap_reading_entry(uuid) TO authenticated;

-- Allow approving suspicious entries (admin override)
CREATE OR REPLACE FUNCTION public.approve_reading_entry(p_reading_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
  v_pts integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  SELECT * INTO r FROM public.reading_history WHERE id = p_reading_id;
  IF r IS NULL THEN
    RAISE EXCEPTION 'Entry not found';
  END IF;
  IF r.status = 'approved' THEN
    RETURN 0;
  END IF;
  IF r.status = 'rejected' THEN
    RAISE EXCEPTION 'Cannot approve a rejected entry';
  END IF;

  v_pts := COALESCE(r.points_earned, 0);
  IF v_pts = 0 THEN
    BEGIN
      SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 25)
      INTO v_pts
      FROM public.system_settings
      WHERE key = 'points_per_book_read';
    EXCEPTION WHEN OTHERS THEN
      v_pts := 25;
    END;
    v_pts := COALESCE(v_pts, 25);
  END IF;

  UPDATE public.reading_history
  SET status = 'approved', points_earned = v_pts, points_awarded = true
  WHERE id = p_reading_id;

  UPDATE public.profiles
  SET points = COALESCE(points, 0) + v_pts
  WHERE id = r.user_id;

  PERFORM public.notify_user(
    r.user_id,
    'Reading approved',
    'Your reading entry "' || COALESCE(r.book_title, '') || '" was approved (+' || v_pts || ' points).',
    'success'
  );
  RETURN v_pts;
END;
$$;

-- Seed default certificate field layout (percent positions on template)
INSERT INTO public.system_settings (key, value) VALUES
  ('certificate_layout', '{
    "name": {"x": 50, "y": 42, "fontSize": 28, "visible": true, "align": "center"},
    "className": {"x": 50, "y": 50, "fontSize": 14, "visible": true, "align": "center"},
    "event": {"x": 50, "y": 56, "fontSize": 16, "visible": true, "align": "center"},
    "title": {"x": 50, "y": 64, "fontSize": 18, "visible": true, "align": "center"},
    "description": {"x": 50, "y": 72, "fontSize": 13, "visible": true, "align": "center"},
    "date": {"x": 50, "y": 82, "fontSize": 12, "visible": true, "align": "center"}
  }'::jsonb)
ON CONFLICT (key) DO NOTHING;


-- >>> FILE: 20260805111000_fix_manual_badge_auto_award.sql
-- Fix: manual badges must never be auto-awarded.
-- Bug: criteria_type='manual' with criteria_value=0 matched ELSE→0 >= 0 and awarded everyone.

CREATE OR REPLACE FUNCTION public.check_and_award_badges(p_user_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  b record;
  v_val integer;
  v_awarded integer := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 0;
  END IF;
  IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  FOR b IN
    SELECT *
    FROM public.badges
    WHERE is_active = true
      AND criteria_type IS NOT NULL
      AND criteria_type <> 'manual'
      AND criteria_value IS NOT NULL
      AND criteria_value > 0
      AND criteria_type IN (
        'books_read', 'books_issued', 'quizzes_completed', 'login_streak',
        'points', 'posts_count', 'comments_count', 'reviews_count', 'friends_count'
      )
  LOOP
    IF EXISTS (
      SELECT 1 FROM public.badge_awards
      WHERE user_id = p_user_id AND badge_id = b.id
    ) THEN
      CONTINUE;
    END IF;

    v_val := CASE b.criteria_type
      WHEN 'books_read' THEN (
        SELECT COUNT(*)::int FROM public.reading_history
        WHERE user_id = p_user_id AND status = 'approved'
      )
      WHEN 'books_issued' THEN (
        SELECT COUNT(*)::int FROM public.book_issues WHERE user_id = p_user_id
      )
      WHEN 'quizzes_completed' THEN (
        SELECT COUNT(*)::int FROM public.quiz_results WHERE user_id = p_user_id
      )
      WHEN 'login_streak' THEN COALESCE(
        (SELECT current_streak FROM public.login_streaks WHERE user_id = p_user_id), 0
      )
      WHEN 'points' THEN COALESCE(
        (SELECT points FROM public.profiles WHERE id = p_user_id), 0
      )
      WHEN 'posts_count' THEN (
        SELECT COUNT(*)::int FROM public.posts WHERE user_id = p_user_id
      )
      WHEN 'comments_count' THEN (
        SELECT COUNT(*)::int FROM public.post_comments WHERE user_id = p_user_id
      )
      WHEN 'reviews_count' THEN (
        SELECT COUNT(*)::int FROM public.book_reviews WHERE user_id = p_user_id
      )
      WHEN 'friends_count' THEN (
        SELECT COUNT(*)::int FROM public.friendships
        WHERE status = 'accepted'
          AND (requester_id = p_user_id OR addressee_id = p_user_id)
      )
      ELSE NULL
    END;

    IF v_val IS NOT NULL AND v_val >= b.criteria_value THEN
      INSERT INTO public.badge_awards (user_id, badge_id, award_type, note)
      VALUES (p_user_id, b.id, 'auto', 'Automatically awarded')
      ON CONFLICT DO NOTHING;
      v_awarded := v_awarded + 1;
    END IF;
  END LOOP;

  RETURN v_awarded;
END;
$$;

REVOKE ALL ON FUNCTION public.check_and_award_badges(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_and_award_badges(uuid) TO authenticated;

-- Remove incorrectly auto-awarded manual badges (keep real admin awards)
DELETE FROM public.badge_awards ba
USING public.badges b
WHERE ba.badge_id = b.id
  AND b.criteria_type = 'manual'
  AND COALESCE(ba.award_type, 'auto') = 'auto';

-- Clear numeric targets on manual badges so they cannot match again
UPDATE public.badges
SET criteria_value = NULL
WHERE criteria_type = 'manual';


-- >>> FILE: 20260805112000_fines_accrue_community_pin_poll.sql
-- Community: pin posts + polls
-- Fines: auto-create/accrue overdue fines while book is still out
-- Support: allow students to see tickets linked by admission number

-- ========== SUPPORT TICKETS: broader student SELECT ==========
DROP POLICY IF EXISTS "Users view own tickets" ON public.support_tickets;
DROP POLICY IF EXISTS "support_tickets select" ON public.support_tickets;
DROP POLICY IF EXISTS "Tickets select own or staff" ON public.support_tickets;
DROP POLICY IF EXISTS "Users view own tickets, staff view all" ON public.support_tickets;
DROP POLICY IF EXISTS "Tickets select own staff or admission match" ON public.support_tickets;

CREATE POLICY "Tickets select own staff or admission match"
ON public.support_tickets FOR SELECT TO authenticated
USING (
  user_id = auth.uid()
  OR public.is_staff_or_admin(auth.uid())
  OR (
    admission_number IS NOT NULL
    AND lower(trim(admission_number)) = lower(trim(COALESCE(
      (SELECT admission_number FROM public.profiles WHERE id = auth.uid()),
      ''
    )))
    AND length(trim(COALESCE(
      (SELECT admission_number FROM public.profiles WHERE id = auth.uid()),
      ''
    ))) > 0
  )
);

-- ========== FINES: accrue while overdue ==========
ALTER TABLE public.library_fines
  ADD COLUMN IF NOT EXISTS accruing boolean NOT NULL DEFAULT false;

ALTER TABLE public.library_fines
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

CREATE OR REPLACE FUNCTION public.sync_overdue_fines()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rate numeric;
  v_grace integer;
  r record;
  v_days integer;
  v_amount numeric;
  v_title text;
  v_count integer := 0;
BEGIN
  -- Anyone authenticated can trigger sync (idempotent); staff/cron preferred
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT rate_per_day, grace_period_days INTO v_rate, v_grace
  FROM public.fine_settings WHERE id = 1;
  v_rate := COALESCE(v_rate, 1);
  v_grace := COALESCE(v_grace, 0);

  FOR r IN
    SELECT bi.id, bi.user_id, bi.book_id, bi.due_date
    FROM public.book_issues bi
    WHERE bi.status IN ('issued', 'overdue')
      AND bi.due_date IS NOT NULL
      AND (CURRENT_DATE - bi.due_date::date) > v_grace
  LOOP
    v_days := GREATEST(0, (CURRENT_DATE - r.due_date::date) - v_grace);
    IF v_days <= 0 THEN CONTINUE; END IF;
    v_amount := v_days * v_rate;
    SELECT title INTO v_title FROM public.books WHERE id = r.book_id;

    INSERT INTO public.library_fines (
      user_id, book_issue_id, days_overdue, rate_per_day, total_amount,
      status, book_title, accruing, updated_at
    ) VALUES (
      r.user_id, r.id, v_days, v_rate, v_amount,
      'pending', v_title, true, now()
    )
    ON CONFLICT (book_issue_id) WHERE book_issue_id IS NOT NULL
    DO UPDATE SET
      days_overdue = EXCLUDED.days_overdue,
      rate_per_day = EXCLUDED.rate_per_day,
      total_amount = EXCLUDED.total_amount,
      book_title = COALESCE(EXCLUDED.book_title, public.library_fines.book_title),
      accruing = true,
      updated_at = now()
    WHERE public.library_fines.status = 'pending';

    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END;
$$;

-- Unique partial index already exists; ON CONFLICT needs constraint name.
-- Recreate as named constraint-friendly unique index if needed:
DROP INDEX IF EXISTS idx_library_fines_issue_unique;
CREATE UNIQUE INDEX idx_library_fines_issue_unique
  ON public.library_fines(book_issue_id) WHERE book_issue_id IS NOT NULL;

-- Fix sync to use the unique index properly via ON CONFLICT (book_issue_id)
CREATE OR REPLACE FUNCTION public.sync_overdue_fines()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rate numeric;
  v_grace integer;
  r record;
  v_days integer;
  v_amount numeric;
  v_title text;
  v_count integer := 0;
  v_existing uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT rate_per_day, grace_period_days INTO v_rate, v_grace
  FROM public.fine_settings WHERE id = 1;
  v_rate := COALESCE(v_rate, 1);
  v_grace := COALESCE(v_grace, 0);

  FOR r IN
    SELECT bi.id, bi.user_id, bi.book_id, bi.due_date
    FROM public.book_issues bi
    WHERE bi.status IN ('issued', 'overdue')
      AND bi.due_date IS NOT NULL
      AND (CURRENT_DATE - bi.due_date::date) > v_grace
  LOOP
    v_days := GREATEST(0, (CURRENT_DATE - r.due_date::date) - v_grace);
    IF v_days <= 0 THEN CONTINUE; END IF;
    v_amount := v_days * v_rate;
    SELECT title INTO v_title FROM public.books WHERE id = r.book_id;

    SELECT id INTO v_existing
    FROM public.library_fines
    WHERE book_issue_id = r.id
    LIMIT 1;

    IF v_existing IS NULL THEN
      INSERT INTO public.library_fines (
        user_id, book_issue_id, days_overdue, rate_per_day, total_amount,
        status, book_title, accruing, updated_at
      ) VALUES (
        r.user_id, r.id, v_days, v_rate, v_amount,
        'pending', v_title, true, now()
      );
    ELSE
      UPDATE public.library_fines
      SET days_overdue = v_days,
          rate_per_day = v_rate,
          total_amount = v_amount,
          book_title = COALESCE(v_title, book_title),
          accruing = CASE WHEN status = 'pending' THEN true ELSE accruing END,
          updated_at = now()
      WHERE id = v_existing
        AND status = 'pending';
    END IF;

    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_overdue_fines() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_overdue_fines() TO authenticated;

-- Finalize fine amount on return (update accruing row or create)
CREATE OR REPLACE FUNCTION public.create_fine_on_return()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rate numeric;
  v_grace integer;
  v_days integer;
  v_amount numeric;
  v_title text;
  v_existing uuid;
BEGIN
  IF NEW.status = 'returned' AND (OLD.status IS DISTINCT FROM 'returned') THEN
    SELECT rate_per_day, grace_period_days INTO v_rate, v_grace
    FROM public.fine_settings WHERE id = 1;
    v_rate := COALESCE(v_rate, 1);
    v_grace := COALESCE(v_grace, 0);

    v_days := GREATEST(0, (COALESCE(NEW.return_date::date, CURRENT_DATE) - NEW.due_date::date) - v_grace);
    v_amount := v_days * v_rate;
    SELECT title INTO v_title FROM public.books WHERE id = NEW.book_id;

    SELECT id INTO v_existing FROM public.library_fines WHERE book_issue_id = NEW.id LIMIT 1;

    IF v_days > 0 AND v_amount > 0 THEN
      IF v_existing IS NULL THEN
        INSERT INTO public.library_fines (
          user_id, book_issue_id, days_overdue, rate_per_day, total_amount,
          status, book_title, accruing, updated_at
        ) VALUES (
          NEW.user_id, NEW.id, v_days, v_rate, v_amount,
          'pending', v_title, false, now()
        );
      ELSE
        UPDATE public.library_fines
        SET days_overdue = v_days,
            rate_per_day = v_rate,
            total_amount = v_amount,
            book_title = COALESCE(v_title, book_title),
            accruing = false,
            updated_at = now()
        WHERE id = v_existing AND status = 'pending';
      END IF;
    ELSIF v_existing IS NOT NULL THEN
      -- Returned on time / within grace: stop accruing; waive zero-day pending if unused
      UPDATE public.library_fines
      SET accruing = false,
          days_overdue = v_days,
          total_amount = v_amount,
          updated_at = now(),
          status = CASE WHEN v_amount <= 0 AND status = 'pending' THEN 'waived' ELSE status END
      WHERE id = v_existing;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_create_fine_on_return ON public.book_issues;
CREATE TRIGGER trg_create_fine_on_return
  AFTER UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.create_fine_on_return();

-- Clients call sync_overdue_fines on My Fines / Fine Manager / Overdue load.

-- ========== COMMUNITY: pin + polls ==========
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS is_pinned boolean NOT NULL DEFAULT false;

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS pinned_at timestamptz;

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS post_type text NOT NULL DEFAULT 'text'
    CHECK (post_type IN ('text', 'poll'));

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS poll_ends_at timestamptz;

DROP POLICY IF EXISTS "Users edit own posts" ON public.posts;
CREATE POLICY "Users or staff edit posts"
ON public.posts FOR UPDATE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.poll_options (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  label text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_poll_options_post ON public.poll_options(post_id);

CREATE TABLE IF NOT EXISTS public.poll_votes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  option_id uuid NOT NULL REFERENCES public.poll_options(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_poll_votes_post ON public.poll_votes(post_id);
CREATE INDEX IF NOT EXISTS idx_poll_votes_option ON public.poll_votes(option_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.poll_options TO authenticated;
GRANT ALL ON public.poll_options TO service_role;
GRANT SELECT, INSERT, DELETE ON public.poll_votes TO authenticated;
GRANT ALL ON public.poll_votes TO service_role;

ALTER TABLE public.poll_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "poll options read" ON public.poll_options;
CREATE POLICY "poll options read" ON public.poll_options
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "poll options write author staff" ON public.poll_options;
CREATE POLICY "poll options write author staff" ON public.poll_options
  FOR ALL TO authenticated
  USING (
    public.is_staff_or_admin(auth.uid())
    OR EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.user_id = auth.uid())
  )
  WITH CHECK (
    public.is_staff_or_admin(auth.uid())
    OR EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.user_id = auth.uid())
  );

DROP POLICY IF EXISTS "poll votes read" ON public.poll_votes;
CREATE POLICY "poll votes read" ON public.poll_votes
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "poll votes insert own" ON public.poll_votes;
CREATE POLICY "poll votes insert own" ON public.poll_votes
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "poll votes delete own" ON public.poll_votes;
CREATE POLICY "poll votes delete own" ON public.poll_votes
  FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE INDEX IF NOT EXISTS idx_posts_pinned ON public.posts (is_pinned DESC, created_at DESC);


-- >>> FILE: 20260806100000_study_events_points_features.sql
-- Feature pack: event deadlines, study sessions, review/issue/return points

-- ========== EVENTS: separate registration & submission deadlines ==========
ALTER TABLE public.library_events
  ADD COLUMN IF NOT EXISTS registration_deadline timestamptz;

ALTER TABLE public.library_events
  ADD COLUMN IF NOT EXISTS submission_deadline timestamptz;

-- ========== STUDY SESSIONS (Pomodoro / tracker) ==========
CREATE TABLE IF NOT EXISTS public.study_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  material_id uuid REFERENCES public.study_materials(id) ON DELETE SET NULL,
  material_title text,
  duration_seconds integer NOT NULL CHECK (duration_seconds > 0),
  points_earned integer NOT NULL DEFAULT 0,
  session_type text NOT NULL DEFAULT 'pomodoro'
    CHECK (session_type IN ('pomodoro', 'focus', 'break')),
  notes text,
  started_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_study_sessions_user ON public.study_sessions(user_id, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.study_sessions TO authenticated;
GRANT ALL ON public.study_sessions TO service_role;

ALTER TABLE public.study_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "study sessions own" ON public.study_sessions;
CREATE POLICY "study sessions own" ON public.study_sessions
  FOR ALL TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
  WITH CHECK (user_id = auth.uid());

-- Points settings seeds
INSERT INTO public.system_settings (key, value) VALUES
  ('points_per_review', '15'::jsonb),
  ('points_per_issue', '100'::jsonb),
  ('points_per_timely_return', '100'::jsonb),
  ('points_per_study_minute', '1'::jsonb),
  ('study_pomodoro_minutes', '25'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- ========== BOOK REVIEW POINTS ==========
CREATE OR REPLACE FUNCTION public.award_review_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pts integer := 15;
BEGIN
  BEGIN
    SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 15)
    INTO v_pts FROM public.system_settings WHERE key = 'points_per_review';
  EXCEPTION WHEN OTHERS THEN
    v_pts := 15;
  END;
  v_pts := COALESCE(v_pts, 15);
  IF v_pts > 0 THEN
    UPDATE public.profiles
    SET points = COALESCE(points, 0) + v_pts
    WHERE id = NEW.user_id;
    PERFORM public.notify_user(
      NEW.user_id,
      'Review points awarded',
      format('Thanks for your book review! +%s points.', v_pts),
      'points'
    );
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_award_review_points ON public.book_reviews;
CREATE TRIGGER trg_award_review_points
  AFTER INSERT ON public.book_reviews
  FOR EACH ROW
  EXECUTE FUNCTION public.award_review_points();

-- ========== ISSUE + TIMELY RETURN POINTS ==========
ALTER TABLE public.book_issues
  ADD COLUMN IF NOT EXISTS issue_points_awarded boolean NOT NULL DEFAULT false;

ALTER TABLE public.book_issues
  ADD COLUMN IF NOT EXISTS return_points_awarded boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.award_issue_return_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_issue_pts integer := 100;
  v_return_pts integer := 100;
BEGIN
  -- On new issue
  IF TG_OP = 'INSERT' AND NEW.status = 'issued' AND NOT NEW.issue_points_awarded THEN
    BEGIN
      SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 100)
      INTO v_issue_pts FROM public.system_settings WHERE key = 'points_per_issue';
    EXCEPTION WHEN OTHERS THEN v_issue_pts := 100; END;
    v_issue_pts := COALESCE(v_issue_pts, 100);
    IF v_issue_pts > 0 THEN
      UPDATE public.profiles SET points = COALESCE(points, 0) + v_issue_pts WHERE id = NEW.user_id;
      NEW.issue_points_awarded := true;
      PERFORM public.notify_user(
        NEW.user_id,
        'Book issued — points!',
        format('You borrowed a book. +%s points.', v_issue_pts),
        'points'
      );
    END IF;
  END IF;

  -- On timely return
  IF TG_OP = 'UPDATE'
     AND NEW.status = 'returned'
     AND (OLD.status IS DISTINCT FROM 'returned')
     AND NOT COALESCE(NEW.return_points_awarded, false)
     AND NEW.due_date IS NOT NULL
     AND COALESCE(NEW.return_date::date, CURRENT_DATE) <= NEW.due_date::date
  THEN
    BEGIN
      SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 100)
      INTO v_return_pts FROM public.system_settings WHERE key = 'points_per_timely_return';
    EXCEPTION WHEN OTHERS THEN v_return_pts := 100; END;
    v_return_pts := COALESCE(v_return_pts, 100);
    IF v_return_pts > 0 THEN
      UPDATE public.profiles SET points = COALESCE(points, 0) + v_return_pts WHERE id = NEW.user_id;
      NEW.return_points_awarded := true;
      PERFORM public.notify_user(
        NEW.user_id,
        'Timely return — points!',
        format('Thanks for returning on time. +%s points.', v_return_pts),
        'points'
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_award_issue_return_points ON public.book_issues;
CREATE TRIGGER trg_award_issue_return_points
  BEFORE INSERT OR UPDATE ON public.book_issues
  FOR EACH ROW
  EXECUTE FUNCTION public.award_issue_return_points();

-- Award study points helper (called from client after session ends)
CREATE OR REPLACE FUNCTION public.complete_study_session(
  p_session_id uuid,
  p_duration_seconds integer,
  p_material_id uuid DEFAULT NULL,
  p_material_title text DEFAULT NULL,
  p_notes text DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r record;
  v_per_min integer := 1;
  v_pts integer;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT * INTO r FROM public.study_sessions WHERE id = p_session_id AND user_id = auth.uid();
  IF r IS NULL THEN RAISE EXCEPTION 'Session not found'; END IF;
  IF r.ended_at IS NOT NULL THEN RETURN r.points_earned; END IF;

  BEGIN
    SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 1)
    INTO v_per_min FROM public.system_settings WHERE key = 'points_per_study_minute';
  EXCEPTION WHEN OTHERS THEN v_per_min := 1; END;
  v_per_min := COALESCE(v_per_min, 1);

  v_pts := GREATEST(0, (GREATEST(p_duration_seconds, 0) / 60) * v_per_min);

  -- Breaks earn no study XP
  IF r.session_type = 'break' THEN
    v_pts := 0;
  END IF;

  UPDATE public.study_sessions SET
    duration_seconds = GREATEST(p_duration_seconds, 1),
    points_earned = v_pts,
    material_id = COALESCE(p_material_id, material_id),
    material_title = COALESCE(p_material_title, material_title),
    notes = COALESCE(p_notes, notes),
    ended_at = now()
  WHERE id = p_session_id;

  IF v_pts > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points, 0) + v_pts WHERE id = auth.uid();
  END IF;

  RETURN v_pts;
END;
$$;

REVOKE ALL ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) TO authenticated;


-- >>> FILE: 20260806110000_enforce_event_deadlines.sql
-- Enforce event registration & submission deadlines at the database level

CREATE OR REPLACE FUNCTION public.enforce_event_registration_deadline()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deadline timestamptz;
  v_end timestamptz;
  v_start timestamptz;
BEGIN
  SELECT registration_deadline, end_date, event_date
  INTO v_deadline, v_end, v_start
  FROM public.library_events
  WHERE id = NEW.event_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Event not found';
  END IF;

  IF v_deadline IS NOT NULL THEN
    IF now() > v_deadline THEN
      RAISE EXCEPTION 'Registration deadline has passed (%).', v_deadline;
    END IF;
  ELSIF v_end IS NOT NULL THEN
    IF now() > v_end THEN
      RAISE EXCEPTION 'This event has ended. Registration is closed.';
    END IF;
  ELSIF v_start IS NOT NULL THEN
    IF now() > v_start THEN
      RAISE EXCEPTION 'This event has already started. Registration is closed.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_event_registration_deadline ON public.event_registrations;
CREATE TRIGGER trg_enforce_event_registration_deadline
  BEFORE INSERT ON public.event_registrations
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_event_registration_deadline();

CREATE OR REPLACE FUNCTION public.enforce_event_submission_deadline()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deadline timestamptz;
  v_end timestamptz;
  v_start timestamptz;
  v_allow boolean;
BEGIN
  SELECT submission_deadline, end_date, event_date, COALESCE(allow_submissions, false)
  INTO v_deadline, v_end, v_start, v_allow
  FROM public.library_events
  WHERE id = NEW.event_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Event not found';
  END IF;

  IF NOT v_allow THEN
    RAISE EXCEPTION 'Submissions are not enabled for this event.';
  END IF;

  IF v_deadline IS NOT NULL THEN
    IF now() > v_deadline THEN
      RAISE EXCEPTION 'Submission deadline has passed (%).', v_deadline;
    END IF;
  ELSIF v_end IS NOT NULL THEN
    IF now() > v_end THEN
      RAISE EXCEPTION 'This event has ended. Submissions are closed.';
    END IF;
  ELSIF v_start IS NOT NULL THEN
    IF now() > v_start THEN
      RAISE EXCEPTION 'Submission window for this event is closed.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_event_submission_deadline ON public.event_submissions;
CREATE TRIGGER trg_enforce_event_submission_deadline
  BEFORE INSERT OR UPDATE ON public.event_submissions
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_event_submission_deadline();


-- >>> FILE: 20260806161209_0a2d8c4e-8c02-4ca4-9484-217037182aa2.sql
-- ============ BOOK CLUBS ============
CREATE TABLE IF NOT EXISTS public.book_clubs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  book_id uuid REFERENCES public.books(id) ON DELETE SET NULL,
  created_by uuid,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_clubs TO authenticated;
GRANT ALL ON public.book_clubs TO service_role;
ALTER TABLE public.book_clubs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "clubs_read" ON public.book_clubs FOR SELECT TO authenticated USING (true);
CREATE POLICY "clubs_staff_write" ON public.book_clubs FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.book_club_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  club_id uuid NOT NULL REFERENCES public.book_clubs(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (club_id, user_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_club_members TO authenticated;
GRANT ALL ON public.book_club_members TO service_role;
ALTER TABLE public.book_club_members ENABLE ROW LEVEL SECURITY;
CREATE POLICY "club_members_read" ON public.book_club_members FOR SELECT TO authenticated USING (true);
CREATE POLICY "club_members_join" ON public.book_club_members FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "club_members_leave" ON public.book_club_members FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.book_club_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  club_id uuid NOT NULL REFERENCES public.book_clubs(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  message text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_club_messages TO authenticated;
GRANT ALL ON public.book_club_messages TO service_role;
ALTER TABLE public.book_club_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "club_msgs_read" ON public.book_club_messages FOR SELECT TO authenticated USING (true);
CREATE POLICY "club_msgs_write" ON public.book_club_messages FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "club_msgs_delete" ON public.book_club_messages FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

-- ============ BOOK SUGGESTIONS ============
CREATE TABLE IF NOT EXISTS public.book_suggestions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  title text NOT NULL,
  author text,
  reason text,
  status text NOT NULL DEFAULT 'pending',
  admin_note text,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_suggestions TO authenticated;
GRANT ALL ON public.book_suggestions TO service_role;
ALTER TABLE public.book_suggestions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "suggestions_own_read" ON public.book_suggestions FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "suggestions_insert" ON public.book_suggestions FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "suggestions_staff_update" ON public.book_suggestions FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "suggestions_staff_delete" ON public.book_suggestions FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- ============ CERTIFICATES ============
CREATE TABLE IF NOT EXISTS public.issued_certificates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  title text NOT NULL,
  description text,
  event_id uuid REFERENCES public.library_events(id) ON DELETE SET NULL,
  template_url text,
  issued_by uuid,
  issued_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.issued_certificates TO authenticated;
GRANT ALL ON public.issued_certificates TO service_role;
ALTER TABLE public.issued_certificates ENABLE ROW LEVEL SECURITY;
CREATE POLICY "certs_read" ON public.issued_certificates FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "certs_staff_write" ON public.issued_certificates FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ FINES ============
CREATE TABLE IF NOT EXISTS public.fine_settings (
  id integer PRIMARY KEY DEFAULT 1,
  rate_per_day numeric NOT NULL DEFAULT 1,
  grace_period_days integer NOT NULL DEFAULT 0,
  upi_id text,
  upi_payee_name text DEFAULT 'PM SHRI KV AFS Sulur Library',
  updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO public.fine_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;
GRANT SELECT ON public.fine_settings TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.fine_settings TO authenticated;
GRANT ALL ON public.fine_settings TO service_role;
ALTER TABLE public.fine_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "fine_settings_read" ON public.fine_settings FOR SELECT TO authenticated USING (true);
CREATE POLICY "fine_settings_staff" ON public.fine_settings FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.library_fines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  book_issue_id uuid REFERENCES public.book_issues(id) ON DELETE SET NULL,
  book_title text,
  days_overdue integer NOT NULL DEFAULT 0,
  rate_per_day numeric NOT NULL DEFAULT 1,
  total_amount numeric NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'pending',
  payment_method text,
  payment_ref text,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.library_fines TO authenticated;
GRANT ALL ON public.library_fines TO service_role;
ALTER TABLE public.library_fines ENABLE ROW LEVEL SECURITY;
CREATE POLICY "fines_read" ON public.library_fines FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "fines_owner_update" ON public.library_fines FOR UPDATE TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "fines_staff_all" ON public.library_fines FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ LOST BOOKS ============
CREATE TABLE IF NOT EXISTS public.lost_book_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  book_issue_id uuid REFERENCES public.book_issues(id) ON DELETE SET NULL,
  book_title text NOT NULL,
  accession_number text,
  replacement_cost numeric NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'reported',
  admin_note text,
  reported_at timestamptz NOT NULL DEFAULT now(),
  settled_at timestamptz
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.lost_book_reports TO authenticated;
GRANT ALL ON public.lost_book_reports TO service_role;
ALTER TABLE public.lost_book_reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY "lost_read" ON public.lost_book_reports FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "lost_insert" ON public.lost_book_reports FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "lost_staff_all" ON public.lost_book_reports FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ PERIODICALS ============
CREATE TABLE IF NOT EXISTS public.periodicals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  type text NOT NULL DEFAULT 'magazine',
  frequency text,
  publisher text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.periodicals TO authenticated;
GRANT ALL ON public.periodicals TO service_role;
ALTER TABLE public.periodicals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "periodicals_read" ON public.periodicals FOR SELECT TO authenticated USING (true);
CREATE POLICY "periodicals_staff" ON public.periodicals FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.periodical_issues (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  periodical_id uuid NOT NULL REFERENCES public.periodicals(id) ON DELETE CASCADE,
  issue_date date NOT NULL,
  volume text,
  issue_number text,
  notes text,
  on_shelf boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.periodical_issues TO authenticated;
GRANT ALL ON public.periodical_issues TO service_role;
ALTER TABLE public.periodical_issues ENABLE ROW LEVEL SECURITY;
CREATE POLICY "periodical_issues_read" ON public.periodical_issues FOR SELECT TO authenticated USING (true);
CREATE POLICY "periodical_issues_staff" ON public.periodical_issues FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ POLLS ============
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS post_type text NOT NULL DEFAULT 'text';
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS is_pinned boolean NOT NULL DEFAULT false;
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS pinned_at timestamptz;

CREATE TABLE IF NOT EXISTS public.poll_options (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  label text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.poll_options TO authenticated;
GRANT ALL ON public.poll_options TO service_role;
ALTER TABLE public.poll_options ENABLE ROW LEVEL SECURITY;
CREATE POLICY "poll_options_read" ON public.poll_options FOR SELECT TO authenticated USING (true);
CREATE POLICY "poll_options_insert" ON public.poll_options FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.user_id = auth.uid()));
CREATE POLICY "poll_options_delete" ON public.poll_options FOR DELETE TO authenticated
  USING (EXISTS (SELECT 1 FROM public.posts p WHERE p.id = post_id AND p.user_id = auth.uid()) OR public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.poll_votes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  option_id uuid NOT NULL REFERENCES public.poll_options(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.poll_votes TO authenticated;
GRANT ALL ON public.poll_votes TO service_role;
ALTER TABLE public.poll_votes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "poll_votes_read" ON public.poll_votes FOR SELECT TO authenticated USING (true);
CREATE POLICY "poll_votes_insert" ON public.poll_votes FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "poll_votes_delete" ON public.poll_votes FOR DELETE TO authenticated USING (user_id = auth.uid());

-- ============ READING GOALS ============
CREATE TABLE IF NOT EXISTS public.reading_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid,
  month text NOT NULL,
  target_books integer NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS reading_goals_school_month ON public.reading_goals (month) WHERE user_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS reading_goals_user_month ON public.reading_goals (user_id, month) WHERE user_id IS NOT NULL;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reading_goals TO authenticated;
GRANT ALL ON public.reading_goals TO service_role;
ALTER TABLE public.reading_goals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "goals_read" ON public.reading_goals FOR SELECT TO authenticated
  USING (user_id IS NULL OR user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "goals_own_write" ON public.reading_goals FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "goals_staff_write" ON public.reading_goals FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ STUDY SESSIONS ============
CREATE TABLE IF NOT EXISTS public.study_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  material_id uuid,
  material_title text,
  duration_seconds integer NOT NULL DEFAULT 0,
  points_earned integer NOT NULL DEFAULT 0,
  session_type text NOT NULL DEFAULT 'study',
  notes text,
  started_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.study_sessions TO authenticated;
GRANT ALL ON public.study_sessions TO service_role;
ALTER TABLE public.study_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sessions_own" ON public.study_sessions FOR ALL TO authenticated
  USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "sessions_staff_read" ON public.study_sessions FOR SELECT TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- ============ EXTRA COLUMNS ============
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS registration_deadline timestamptz;
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS submission_deadline timestamptz;
ALTER TABLE public.support_tickets ADD COLUMN IF NOT EXISTS ticket_number text;
CREATE UNIQUE INDEX IF NOT EXISTS support_tickets_number_uq ON public.support_tickets (ticket_number);

CREATE OR REPLACE FUNCTION public.tg_set_ticket_number()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.ticket_number IS NULL THEN
    NEW.ticket_number := 'KVS-' || to_char(now(), 'YYMM') || '-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS set_ticket_number ON public.support_tickets;
CREATE TRIGGER set_ticket_number BEFORE INSERT ON public.support_tickets
FOR EACH ROW EXECUTE FUNCTION public.tg_set_ticket_number();
UPDATE public.support_tickets SET ticket_number = 'KVS-' || to_char(created_at, 'YYMM') || '-' || upper(substr(replace(id::text, '-', ''), 1, 6)) WHERE ticket_number IS NULL;

-- >>> FILE: 20260806161328_db8acd11-4b64-4f03-9b8a-7de805178ade.sql
ALTER TABLE public.reading_history ADD COLUMN IF NOT EXISTS book_id uuid REFERENCES public.books(id) ON DELETE SET NULL;

-- Sync overdue fines
CREATE OR REPLACE FUNCTION public.sync_overdue_fines()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_rate numeric; v_grace integer; r record; v_days integer; v_count integer := 0;
BEGIN
  SELECT rate_per_day, grace_period_days INTO v_rate, v_grace FROM public.fine_settings WHERE id = 1;
  v_rate := COALESCE(v_rate, 1); v_grace := COALESCE(v_grace, 0);

  FOR r IN
    SELECT bi.id, bi.user_id, bi.due_date, b.title
    FROM public.book_issues bi
    LEFT JOIN public.books b ON b.id = bi.book_id
    WHERE bi.return_date IS NULL
      AND bi.due_date < (CURRENT_DATE - v_grace)
  LOOP
    v_days := GREATEST((CURRENT_DATE - r.due_date) - v_grace, 0);
    IF v_days <= 0 THEN CONTINUE; END IF;
    IF EXISTS (SELECT 1 FROM public.library_fines f WHERE f.book_issue_id = r.id) THEN
      UPDATE public.library_fines
      SET days_overdue = v_days,
          rate_per_day = v_rate,
          total_amount = v_days * v_rate,
          updated_at = now()
      WHERE book_issue_id = r.id AND status <> 'paid';
    ELSE
      INSERT INTO public.library_fines (user_id, book_issue_id, book_title, days_overdue, rate_per_day, total_amount, status)
      VALUES (r.user_id, r.id, COALESCE(r.title, 'Book'), v_days, v_rate, v_days * v_rate, 'pending');
    END IF;
    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END; $$;
REVOKE EXECUTE ON FUNCTION public.sync_overdue_fines() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_overdue_fines() TO authenticated;

-- Complete a study session
DROP FUNCTION IF EXISTS public.complete_study_session(uuid, integer, uuid, text, text);
CREATE FUNCTION public.complete_study_session(
  p_session_id uuid, p_duration_seconds integer, p_material_id uuid DEFAULT NULL,
  p_material_title text DEFAULT NULL, p_notes text DEFAULT NULL)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_points integer; v_type text;
BEGIN
  SELECT session_type INTO v_type FROM public.study_sessions
  WHERE id = p_session_id AND user_id = auth.uid();
  IF v_type IS NULL THEN RAISE EXCEPTION 'Session not found'; END IF;

  v_points := CASE WHEN v_type = 'break' THEN 0
                   ELSE LEAST(FLOOR(GREATEST(p_duration_seconds,0) / 600.0)::int * 2, 30) END;

  UPDATE public.study_sessions
  SET duration_seconds = GREATEST(p_duration_seconds, 0),
      material_id = COALESCE(p_material_id, material_id),
      material_title = COALESCE(p_material_title, material_title),
      notes = COALESCE(p_notes, notes),
      points_earned = v_points,
      ended_at = now()
  WHERE id = p_session_id AND user_id = auth.uid();

  IF v_points > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points,0) + v_points WHERE id = auth.uid();
  END IF;
  RETURN v_points;
END; $$;
REVOKE EXECUTE ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) TO authenticated;

-- Reading goal progress
CREATE OR REPLACE FUNCTION public.get_reading_goal_progress(p_user_id uuid, p_month text)
RETURNS TABLE(target_books integer, books_read integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT
    COALESCE(
      (SELECT rg.target_books FROM public.reading_goals rg WHERE rg.user_id = p_user_id AND rg.month = p_month),
      (SELECT rg.target_books FROM public.reading_goals rg WHERE rg.user_id IS NULL AND rg.month = p_month),
      0
    )::int,
    (SELECT COUNT(*) FROM public.reading_history rh
      WHERE rh.user_id = p_user_id
        AND rh.status = 'approved'
        AND to_char(rh.completed_date, 'YYYY-MM') = p_month)::int
$$;
REVOKE EXECUTE ON FUNCTION public.get_reading_goal_progress(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_reading_goal_progress(uuid, text) TO authenticated;

-- Due soon reminders
CREATE OR REPLACE FUNCTION public.send_due_soon_reminders(p_days integer DEFAULT 2)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; v_count integer := 0;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorised'; END IF;
  FOR r IN
    SELECT bi.user_id, bi.due_date, b.title
    FROM public.book_issues bi
    LEFT JOIN public.books b ON b.id = bi.book_id
    WHERE bi.return_date IS NULL
      AND bi.due_date BETWEEN CURRENT_DATE AND (CURRENT_DATE + COALESCE(p_days,2))
  LOOP
    PERFORM public.notify_user(
      r.user_id, 'Book due soon',
      format('"%s" is due on %s. Please return or request a renewal.', COALESCE(r.title,'Your book'), to_char(r.due_date,'DD Mon YYYY')),
      'warning');
    v_count := v_count + 1;
  END LOOP;
  RETURN v_count;
END; $$;
REVOKE EXECUTE ON FUNCTION public.send_due_soon_reminders(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_due_soon_reminders(integer) TO authenticated;

-- Scrap a reading entry
CREATE OR REPLACE FUNCTION public.scrap_reading_entry(p_reading_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r record; v_deducted integer := 0;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorised'; END IF;
  SELECT * INTO r FROM public.reading_history WHERE id = p_reading_id;
  IF r.id IS NULL THEN RETURN 0; END IF;
  IF r.status = 'approved' AND COALESCE(r.points_earned,0) > 0 THEN
    v_deducted := r.points_earned;
    UPDATE public.profiles SET points = GREATEST(COALESCE(points,0) - v_deducted, 0) WHERE id = r.user_id;
  END IF;
  DELETE FROM public.reading_history WHERE id = p_reading_id;
  RETURN v_deducted;
END; $$;
REVOKE EXECUTE ON FUNCTION public.scrap_reading_entry(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.scrap_reading_entry(uuid) TO authenticated;

-- Public ticket submission
CREATE OR REPLACE FUNCTION public.submit_public_support_ticket(
  p_admission text, p_full_name text, p_email text, p_student_class text, p_role text,
  p_category text, p_priority text, p_subject text, p_description text)
RETURNS TABLE(id uuid, ticket_number text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_user uuid; v_id uuid; v_no text;
BEGIN
  IF COALESCE(trim(p_admission),'') = '' OR COALESCE(trim(p_subject),'') = '' THEN
    RAISE EXCEPTION 'Admission number and subject are required';
  END IF;
  SELECT p.id INTO v_user FROM public.profiles p WHERE p.admission_number = trim(p_admission) LIMIT 1;

  INSERT INTO public.support_tickets (
    user_id, admission_number, full_name, email, student_class, role,
    category, subject, description, priority, status)
  VALUES (v_user, trim(p_admission), left(p_full_name,120), nullif(left(p_email,255),''), p_student_class, p_role,
    p_category, left(p_subject,150), left(p_description,2000), COALESCE(p_priority,'medium'), 'open')
  RETURNING support_tickets.id, support_tickets.ticket_number INTO v_id, v_no;

  RETURN QUERY SELECT v_id, v_no;
END; $$;
REVOKE EXECUTE ON FUNCTION public.submit_public_support_ticket(text,text,text,text,text,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_support_ticket(text,text,text,text,text,text,text,text,text) TO anon, authenticated;

-- Public ticket lookup
DROP FUNCTION IF EXISTS public.lookup_ticket_status(text, text);
CREATE FUNCTION public.lookup_ticket_status(p_ticket_number text, p_admission text)
RETURNS TABLE(id uuid, ticket_number text, subject text, category text, status text,
              priority text, admin_response text, created_at timestamptz, resolved_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT t.id, t.ticket_number, t.subject, t.category, t.status, t.priority,
         t.admin_response, t.created_at, t.resolved_at
  FROM public.support_tickets t
  WHERE upper(t.ticket_number) = upper(trim(p_ticket_number))
    AND t.admission_number = trim(p_admission)
  LIMIT 1
$$;
REVOKE EXECUTE ON FUNCTION public.lookup_ticket_status(text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.lookup_ticket_status(text,text) TO anon, authenticated;

-- Link guest tickets to the signed-in member
CREATE OR REPLACE FUNCTION public.link_my_support_tickets()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_adm text; v_count integer := 0;
BEGIN
  SELECT admission_number INTO v_adm FROM public.profiles WHERE id = auth.uid();
  IF v_adm IS NULL OR v_adm = '' THEN RETURN 0; END IF;
  UPDATE public.support_tickets SET user_id = auth.uid()
  WHERE user_id IS NULL AND admission_number = v_adm;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END; $$;
REVOKE EXECUTE ON FUNCTION public.link_my_support_tickets() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.link_my_support_tickets() TO authenticated;

-- >>> FILE: 20260807164159_8ba756b6-0536-4725-84b4-b6b267015f59.sql
-- 1. Support tickets: prevent identity spoofing on direct inserts
DROP POLICY IF EXISTS "Anyone can submit a ticket" ON public.support_tickets;
CREATE POLICY "Users submit their own tickets"
ON public.support_tickets FOR INSERT TO authenticated
WITH CHECK (user_id = auth.uid());
REVOKE INSERT ON public.support_tickets FROM anon;

-- 2. Book reviews: authenticated readers only
DROP POLICY IF EXISTS "reviews public select" ON public.book_reviews;
CREATE POLICY "reviews select authenticated"
ON public.book_reviews FOR SELECT TO authenticated
USING ((is_hidden = false) OR (user_id = auth.uid()) OR public.is_staff_or_admin(auth.uid()));
REVOKE SELECT ON public.book_reviews FROM anon;

-- 3. Settings / curriculum tables: require login (events + gallery stay public intentionally)
DROP POLICY IF EXISTS "settings readable" ON public.system_settings;
CREATE POLICY "settings readable" ON public.system_settings FOR SELECT TO authenticated USING (true);
REVOKE SELECT ON public.system_settings FROM anon;

DROP POLICY IF EXISTS "ncert public read" ON public.ncert_books;
CREATE POLICY "ncert read authenticated" ON public.ncert_books FOR SELECT TO authenticated USING (true);
REVOKE SELECT ON public.ncert_books FROM anon;

DROP POLICY IF EXISTS "cbse public read" ON public.cbse_curriculum;
CREATE POLICY "cbse read authenticated" ON public.cbse_curriculum FOR SELECT TO authenticated USING (true);
REVOKE SELECT ON public.cbse_curriculum FROM anon;

-- 4. Trigger functions must never be directly callable
REVOKE EXECUTE ON FUNCTION public.tg_enforce_issue_limits() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_badge_award() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_book_issue() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_book_return() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_friendship() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_level_up() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_post_comment() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_post_like() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.tg_notify_ticket_update() FROM anon, authenticated;

-- 5. Social/profile definer functions: keep anon access for public profile queries
-- REVOKE EXECUTE ON FUNCTION public.get_public_posts_by_user(uuid, integer) FROM anon;
-- REVOKE EXECUTE ON FUNCTION public.get_public_profile_full(uuid) FROM anon;
-- REVOKE EXECUTE ON FUNCTION public.get_public_profiles(uuid[]) FROM anon;
-- REVOKE EXECUTE ON FUNCTION public.get_class_league() FROM anon;
-- REVOKE EXECUTE ON FUNCTION public.get_available_accessions(uuid) FROM anon;
-- REVOKE EXECUTE ON FUNCTION public.get_book_borrow_counts() FROM anon;

-- 6. Internal helpers not meant to be called from the client
REVOKE EXECUTE ON FUNCTION public.notify_user(uuid, text, text, text) FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.get_profile_role(uuid) FROM anon, authenticated;


-- >>> FILE: 20260807164604_c5ae1cbc-2141-4d05-886c-a57c1c4f3fa9.sql
CREATE TABLE public.games (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  key text NOT NULL UNIQUE,
  name text NOT NULL,
  description text,
  icon_name text NOT NULL DEFAULT 'Gamepad2',
  category text NOT NULL DEFAULT 'puzzle',
  is_enabled boolean NOT NULL DEFAULT true,
  points_per_win integer NOT NULL DEFAULT 10,
  max_points_per_day integer NOT NULL DEFAULT 50,
  daily_play_limit integer NOT NULL DEFAULT 5,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.games TO authenticated;
GRANT ALL ON public.games TO service_role;
ALTER TABLE public.games ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated can view games" ON public.games
  FOR SELECT TO authenticated USING (true);
CREATE POLICY "Staff manage games" ON public.games
  FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TRIGGER trg_games_updated BEFORE UPDATE ON public.games
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.game_plays (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  game_id uuid REFERENCES public.games(id) ON DELETE SET NULL,
  game_key text NOT NULL,
  score integer NOT NULL DEFAULT 0,
  points_earned integer NOT NULL DEFAULT 0,
  duration_seconds integer NOT NULL DEFAULT 0,
  is_win boolean NOT NULL DEFAULT false,
  played_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT ON public.game_plays TO authenticated;
GRANT ALL ON public.game_plays TO service_role;
ALTER TABLE public.game_plays ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users view own plays" ON public.game_plays
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "Users insert own plays" ON public.game_plays
  FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

CREATE INDEX idx_game_plays_user_day ON public.game_plays (user_id, game_key, played_at);

CREATE OR REPLACE FUNCTION public.record_game_play(
  p_game_key text,
  p_score integer,
  p_is_win boolean,
  p_duration_seconds integer DEFAULT 0
) RETURNS TABLE(points_awarded integer, plays_left integer, message text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  g record;
  v_plays integer;
  v_today_pts integer;
  v_pts integer := 0;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT * INTO g FROM public.games WHERE key = p_game_key;
  IF g IS NULL OR NOT g.is_enabled THEN
    RETURN QUERY SELECT 0, 0, 'This game is currently unavailable.'; RETURN;
  END IF;

  SELECT COUNT(*)::int, COALESCE(SUM(points_earned),0)::int
    INTO v_plays, v_today_pts
  FROM public.game_plays
  WHERE user_id = v_uid AND game_key = p_game_key AND played_at::date = CURRENT_DATE;

  IF g.daily_play_limit > 0 AND v_plays >= g.daily_play_limit THEN
    INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win)
    VALUES (v_uid, g.id, p_game_key, COALESCE(p_score,0), 0, GREATEST(COALESCE(p_duration_seconds,0),0), COALESCE(p_is_win,false));
    RETURN QUERY SELECT 0, 0, 'Daily play limit reached — no more points today.'; RETURN;
  END IF;

  IF COALESCE(p_is_win, false) THEN
    v_pts := GREATEST(g.points_per_win, 0);
    IF g.max_points_per_day > 0 THEN
      v_pts := GREATEST(LEAST(v_pts, g.max_points_per_day - v_today_pts), 0);
    END IF;
  END IF;

  INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win)
  VALUES (v_uid, g.id, p_game_key, COALESCE(p_score,0), v_pts, GREATEST(COALESCE(p_duration_seconds,0),0), COALESCE(p_is_win,false));

  IF v_pts > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points,0) + v_pts WHERE id = v_uid;
  END IF;

  RETURN QUERY SELECT v_pts,
    CASE WHEN g.daily_play_limit > 0 THEN GREATEST(g.daily_play_limit - v_plays - 1, 0) ELSE 999 END,
    CASE WHEN v_pts > 0 THEN 'Nice work!' ELSE 'Play recorded.' END;
END; $$;

REVOKE EXECUTE ON FUNCTION public.record_game_play(text, integer, boolean, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.record_game_play(text, integer, boolean, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.award_material_reading(
  p_material_id uuid,
  p_material_title text,
  p_seconds integer
) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_secs integer := GREATEST(COALESCE(p_seconds,0), 0);
  v_rate integer;
  v_cap integer;
  v_today integer;
  v_pts integer;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF v_secs < 60 THEN RETURN 0; END IF;

  SELECT COALESCE((value)::text::integer, 1) INTO v_rate FROM public.system_settings WHERE key = 'points_per_reading_minute';
  v_rate := COALESCE(v_rate, 1);
  SELECT COALESCE((value)::text::integer, 30) INTO v_cap FROM public.system_settings WHERE key = 'max_reading_points_per_day';
  v_cap := COALESCE(v_cap, 30);

  v_pts := LEAST(FLOOR(v_secs / 60.0)::int * v_rate, 20);

  SELECT COALESCE(SUM(points_earned),0)::int INTO v_today
  FROM public.study_sessions
  WHERE user_id = v_uid AND session_type = 'reading' AND started_at::date = CURRENT_DATE;

  IF v_cap > 0 THEN v_pts := GREATEST(LEAST(v_pts, v_cap - v_today), 0); END IF;

  INSERT INTO public.study_sessions (user_id, material_id, material_title, duration_seconds, points_earned, session_type, started_at, ended_at)
  VALUES (v_uid, p_material_id, p_material_title, v_secs, v_pts, 'reading', now() - make_interval(secs => v_secs), now());

  IF v_pts > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points,0) + v_pts WHERE id = v_uid;
  END IF;
  RETURN v_pts;
END; $$;

REVOKE EXECUTE ON FUNCTION public.award_material_reading(uuid, text, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.award_material_reading(uuid, text, integer) TO authenticated;

INSERT INTO public.games (key, name, description, icon_name, category, points_per_win, max_points_per_day, daily_play_limit, sort_order) VALUES
  ('book-match', 'Book Match', 'Flip cards and match book titles with their authors.', 'Layers', 'memory', 10, 40, 5, 1),
  ('library-bingo', 'Library Bingo', 'Complete a row of library reading tasks to win.', 'Grid3x3', 'bingo', 15, 30, 3, 2),
  ('word-scramble', 'Word Scramble', 'Unscramble book titles and literary words against the clock.', 'Shuffle', 'word', 8, 40, 6, 3),
  ('sliding-puzzle', 'Jigsaw Slider', 'Slide the tiles to rebuild a book cover.', 'PuzzleIcon', 'puzzle', 12, 36, 4, 4),
  ('book-cards', 'Book Card Duel', 'Guess which book is more popular in the library.', 'Spade', 'cards', 10, 40, 5, 5),
  ('crossword', 'Mini Crossword', 'Solve a crossword built from library and book clues.', 'Grid2x2', 'word', 20, 40, 2, 6);

INSERT INTO public.system_settings (key, value) VALUES
  ('points_per_reading_minute', '1'::jsonb),
  ('max_reading_points_per_day', '30'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- >>> FILE: 20260808041035_restore_profile_access.sql
-- Restore access to profile functions that dashboards need
GRANT EXECUTE ON FUNCTION public.get_public_posts_by_user(uuid, integer) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_public_profile_full(uuid) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_public_profiles(uuid[]) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_class_league() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_available_accessions(uuid) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_book_borrow_counts() TO anon, authenticated;

-- >>> FILE: 20260808042620_grant_get_profile_role.sql
-- Restore execute permission for get_profile_role used by RLS policies
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated, service_role;

-- >>> FILE: 20260808043535_ddb37c6a-2bf8-46a3-ad51-1fb93275e7a1.sql
CREATE TABLE public.game_content (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  game_key text NOT NULL,
  kind text NOT NULL DEFAULT 'word',
  value text NOT NULL,
  hint text,
  extra jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_active boolean NOT NULL DEFAULT true,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX game_content_game_key_idx ON public.game_content (game_key, is_active);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.game_content TO authenticated;
GRANT ALL ON public.game_content TO service_role;

ALTER TABLE public.game_content ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated can view active game content"
ON public.game_content FOR SELECT TO authenticated
USING (is_active = true OR public.is_staff_or_admin(auth.uid()));

CREATE POLICY "Staff manage game content insert"
ON public.game_content FOR INSERT TO authenticated
WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE POLICY "Staff manage game content update"
ON public.game_content FOR UPDATE TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE POLICY "Staff manage game content delete"
ON public.game_content FOR DELETE TO authenticated
USING (public.is_staff_or_admin(auth.uid()));

CREATE TRIGGER trg_game_content_updated
BEFORE UPDATE ON public.game_content
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- >>> FILE: 20260808044000_insert_remaining_games.sql
-- Insert the remaining developed games if they do not exist
INSERT INTO public.games (key, name, description, icon_name, category, points_per_win, max_points_per_day, daily_play_limit, sort_order) VALUES
  ('reading-wordle', 'Reading Wordle', 'Guess the 5-letter book-related word in 6 tries.', 'Sparkles', 'word', 10, 40, 5, 7),
  ('book-hangman', 'Book Hangman', 'Guess the letters to solve the secret book title or literary word.', 'Gamepad2', 'word', 8, 40, 5, 8),
  ('spell-bee', 'Spell Bee', 'Listen to or read a hint and spell the library term correctly.', 'Trophy', 'word', 10, 30, 3, 9),
  ('word-chain', 'Word Chain', 'Build a chain of words where each starts with the last letter of the previous.', 'Shuffle', 'word', 10, 40, 5, 10),
  ('word-search', 'Word Search', 'Find hidden library and literary words in the puzzle grid.', 'Grid3x3', 'word', 12, 36, 4, 11),
  ('speed-typing', 'Speed Typing', 'Test your words-per-minute rate by typing literary quotes.', 'Zap', 'speed', 10, 40, 5, 12),
  ('quick-draw', 'Quick Draw', 'Draw and sketch the given book themed prompt before time runs out.', 'Sparkles', 'creative', 15, 30, 3, 13),
  ('spot-difference', 'Spot the Difference', 'Compare book cover images or patterns and find the odd one.', 'Layers', 'puzzle', 8, 40, 5, 14),
  ('riddle-rounds', 'Riddle Rounds', 'Solve clever riddles about popular library books and authors.', 'Gamepad2', 'puzzle', 12, 36, 4, 15),
  ('literary-places', 'Literary Places', 'Trivia challenge: Guess the book setting, country or location.', 'Layers', 'trivia', 15, 30, 3, 16),
  ('reaction-test', 'Reaction Test', 'Click as fast as you can when the screen changes color.', 'Zap', 'reflex', 8, 40, 5, 17)
ON CONFLICT (key) DO NOTHING;


-- >>> FILE: 20260808060000_fix_streak_multiplier.sql
-- Fix claim_streak_points to apply the same tier multipliers shown in the UI
-- Tiers (matching LoginStreakCard.tsx):
--   streak >= 28 → 2.0×
--   streak >= 14 → 1.8×
--   streak >= 7  → 1.5×
--   streak >= 3  → 1.2×
--   else         → 1.0×

CREATE OR REPLACE FUNCTION public.claim_streak_points()
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  streak_days  integer;
  base_points  integer;
  multiplier   numeric;
  earned       integer;
  last_claimed date;
BEGIN
  -- Guard: already claimed today?
  SELECT p.streak_last_claimed INTO last_claimed
  FROM public.profiles p WHERE p.id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile not found'; END IF;
  IF last_claimed = CURRENT_DATE THEN
    RAISE EXCEPTION 'Today''s streak reward has already been claimed';
  END IF;

  -- Current streak length
  SELECT COALESCE(ls.current_streak, 0) INTO streak_days
  FROM public.login_streaks ls WHERE ls.user_id = auth.uid();
  IF COALESCE(streak_days, 0) < 1 THEN
    RAISE EXCEPTION 'No active streak to claim';
  END IF;

  -- Base points per day from settings (default 10)
  SELECT COALESCE((s.value #>> '{}')::integer, 10) INTO base_points
  FROM public.system_settings s WHERE s.key = 'points_per_daily_streak';
  base_points := COALESCE(base_points, 10);

  -- Apply tier multiplier (mirrors LoginStreakCard.tsx getStreakMultiplier)
  IF    streak_days >= 28 THEN multiplier := 2.0;
  ELSIF streak_days >= 14 THEN multiplier := 1.8;
  ELSIF streak_days >= 7  THEN multiplier := 1.5;
  ELSIF streak_days >= 3  THEN multiplier := 1.2;
  ELSE                        multiplier := 1.0;
  END IF;

  -- earned = base × multiplier (rounded)
  earned := ROUND(base_points * multiplier);

  UPDATE public.profiles
  SET points              = COALESCE(points, 0) + earned,
      streak_last_claimed = CURRENT_DATE
  WHERE id = auth.uid();

  RETURN earned;
END;
$$;

GRANT EXECUTE ON FUNCTION public.claim_streak_points() TO authenticated;


-- >>> FILE: 20260809000000_analytics_functions.sql
-- Create a function to get game analytics to bypass the 1000 row API limit and reduce cache/network usage
CREATE OR REPLACE FUNCTION get_game_analytics()
RETURNS TABLE (
  game_key text,
  plays bigint,
  wins bigint,
  xp_awarded bigint,
  total_time bigint
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    gp.game_key,
    COUNT(gp.id) as plays,
    COUNT(gp.id) FILTER (WHERE gp.is_win) as wins,
    COALESCE(SUM(gp.points_earned), 0) as xp_awarded,
    COALESCE(SUM(gp.duration_seconds), 0) as total_time
  FROM game_plays gp
  GROUP BY gp.game_key;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create a function to get the current database size in bytes
CREATE OR REPLACE FUNCTION get_database_size()
RETURNS bigint AS $$
BEGIN
  RETURN pg_database_size(current_database());
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- >>> FILE: 20260809000001_storage_size_function.sql
-- Create a function to get total Supabase Storage usage across all buckets
CREATE OR REPLACE FUNCTION get_storage_size()
RETURNS bigint AS $$
DECLARE
  total_size bigint;
BEGIN
  -- We sum the 'size' attribute from the JSONB metadata column in storage.objects
  SELECT SUM((metadata->>'size')::bigint) INTO total_size
  FROM storage.objects;
  
  RETURN COALESCE(total_size, 0);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- >>> FILE: 20260817185420_add_feedback_reviews_and_upgrades.sql
-- Create user_feedback table
CREATE TABLE IF NOT EXISTS public.user_feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    full_name TEXT NOT NULL,
    email TEXT,
    category TEXT NOT NULL CHECK (category IN ('suggestion', 'bug', 'compliment', 'other')),
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    subject TEXT NOT NULL,
    description TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS
ALTER TABLE public.user_feedback ENABLE ROW LEVEL SECURITY;

-- Allow anonymous and authenticated insertions
CREATE POLICY "Allow public feedback submission" ON public.user_feedback
    FOR INSERT WITH CHECK (true);

-- Allow admins to read all feedback
CREATE POLICY "Allow admin to read all feedback" ON public.user_feedback
    FOR SELECT TO authenticated USING (
        EXISTS (
            SELECT 1 FROM public.profiles
            WHERE profiles.id = auth.uid() AND profiles.role = 'admin'
        )
    );

-- Add book_reviews table
CREATE TABLE IF NOT EXISTS public.book_reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    book_id UUID NOT NULL REFERENCES public.books(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    review_text TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(book_id, user_id)
);

ALTER TABLE public.book_reviews ADD COLUMN IF NOT EXISTS is_approved BOOLEAN DEFAULT FALSE;
ALTER TABLE public.book_reviews ADD COLUMN IF NOT EXISTS helpful_votes INTEGER DEFAULT 0;

-- Enable RLS for book reviews
ALTER TABLE public.book_reviews ENABLE ROW LEVEL SECURITY;

-- Allow anyone to read approved reviews
CREATE POLICY "Allow public to read approved reviews" ON public.book_reviews
    FOR SELECT USING (is_approved = TRUE);

-- Allow authenticated users to create/update reviews
CREATE POLICY "Allow authenticated users to manage reviews" ON public.book_reviews
    FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- Allow admins full access to reviews
CREATE POLICY "Allow admin full access to reviews" ON public.book_reviews
    FOR ALL TO authenticated USING (
        EXISTS (
            SELECT 1 FROM public.profiles
            WHERE profiles.id = auth.uid() AND profiles.role = 'admin'
        )
    );

-- Add is_book_of_the_week column to books
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS is_book_of_the_week BOOLEAN DEFAULT FALSE;

-- Add currently_reading status metadata column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS currently_reading JSONB;


-- >>> FILE: 20260817190000_features_batch2.sql
-- ============================================================
-- Migration: Feature upgrades batch 2
-- Features: 18 (FTS search_books RPC), 4 (reading_goals),
--           15 (reading_challenges), 26 (Realtime), 32 (velocity),
--           33 (daily study plan), 13 (class competitions),
--           36 (multiplayer quiz sessions)
-- ============================================================

-- ----------------------------------------
-- FEATURE 18: Full-Text Search RPC
-- Creates a fast search_books function using tsvector
-- ----------------------------------------
CREATE INDEX IF NOT EXISTS idx_books_fts ON books
  USING gin(
    to_tsvector('english',
      coalesce(title, '') || ' ' ||
      coalesce(author, '') || ' ' ||
      coalesce(subject, '') || ' ' ||
      coalesce(category, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(accession_number, '')
    )
  );

CREATE OR REPLACE FUNCTION search_books(
  search_query text DEFAULT NULL,
  p_category text DEFAULT NULL,
  p_subject text DEFAULT NULL,
  p_class_level text DEFAULT NULL,
  p_language text DEFAULT NULL,
  p_author text DEFAULT NULL,
  p_availability text DEFAULT 'all',
  p_sort_by text DEFAULT 'newest',
  p_limit int DEFAULT 100
)
RETURNS TABLE (
  id uuid,
  title text,
  author text,
  category text,
  subject text,
  class_level text,
  language text,
  cover_url text,
  total_copies int,
  available_copies int,
  first_added_at timestamptz,
  created_at timestamptz,
  accession_number text,
  issue_count int,
  shelf_number text,
  cupboard_number text,
  rank real
)
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT
    b.id, b.title, b.author, b.category, b.subject, b.class_level,
    b.language, b.cover_url, b.total_copies, b.available_copies,
    b.first_added_at, b.created_at, b.accession_number, b.issue_count,
    b.shelf_number, b.cupboard_number,
    CASE
      WHEN search_query IS NOT NULL AND search_query <> ''
      THEN ts_rank(
        to_tsvector('english',
          coalesce(b.title, '') || ' ' ||
          coalesce(b.author, '') || ' ' ||
          coalesce(b.subject, '') || ' ' ||
          coalesce(b.category, '') || ' ' ||
          coalesce(b.description, '') || ' ' ||
          coalesce(b.accession_number, '')
        ),
        plainto_tsquery('english', search_query)
      )
      ELSE 0.0
    END AS rank
  FROM books b
  WHERE b.total_copies > 0
    AND (
      search_query IS NULL OR search_query = '' OR
      to_tsvector('english',
        coalesce(b.title, '') || ' ' ||
        coalesce(b.author, '') || ' ' ||
        coalesce(b.subject, '') || ' ' ||
        coalesce(b.category, '') || ' ' ||
        coalesce(b.description, '') || ' ' ||
        coalesce(b.accession_number, '')
      ) @@ plainto_tsquery('english', search_query) OR
      b.title ILIKE '%' || search_query || '%' OR
      b.author ILIKE '%' || search_query || '%' OR
      b.accession_number ILIKE '%' || search_query || '%'
    )
    AND (p_category IS NULL OR b.category = p_category)
    AND (p_subject IS NULL OR b.subject = p_subject)
    AND (p_class_level IS NULL OR b.class_level = p_class_level)
    AND (p_language IS NULL OR b.language = p_language)
    AND (p_author IS NULL OR b.author = p_author)
    AND (
      p_availability = 'all' OR
      (p_availability = 'available' AND b.available_copies > 0) OR
      (p_availability = 'new' AND b.first_added_at >= now() - interval '30 days')
    )
  ORDER BY
    CASE WHEN search_query IS NOT NULL AND search_query <> '' THEN
      ts_rank(
        to_tsvector('english',
          coalesce(b.title, '') || ' ' || coalesce(b.author, '') || ' ' ||
          coalesce(b.subject, '') || ' ' || coalesce(b.category, '') || ' ' ||
          coalesce(b.description, '') || ' ' || coalesce(b.accession_number, '')
        ),
        plainto_tsquery('english', search_query)
      )
    END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'most_borrowed' THEN b.issue_count END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'title_az' THEN b.title END ASC NULLS LAST,
    CASE WHEN p_sort_by = 'newest' THEN b.created_at END DESC NULLS LAST,
    b.issue_count DESC NULLS LAST,
    b.cover_url DESC NULLS LAST
  LIMIT p_limit;
$$;

GRANT EXECUTE ON FUNCTION search_books TO anon, authenticated;


-- ----------------------------------------
-- FEATURE 4: Reading Goals & Heatmap
-- ----------------------------------------
CREATE TABLE IF NOT EXISTS reading_goals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  goal_type text NOT NULL CHECK (goal_type IN ('books_per_month', 'pages_per_week', 'minutes_per_day')),
  target_value int NOT NULL DEFAULT 4,
  start_date date NOT NULL DEFAULT CURRENT_DATE,
  end_date date,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS reading_activity_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  activity_date date NOT NULL DEFAULT CURRENT_DATE,
  books_read int NOT NULL DEFAULT 0,
  pages_read int NOT NULL DEFAULT 0,
  minutes_read int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id, activity_date)
);

ALTER TABLE reading_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE reading_activity_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users manage own goals" ON reading_goals FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Admins view all goals" ON reading_goals FOR SELECT USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Users manage own activity" ON reading_activity_log FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Admins view all activity" ON reading_activity_log FOR SELECT USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);


-- ----------------------------------------
-- FEATURE 15: Reading Challenge Calendar
-- ----------------------------------------
CREATE TABLE IF NOT EXISTS reading_challenges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  start_date date NOT NULL,
  end_date date NOT NULL,
  target_books int NOT NULL DEFAULT 5,
  badge_name text,
  badge_emoji text DEFAULT '🏆',
  is_active boolean NOT NULL DEFAULT true,
  created_by uuid REFERENCES profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS challenge_participants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  challenge_id uuid REFERENCES reading_challenges(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  books_completed int NOT NULL DEFAULT 0,
  completed_at timestamptz,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(challenge_id, user_id)
);

ALTER TABLE reading_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE challenge_participants ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Everyone views challenges" ON reading_challenges FOR SELECT USING (true);
CREATE POLICY "Admins manage challenges" ON reading_challenges FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);
CREATE POLICY "Users manage own participation" ON challenge_participants FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Everyone views participants" ON challenge_participants FOR SELECT USING (true);


-- ----------------------------------------
-- FEATURE 13: Class vs Class Competitions
-- ----------------------------------------
CREATE TABLE IF NOT EXISTS class_competitions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  class_a text NOT NULL,
  class_b text NOT NULL,
  start_date date NOT NULL,
  end_date date NOT NULL,
  metric text NOT NULL DEFAULT 'books_read' CHECK (metric IN ('books_read', 'quiz_score', 'points_earned')),
  status text NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'active', 'completed')),
  winner_class text,
  created_by uuid REFERENCES profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE class_competitions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Everyone views competitions" ON class_competitions FOR SELECT USING (true);
CREATE POLICY "Admins manage competitions" ON class_competitions FOR ALL USING (
  EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin')
);


-- ----------------------------------------
-- FEATURE 32: Student Reading Velocity
-- ----------------------------------------
CREATE OR REPLACE FUNCTION get_student_reading_velocity(p_user_id uuid)
RETURNS TABLE(
  books_last_30_days bigint,
  books_last_60_days bigint,
  velocity_score numeric,
  velocity_label text
)
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  WITH counts AS (
    SELECT
      COUNT(*) FILTER (WHERE completed_date >= CURRENT_DATE - 30) AS last_30,
      COUNT(*) FILTER (WHERE completed_date >= CURRENT_DATE - 60 AND completed_date < CURRENT_DATE - 30) AS prev_30
    FROM reading_history
    WHERE user_id = p_user_id
  )
  SELECT
    last_30,
    prev_30,
    CASE WHEN prev_30 = 0 THEN last_30::numeric ELSE round((last_30::numeric / prev_30::numeric * 100), 1) END AS velocity_score,
    CASE
      WHEN prev_30 = 0 AND last_30 > 0 THEN 'Rising ⭐'
      WHEN last_30 > prev_30 THEN 'Accelerating 🚀'
      WHEN last_30 = prev_30 THEN 'Steady 📖'
      WHEN last_30 < prev_30 THEN 'Slowing 📉'
      ELSE 'Just Starting 🌱'
    END AS velocity_label
  FROM counts;
$$;

GRANT EXECUTE ON FUNCTION get_student_reading_velocity TO authenticated;


-- ----------------------------------------
-- FEATURE 36: Multiplayer Quiz Sessions
-- ----------------------------------------
CREATE TABLE IF NOT EXISTS quiz_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id uuid REFERENCES quizzes(id) ON DELETE CASCADE NOT NULL,
  host_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  room_code text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'in_progress', 'completed')),
  current_question_index int NOT NULL DEFAULT 0,
  max_players int NOT NULL DEFAULT 10,
  started_at timestamptz,
  ended_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS quiz_session_players (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid REFERENCES quiz_sessions(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  display_name text NOT NULL,
  score int NOT NULL DEFAULT 0,
  answers jsonb DEFAULT '[]'::jsonb,
  is_ready boolean NOT NULL DEFAULT false,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(session_id, user_id)
);

ALTER TABLE quiz_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE quiz_session_players ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Everyone views sessions" ON quiz_sessions FOR SELECT USING (true);
CREATE POLICY "Authenticated create sessions" ON quiz_sessions FOR INSERT WITH CHECK (auth.uid() = host_id);
CREATE POLICY "Host updates sessions" ON quiz_sessions FOR UPDATE USING (auth.uid() = host_id);
CREATE POLICY "Everyone views players" ON quiz_session_players FOR SELECT USING (true);
CREATE POLICY "Players manage own record" ON quiz_session_players FOR ALL USING (auth.uid() = user_id);

-- Generate unique 6-char room codes
CREATE OR REPLACE FUNCTION generate_room_code() RETURNS text LANGUAGE sql AS $$
  SELECT upper(substring(md5(random()::text), 1, 6));
$$;

-- ----------------------------------------
-- FEATURE 26: Supabase Realtime
-- Enable realtime on key tables
-- ----------------------------------------
ALTER PUBLICATION supabase_realtime ADD TABLE quiz_sessions;
ALTER PUBLICATION supabase_realtime ADD TABLE quiz_session_players;
ALTER PUBLICATION supabase_realtime ADD TABLE book_issues;
ALTER PUBLICATION supabase_realtime ADD TABLE notifications;


-- >>> FILE: 20260818003000_fix_push_subscriptions_updated_at.sql
-- Add missing updated_at column to push_subscriptions
ALTER TABLE public.push_subscriptions
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT now();

-- Ensure the trigger function for updating updated_at exists
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- Drop any stale trigger and recreate
DROP TRIGGER IF EXISTS trg_push_subscriptions_updated ON public.push_subscriptions;
CREATE TRIGGER trg_push_subscriptions_updated
  BEFORE UPDATE ON public.push_subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();


-- >>> FILE: 20260818120000_student_library_barcodes.sql
-- Student library card barcodes + DB consistency fixes
-- Adds library_card_barcode to profiles for scannable student ID cards

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS library_card_barcode TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_library_card_barcode
  ON public.profiles (lower(trim(library_card_barcode)))
  WHERE library_card_barcode IS NOT NULL AND trim(library_card_barcode) <> '';

-- Backfill barcodes from admission numbers for approved students
UPDATE public.profiles
SET library_card_barcode = 'KVS-' || upper(trim(admission_number))
WHERE role = 'student'
  AND is_approved = true
  AND admission_number IS NOT NULL
  AND trim(admission_number) <> ''
  AND (library_card_barcode IS NULL OR trim(library_card_barcode) = '');

-- Auto-set barcode on profile insert/update when admission_number is present
CREATE OR REPLACE FUNCTION public.set_student_library_barcode()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.role = 'student'
     AND NEW.admission_number IS NOT NULL
     AND trim(NEW.admission_number) <> ''
     AND (NEW.library_card_barcode IS NULL OR trim(NEW.library_card_barcode) = '') THEN
    NEW.library_card_barcode := 'KVS-' || upper(trim(NEW.admission_number));
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_student_library_barcode ON public.profiles;
CREATE TRIGGER trg_set_student_library_barcode
  BEFORE INSERT OR UPDATE OF admission_number, role, library_card_barcode ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_student_library_barcode();

-- Admin delete policy for user_feedback (was missing)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'user_feedback' AND policyname = 'Allow admin to delete feedback'
  ) THEN
    CREATE POLICY "Allow admin to delete feedback" ON public.user_feedback
      FOR DELETE TO authenticated USING (
        EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
      );
  END IF;
END $$;

-- Ensure currently_reading column exists (docs referenced reading_status incorrectly)
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS currently_reading JSONB;

-- Grant profile column access via existing RLS (users update own profile)
COMMENT ON COLUMN public.profiles.library_card_barcode IS 'Code 39 barcode printed on student library ID card; scanned at circulation desk';


-- >>> FILE: 20260818130000_public_portfolio_stats.sql
-- Migration: Allow public/anonymous visitors to view student portfolio stats securely via security definer function
CREATE OR REPLACE FUNCTION public.get_public_portfolio_data(target_user_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_books_read INT;
  v_quizzes_passed INT;
  v_badges INT;
  v_goals_completed INT;
  v_monthly_read INT;
  v_streak INT;
  v_class_rank INT;
  v_points INT;
  v_class TEXT;
  v_milestones JSONB;
  v_activity_log JSONB;
  v_month_start TIMESTAMPTZ;
BEGIN
  -- Get user info
  SELECT points, student_class INTO v_points, v_class FROM public.profiles WHERE id = target_user_id;
  
  -- Calculate counts
  SELECT COUNT(*)::INT INTO v_books_read FROM public.reading_history WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_quizzes_passed FROM public.quiz_results WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_badges FROM public.badge_awards WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_goals_completed FROM public.challenge_progress WHERE user_id = target_user_id AND is_completed = true;
  
  v_month_start := date_trunc('month', now());
  SELECT COUNT(*)::INT INTO v_monthly_read FROM public.reading_history 
  WHERE user_id = target_user_id AND completed_date >= v_month_start;
  
  SELECT current_streak INTO v_streak FROM public.login_streaks WHERE user_id = target_user_id;
  IF v_streak IS NULL THEN
    v_streak := 0;
  END IF;

  -- Get rank
  IF v_class IS NOT NULL AND v_points IS NOT NULL THEN
    SELECT (COUNT(*) + 1)::INT INTO v_class_rank 
    FROM public.profiles 
    WHERE student_class = v_class AND points > v_points AND is_approved = true;
  ELSE
    v_class_rank := NULL;
  END IF;

  -- Milestones (badges + challenges)
  SELECT coalesce(jsonb_agg(m), '[]'::jsonb) INTO v_milestones FROM (
    SELECT 'badge' as type, b.name as title, b.description, a.awarded_at as date
    FROM public.badge_awards a
    JOIN public.badges b ON a.badge_id = b.id
    WHERE a.user_id = target_user_id
    UNION ALL
    SELECT 'challenge' as type, c.title, 'Earned ' || c.reward_points || ' bonus points.' as description, p.completed_at as date
    FROM public.challenge_progress p
    JOIN public.challenges c ON p.challenge_id = c.id
    WHERE p.user_id = target_user_id AND p.is_completed = true
    ORDER BY date DESC
    LIMIT 5
  ) m;

  -- Activity Log
  SELECT coalesce(jsonb_agg(log_row), '[]'::jsonb) INTO v_activity_log FROM (
    SELECT completed_date::date::text as date, COUNT(*)::int as value
    FROM public.reading_history
    WHERE user_id = target_user_id AND completed_date IS NOT NULL
    GROUP BY completed_date::date
  ) log_row;

  RETURN jsonb_build_object(
    'booksRead', v_books_read,
    'quizzesPassed', v_quizzes_passed,
    'points', COALESCE(v_points, 0),
    'badges', v_badges,
    'goalsCompleted', v_goals_completed,
    'monthlyRead', v_monthly_read,
    'streak', v_streak,
    'classRank', COALESCE(v_class_rank::text, '—'),
    'milestones', v_milestones,
    'activityLog', v_activity_log
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_public_portfolio_data(UUID) TO anon, authenticated;


-- >>> FILE: 20260826120000_session_features_aug2026.sql
-- ============================================================
-- Migration: 20260826120000_session_features_aug2026.sql
-- Features: Force Update Banner, NCERT data type column,
--           posts suggestion types, feedback wizard columns,
--           and system_settings seed keys
-- ============================================================

-- ──────────────────────────────────────────────────────────────
-- 1. system_settings: seed app_version and force_update keys
--    (used by UpdateBanner to check if clients need updating)
-- ──────────────────────────────────────────────────────────────
INSERT INTO public.system_settings (key, value)
VALUES
  ('app_version', '"1.0.0"'),
  ('force_update', '"false"')
ON CONFLICT (key) DO NOTHING;

-- ──────────────────────────────────────────────────────────────
-- 2. study_materials: add type, url, class_level columns
--    NcertCbseReview uses:
--      type        = 'ncert'  (to distinguish NCERT entries)
--      url         = the PDF / Google Drive link
--      class_level = "6", "7", ..., "12"
--    (file_url is the original upload column; url is for links)
-- ──────────────────────────────────────────────────────────────
ALTER TABLE public.study_materials
  ADD COLUMN IF NOT EXISTS type        text NOT NULL DEFAULT 'upload'
    CHECK (type IN ('upload', 'ncert', 'cbse', 'link')),
  ADD COLUMN IF NOT EXISTS url         text,
  ADD COLUMN IF NOT EXISTS class_level text;

-- Back-fill existing rows to have type='upload'
UPDATE public.study_materials
  SET type = 'upload'
  WHERE type IS NULL OR type = '';

-- For NCERT rows the url is the external link; file_url can be null/empty
-- Allow file_url to be nullable for link-type materials
ALTER TABLE public.study_materials
  ALTER COLUMN file_url DROP NOT NULL;

CREATE INDEX IF NOT EXISTS idx_study_materials_type        ON public.study_materials(type);
CREATE INDEX IF NOT EXISTS idx_study_materials_class_level ON public.study_materials(class_level);

-- 3. posts: drop any restrictive post_type CHECK so suggestion types work
--    We do NOT re-add a CHECK — existing rows may have arbitrary types.
--    An index is enough for query performance.
ALTER TABLE public.posts DROP CONSTRAINT IF EXISTS posts_post_type_check;

-- Ensure title column exists on posts (SuggestionVoting writes title)
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS title text;

-- ──────────────────────────────────────────────────────────────
-- 4. user_feedback: add wizard columns used by the new
--    multi-step Feedback form (urgency, area, reference_id,
--    allow_follow_up)
-- ──────────────────────────────────────────────────────────────
ALTER TABLE public.user_feedback
  ADD COLUMN IF NOT EXISTS urgency        text DEFAULT 'low'
    CHECK (urgency IN ('low', 'medium', 'high', 'critical')),
  ADD COLUMN IF NOT EXISTS area           text,
  ADD COLUMN IF NOT EXISTS reference_id   text,
  ADD COLUMN IF NOT EXISTS allow_follow_up boolean DEFAULT true;

-- Allow own users to read their submitted feedback
DROP POLICY IF EXISTS "Allow own user to read own feedback" ON public.user_feedback;
CREATE POLICY "Allow own user to read own feedback"
  ON public.user_feedback FOR SELECT TO authenticated
  USING (user_id = auth.uid());

-- ──────────────────────────────────────────────────────────────
-- 5. Indexes for performance on new query patterns
-- ──────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_posts_post_type   ON public.posts(post_type);
CREATE INDEX IF NOT EXISTS idx_user_feedback_uid ON public.user_feedback(user_id);


-- >>> FILE: 20260830150000_moderation_and_monthly_leaderboard.sql
-- Add user moderation columns to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_blocked_until timestamptz DEFAULT NULL;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_warn_count integer DEFAULT 0;

-- Add monthly points column to profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS monthly_points integer DEFAULT 0;

-- Create monthly leaderboard archive history table
CREATE TABLE IF NOT EXISTS public.monthly_leaderboard_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  month text NOT NULL, -- Format: YYYY-MM
  user_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
  rank integer,
  monthly_points integer,
  created_at timestamptz DEFAULT now()
);

-- Trigger function to automatically keep monthly_points in sync with points delta
CREATE OR REPLACE FUNCTION public.sync_monthly_points()
RETURNS TRIGGER AS $$
DECLARE
  old_pts integer := COALESCE(OLD.points, 0);
  new_pts integer := COALESCE(NEW.points, 0);
  delta integer := 0;
BEGIN
  IF NEW.points IS DISTINCT FROM OLD.points THEN
    delta := new_pts - old_pts;
    IF delta > 0 THEN
      NEW.monthly_points := COALESCE(NEW.monthly_points, 0) + delta;
    ELSIF delta < 0 THEN
      NEW.monthly_points := GREATEST(0, COALESCE(NEW.monthly_points, 0) + delta);
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to execute sync on profile update
DROP TRIGGER IF EXISTS trigger_sync_monthly_points ON public.profiles;
CREATE TRIGGER trigger_sync_monthly_points
BEFORE UPDATE OF points ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.sync_monthly_points();

-- Function to reset the monthly leaderboard and archive standings
CREATE OR REPLACE FUNCTION public.reset_monthly_leaderboard()
RETURNS void AS $$
DECLARE
  month_key text := to_char(now() - interval '1 day', 'YYYY-MM'); -- archive as previous month's key
BEGIN
  -- 1. Archive current standings for students
  INSERT INTO public.monthly_leaderboard_history (month, user_id, rank, monthly_points)
  SELECT 
    month_key,
    id,
    ROW_NUMBER() OVER (ORDER BY monthly_points DESC),
    monthly_points
  FROM public.profiles
  WHERE role = 'student' AND monthly_points > 0;
  
  -- 2. Reset monthly points to 0 for all users
  -- Note: The trigger trigger_sync_monthly_points only fires BEFORE UPDATE OF points,
  -- so updating monthly_points directly will not fire it. No need to disable/enable trigger.
  UPDATE public.profiles SET monthly_points = 0;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Try to register plpgsql reset function as Pl/PgSQL Cron job if pg_cron exists
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    -- Reset at midnight on the first day of every month
    PERFORM cron.schedule('monthly-leaderboard-reset', '0 0 1 * *', 'SELECT public.reset_monthly_leaderboard()');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    RAISE NOTICE 'pg_cron not enabled or accessible. Monthly resets will need to be manually triggered or scheduled externally.';
END;
$$;


-- >>> FILE: 20260901101411_b13cb60c-1479-466f-8012-1b2bd5872030.sql

-- 1. PWA install reward
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS pwa_installed_at timestamptz;

CREATE OR REPLACE FUNCTION public.award_pwa_install()
RETURNS TABLE(points_awarded integer, already_claimed boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_uid uuid := auth.uid(); v_existing timestamptz;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT pwa_installed_at INTO v_existing FROM public.profiles WHERE id = v_uid;
  IF v_existing IS NOT NULL THEN
    RETURN QUERY SELECT 0, true; RETURN;
  END IF;
  UPDATE public.profiles
    SET pwa_installed_at = now(), points = COALESCE(points,0) + 500
  WHERE id = v_uid;
  PERFORM public.notify_user(v_uid, 'App installed 🎉', 'You earned 500 XP for installing the DLMS app!', 'success');
  RETURN QUERY SELECT 500, false;
END; $$;

REVOKE ALL ON FUNCTION public.award_pwa_install() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.award_pwa_install() TO authenticated;

-- 2. Game anti-cheat scaffolding
ALTER TABLE public.games ADD COLUMN IF NOT EXISTS min_duration_seconds integer NOT NULL DEFAULT 5;
ALTER TABLE public.games ADD COLUMN IF NOT EXISTS max_score integer NOT NULL DEFAULT 100000;
ALTER TABLE public.games ADD COLUMN IF NOT EXISTS offline_capable boolean NOT NULL DEFAULT false;

UPDATE public.games SET offline_capable = true
WHERE key IN ('word-scramble','sliding-puzzle','reading-wordle','book-hangman','word-search','word-chain','speed-typing','reaction-test','spot-difference','book-cards','library-bingo');

ALTER TABLE public.game_plays ADD COLUMN IF NOT EXISTS client_nonce text;
ALTER TABLE public.game_plays ADD COLUMN IF NOT EXISTS session_id uuid;
ALTER TABLE public.game_plays ADD COLUMN IF NOT EXISTS was_offline boolean NOT NULL DEFAULT false;
CREATE UNIQUE INDEX IF NOT EXISTS game_plays_user_nonce_uidx
  ON public.game_plays (user_id, client_nonce) WHERE client_nonce IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.game_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  game_key text NOT NULL,
  started_at timestamptz NOT NULL DEFAULT now(),
  consumed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.game_sessions TO authenticated;
GRANT ALL ON public.game_sessions TO service_role;
ALTER TABLE public.game_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "own game sessions read" ON public.game_sessions;
CREATE POLICY "own game sessions read" ON public.game_sessions
  FOR SELECT TO authenticated USING (user_id = auth.uid());
DROP POLICY IF EXISTS "own game sessions insert" ON public.game_sessions;
CREATE POLICY "own game sessions insert" ON public.game_sessions
  FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.start_game_session(p_game_key text)
RETURNS TABLE(session_id uuid, server_time timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_uid uuid := auth.uid(); v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.games WHERE key = p_game_key AND is_enabled) THEN
    RAISE EXCEPTION 'Game unavailable';
  END IF;
  DELETE FROM public.game_sessions
    WHERE user_id = v_uid AND consumed_at IS NULL AND started_at < now() - interval '6 hours';
  INSERT INTO public.game_sessions (user_id, game_key) VALUES (v_uid, p_game_key) RETURNING id INTO v_id;
  RETURN QUERY SELECT v_id, now();
END; $$;

REVOKE ALL ON FUNCTION public.start_game_session(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_game_session(text) TO authenticated;

-- Verified scoring
CREATE OR REPLACE FUNCTION public.record_game_play_v2(
  p_game_key text,
  p_score integer,
  p_is_win boolean,
  p_duration_seconds integer,
  p_session_id uuid DEFAULT NULL,
  p_client_nonce text DEFAULT NULL,
  p_answers jsonb DEFAULT NULL,
  p_offline boolean DEFAULT false
)
RETURNS TABLE(points_awarded integer, plays_left integer, message text, verified boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  g record;
  s record;
  v_plays integer;
  v_today_pts integer;
  v_pts integer := 0;
  v_win boolean := COALESCE(p_is_win,false);
  v_score integer := GREATEST(COALESCE(p_score,0),0);
  v_dur integer := GREATEST(COALESCE(p_duration_seconds,0),0);
  v_verified boolean := true;
  v_msg text := 'Play recorded.';
  a jsonb;
  v_expected text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;

  SELECT * INTO g FROM public.games WHERE key = p_game_key;
  IF g IS NULL OR NOT g.is_enabled THEN
    RETURN QUERY SELECT 0, 0, 'This game is currently unavailable.', false; RETURN;
  END IF;

  -- Replay protection via nonce
  IF p_client_nonce IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.game_plays WHERE user_id = v_uid AND client_nonce = p_client_nonce
  ) THEN
    RETURN QUERY SELECT 0, 0, 'This round was already submitted.', false; RETURN;
  END IF;

  -- Session verification (online plays)
  IF p_session_id IS NOT NULL THEN
    SELECT * INTO s FROM public.game_sessions WHERE id = p_session_id AND user_id = v_uid;
    IF s IS NULL OR s.consumed_at IS NOT NULL OR s.game_key <> p_game_key THEN
      v_verified := false; v_win := false; v_msg := 'Round could not be verified.';
    ELSE
      UPDATE public.game_sessions SET consumed_at = now() WHERE id = p_session_id;
      -- trust the server clock, not the client
      v_dur := GREATEST(EXTRACT(EPOCH FROM (now() - s.started_at))::int, 0);
    END IF;
  ELSIF NOT p_offline THEN
    v_verified := false; v_win := false; v_msg := 'Round could not be verified.';
  END IF;

  -- Timing plausibility
  IF v_verified AND v_dur < COALESCE(g.min_duration_seconds,5) THEN
    v_verified := false; v_win := false; v_msg := 'Round finished too quickly to count.';
  END IF;
  IF v_verified AND v_dur > 7200 THEN
    v_verified := false; v_win := false; v_msg := 'Round took too long to count.';
  END IF;

  -- Score bounds
  IF v_score > COALESCE(g.max_score,100000) THEN
    v_verified := false; v_win := false; v_msg := 'Reported score is out of range.';
    v_score := LEAST(v_score, COALESCE(g.max_score,100000));
  END IF;

  -- Answer verification against admin content
  IF v_verified AND p_answers IS NOT NULL AND jsonb_typeof(p_answers) = 'array' THEN
    FOR a IN SELECT jsonb_array_elements(p_answers) LOOP
      SELECT COALESCE(NULLIF(extra->>'answer',''), value) INTO v_expected
      FROM public.game_content
      WHERE id = (a->>'id')::uuid AND game_key = p_game_key;
      IF v_expected IS NULL
         OR lower(regexp_replace(COALESCE(a->>'answer',''), '[^a-zA-Z0-9]', '', 'g'))
            <> lower(regexp_replace(v_expected, '[^a-zA-Z0-9]', '', 'g')) THEN
        v_verified := false; v_win := false; v_msg := 'Answers did not match the library content.';
        EXIT;
      END IF;
    END LOOP;
  END IF;

  SELECT COUNT(*)::int, COALESCE(SUM(points_earned),0)::int
    INTO v_plays, v_today_pts
  FROM public.game_plays
  WHERE user_id = v_uid AND game_key = p_game_key AND played_at::date = CURRENT_DATE;

  IF g.daily_play_limit > 0 AND v_plays >= g.daily_play_limit THEN
    INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win, client_nonce, session_id, was_offline)
    VALUES (v_uid, g.id, p_game_key, v_score, 0, v_dur, v_win, p_client_nonce, p_session_id, p_offline);
    RETURN QUERY SELECT 0, 0, 'Daily play limit reached — no more points today.', v_verified; RETURN;
  END IF;

  IF v_win AND v_verified THEN
    v_pts := GREATEST(g.points_per_win, 0);
    IF g.max_points_per_day > 0 THEN
      v_pts := GREATEST(LEAST(v_pts, g.max_points_per_day - v_today_pts), 0);
    END IF;
    v_msg := 'Nice work!';
  END IF;

  INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win, client_nonce, session_id, was_offline)
  VALUES (v_uid, g.id, p_game_key, v_score, v_pts, v_dur, v_win, p_client_nonce, p_session_id, p_offline);

  IF v_pts > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points,0) + v_pts WHERE id = v_uid;
  END IF;

  RETURN QUERY SELECT v_pts,
    CASE WHEN g.daily_play_limit > 0 THEN GREATEST(g.daily_play_limit - v_plays - 1, 0) ELSE 999 END,
    v_msg, v_verified;
END; $$;

REVOKE ALL ON FUNCTION public.record_game_play_v2(text,integer,boolean,integer,uuid,text,jsonb,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_game_play_v2(text,integer,boolean,integer,uuid,text,jsonb,boolean) TO authenticated;

-- 3. Period-aware leaderboards
CREATE OR REPLACE FUNCTION public.get_period_points(p_since timestamptz)
RETURNS TABLE(user_id uuid, pts bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT u, SUM(p)::bigint FROM (
    SELECT gp.user_id AS u, COALESCE(gp.points_earned,0) AS p
      FROM public.game_plays gp WHERE gp.played_at >= p_since
    UNION ALL
    SELECT qr.user_id, COALESCE(qr.points_earned,0)
      FROM public.quiz_results qr WHERE qr.completed_at >= p_since
    UNION ALL
    SELECT rh.user_id, COALESCE(rh.points_earned,0)
      FROM public.reading_history rh WHERE rh.completed_date >= p_since::date
    UNION ALL
    SELECT ss.user_id, COALESCE(ss.points_earned,0)
      FROM public.study_sessions ss WHERE ss.created_at >= p_since
    UNION ALL
    SELECT cp.user_id, COALESCE(cp.points_earned,0)
      FROM public.challenge_progress cp WHERE cp.completed_at >= p_since
    UNION ALL
    SELECT ba.user_id, COALESCE(b.points,0)
      FROM public.badge_awards ba JOIN public.badges b ON b.id = ba.badge_id
      WHERE ba.awarded_at >= p_since
  ) t(u, p)
  GROUP BY u;
$$;

REVOKE ALL ON FUNCTION public.get_period_points(timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_period_points(timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(id uuid, first_name text, last_name text, student_class text, avatar_url text, points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF p_period = 'monthly' THEN
    v_since := date_trunc('month', now());
    RETURN QUERY
      SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url, COALESCE(pp.pts,0)::bigint
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student'
        AND (p_class IS NULL OR p.student_class = p_class)
        AND COALESCE(pp.pts,0) > 0
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  ELSE
    RETURN QUERY
      SELECT p.id, p.first_name, p.last_name, p.student_class, p.avatar_url, COALESCE(p.points,0)::bigint
      FROM public.profiles p
      WHERE p.role = 'student'
        AND (p_class IS NULL OR p.student_class = p_class)
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  END IF;
END; $$;

REVOKE ALL ON FUNCTION public.get_leaderboard_v2(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_v2(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_class_league_v2(p_period text DEFAULT 'lifetime')
RETURNS TABLE(student_class text, total_points bigint, student_count bigint, avg_points numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_since := date_trunc('month', now());
  IF p_period = 'monthly' THEN
    RETURN QUERY
      SELECT p.student_class, COALESCE(SUM(pp.pts),0)::bigint, COUNT(*)::bigint,
             ROUND(COALESCE(SUM(pp.pts),0)::numeric / GREATEST(COUNT(*),1), 1)
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 2 DESC;
  ELSE
    RETURN QUERY
      SELECT p.student_class, COALESCE(SUM(p.points),0)::bigint, COUNT(*)::bigint,
             ROUND(COALESCE(SUM(p.points),0)::numeric / GREATEST(COUNT(*),1), 1)
      FROM public.profiles p
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 2 DESC;
  END IF;
END; $$;

REVOKE ALL ON FUNCTION public.get_class_league_v2(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_class_league_v2(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_stats_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric, top_points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN QUERY
    SELECT COUNT(*)::bigint,
           COALESCE(SUM(l.points),0)::bigint,
           ROUND(COALESCE(AVG(l.points),0)::numeric, 1),
           COALESCE(MAX(l.points),0)::bigint
    FROM public.get_leaderboard_v2(p_period, p_class) l;
END; $$;

REVOKE ALL ON FUNCTION public.get_leaderboard_stats_v2(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_stats_v2(text,text) TO authenticated;


-- >>> FILE: 20260902000000_schema_additions_and_rpcs.sql
-- ============================================================
-- Consolidated Migration: Schema Additions & Database RPCs
-- Date: 2026-09-02
-- Covers missing tables (user_feedback, class_competitions, quiz_sessions, quiz_session_players),
-- missing table columns (profiles, books, posts, book_reviews),
-- and missing RPC functions (analytics, leaderboard, storage/db size, FTS search, public portfolio).
-- ============================================================

-- ------------------------------------------------------------
-- 1. Table Additions
-- ------------------------------------------------------------

-- Table: user_feedback
CREATE TABLE IF NOT EXISTS public.user_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  rating integer NOT NULL CHECK (rating >= 1 AND rating <= 5),
  feedback_text text NOT NULL,
  category text DEFAULT 'general',
  subject text,
  urgency text DEFAULT 'low' CHECK (urgency IN ('low', 'medium', 'high', 'critical')),
  area text,
  reference_id text,
  allow_follow_up boolean DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.user_feedback ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public feedback submission" ON public.user_feedback;
CREATE POLICY "Allow public feedback submission" ON public.user_feedback FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS "Allow admin to read all feedback" ON public.user_feedback;
CREATE POLICY "Allow admin to read all feedback" ON public.user_feedback FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);

DROP POLICY IF EXISTS "Allow admin to delete feedback" ON public.user_feedback;
CREATE POLICY "Allow admin to delete feedback" ON public.user_feedback FOR DELETE USING (
  EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);

DROP POLICY IF EXISTS "Allow own user to read own feedback" ON public.user_feedback;
CREATE POLICY "Allow own user to read own feedback" ON public.user_feedback FOR SELECT TO authenticated USING (user_id = auth.uid());


-- Table: class_competitions
CREATE TABLE IF NOT EXISTS public.class_competitions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  class_a text NOT NULL,
  class_b text NOT NULL,
  start_date date NOT NULL,
  end_date date NOT NULL,
  metric text NOT NULL DEFAULT 'books_read' CHECK (metric IN ('books_read', 'quiz_score', 'points_earned')),
  status text NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'active', 'completed')),
  winner_class text,
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.class_competitions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Everyone views competitions" ON public.class_competitions;
CREATE POLICY "Everyone views competitions" ON public.class_competitions FOR SELECT USING (true);

DROP POLICY IF EXISTS "Admins manage competitions" ON public.class_competitions;
CREATE POLICY "Admins manage competitions" ON public.class_competitions FOR ALL USING (
  EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);


-- Table: quiz_sessions
CREATE TABLE IF NOT EXISTS public.quiz_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id uuid REFERENCES public.quizzes(id) ON DELETE CASCADE NOT NULL,
  host_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  room_code text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'in_progress', 'completed', 'active', 'finished')),
  current_question_index int NOT NULL DEFAULT 0,
  max_players int NOT NULL DEFAULT 10,
  started_at timestamptz,
  ended_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.quiz_session_players (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid REFERENCES public.quiz_sessions(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  display_name text NOT NULL,
  score int NOT NULL DEFAULT 0,
  answers jsonb DEFAULT '[]'::jsonb,
  is_ready boolean NOT NULL DEFAULT false,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(session_id, user_id)
);

ALTER TABLE public.quiz_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_session_players ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Everyone views sessions" ON public.quiz_sessions;
CREATE POLICY "Everyone views sessions" ON public.quiz_sessions FOR SELECT USING (true);

DROP POLICY IF EXISTS "Authenticated create sessions" ON public.quiz_sessions;
CREATE POLICY "Authenticated create sessions" ON public.quiz_sessions FOR INSERT WITH CHECK (auth.uid() = host_id);

DROP POLICY IF EXISTS "Host updates sessions" ON public.quiz_sessions;
CREATE POLICY "Host updates sessions" ON public.quiz_sessions FOR UPDATE USING (auth.uid() = host_id);

DROP POLICY IF EXISTS "Everyone views players" ON public.quiz_session_players;
CREATE POLICY "Everyone views players" ON public.quiz_session_players FOR SELECT USING (true);

DROP POLICY IF EXISTS "Players manage own record" ON public.quiz_session_players;
CREATE POLICY "Players manage own record" ON public.quiz_session_players FOR ALL USING (auth.uid() = user_id);


-- ------------------------------------------------------------
-- 2. Column Additions
-- ------------------------------------------------------------

-- profiles columns
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS library_card_barcode text;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_blocked_until timestamptz DEFAULT NULL;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_warn_count integer DEFAULT 0;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS currently_reading jsonb DEFAULT NULL;

-- books column
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS is_book_of_the_week boolean DEFAULT false;

-- posts column
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS poll_ends_at timestamptz DEFAULT NULL;

-- book_reviews column
ALTER TABLE public.book_reviews ADD COLUMN IF NOT EXISTS is_approved boolean DEFAULT true;


-- ------------------------------------------------------------
-- 3. Stored Procedures (RPCs)
-- ------------------------------------------------------------

-- RPC: get_game_analytics
CREATE OR REPLACE FUNCTION public.get_game_analytics()
RETURNS TABLE (
  game_key text,
  plays bigint,
  wins bigint,
  xp_awarded bigint,
  total_time bigint
) LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  RETURN QUERY
  SELECT 
    gp.game_key,
    COUNT(gp.id) as plays,
    COUNT(gp.id) FILTER (WHERE gp.is_win) as wins,
    COALESCE(SUM(gp.points_earned), 0) as xp_awarded,
    COALESCE(SUM(gp.duration_seconds), 0) as total_time
  FROM game_plays gp
  GROUP BY gp.game_key;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_game_analytics TO authenticated, anon;

-- RPC: get_database_size
CREATE OR REPLACE FUNCTION public.get_database_size()
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  RETURN pg_database_size(current_database());
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_database_size TO authenticated, anon;

-- RPC: get_storage_size
CREATE OR REPLACE FUNCTION public.get_storage_size()
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  total_size bigint;
BEGIN
  SELECT SUM((metadata->>'size')::bigint) INTO total_size FROM storage.objects;
  RETURN COALESCE(total_size, 0);
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_storage_size TO authenticated, anon;

-- RPC: reset_monthly_leaderboard
CREATE OR REPLACE FUNCTION public.reset_monthly_leaderboard()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  month_key text := to_char(now() - interval '1 day', 'YYYY-MM');
BEGIN
  INSERT INTO public.monthly_leaderboard_history (month, user_id, rank, monthly_points)
  SELECT 
    month_key,
    id,
    ROW_NUMBER() OVER (ORDER BY monthly_points DESC),
    monthly_points
  FROM public.profiles
  WHERE role = 'student' AND monthly_points > 0;
  
  UPDATE public.profiles SET monthly_points = 0;
END;
$$;

GRANT EXECUTE ON FUNCTION public.reset_monthly_leaderboard TO authenticated, anon;

-- RPC: search_books
CREATE OR REPLACE FUNCTION public.search_books(
  search_query text DEFAULT NULL,
  p_category text DEFAULT NULL,
  p_subject text DEFAULT NULL,
  p_class_level text DEFAULT NULL,
  p_language text DEFAULT NULL,
  p_author text DEFAULT NULL,
  p_availability text DEFAULT 'all',
  p_sort_by text DEFAULT 'newest',
  p_limit int DEFAULT 100
)
RETURNS TABLE (
  id uuid,
  title text,
  author text,
  category text,
  subject text,
  class_level text,
  language text,
  cover_url text,
  total_copies int,
  available_copies int,
  first_added_at timestamptz,
  created_at timestamptz,
  accession_number text,
  issue_count int,
  shelf_number text,
  cupboard_number text,
  rank real
)
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT
    b.id, b.title, b.author, b.category, b.subject, b.class_level,
    b.language, b.cover_url, b.total_copies, b.available_copies,
    b.first_added_at, b.created_at, b.accession_number, b.issue_count,
    b.shelf_number, b.cupboard_number,
    CASE
      WHEN search_query IS NOT NULL AND search_query <> ''
      THEN ts_rank(
        to_tsvector('english',
          coalesce(b.title, '') || ' ' ||
          coalesce(b.author, '') || ' ' ||
          coalesce(b.subject, '') || ' ' ||
          coalesce(b.category, '') || ' ' ||
          coalesce(b.description, '') || ' ' ||
          coalesce(b.accession_number, '')
        ),
        plainto_tsquery('english', search_query)
      )
      ELSE 0.0
    END AS rank
  FROM books b
  WHERE b.total_copies > 0
    AND (
      search_query IS NULL OR search_query = '' OR
      to_tsvector('english',
        coalesce(b.title, '') || ' ' ||
        coalesce(b.author, '') || ' ' ||
        coalesce(b.subject, '') || ' ' ||
        coalesce(b.category, '') || ' ' ||
        coalesce(b.description, '') || ' ' ||
        coalesce(b.accession_number, '')
      ) @@ plainto_tsquery('english', search_query) OR
      b.title ILIKE '%' || search_query || '%' OR
      b.author ILIKE '%' || search_query || '%' OR
      b.accession_number ILIKE '%' || search_query || '%'
    )
    AND (p_category IS NULL OR b.category = p_category)
    AND (p_subject IS NULL OR b.subject = p_subject)
    AND (p_class_level IS NULL OR b.class_level = p_class_level)
    AND (p_language IS NULL OR b.language = p_language)
    AND (p_author IS NULL OR b.author = p_author)
    AND (
      p_availability = 'all' OR
      (p_availability = 'available' AND b.available_copies > 0) OR
      (p_availability = 'new' AND b.first_added_at >= now() - interval '30 days')
    )
  ORDER BY
    CASE WHEN search_query IS NOT NULL AND search_query <> '' THEN
      ts_rank(
        to_tsvector('english',
          coalesce(b.title, '') || ' ' || coalesce(b.author, '') || ' ' ||
          coalesce(b.subject, '') || ' ' || coalesce(b.category, '') || ' ' ||
          coalesce(b.description, '') || ' ' || coalesce(b.accession_number, '')
        ),
        plainto_tsquery('english', search_query)
      )
    END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'most_borrowed' THEN b.issue_count END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'title_az' THEN b.title END ASC NULLS LAST,
    CASE WHEN p_sort_by = 'newest' THEN b.created_at END DESC NULLS LAST,
    b.issue_count DESC NULLS LAST,
    b.cover_url DESC NULLS LAST
  LIMIT p_limit;
$$;

GRANT EXECUTE ON FUNCTION public.search_books TO anon, authenticated;

-- RPC: get_public_portfolio_data
CREATE OR REPLACE FUNCTION public.get_public_portfolio_data(target_user_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_books_read INT;
  v_quizzes_passed INT;
  v_badges INT;
  v_goals_completed INT;
  v_monthly_read INT;
  v_streak INT;
  v_class_rank INT;
  v_points INT;
  v_class TEXT;
  v_milestones JSONB;
  v_activity_log JSONB;
  v_month_start TIMESTAMPTZ;
BEGIN
  SELECT points, student_class INTO v_points, v_class FROM public.profiles WHERE id = target_user_id;
  
  SELECT COUNT(*)::INT INTO v_books_read FROM public.reading_history WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_quizzes_passed FROM public.quiz_results WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_badges FROM public.badge_awards WHERE user_id = target_user_id;
  SELECT COUNT(*)::INT INTO v_goals_completed FROM public.challenge_progress WHERE user_id = target_user_id AND is_completed = true;
  
  v_month_start := date_trunc('month', now());
  SELECT COUNT(*)::INT INTO v_monthly_read FROM public.reading_history 
  WHERE user_id = target_user_id AND completed_date >= v_month_start;
  
  SELECT current_streak INTO v_streak FROM public.login_streaks WHERE user_id = target_user_id;
  IF v_streak IS NULL THEN
    v_streak := 0;
  END IF;

  IF v_class IS NOT NULL AND v_points IS NOT NULL THEN
    SELECT (COUNT(*) + 1)::INT INTO v_class_rank 
    FROM public.profiles 
    WHERE student_class = v_class AND points > v_points AND is_approved = true;
  ELSE
    v_class_rank := NULL;
  END IF;

  SELECT coalesce(jsonb_agg(m), '[]'::jsonb) INTO v_milestones FROM (
    SELECT 'badge' as type, b.name as title, b.description, a.awarded_at as date
    FROM public.badge_awards a
    JOIN public.badges b ON a.badge_id = b.id
    WHERE a.user_id = target_user_id
    UNION ALL
    SELECT 'challenge' as type, c.title, 'Earned ' || c.reward_points || ' bonus points.' as description, p.completed_at as date
    FROM public.challenge_progress p
    JOIN public.challenges c ON p.challenge_id = c.id
    WHERE p.user_id = target_user_id AND p.is_completed = true
    ORDER BY date DESC
    LIMIT 5
  ) m;

  SELECT coalesce(jsonb_agg(log_row), '[]'::jsonb) INTO v_activity_log FROM (
    SELECT completed_date::date::text as date, COUNT(*)::int as value
    FROM public.reading_history
    WHERE user_id = target_user_id AND completed_date IS NOT NULL
    GROUP BY completed_date::date
  ) log_row;

  RETURN jsonb_build_object(
    'booksRead', v_books_read,
    'quizzesPassed', v_quizzes_passed,
    'points', COALESCE(v_points, 0),
    'badges', v_badges,
    'goalsCompleted', v_goals_completed,
    'monthlyRead', v_monthly_read,
    'streak', v_streak,
    'classRank', COALESCE(v_class_rank::text, '—'),
    'milestones', v_milestones,
    'activityLog', v_activity_log
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_public_portfolio_data(UUID) TO anon, authenticated;


-- >>> FILE: 20260904075413_6abfff16-c73b-411d-accc-52b83cafa639.sql
CREATE OR REPLACE FUNCTION public.get_profile_role(_user_id uuid)
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.role
  FROM public.profiles p
  WHERE p.id = _user_id
    AND _user_id = auth.uid()
$$;

REVOKE ALL ON FUNCTION public.get_profile_role(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_role(uuid) TO authenticated, service_role;

-- >>> FILE: 20260904075541_9eb21fb4-95a5-487e-a23b-d3dd7dd10434.sql
ALTER TABLE public.book_issues
  ADD COLUMN IF NOT EXISTS book_title text,
  ADD COLUMN IF NOT EXISTS book_author text;

ALTER TABLE public.book_issues ALTER COLUMN book_id DROP NOT NULL;

ALTER TABLE public.book_issues DROP CONSTRAINT IF EXISTS book_issues_book_id_fkey;
ALTER TABLE public.book_issues
  ADD CONSTRAINT book_issues_book_id_fkey
  FOREIGN KEY (book_id) REFERENCES public.books(id) ON DELETE SET NULL;

UPDATE public.book_issues bi
SET book_title = COALESCE(bi.book_title, b.title),
    book_author = COALESCE(bi.book_author, b.author)
FROM public.books b
WHERE b.id = bi.book_id AND bi.book_title IS NULL;

CREATE OR REPLACE FUNCTION public.tg_snapshot_issue_book()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.book_id IS NOT NULL AND (NEW.book_title IS NULL OR NEW.book_title = '') THEN
    SELECT b.title, b.author INTO NEW.book_title, NEW.book_author
    FROM public.books b WHERE b.id = NEW.book_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS snapshot_issue_book ON public.book_issues;
CREATE TRIGGER snapshot_issue_book
BEFORE INSERT OR UPDATE OF book_id ON public.book_issues
FOR EACH ROW EXECUTE FUNCTION public.tg_snapshot_issue_book();

-- >>> FILE: 20260906121907_09ed6ed2-ae43-4532-8822-80487dc127b3.sql
-- ============ FIX BADGE AUTHORIZATION FOR TRIGGERS / MIGRATIONS ============
CREATE OR REPLACE FUNCTION public.check_and_award_badges(p_user_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  b record;
  v_val integer;
  v_awarded integer := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 0;
  END IF;
  IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  FOR b IN
    SELECT *
    FROM public.badges
    WHERE is_active = true
      AND criteria_type IS NOT NULL
      AND criteria_type <> 'manual'
      AND criteria_value IS NOT NULL
      AND criteria_value > 0
      AND criteria_type IN (
        'books_read', 'books_issued', 'quizzes_completed', 'login_streak',
        'points', 'posts_count', 'comments_count', 'reviews_count', 'friends_count'
      )
  LOOP
    IF EXISTS (
      SELECT 1 FROM public.badge_awards
      WHERE user_id = p_user_id AND badge_id = b.id
    ) THEN
      CONTINUE;
    END IF;

    v_val := CASE b.criteria_type
      WHEN 'books_read' THEN (
        SELECT COUNT(*)::int FROM public.reading_history
        WHERE user_id = p_user_id AND status = 'approved'
      )
      WHEN 'books_issued' THEN (
        SELECT COUNT(*)::int FROM public.book_issues WHERE user_id = p_user_id
      )
      WHEN 'quizzes_completed' THEN (
        SELECT COUNT(*)::int FROM public.quiz_results WHERE user_id = p_user_id
      )
      WHEN 'login_streak' THEN COALESCE(
        (SELECT current_streak FROM public.login_streaks WHERE user_id = p_user_id), 0
      )
      WHEN 'points' THEN COALESCE(
        (SELECT points FROM public.profiles WHERE id = p_user_id), 0
      )
      WHEN 'posts_count' THEN (
        SELECT COUNT(*)::int FROM public.posts WHERE user_id = p_user_id
      )
      WHEN 'comments_count' THEN (
        SELECT COUNT(*)::int FROM public.post_comments WHERE user_id = p_user_id
      )
      WHEN 'reviews_count' THEN (
        SELECT COUNT(*)::int FROM public.book_reviews WHERE user_id = p_user_id
      )
      WHEN 'friends_count' THEN (
        SELECT COUNT(*)::int FROM public.friendships
        WHERE status = 'accepted'
          AND (requester_id = p_user_id OR addressee_id = p_user_id)
      )
      ELSE NULL
    END;

    IF v_val IS NOT NULL AND v_val >= b.criteria_value THEN
      INSERT INTO public.badge_awards (user_id, badge_id, award_type, note)
      VALUES (p_user_id, b.id, 'auto', 'Automatically awarded')
      ON CONFLICT DO NOTHING;
      v_awarded := v_awarded + 1;
    END IF;
  END LOOP;

  RETURN v_awarded;
END;
$$;

-- ============ COLUMNS ============
ALTER TABLE public.books ADD COLUMN IF NOT EXISTS is_book_of_the_week boolean NOT NULL DEFAULT false;
ALTER TABLE public.book_reviews ADD COLUMN IF NOT EXISTS is_approved boolean NOT NULL DEFAULT true;
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS poll_ends_at timestamptz;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS library_card_barcode text;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_warn_count integer NOT NULL DEFAULT 0;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS community_blocked_until timestamptz;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS currently_reading jsonb;

-- ============ user_feedback ============
CREATE TABLE IF NOT EXISTS public.user_feedback (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid,
  full_name text,
  email text,
  category text NOT NULL DEFAULT 'suggestion',
  area text,
  urgency text NOT NULL DEFAULT 'low',
  reference_id text,
  allow_follow_up boolean NOT NULL DEFAULT true,
  rating integer NOT NULL DEFAULT 5,
  subject text NOT NULL,
  feedback_text text,
  message text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_feedback TO authenticated;
GRANT INSERT ON public.user_feedback TO anon;
GRANT ALL ON public.user_feedback TO service_role;
ALTER TABLE public.user_feedback ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can submit feedback" ON public.user_feedback;
CREATE POLICY "Anyone can submit feedback" ON public.user_feedback FOR INSERT TO anon, authenticated WITH CHECK (true);
DROP POLICY IF EXISTS "Staff can read feedback" ON public.user_feedback;
CREATE POLICY "Staff can read feedback" ON public.user_feedback FOR SELECT TO authenticated USING (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff can update feedback" ON public.user_feedback;
CREATE POLICY "Staff can update feedback" ON public.user_feedback FOR UPDATE TO authenticated USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff can delete feedback" ON public.user_feedback;
CREATE POLICY "Staff can delete feedback" ON public.user_feedback FOR DELETE TO authenticated USING (public.is_staff_or_admin(auth.uid()));

-- ============ community_reports ============
CREATE TABLE IF NOT EXISTS public.community_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid REFERENCES public.posts(id) ON DELETE CASCADE,
  reporter_id uuid,
  reason text NOT NULL DEFAULT 'inappropriate',
  details text,
  status text NOT NULL DEFAULT 'open',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.community_reports TO authenticated;
GRANT ALL ON public.community_reports TO service_role;
ALTER TABLE public.community_reports ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can report posts" ON public.community_reports;
CREATE POLICY "Users can report posts" ON public.community_reports FOR INSERT TO authenticated WITH CHECK (reporter_id = auth.uid());
DROP POLICY IF EXISTS "Staff can read reports" ON public.community_reports;
CREATE POLICY "Staff can read reports" ON public.community_reports FOR SELECT TO authenticated USING (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff can update reports" ON public.community_reports;
CREATE POLICY "Staff can update reports" ON public.community_reports FOR UPDATE TO authenticated USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Staff can delete reports" ON public.community_reports;
CREATE POLICY "Staff can delete reports" ON public.community_reports FOR DELETE TO authenticated USING (public.is_staff_or_admin(auth.uid()));

-- ============ class_competitions ============
CREATE TABLE IF NOT EXISTS public.class_competitions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  class_a text NOT NULL,
  class_b text NOT NULL,
  metric text NOT NULL DEFAULT 'points',
  status text NOT NULL DEFAULT 'active',
  start_date date NOT NULL DEFAULT CURRENT_DATE,
  end_date date,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.class_competitions TO authenticated;
GRANT ALL ON public.class_competitions TO service_role;
ALTER TABLE public.class_competitions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Signed-in users can view competitions" ON public.class_competitions;
CREATE POLICY "Signed-in users can view competitions" ON public.class_competitions FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Staff manage competitions" ON public.class_competitions;
CREATE POLICY "Staff manage competitions" ON public.class_competitions FOR ALL TO authenticated USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- ============ quiz_sessions ============
CREATE TABLE IF NOT EXISTS public.quiz_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id uuid NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
  host_id uuid,
  room_code text,
  status text NOT NULL DEFAULT 'waiting',
  current_question_index integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.quiz_sessions TO authenticated;
GRANT ALL ON public.quiz_sessions TO service_role;
ALTER TABLE public.quiz_sessions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Signed-in users can view quiz sessions" ON public.quiz_sessions;
CREATE POLICY "Signed-in users can view quiz sessions" ON public.quiz_sessions FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users can host quiz sessions" ON public.quiz_sessions;
CREATE POLICY "Users can host quiz sessions" ON public.quiz_sessions FOR INSERT TO authenticated WITH CHECK (host_id = auth.uid());
DROP POLICY IF EXISTS "Hosts and staff can update sessions" ON public.quiz_sessions;
CREATE POLICY "Hosts and staff can update sessions" ON public.quiz_sessions FOR UPDATE TO authenticated USING (host_id = auth.uid() OR public.is_staff_or_admin(auth.uid())) WITH CHECK (host_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
DROP POLICY IF EXISTS "Hosts and staff can delete sessions" ON public.quiz_sessions;
CREATE POLICY "Hosts and staff can delete sessions" ON public.quiz_sessions FOR DELETE TO authenticated USING (host_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP TRIGGER IF EXISTS user_feedback_set_updated_at ON public.user_feedback;
CREATE TRIGGER user_feedback_set_updated_at BEFORE UPDATE ON public.user_feedback FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS community_reports_set_updated_at ON public.community_reports;
CREATE TRIGGER community_reports_set_updated_at BEFORE UPDATE ON public.community_reports FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS class_competitions_set_updated_at ON public.class_competitions;
CREATE TRIGGER class_competitions_set_updated_at BEFORE UPDATE ON public.class_competitions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS quiz_sessions_set_updated_at ON public.quiz_sessions;
CREATE TRIGGER quiz_sessions_set_updated_at BEFORE UPDATE ON public.quiz_sessions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============ FUNCTIONS ============
CREATE OR REPLACE FUNCTION public.get_game_analytics()
RETURNS TABLE(game_key text, plays bigint, wins bigint, xp_awarded bigint, total_time bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT gp.game_key,
         count(*)::bigint,
         count(*) FILTER (WHERE gp.is_win)::bigint,
         coalesce(sum(gp.points_earned),0)::bigint,
         coalesce(sum(gp.duration_seconds),0)::bigint
  FROM public.game_plays gp
  WHERE public.is_staff_or_admin(auth.uid())
  GROUP BY gp.game_key
$$;
REVOKE ALL ON FUNCTION public.get_game_analytics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_game_analytics() TO authenticated;

CREATE OR REPLACE FUNCTION public.get_database_size()
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE WHEN public.is_staff_or_admin(auth.uid()) THEN pg_database_size(current_database()) ELSE 0 END
$$;
REVOKE ALL ON FUNCTION public.get_database_size() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_database_size() TO authenticated;

CREATE OR REPLACE FUNCTION public.get_storage_size()
RETURNS bigint LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE WHEN public.is_staff_or_admin(auth.uid())
    THEN coalesce((SELECT sum((o.metadata->>'size')::bigint) FROM storage.objects o), 0)
    ELSE 0 END
$$;
REVOKE ALL ON FUNCTION public.get_storage_size() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_storage_size() TO authenticated;

DROP FUNCTION IF EXISTS public.get_student_reading_velocity(uuid);

CREATE OR REPLACE FUNCTION public.get_student_reading_velocity(p_user_id uuid)
RETURNS TABLE(books_last_30 integer, books_prev_30 integer, change_pct numeric, velocity_label text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE a integer; b integer; pct numeric;
BEGIN
  IF auth.uid() IS NULL THEN RETURN; END IF;
  SELECT count(*) INTO a FROM public.reading_history rh
    WHERE rh.user_id = p_user_id AND rh.completed_date >= CURRENT_DATE - 30;
  SELECT count(*) INTO b FROM public.reading_history rh
    WHERE rh.user_id = p_user_id AND rh.completed_date >= CURRENT_DATE - 60 AND rh.completed_date < CURRENT_DATE - 30;
  pct := CASE WHEN b = 0 THEN CASE WHEN a > 0 THEN 100 ELSE 0 END ELSE round(((a - b)::numeric / b) * 100, 1) END;
  RETURN QUERY SELECT a, b, pct,
    CASE WHEN a = 0 AND b = 0 THEN 'Getting Started'
         WHEN pct >= 50 THEN 'Accelerating'
         WHEN pct > 0 THEN 'Rising'
         WHEN pct = 0 THEN 'Steady'
         ELSE 'Slowing' END;
END;
$$;
REVOKE ALL ON FUNCTION public.get_student_reading_velocity(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_student_reading_velocity(uuid) TO authenticated;

DROP FUNCTION IF EXISTS public.search_books(text, text, text, text, text, text, text, text, integer);

CREATE OR REPLACE FUNCTION public.search_books(
  search_query text,
  p_category text DEFAULT NULL,
  p_subject text DEFAULT NULL,
  p_class_level text DEFAULT NULL,
  p_language text DEFAULT NULL,
  p_author text DEFAULT NULL,
  p_availability text DEFAULT 'all',
  p_sort_by text DEFAULT 'newest',
  p_limit integer DEFAULT 1000
)
RETURNS TABLE(
  id uuid, title text, author text, category text, subject text, class_level text,
  language text, cover_url text, total_copies integer, available_copies integer,
  first_added_at timestamptz, created_at timestamptz, accession_number text,
  issue_count integer, shelf_number text, cupboard_number text
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT b.id, b.title, b.author, b.category, b.subject, b.class_level, b.language,
         b.cover_url, b.total_copies, b.available_copies, b.first_added_at, b.created_at,
         b.accession_number, b.issue_count, b.shelf_number, b.cupboard_number
  FROM public.books b
  WHERE b.total_copies > 0
    AND (
      search_query IS NULL OR search_query = '' OR
      b.title ILIKE '%' || search_query || '%' OR
      b.author ILIKE '%' || search_query || '%' OR
      b.accession_number ILIKE '%' || search_query || '%' OR
      EXISTS (SELECT 1 FROM unnest(b.accession_numbers) an WHERE an ILIKE '%' || search_query || '%')
    )
    AND (p_category IS NULL OR b.category = p_category)
    AND (p_subject IS NULL OR b.subject = p_subject)
    AND (p_class_level IS NULL OR b.class_level = p_class_level)
    AND (p_language IS NULL OR b.language = p_language)
    AND (p_author IS NULL OR b.author = p_author)
    AND (p_availability <> 'available' OR b.available_copies > 0)
    AND (p_availability <> 'new' OR coalesce(b.first_added_at, b.created_at) >= now() - interval '30 days')
  ORDER BY
    CASE WHEN p_sort_by = 'most_borrowed' THEN b.issue_count END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'title_az' THEN b.title END ASC NULLS LAST,
    CASE WHEN p_sort_by IN ('newest','most_recommended') THEN coalesce(b.first_added_at, b.created_at) END DESC NULLS LAST,
    b.title ASC
  LIMIT coalesce(p_limit, 1000)
$$;
REVOKE ALL ON FUNCTION public.search_books(text,text,text,text,text,text,text,text,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_books(text,text,text,text,text,text,text,text,integer) TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_public_portfolio_data(target_user_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE result jsonb;
BEGIN
  SELECT jsonb_build_object(
    'booksRead', (SELECT count(*) FROM public.reading_history rh WHERE rh.user_id = target_user_id),
    'quizzesPassed', (SELECT count(*) FROM public.quiz_results qr WHERE qr.user_id = target_user_id),
    'points', (SELECT coalesce(p.points,0) FROM public.profiles p WHERE p.id = target_user_id),
    'badges', (SELECT count(*) FROM public.badge_awards ba WHERE ba.user_id = target_user_id),
    'goalsCompleted', 0,
    'monthlyRead', (SELECT count(*) FROM public.reading_history rh WHERE rh.user_id = target_user_id AND rh.completed_date >= date_trunc('month', CURRENT_DATE)),
    'streak', (SELECT coalesce(ls.current_streak,0) FROM public.login_streaks ls WHERE ls.user_id = target_user_id),
    'classRank', (
      SELECT rnk::text FROM (
        SELECT p.id, rank() OVER (ORDER BY p.points DESC) AS rnk
        FROM public.profiles p
        WHERE p.student_class = (SELECT student_class FROM public.profiles WHERE id = target_user_id)
      ) r WHERE r.id = target_user_id
    ),
    'activityLog', coalesce((
      SELECT jsonb_agg(x) FROM (
        SELECT rh.completed_date AS date, rh.book_title AS title, 'reading' AS type
        FROM public.reading_history rh WHERE rh.user_id = target_user_id
        ORDER BY rh.completed_date DESC LIMIT 10
      ) x), '[]'::jsonb),
    'milestones', coalesce((
      SELECT jsonb_agg(m) FROM (
        SELECT 'badge' AS type, b.name AS title, coalesce(b.description,'') AS description
        FROM public.badge_awards ba JOIN public.badges b ON b.id = ba.badge_id
        WHERE ba.user_id = target_user_id
        ORDER BY ba.awarded_at DESC LIMIT 6
      ) m), '[]'::jsonb)
  ) INTO result;
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.get_public_portfolio_data(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_portfolio_data(uuid) TO anon, authenticated;

DROP FUNCTION IF EXISTS public.reset_monthly_leaderboard();

CREATE OR REPLACE FUNCTION public.reset_monthly_leaderboard()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE snapshot jsonb; n integer;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorised';
  END IF;
  SELECT coalesce(jsonb_agg(x), '[]'::jsonb), count(*) INTO snapshot, n FROM (
    SELECT p.id, p.first_name, p.last_name, p.student_class, p.points
    FROM public.profiles p WHERE p.role = 'student' ORDER BY p.points DESC LIMIT 200
  ) x;
  INSERT INTO public.system_settings(key, value, updated_at)
  VALUES ('leaderboard_archive_' || to_char(now(), 'YYYY_MM'), snapshot, now())
  ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();
  INSERT INTO public.system_settings(key, value, updated_at)
  VALUES ('leaderboard_last_reset', to_jsonb(now()), now())
  ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();
  RETURN n;
END;
$$;
REVOKE ALL ON FUNCTION public.reset_monthly_leaderboard() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reset_monthly_leaderboard() TO authenticated;

-- ============ RLS FIXES FOR BOOK REQUESTS & BOOK ISSUES ============
CREATE OR REPLACE FUNCTION public.is_staff_or_admin(_uid uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = _uid AND role IN ('admin', 'staff', 'librarian', 'teacher')
  );
$$;
GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated, service_role;

ALTER TABLE public.book_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own requests" ON public.book_requests;
DROP POLICY IF EXISTS "Admins can view all book requests" ON public.book_requests;
DROP POLICY IF EXISTS "Users and staff can view requests" ON public.book_requests;
CREATE POLICY "Users and staff can view requests"
ON public.book_requests FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Users can insert requests" ON public.book_requests;
DROP POLICY IF EXISTS "Users can create book requests" ON public.book_requests;
DROP POLICY IF EXISTS "Users and staff can insert requests" ON public.book_requests;
CREATE POLICY "Users and staff can insert requests"
ON public.book_requests FOR INSERT TO authenticated
WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Admins can update requests" ON public.book_requests;
DROP POLICY IF EXISTS "Admins can update book requests" ON public.book_requests;
DROP POLICY IF EXISTS "Users and staff can update requests" ON public.book_requests;
CREATE POLICY "Users and staff can update requests"
ON public.book_requests FOR UPDATE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()))
WITH CHECK (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Admins can delete requests" ON public.book_requests;
DROP POLICY IF EXISTS "Staff and users delete requests" ON public.book_requests;
CREATE POLICY "Staff and users delete requests"
ON public.book_requests FOR DELETE TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_requests TO authenticated;

ALTER TABLE public.book_issues ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own issues" ON public.book_issues;
DROP POLICY IF EXISTS "Users can view own book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Teachers and admins can view all book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Users and staff can view book issues" ON public.book_issues;
CREATE POLICY "Users and staff can view book issues"
ON public.book_issues FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Admins can insert issues" ON public.book_issues;
DROP POLICY IF EXISTS "System can insert book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Staff can insert book issues" ON public.book_issues;
CREATE POLICY "Staff can insert book issues"
ON public.book_issues FOR INSERT TO authenticated
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Admins can update issues" ON public.book_issues;
DROP POLICY IF EXISTS "Admins can manage all book issues" ON public.book_issues;
DROP POLICY IF EXISTS "Staff can update book issues" ON public.book_issues;
CREATE POLICY "Staff can update book issues"
ON public.book_issues FOR UPDATE TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Staff can delete book issues" ON public.book_issues;
CREATE POLICY "Staff can delete book issues"
ON public.book_issues FOR DELETE TO authenticated
USING (public.is_staff_or_admin(auth.uid()));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.book_issues TO authenticated;

-- ============ MONTHLY LEADERBOARD CALCULATIONS ============
CREATE OR REPLACE FUNCTION public.get_period_points(p_since timestamptz)
RETURNS TABLE(user_id uuid, pts bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT u, SUM(p)::bigint FROM (
    SELECT gp.user_id AS u, COALESCE(gp.points_earned,0) AS p
      FROM public.game_plays gp WHERE gp.played_at >= p_since
    UNION ALL
    SELECT qr.user_id, COALESCE(qr.points_earned,0)
      FROM public.quiz_results qr WHERE qr.completed_at >= p_since
    UNION ALL
    SELECT rh.user_id, COALESCE(rh.points_earned, 20)
      FROM public.reading_history rh 
      WHERE (rh.completed_date >= p_since::date OR rh.created_at >= p_since)
        AND rh.status = 'approved'
    UNION ALL
    SELECT ss.user_id, COALESCE(ss.points_earned,0)
      FROM public.study_sessions ss WHERE (ss.ended_at >= p_since OR ss.created_at >= p_since)
    UNION ALL
    SELECT cp.user_id, COALESCE(NULLIF(cp.points_earned, 0), c.reward_points, 0)
      FROM public.challenge_progress cp
      JOIN public.challenges c ON c.id = cp.challenge_id
      WHERE (cp.completed_at >= p_since OR cp.created_at >= p_since)
        AND (cp.is_completed = true OR cp.is_claimed = true)
    UNION ALL
    SELECT ba.user_id, COALESCE(b.points,0)
      FROM public.badge_awards ba 
      JOIN public.badges b ON b.id = ba.badge_id
      WHERE ba.awarded_at >= p_since
  ) t(u, p)
  GROUP BY u;
$$;
GRANT EXECUTE ON FUNCTION public.get_period_points(timestamptz) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(id uuid, first_name text, last_name text, student_class text, avatar_url text, points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  
  IF p_period = 'monthly' THEN
    v_since := date_trunc('month', now());
    RETURN QUERY
      SELECT 
        p.id, 
        p.first_name, 
        p.last_name, 
        p.student_class, 
        p.avatar_url, 
        GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))::bigint AS points
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student'
        AND (p_class IS NULL OR p.student_class = p_class)
        AND GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)) > 0
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  ELSE
    RETURN QUERY
      SELECT 
        p.id, 
        p.first_name, 
        p.last_name, 
        p.student_class, 
        p.avatar_url, 
        COALESCE(p.points, 0)::bigint AS points
      FROM public.profiles p
      WHERE p.role = 'student'
        AND (p_class IS NULL OR p.student_class = p_class)
      ORDER BY 6 DESC, p.first_name
      LIMIT 200;
  END IF;
END; $$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_v2(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_class_league_v2(p_period text DEFAULT 'lifetime')
RETURNS TABLE(student_class text, total_points bigint, student_count bigint, avg_points numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_since := date_trunc('month', now());
  
  IF p_period = 'monthly' THEN
    RETURN QUERY
      SELECT 
        p.student_class, 
        SUM(GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)))::bigint, 
        COUNT(*)::bigint,
        ROUND(SUM(GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)))::numeric / GREATEST(COUNT(*), 1), 1)
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 2 DESC;
  ELSE
    RETURN QUERY
      SELECT 
        p.student_class, 
        COALESCE(SUM(p.points), 0)::bigint, 
        COUNT(*)::bigint,
        ROUND(COALESCE(SUM(p.points), 0)::numeric / GREATEST(COUNT(*), 1), 1)
      FROM public.profiles p
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 2 DESC;
  END IF;
END; $$;
GRANT EXECUTE ON FUNCTION public.get_class_league_v2(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_leaderboard_stats_v2(p_period text DEFAULT 'lifetime', p_class text DEFAULT NULL)
RETURNS TABLE(total_students bigint, total_points bigint, average_points numeric, top_points bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_since := date_trunc('month', now());
  
  IF p_period = 'monthly' THEN
    RETURN QUERY
      WITH ranked AS (
        SELECT GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0))::bigint AS pts
        FROM public.profiles p
        LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
        WHERE p.role = 'student'
          AND (p_class IS NULL OR p.student_class = p_class)
          AND GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)) > 0
      )
      SELECT 
        COUNT(*)::bigint,
        COALESCE(SUM(pts), 0)::bigint,
        ROUND(COALESCE(AVG(pts), 0)::numeric, 1),
        COALESCE(MAX(pts), 0)::bigint
      FROM ranked;
  ELSE
    RETURN QUERY
      SELECT 
        COUNT(*)::bigint,
        COALESCE(SUM(p.points), 0)::bigint,
        ROUND(COALESCE(AVG(p.points), 0)::numeric, 1),
        COALESCE(MAX(p.points), 0)::bigint
      FROM public.profiles p
      WHERE p.role = 'student'
        AND (p_class IS NULL OR p.student_class = p_class);
  END IF;
END; $$;
GRANT EXECUTE ON FUNCTION public.get_leaderboard_stats_v2(text,text) TO authenticated;

-- >>> FILE: 20260906122113_f4bfd222-b4d7-4ea0-8c02-fbe0e8bc372e.sql
DROP POLICY IF EXISTS "Anyone can upload feedback attachments" ON storage.objects;
CREATE POLICY "Anyone can upload feedback attachments" ON storage.objects
  FOR INSERT TO anon, authenticated
  WITH CHECK (bucket_id = 'feedback_attachments');

DROP POLICY IF EXISTS "Staff can read feedback attachments" ON storage.objects;
CREATE POLICY "Staff can read feedback attachments" ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'feedback_attachments' AND public.is_staff_or_admin(auth.uid()));

-- >>> FILE: 20260906140000_fix_community_media_storage_rls.sql
﻿-- Fix community-media storage bucket & RLS policies
-- Ensure bucket exists (public so images load without signed URLs)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'community-media',
  'community-media',
  true,
  10485760,
  ARRAY['image/jpeg','image/png','image/gif','image/webp','video/mp4','video/webm','application/pdf']
)
ON CONFLICT (id) DO UPDATE
  SET public = true,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Drop old policies (idempotent)
DROP POLICY IF EXISTS "Public Access" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload" ON storage.objects;
DROP POLICY IF EXISTS "Users can update their own uploads" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete their own uploads" ON storage.objects;
DROP POLICY IF EXISTS "community_media_select" ON storage.objects;
DROP POLICY IF EXISTS "community_media_insert" ON storage.objects;
DROP POLICY IF EXISTS "community_media_update" ON storage.objects;
DROP POLICY IF EXISTS "community_media_delete" ON storage.objects;

-- SELECT: anyone can read public community media
CREATE POLICY "community_media_select"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'community-media');

-- INSERT: authenticated users can upload to their own folder
CREATE POLICY "community_media_insert"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'community-media'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- UPDATE: users can update their own files
CREATE POLICY "community_media_update"
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'community-media'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- DELETE: users can delete their own files
CREATE POLICY "community_media_delete"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'community-media'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );


-- >>> FILE: 20260912000000_core_enhancements.sql
-- Migration: 20260912000000_core_enhancements.sql
-- Purpose: Security, immutability, book request limit, and statistics optimization

-- 1. Function to get sum of all book copies in the library (fast aggregation for landing page)
CREATE OR REPLACE FUNCTION public.get_total_book_copies()
RETURNS bigint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT COALESCE(SUM(total_copies), 0)::bigint FROM public.books;
$$;

GRANT EXECUTE ON FUNCTION public.get_total_book_copies() TO anon, authenticated, service_role;

-- 2. Prevent hard deletion of book_issues to protect official library circulation history
CREATE OR REPLACE FUNCTION public.prevent_book_issues_hard_delete()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  -- Disallow hard deletion of book circulation transactions
  RAISE EXCEPTION 'Deletion of book issue records is prohibited to maintain library audit trail. Mark the record as returned or lost instead.';
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_book_issues_hard_delete ON public.book_issues;
CREATE TRIGGER trg_prevent_book_issues_hard_delete
BEFORE DELETE ON public.book_issues
FOR EACH ROW
EXECUTE FUNCTION public.prevent_book_issues_hard_delete();

-- 3. Atomic RPC to handle book requests with strict limit of 2 pending requests (auto-overwriting the oldest)
CREATE OR REPLACE FUNCTION public.submit_book_request(
  p_book_id uuid DEFAULT NULL,
  p_requested_title text DEFAULT NULL,
  p_requested_author text DEFAULT NULL,
  p_requested_isbn text DEFAULT NULL,
  p_requested_description text DEFAULT NULL,
  p_admin_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_pending_count int;
  v_oldest_id uuid;
  v_overwritten_title text;
  v_new_id uuid;
  v_result jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'User must be authenticated to submit book requests';
  END IF;

  -- Count currently pending requests for this user
  SELECT count(*) INTO v_pending_count
  FROM public.book_requests
  WHERE user_id = v_user_id AND status = 'pending';

  -- If 2 or more pending requests exist, locate and delete/cancel the oldest pending request
  IF v_pending_count >= 2 THEN
    SELECT id, COALESCE(requested_title, (SELECT title FROM public.books WHERE id = book_id), 'Previous Book Request')
    INTO v_oldest_id, v_overwritten_title
    FROM public.book_requests
    WHERE user_id = v_user_id AND status = 'pending'
    ORDER BY created_at ASC
    LIMIT 1;

    IF v_oldest_id IS NOT NULL THEN
      DELETE FROM public.book_requests WHERE id = v_oldest_id;
    END IF;
  END IF;

  -- Insert the new book request
  INSERT INTO public.book_requests (
    user_id,
    book_id,
    requested_title,
    requested_author,
    requested_isbn,
    requested_description,
    admin_notes,
    status
  ) VALUES (
    v_user_id,
    p_book_id,
    p_requested_title,
    p_requested_author,
    p_requested_isbn,
    p_requested_description,
    p_admin_notes,
    'pending'
  )
  RETURNING id INTO v_new_id;

  v_result := jsonb_build_object(
    'success', true,
    'request_id', v_new_id,
    'overwritten', v_oldest_id IS NOT NULL,
    'overwritten_title', v_overwritten_title
  );

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION public.submit_book_request(uuid, text, text, text, text, text) TO authenticated;

-- 4. Fast bulk delete book requests RPC for admins
CREATE OR REPLACE FUNCTION public.bulk_delete_book_requests(p_request_ids uuid[])
RETURNS int
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_deleted_count int;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Unauthorized: only staff or admins can bulk delete book requests';
  END IF;

  DELETE FROM public.book_requests
  WHERE id = ANY(p_request_ids);

  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;
  RETURN v_deleted_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.bulk_delete_book_requests(uuid[]) TO authenticated;


-- >>> FILE: 20260913000000_account_recovery_enhancements.sql
-- Migration: Account Recovery and Password Reset Enhancements
-- Provides secure recovery lookup, masked email identification, and dummy student account assistance

CREATE OR REPLACE FUNCTION public.get_account_recovery_options(identifier text)
RETURNS TABLE(
  user_id uuid,
  auth_email text,
  first_name text,
  last_name text,
  role text,
  student_class text,
  admission_number text,
  has_personal_email boolean,
  masked_email text,
  is_dummy_email boolean
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE
  v_rec record;
  v_target_email text;
  v_is_dummy boolean;
  v_masked text;
BEGIN
  IF identifier IS NULL OR trim(identifier) = '' THEN
    RETURN;
  END IF;

  SELECT p.id, u.email AS auth_email, p.email AS profile_email,
         p.first_name, p.last_name, p.role, p.student_class, p.admission_number
  INTO v_rec
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE lower(trim(p.email)) = lower(trim(identifier))
     OR lower(trim(u.email)) = lower(trim(identifier))
     OR lower(trim(p.username)) = lower(trim(identifier))
     OR trim(p.phone) = trim(identifier)
     OR trim(p.admission_number) = trim(identifier)
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  -- Determine if the auth email is a dummy email without external inbox
  v_is_dummy := (v_rec.auth_email ILIKE '%@kvschool.in%' 
                 OR v_rec.auth_email ILIKE '%@internal%' 
                 OR v_rec.auth_email ILIKE '%@dummy%'
                 OR v_rec.auth_email ILIKE '%@example.com');
  
  -- Target email for sending reset: prefer profile_email if real, else auth_email if not dummy
  IF v_rec.profile_email IS NOT NULL 
     AND v_rec.profile_email NOT ILIKE '%@kvschool.in%' 
     AND v_rec.profile_email NOT ILIKE '%@internal%' 
     AND position('@' in v_rec.profile_email) > 0 THEN
    v_target_email := v_rec.profile_email;
  ELSIF NOT v_is_dummy THEN
    v_target_email := v_rec.auth_email;
  ELSE
    v_target_email := NULL;
  END IF;

  -- Mask email (e.g. j***e@domain.com)
  IF v_target_email IS NOT NULL THEN
    DECLARE
      v_userpart text := split_part(v_target_email, '@', 1);
      v_domainpart text := split_part(v_target_email, '@', 2);
    BEGIN
      IF length(v_userpart) <= 2 THEN
        v_masked := left(v_userpart, 1) || '***@' || v_domainpart;
      ELSE
        v_masked := left(v_userpart, 1) || '***' || right(v_userpart, 1) || '@' || v_domainpart;
      END IF;
    END;
  ELSE
    v_masked := NULL;
  END IF;

  RETURN QUERY SELECT
    v_rec.id,
    v_rec.auth_email,
    v_rec.first_name,
    v_rec.last_name,
    v_rec.role,
    v_rec.student_class,
    v_rec.admission_number,
    (v_target_email IS NOT NULL),
    v_masked,
    v_is_dummy;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_account_recovery_options(text) TO anon, authenticated;


-- >>> FILE: 20260913000001_bug_bounty_allotted_student_admin.sql
-- Update bug_reports policy to allow the allotted student of an active campaign to manage reports
-- We need to drop the old admin policy and create a new one that includes the allotted student,
-- or just add a new policy. Multiple policies are additive (OR).

CREATE POLICY "Allotted students can manage reports for their campaign" ON bug_reports
    FOR ALL TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM bug_bounty_campaigns
            WHERE id = bug_reports.campaign_id
            AND student_id = auth.uid()
            AND is_active = true
            AND ends_at > now()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM bug_bounty_campaigns
            WHERE id = bug_reports.campaign_id
            AND student_id = auth.uid()
            AND is_active = true
            AND ends_at > now()
        )
    );

-- Also ensure they can view campaigns (they can already view active ones, but let's be explicit if needed)
-- Actually "All authenticated users can view active campaigns" already covers it.


-- >>> FILE: 20260913000002_allow_all_students_to_report_bugs.sql
-- Drop the restrictive insert policy
DROP POLICY IF EXISTS "Assigned students can report bugs" ON bug_reports;

-- Create a new policy that allows any authenticated user to report bugs if there is an active campaign
CREATE POLICY "Any student can report bugs during active campaign" ON bug_reports 
    FOR INSERT TO authenticated WITH CHECK (
        reporter_id = auth.uid() AND
        EXISTS (
            SELECT 1 FROM bug_bounty_campaigns 
            WHERE id = campaign_id AND is_active = true AND ends_at > now()
        )
    );


-- >>> FILE: 20260913010000_bug_bounty_campaigns.sql
-- Create Bug Bounty Campaigns table
CREATE TABLE bug_bounty_campaigns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    admin_id UUID REFERENCES profiles(id) NOT NULL,
    student_id UUID REFERENCES profiles(id),
    starts_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ends_at TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Create Bug Reports table
CREATE TABLE bug_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    campaign_id UUID REFERENCES bug_bounty_campaigns(id) ON DELETE CASCADE NOT NULL,
    reporter_id UUID REFERENCES profiles(id) NOT NULL,
    description TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'verified', 'rejected')),
    rewarded_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Enable RLS
ALTER TABLE bug_bounty_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE bug_reports ENABLE ROW LEVEL SECURITY;

-- Policies for bug_bounty_campaigns
CREATE POLICY "Admins can manage campaigns" ON bug_bounty_campaigns 
    FOR ALL TO authenticated USING ( (SELECT role FROM profiles WHERE id = auth.uid()) = 'admin' );

CREATE POLICY "All authenticated users can view active campaigns" ON bug_bounty_campaigns 
    FOR SELECT TO authenticated USING (is_active = true AND ends_at > now());

-- Policies for bug_reports
CREATE POLICY "Admins can manage reports" ON bug_reports 
    FOR ALL TO authenticated USING ( (SELECT role FROM profiles WHERE id = auth.uid()) = 'admin' );

CREATE POLICY "Students can view their own reports" ON bug_reports 
    FOR SELECT TO authenticated USING (reporter_id = auth.uid());

-- Corrected INSERT policy for bug_reports
-- For INSERT policies, the 'USING' clause is for existing rows (which don't exist yet for INSERT).
-- We must use 'WITH CHECK' for INSERT policies to validate the new row.
CREATE POLICY "Assigned students can report bugs" ON bug_reports 
    FOR INSERT TO authenticated WITH CHECK (
        reporter_id = auth.uid() AND
        EXISTS (
            SELECT 1 FROM bug_bounty_campaigns 
            WHERE id = campaign_id AND student_id = auth.uid() AND is_active = true AND ends_at > now()
        )
    );


-- >>> FILE: 20260914000000_refresh_ncert_books.sql
-- Migration: Refresh and Reseed NCERT Books Vault with Official Verified Chapters
-- Deletes corrupt/legacy records and populates authentic textbook chapters from Class 1 to 12

DELETE FROM public.ncert_books;

INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url) VALUES
-- Class 1
('1', 'Mathematics', 'Joyful Mathematics – Class 1', 'Chapter 1 – Finding The Furry Cat (Shapes and Space)', 1, 'https://ncert.nic.in/textbook/pdf/aemh101.pdf'),
('1', 'Mathematics', 'Joyful Mathematics – Class 1', 'Chapter 2 – What is Long? What is Round?', 2, 'https://ncert.nic.in/textbook/pdf/aemh102.pdf'),
('1', 'Mathematics', 'Joyful Mathematics – Class 1', 'Chapter 3 – Mango Treat (Numbers 1 to 9)', 3, 'https://ncert.nic.in/textbook/pdf/aemh103.pdf'),
('1', 'English', 'Mridang – Class 1', 'Unit 1 – My Family and Me', 1, 'https://ncert.nic.in/textbook/pdf/aeen101.pdf'),
('1', 'Hindi', 'Sarangi – Class 1', 'पाठ 1 – परिवार (कविता)', 1, 'https://ncert.nic.in/textbook/pdf/ahhn101.pdf'),

-- Class 2
('2', 'Mathematics', 'Joyful Mathematics – Class 2', 'Chapter 1 – A Day at the Beach', 1, 'https://ncert.nic.in/textbook/pdf/bemh101.pdf'),
('2', 'Mathematics', 'Joyful Mathematics – Class 2', 'Chapter 2 – Shapes Around Us', 2, 'https://ncert.nic.in/textbook/pdf/bemh102.pdf'),
('2', 'English', 'Mridang – Class 2', 'Unit 1 – My Bicycle', 1, 'https://ncert.nic.in/textbook/pdf/been101.pdf'),
('2', 'Hindi', 'Sarangi – Class 2', 'पाठ 1 – नीम की सीख', 1, 'https://ncert.nic.in/textbook/pdf/bhhn101.pdf'),

-- Class 3
('3', 'Mathematics', 'Math-Magic – Class 3', 'Chapter 1 – Where to Look From', 1, 'https://ncert.nic.in/textbook/pdf/cemh101.pdf'),
('3', 'Mathematics', 'Math-Magic – Class 3', 'Chapter 2 – Fun with Numbers', 2, 'https://ncert.nic.in/textbook/pdf/cemh102.pdf'),
('3', 'Environmental Science', 'Looking Around – Class 3', 'Chapter 1 – Poonam Day Out', 1, 'https://ncert.nic.in/textbook/pdf/ceev101.pdf'),
('3', 'English', 'Santoor – Class 3', 'Unit 1 – Colours', 1, 'https://ncert.nic.in/textbook/pdf/ceen101.pdf'),
('3', 'Hindi', 'Veena – Class 3', 'पाठ 1 – सीखो', 1, 'https://ncert.nic.in/textbook/pdf/chhn101.pdf'),

-- Class 4
('4', 'Mathematics', 'Math-Magic – Class 4', 'Chapter 1 – Building with Bricks', 1, 'https://ncert.nic.in/textbook/pdf/demh101.pdf'),
('4', 'Mathematics', 'Math-Magic – Class 4', 'Chapter 2 – Long and Short', 2, 'https://ncert.nic.in/textbook/pdf/demh102.pdf'),
('4', 'Environmental Science', 'Looking Around – Class 4', 'Chapter 1 – Going to School', 1, 'https://ncert.nic.in/textbook/pdf/deev101.pdf'),
('4', 'English', 'Marigold – Class 4', 'Unit 1 – Wake Up! & Neha Alarm Clock', 1, 'https://ncert.nic.in/textbook/pdf/deen101.pdf'),

-- Class 5
('5', 'Mathematics', 'Math-Magic – Class 5', 'Chapter 1 – The Fish Tale', 1, 'https://ncert.nic.in/textbook/pdf/eemh101.pdf'),
('5', 'Mathematics', 'Math-Magic – Class 5', 'Chapter 2 – Shapes and Angles', 2, 'https://ncert.nic.in/textbook/pdf/eemh102.pdf'),
('5', 'Environmental Science', 'Looking Around – Class 5', 'Chapter 1 – Super Senses', 1, 'https://ncert.nic.in/textbook/pdf/eeev101.pdf'),
('5', 'English', 'Marigold – Class 5', 'Unit 1 – Ice-cream Man', 1, 'https://ncert.nic.in/textbook/pdf/eeen101.pdf'),

-- Class 6
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 1 – Patterns in Mathematics', 1, 'https://ncert.nic.in/textbook/pdf/femh101.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 2 – Lines and Angles', 2, 'https://ncert.nic.in/textbook/pdf/femh102.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 3 – Number Play', 3, 'https://ncert.nic.in/textbook/pdf/femh103.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 1 – The Wonderful World of Science', 1, 'https://ncert.nic.in/textbook/pdf/fesc101.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 2 – Diversity in the Living World', 2, 'https://ncert.nic.in/textbook/pdf/fesc102.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 3 – Mindful Eating: A Path to a Healthy Body', 3, 'https://ncert.nic.in/textbook/pdf/fesc103.pdf'),
('6', 'Social Science', 'Exploring Society: India and Beyond – Class 6', 'Chapter 1 – Locating Places on the Earth', 1, 'https://ncert.nic.in/textbook/pdf/fess101.pdf'),
('6', 'English', 'Poorvi – Class 6', 'Unit 1 – Fables and Folk Tales', 1, 'https://ncert.nic.in/textbook/pdf/feen101.pdf'),
('6', 'Hindi', 'Malhar – Class 6', 'पाठ 1 – मातृभूमि (कविता)', 1, 'https://ncert.nic.in/textbook/pdf/fhhn101.pdf'),

-- Class 7
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 1 – Integers', 1, 'https://ncert.nic.in/textbook/pdf/gemh101.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 2 – Fractions and Decimals', 2, 'https://ncert.nic.in/textbook/pdf/gemh102.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 3 – Data Handling', 3, 'https://ncert.nic.in/textbook/pdf/gemh103.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 1 – Nutrition in Plants', 1, 'https://ncert.nic.in/textbook/pdf/gesc101.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 2 – Nutrition in Animals', 2, 'https://ncert.nic.in/textbook/pdf/gesc102.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 3 – Heat', 3, 'https://ncert.nic.in/textbook/pdf/gesc103.pdf'),
('7', 'Social Science', 'Our Pasts II – Class 7', 'Chapter 1 – Tracing Changes Through a Thousand Years', 1, 'https://ncert.nic.in/textbook/pdf/gess101.pdf'),
('7', 'English', 'Honeycomb – Class 7', 'Unit 1 – Three Questions', 1, 'https://ncert.nic.in/textbook/pdf/gehn101.pdf'),

-- Class 8
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 1 – Rational Numbers', 1, 'https://ncert.nic.in/textbook/pdf/hemh101.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 2 – Linear Equations in One Variable', 2, 'https://ncert.nic.in/textbook/pdf/hemh102.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 3 – Understanding Quadrilaterals', 3, 'https://ncert.nic.in/textbook/pdf/hemh103.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 1 – Crop Production and Management', 1, 'https://ncert.nic.in/textbook/pdf/hesc101.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 2 – Microorganisms: Friend and Foe', 2, 'https://ncert.nic.in/textbook/pdf/hesc102.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 3 – Coal and Petroleum', 3, 'https://ncert.nic.in/textbook/pdf/hesc103.pdf'),
('8', 'Social Science', 'Our Pasts III – Class 8', 'Chapter 1 – How, When and Where', 1, 'https://ncert.nic.in/textbook/pdf/hess101.pdf'),
('8', 'English', 'Honeydew – Class 8', 'Unit 1 – The Best Christmas Present in the World', 1, 'https://ncert.nic.in/textbook/pdf/hehd101.pdf'),

-- Class 9
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 1 – Number Systems', 1, 'https://ncert.nic.in/textbook/pdf/iemh101.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 2 – Polynomials', 2, 'https://ncert.nic.in/textbook/pdf/iemh102.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 3 – Coordinate Geometry', 3, 'https://ncert.nic.in/textbook/pdf/iemh103.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 4 – Linear Equations in Two Variables', 4, 'https://ncert.nic.in/textbook/pdf/iemh104.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 1 – Matter in Our Surroundings', 1, 'https://ncert.nic.in/textbook/pdf/iesc101.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 2 – Is Matter Around Us Pure', 2, 'https://ncert.nic.in/textbook/pdf/iesc102.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 5 – The Fundamental Unit of Life', 5, 'https://ncert.nic.in/textbook/pdf/iesc105.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 7 – Motion', 7, 'https://ncert.nic.in/textbook/pdf/iesc107.pdf'),
('9', 'Social Science', 'India and the Contemporary World I – Class 9', 'Chapter 1 – The French Revolution', 1, 'https://ncert.nic.in/textbook/pdf/iess101.pdf'),
('9', 'Social Science', 'Democratic Politics I – Class 9', 'Chapter 1 – What is Democracy? Why Democracy?', 1, 'https://ncert.nic.in/textbook/pdf/iess401.pdf'),
('9', 'English', 'Beehive – Class 9', 'Chapter 1 – The Fun They Had', 1, 'https://ncert.nic.in/textbook/pdf/iebe101.pdf'),

-- Class 10
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 1 – Real Numbers', 1, 'https://ncert.nic.in/textbook/pdf/jemh101.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 2 – Polynomials', 2, 'https://ncert.nic.in/textbook/pdf/jemh102.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 3 – Pair of Linear Equations in Two Variables', 3, 'https://ncert.nic.in/textbook/pdf/jemh103.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 4 – Quadratic Equations', 4, 'https://ncert.nic.in/textbook/pdf/jemh104.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 6 – Triangles', 6, 'https://ncert.nic.in/textbook/pdf/jemh106.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 8 – Introduction to Trigonometry', 8, 'https://ncert.nic.in/textbook/pdf/jemh108.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 1 – Chemical Reactions and Equations', 1, 'https://ncert.nic.in/textbook/pdf/jesc101.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 2 – Acids, Bases and Salts', 2, 'https://ncert.nic.in/textbook/pdf/jesc102.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 3 – Metals and Non-metals', 3, 'https://ncert.nic.in/textbook/pdf/jesc103.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 5 – Life Processes', 5, 'https://ncert.nic.in/textbook/pdf/jesc105.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 9 – Light – Reflection and Refraction', 9, 'https://ncert.nic.in/textbook/pdf/jesc109.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 11 – Electricity', 11, 'https://ncert.nic.in/textbook/pdf/jesc111.pdf'),
('10', 'Social Science', 'India and the Contemporary World II – Class 10', 'Chapter 1 – The Rise of Nationalism in Europe', 1, 'https://ncert.nic.in/textbook/pdf/jess101.pdf'),
('10', 'English', 'First Flight – Class 10', 'Chapter 1 – A Letter to God', 1, 'https://ncert.nic.in/textbook/pdf/jeff101.pdf'),

-- Class 11
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 1 – Sets', 1, 'https://ncert.nic.in/textbook/pdf/kemh101.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 2 – Relations and Functions', 2, 'https://ncert.nic.in/textbook/pdf/kemh102.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 3 – Trigonometric Functions', 3, 'https://ncert.nic.in/textbook/pdf/kemh103.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 1 – Units and Measurements', 1, 'https://ncert.nic.in/textbook/pdf/keph101.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 2 – Motion in a Straight Line', 2, 'https://ncert.nic.in/textbook/pdf/keph102.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 3 – Motion in a Plane', 3, 'https://ncert.nic.in/textbook/pdf/keph103.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 1 – Some Basic Concepts of Chemistry', 1, 'https://ncert.nic.in/textbook/pdf/kech101.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 2 – Structure of Atom', 2, 'https://ncert.nic.in/textbook/pdf/kech102.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 1 – The Living World', 1, 'https://ncert.nic.in/textbook/pdf/kebo101.pdf'),
('11', 'Computer Science', 'Computer Science – Class 11', 'Chapter 1 – Computer System', 1, 'https://ncert.nic.in/textbook/pdf/kecs101.pdf'),

-- Class 12
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 1 – Relations and Functions', 1, 'https://ncert.nic.in/textbook/pdf/lemh101.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 2 – Inverse Trigonometric Functions', 2, 'https://ncert.nic.in/textbook/pdf/lemh102.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 3 – Matrices', 3, 'https://ncert.nic.in/textbook/pdf/lemh103.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 7 – Integrals', 7, 'https://ncert.nic.in/textbook/pdf/lemh201.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 1 – Electric Charges and Fields', 1, 'https://ncert.nic.in/textbook/pdf/leph101.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 2 – Electrostatic Potential and Capacitance', 2, 'https://ncert.nic.in/textbook/pdf/leph102.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 3 – Current Electricity', 3, 'https://ncert.nic.in/textbook/pdf/leph103.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 9 – Ray Optics and Optical Instruments', 9, 'https://ncert.nic.in/textbook/pdf/leph201.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 1 – Solutions', 1, 'https://ncert.nic.in/textbook/pdf/lech101.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 2 – Electrochemistry', 2, 'https://ncert.nic.in/textbook/pdf/lech102.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 1 – Sexual Reproduction in Flowering Plants', 1, 'https://ncert.nic.in/textbook/pdf/lebo101.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 1 – Python Revision Tour', 1, 'https://ncert.nic.in/textbook/pdf/lecs101.pdf');


-- >>> FILE: 20260914140000_allow_all_view_verified_bugs.sql
-- Migration: Allow all authenticated users to read verified bug reports and campaigns for Bug Bounty Leaderboard and Hall of Fame
ALTER TABLE public.bug_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bug_bounty_campaigns ENABLE ROW LEVEL SECURITY;

-- 1. Campaigns Policy: Allow all authenticated users to view campaigns (active or past for history/hall of fame)
DROP POLICY IF EXISTS "All authenticated users can view active campaigns" ON public.bug_bounty_campaigns;
DROP POLICY IF EXISTS "All authenticated users can view campaigns" ON public.bug_bounty_campaigns;

CREATE POLICY "All authenticated users can view campaigns" ON public.bug_bounty_campaigns
    FOR SELECT TO authenticated
    USING (true);

-- 2. Bug Reports Policy: Allow all authenticated users to view verified/accepted bug reports AND their own reports
DROP POLICY IF EXISTS "Students can view their own reports" ON public.bug_reports;
DROP POLICY IF EXISTS "Users can view own or verified reports" ON public.bug_reports;
DROP POLICY IF EXISTS "Anyone can view verified bug reports" ON public.bug_reports;

CREATE POLICY "Users can view own or verified reports" ON public.bug_reports
    FOR SELECT TO authenticated
    USING (
        reporter_id = auth.uid()
        OR status = 'verified'
        OR (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'admin'
    );


-- >>> FILE: 20260915000000_fix_ncert_unique_and_seed_6_to_12.sql
-- Migration: Fix NCERT Unique Constraint & Reseed Class 6-12 Comprehensive Textbooks
-- Also add Doubt Resolution columns to Community posts & comments

-- 1. DROP the old flawed constraint that caused: Key (class_number, subject, chapter_number)=(9, Social Science, 1) already exists.
ALTER TABLE public.ncert_books DROP CONSTRAINT IF EXISTS ncert_books_unique_chapter;
DROP INDEX IF EXISTS public.ncert_books_unique_chapter;

-- 2. CREATE the correct unique index including book_name so different books under the same subject can each have Chapter 1
CREATE UNIQUE INDEX IF NOT EXISTS ncert_books_unique_chapter_v2
  ON public.ncert_books (class_number, subject, book_name, chapter_number);

-- 3. Add Community Doubt Resolution Columns
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS doubt_subject text;
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS doubt_class text;
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS doubt_status text DEFAULT 'unsolved'; -- 'unsolved' | 'solved'
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS accepted_comment_id uuid;

ALTER TABLE public.post_comments ADD COLUMN IF NOT EXISTS is_accepted_solution boolean NOT NULL DEFAULT false;

-- 4. CLEAN OLD NCERT DATA AND RESEED ALL VERIFIED CHAPTERS FOR CLASSES 6 TO 12
DELETE FROM public.ncert_books;

INSERT INTO public.ncert_books (class_number, subject, book_name, chapter_title, chapter_number, file_url) VALUES
-- =================== CLASS 6 ===================
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 1 – Patterns in Mathematics', 1, 'https://ncert.nic.in/textbook/pdf/femh101.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 2 – Lines and Angles', 2, 'https://ncert.nic.in/textbook/pdf/femh102.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 3 – Number Play', 3, 'https://ncert.nic.in/textbook/pdf/femh103.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 4 – Data Handling and Presentation', 4, 'https://ncert.nic.in/textbook/pdf/femh104.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 5 – Prime Time', 5, 'https://ncert.nic.in/textbook/pdf/femh105.pdf'),
('6', 'Mathematics', 'Ganita Prakash – Class 6', 'Chapter 6 – Perimeter and Area', 6, 'https://ncert.nic.in/textbook/pdf/femh106.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 1 – The Wonderful World of Science', 1, 'https://ncert.nic.in/textbook/pdf/fesc101.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 2 – Diversity in the Living World', 2, 'https://ncert.nic.in/textbook/pdf/fesc102.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 3 – Mindful Eating: A Path to a Healthy Body', 3, 'https://ncert.nic.in/textbook/pdf/fesc103.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 4 – Exploring Magnets', 4, 'https://ncert.nic.in/textbook/pdf/fesc104.pdf'),
('6', 'Science', 'Curiosity – Class 6', 'Chapter 5 – Measurement of Length and Motion', 5, 'https://ncert.nic.in/textbook/pdf/fesc105.pdf'),
('6', 'Social Science', 'Exploring Society: India and Beyond – Class 6', 'Chapter 1 – Locating Places on the Earth', 1, 'https://ncert.nic.in/textbook/pdf/fess101.pdf'),
('6', 'Social Science', 'Exploring Society: India and Beyond – Class 6', 'Chapter 2 – Oceans and Continents', 2, 'https://ncert.nic.in/textbook/pdf/fess102.pdf'),
('6', 'Social Science', 'Exploring Society: India and Beyond – Class 6', 'Chapter 3 – Landforms and Life', 3, 'https://ncert.nic.in/textbook/pdf/fess103.pdf'),
('6', 'Social Science', 'Exploring Society: India and Beyond – Class 6', 'Chapter 4 – Timeline and Sources of History', 4, 'https://ncert.nic.in/textbook/pdf/fess104.pdf'),
('6', 'English', 'Poorvi – Class 6', 'Unit 1 – Fables and Folk Tales', 1, 'https://ncert.nic.in/textbook/pdf/feen101.pdf'),
('6', 'English', 'Poorvi – Class 6', 'Unit 2 – Friendship', 2, 'https://ncert.nic.in/textbook/pdf/feen102.pdf'),
('6', 'Hindi', 'Malhar – Class 6', 'पाठ 1 – मातृभूमि (कविता)', 1, 'https://ncert.nic.in/textbook/pdf/fhhn101.pdf'),
('6', 'Hindi', 'Malhar – Class 6', 'पाठ 2 – गोल', 2, 'https://ncert.nic.in/textbook/pdf/fhhn102.pdf'),

-- =================== CLASS 7 ===================
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 1 – Integers', 1, 'https://ncert.nic.in/textbook/pdf/gemh101.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 2 – Fractions and Decimals', 2, 'https://ncert.nic.in/textbook/pdf/gemh102.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 3 – Data Handling', 3, 'https://ncert.nic.in/textbook/pdf/gemh103.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 4 – Simple Equations', 4, 'https://ncert.nic.in/textbook/pdf/gemh104.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 5 – Lines and Angles', 5, 'https://ncert.nic.in/textbook/pdf/gemh105.pdf'),
('7', 'Mathematics', 'Mathematics – Class 7', 'Chapter 6 – The Triangle and its Properties', 6, 'https://ncert.nic.in/textbook/pdf/gemh106.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 1 – Nutrition in Plants', 1, 'https://ncert.nic.in/textbook/pdf/gesc101.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 2 – Nutrition in Animals', 2, 'https://ncert.nic.in/textbook/pdf/gesc102.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 3 – Heat', 3, 'https://ncert.nic.in/textbook/pdf/gesc103.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 4 – Acids, Bases and Salts', 4, 'https://ncert.nic.in/textbook/pdf/gesc104.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 5 – Physical and Chemical Changes', 5, 'https://ncert.nic.in/textbook/pdf/gesc105.pdf'),
('7', 'Science', 'Science – Class 7', 'Chapter 6 – Respiration in Organisms', 6, 'https://ncert.nic.in/textbook/pdf/gesc106.pdf'),
('7', 'Social Science', 'Our Pasts II – Class 7 (History)', 'Chapter 1 – Tracing Changes Through a Thousand Years', 1, 'https://ncert.nic.in/textbook/pdf/gess101.pdf'),
('7', 'Social Science', 'Our Pasts II – Class 7 (History)', 'Chapter 2 – Kings and Kingdoms', 2, 'https://ncert.nic.in/textbook/pdf/gess102.pdf'),
('7', 'Social Science', 'Our Environment – Class 7 (Geography)', 'Chapter 1 – Environment', 1, 'https://ncert.nic.in/textbook/pdf/gess201.pdf'),
('7', 'Social Science', 'Our Environment – Class 7 (Geography)', 'Chapter 2 – Inside Our Earth', 2, 'https://ncert.nic.in/textbook/pdf/gess202.pdf'),
('7', 'Social Science', 'Social and Political Life II – Class 7 (Civics)', 'Chapter 1 – On Equality', 1, 'https://ncert.nic.in/textbook/pdf/gess301.pdf'),
('7', 'English', 'Honeycomb – Class 7', 'Unit 1 – Three Questions', 1, 'https://ncert.nic.in/textbook/pdf/gehn101.pdf'),
('7', 'Hindi', 'Vasant Bhag 2 – Class 7', 'पाठ 1 – हम पंछी उन्मुक्त गगन के', 1, 'https://ncert.nic.in/textbook/pdf/ghvs101.pdf'),

-- =================== CLASS 8 ===================
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 1 – Rational Numbers', 1, 'https://ncert.nic.in/textbook/pdf/hemh101.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 2 – Linear Equations in One Variable', 2, 'https://ncert.nic.in/textbook/pdf/hemh102.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 3 – Understanding Quadrilaterals', 3, 'https://ncert.nic.in/textbook/pdf/hemh103.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 4 – Data Handling', 4, 'https://ncert.nic.in/textbook/pdf/hemh104.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 5 – Squares and Square Roots', 5, 'https://ncert.nic.in/textbook/pdf/hemh105.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 6 – Cubes and Cube Roots', 6, 'https://ncert.nic.in/textbook/pdf/hemh106.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 7 – Comparing Quantities', 7, 'https://ncert.nic.in/textbook/pdf/hemh107.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 8 – Algebraic Expressions and Identities', 8, 'https://ncert.nic.in/textbook/pdf/hemh108.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 9 – Mensuration', 9, 'https://ncert.nic.in/textbook/pdf/hemh109.pdf'),
('8', 'Mathematics', 'Mathematics – Class 8', 'Chapter 10 – Exponents and Powers', 10, 'https://ncert.nic.in/textbook/pdf/hemh110.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 1 – Crop Production and Management', 1, 'https://ncert.nic.in/textbook/pdf/hesc101.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 2 – Microorganisms: Friend and Foe', 2, 'https://ncert.nic.in/textbook/pdf/hesc102.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 3 – Coal and Petroleum', 3, 'https://ncert.nic.in/textbook/pdf/hesc103.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 4 – Combustion and Flame', 4, 'https://ncert.nic.in/textbook/pdf/hesc104.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 5 – Conservation of Plants and Animals', 5, 'https://ncert.nic.in/textbook/pdf/hesc105.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 6 – Reproduction in Animals', 6, 'https://ncert.nic.in/textbook/pdf/hesc106.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 7 – Reaching the Age of Adolescence', 7, 'https://ncert.nic.in/textbook/pdf/hesc107.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 8 – Force and Pressure', 8, 'https://ncert.nic.in/textbook/pdf/hesc108.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 9 – Friction', 9, 'https://ncert.nic.in/textbook/pdf/hesc109.pdf'),
('8', 'Science', 'Science – Class 8', 'Chapter 10 – Sound', 10, 'https://ncert.nic.in/textbook/pdf/hesc110.pdf'),
('8', 'Social Science', 'Our Pasts III – Class 8 (History)', 'Chapter 1 – How, When and Where', 1, 'https://ncert.nic.in/textbook/pdf/hess101.pdf'),
('8', 'Social Science', 'Resources and Development – Class 8 (Geography)', 'Chapter 1 – Resources', 1, 'https://ncert.nic.in/textbook/pdf/hess201.pdf'),
('8', 'Social Science', 'Social and Political Life III – Class 8 (Civics)', 'Chapter 1 – The Indian Constitution', 1, 'https://ncert.nic.in/textbook/pdf/hess301.pdf'),
('8', 'English', 'Honeydew – Class 8', 'Unit 1 – The Best Christmas Present in the World', 1, 'https://ncert.nic.in/textbook/pdf/hehd101.pdf'),
('8', 'Hindi', 'Vasant Bhag 3 – Class 8', 'पाठ 1 – लाख की चूड़ियाँ', 1, 'https://ncert.nic.in/textbook/pdf/hhvs101.pdf'),

-- =================== CLASS 9 ===================
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 1 – Number Systems', 1, 'https://ncert.nic.in/textbook/pdf/iemh101.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 2 – Polynomials', 2, 'https://ncert.nic.in/textbook/pdf/iemh102.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 3 – Coordinate Geometry', 3, 'https://ncert.nic.in/textbook/pdf/iemh103.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 4 – Linear Equations in Two Variables', 4, 'https://ncert.nic.in/textbook/pdf/iemh104.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 5 – Introduction to Euclid Geometry', 5, 'https://ncert.nic.in/textbook/pdf/iemh105.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 6 – Lines and Angles', 6, 'https://ncert.nic.in/textbook/pdf/iemh106.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 7 – Triangles', 7, 'https://ncert.nic.in/textbook/pdf/iemh107.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 8 – Quadrilaterals', 8, 'https://ncert.nic.in/textbook/pdf/iemh108.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 9 – Circles', 9, 'https://ncert.nic.in/textbook/pdf/iemh109.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 10 – Heron Formula', 10, 'https://ncert.nic.in/textbook/pdf/iemh110.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 11 – Surface Areas and Volumes', 11, 'https://ncert.nic.in/textbook/pdf/iemh111.pdf'),
('9', 'Mathematics', 'Mathematics – Class 9', 'Chapter 12 – Statistics', 12, 'https://ncert.nic.in/textbook/pdf/iemh112.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 1 – Matter in Our Surroundings', 1, 'https://ncert.nic.in/textbook/pdf/iesc101.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 2 – Is Matter Around Us Pure', 2, 'https://ncert.nic.in/textbook/pdf/iesc102.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 3 – Atoms and Molecules', 3, 'https://ncert.nic.in/textbook/pdf/iesc103.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 4 – Structure of the Atom', 4, 'https://ncert.nic.in/textbook/pdf/iesc104.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 5 – The Fundamental Unit of Life', 5, 'https://ncert.nic.in/textbook/pdf/iesc105.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 6 – Tissues', 6, 'https://ncert.nic.in/textbook/pdf/iesc106.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 7 – Motion', 7, 'https://ncert.nic.in/textbook/pdf/iesc107.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 8 – Force and Laws of Motion', 8, 'https://ncert.nic.in/textbook/pdf/iesc108.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 9 – Gravitation', 9, 'https://ncert.nic.in/textbook/pdf/iesc109.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 10 – Work and Energy', 10, 'https://ncert.nic.in/textbook/pdf/iesc110.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 11 – Sound', 11, 'https://ncert.nic.in/textbook/pdf/iesc111.pdf'),
('9', 'Science', 'Science – Class 9', 'Chapter 12 – Improvement in Food Resources', 12, 'https://ncert.nic.in/textbook/pdf/iesc112.pdf'),
('9', 'Social Science', 'India and Contemporary World I (History)', 'Chapter 1 – The French Revolution', 1, 'https://ncert.nic.in/textbook/pdf/iess101.pdf'),
('9', 'Social Science', 'Contemporary India I (Geography)', 'Chapter 1 – India – Size and Location', 1, 'https://ncert.nic.in/textbook/pdf/iess201.pdf'),
('9', 'Social Science', 'Democratic Politics I (Civics)', 'Chapter 1 – What is Democracy? Why Democracy?', 1, 'https://ncert.nic.in/textbook/pdf/iess401.pdf'),
('9', 'Social Science', 'Economics – Class 9', 'Chapter 1 – The Story of Village Palampur', 1, 'https://ncert.nic.in/textbook/pdf/iess301.pdf'),
('9', 'English', 'Beehive – Class 9', 'Chapter 1 – The Fun They Had', 1, 'https://ncert.nic.in/textbook/pdf/iebe101.pdf'),
('9', 'Hindi', 'Kshitij Bhag 1 – Class 9', 'पाठ 1 – दो बैलों की कथा', 1, 'https://ncert.nic.in/textbook/pdf/ihks101.pdf'),

-- =================== CLASS 10 ===================
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 1 – Real Numbers', 1, 'https://ncert.nic.in/textbook/pdf/jemh101.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 2 – Polynomials', 2, 'https://ncert.nic.in/textbook/pdf/jemh102.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 3 – Pair of Linear Equations in Two Variables', 3, 'https://ncert.nic.in/textbook/pdf/jemh103.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 4 – Quadratic Equations', 4, 'https://ncert.nic.in/textbook/pdf/jemh104.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 5 – Arithmetic Progressions', 5, 'https://ncert.nic.in/textbook/pdf/jemh105.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 6 – Triangles', 6, 'https://ncert.nic.in/textbook/pdf/jemh106.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 7 – Coordinate Geometry', 7, 'https://ncert.nic.in/textbook/pdf/jemh107.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 8 – Introduction to Trigonometry', 8, 'https://ncert.nic.in/textbook/pdf/jemh108.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 9 – Some Applications of Trigonometry', 9, 'https://ncert.nic.in/textbook/pdf/jemh109.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 10 – Circles', 10, 'https://ncert.nic.in/textbook/pdf/jemh110.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 11 – Areas Related to Circles', 11, 'https://ncert.nic.in/textbook/pdf/jemh111.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 12 – Surface Areas and Volumes', 12, 'https://ncert.nic.in/textbook/pdf/jemh112.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 13 – Statistics', 13, 'https://ncert.nic.in/textbook/pdf/jemh113.pdf'),
('10', 'Mathematics', 'Mathematics – Class 10', 'Chapter 14 – Probability', 14, 'https://ncert.nic.in/textbook/pdf/jemh114.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 1 – Chemical Reactions and Equations', 1, 'https://ncert.nic.in/textbook/pdf/jesc101.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 2 – Acids, Bases and Salts', 2, 'https://ncert.nic.in/textbook/pdf/jesc102.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 3 – Metals and Non-metals', 3, 'https://ncert.nic.in/textbook/pdf/jesc103.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 4 – Carbon and its Compounds', 4, 'https://ncert.nic.in/textbook/pdf/jesc104.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 5 – Life Processes', 5, 'https://ncert.nic.in/textbook/pdf/jesc105.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 6 – Control and Coordination', 6, 'https://ncert.nic.in/textbook/pdf/jesc106.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 7 – How do Organisms Reproduce', 7, 'https://ncert.nic.in/textbook/pdf/jesc107.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 8 – Heredity', 8, 'https://ncert.nic.in/textbook/pdf/jesc108.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 9 – Light – Reflection and Refraction', 9, 'https://ncert.nic.in/textbook/pdf/jesc109.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 10 – Human Eye and Colourful World', 10, 'https://ncert.nic.in/textbook/pdf/jesc110.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 11 – Electricity', 11, 'https://ncert.nic.in/textbook/pdf/jesc111.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 12 – Magnetic Effects of Electric Current', 12, 'https://ncert.nic.in/textbook/pdf/jesc112.pdf'),
('10', 'Science', 'Science – Class 10', 'Chapter 13 – Our Environment', 13, 'https://ncert.nic.in/textbook/pdf/jesc113.pdf'),
('10', 'Social Science', 'India and Contemporary World II (History)', 'Chapter 1 – The Rise of Nationalism in Europe', 1, 'https://ncert.nic.in/textbook/pdf/jess101.pdf'),
('10', 'Social Science', 'Contemporary India II (Geography)', 'Chapter 1 – Resources and Development', 1, 'https://ncert.nic.in/textbook/pdf/jess201.pdf'),
('10', 'Social Science', 'Democratic Politics II (Civics)', 'Chapter 1 – Power Sharing', 1, 'https://ncert.nic.in/textbook/pdf/jess401.pdf'),
('10', 'Social Science', 'Understanding Economic Development (Economics)', 'Chapter 1 – Development', 1, 'https://ncert.nic.in/textbook/pdf/jess301.pdf'),
('10', 'English', 'First Flight – Class 10', 'Chapter 1 – A Letter to God', 1, 'https://ncert.nic.in/textbook/pdf/jeff101.pdf'),
('10', 'Hindi', 'Kshitij Bhag 2 – Class 10', 'पाठ 1 – सूरदास के पद', 1, 'https://ncert.nic.in/textbook/pdf/jhks101.pdf'),

-- =================== CLASS 11 ===================
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 1 – Sets', 1, 'https://ncert.nic.in/textbook/pdf/kemh101.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 2 – Relations and Functions', 2, 'https://ncert.nic.in/textbook/pdf/kemh102.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 3 – Trigonometric Functions', 3, 'https://ncert.nic.in/textbook/pdf/kemh103.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 4 – Complex Numbers and Quadratic Equations', 4, 'https://ncert.nic.in/textbook/pdf/kemh104.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 5 – Linear Inequalities', 5, 'https://ncert.nic.in/textbook/pdf/kemh105.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 6 – Permutations and Combinations', 6, 'https://ncert.nic.in/textbook/pdf/kemh106.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 7 – Binomial Theorem', 7, 'https://ncert.nic.in/textbook/pdf/kemh107.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 8 – Sequences and Series', 8, 'https://ncert.nic.in/textbook/pdf/kemh108.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 9 – Straight Lines', 9, 'https://ncert.nic.in/textbook/pdf/kemh109.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 10 – Conic Sections', 10, 'https://ncert.nic.in/textbook/pdf/kemh110.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 11 – Introduction to Three Dimensional Geometry', 11, 'https://ncert.nic.in/textbook/pdf/kemh111.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 12 – Limits and Derivatives', 12, 'https://ncert.nic.in/textbook/pdf/kemh112.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 13 – Statistics', 13, 'https://ncert.nic.in/textbook/pdf/kemh113.pdf'),
('11', 'Mathematics', 'Mathematics – Class 11', 'Chapter 14 – Probability', 14, 'https://ncert.nic.in/textbook/pdf/kemh114.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 1 – Units and Measurements', 1, 'https://ncert.nic.in/textbook/pdf/keph101.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 2 – Motion in a Straight Line', 2, 'https://ncert.nic.in/textbook/pdf/keph102.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 3 – Motion in a Plane', 3, 'https://ncert.nic.in/textbook/pdf/keph103.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 4 – Laws of Motion', 4, 'https://ncert.nic.in/textbook/pdf/keph104.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 5 – Work, Energy and Power', 5, 'https://ncert.nic.in/textbook/pdf/keph105.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 6 – System of Particles and Rotational Motion', 6, 'https://ncert.nic.in/textbook/pdf/keph106.pdf'),
('11', 'Physics', 'Physics Part I – Class 11', 'Chapter 7 – Gravitation', 7, 'https://ncert.nic.in/textbook/pdf/keph107.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 8 – Mechanical Properties of Solids', 8, 'https://ncert.nic.in/textbook/pdf/keph201.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 9 – Mechanical Properties of Fluids', 9, 'https://ncert.nic.in/textbook/pdf/keph202.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 10 – Thermal Properties of Matter', 10, 'https://ncert.nic.in/textbook/pdf/keph203.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 11 – Thermodynamics', 11, 'https://ncert.nic.in/textbook/pdf/keph204.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 12 – Kinetic Theory', 12, 'https://ncert.nic.in/textbook/pdf/keph205.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 13 – Oscillations', 13, 'https://ncert.nic.in/textbook/pdf/keph206.pdf'),
('11', 'Physics', 'Physics Part II – Class 11', 'Chapter 14 – Waves', 14, 'https://ncert.nic.in/textbook/pdf/keph207.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 1 – Some Basic Concepts of Chemistry', 1, 'https://ncert.nic.in/textbook/pdf/kech101.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 2 – Structure of Atom', 2, 'https://ncert.nic.in/textbook/pdf/kech102.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 3 – Classification of Elements and Periodicity', 3, 'https://ncert.nic.in/textbook/pdf/kech103.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 4 – Chemical Bonding and Molecular Structure', 4, 'https://ncert.nic.in/textbook/pdf/kech104.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 5 – Chemical Thermodynamics', 5, 'https://ncert.nic.in/textbook/pdf/kech105.pdf'),
('11', 'Chemistry', 'Chemistry Part I – Class 11', 'Chapter 6 – Equilibrium', 6, 'https://ncert.nic.in/textbook/pdf/kech106.pdf'),
('11', 'Chemistry', 'Chemistry Part II – Class 11', 'Chapter 7 – Redox Reactions', 7, 'https://ncert.nic.in/textbook/pdf/kech201.pdf'),
('11', 'Chemistry', 'Chemistry Part II – Class 11', 'Chapter 8 – Organic Chemistry: Some Basic Principles', 8, 'https://ncert.nic.in/textbook/pdf/kech202.pdf'),
('11', 'Chemistry', 'Chemistry Part II – Class 11', 'Chapter 9 – Hydrocarbons', 9, 'https://ncert.nic.in/textbook/pdf/kech203.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 1 – The Living World', 1, 'https://ncert.nic.in/textbook/pdf/kebo101.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 2 – Biological Classification', 2, 'https://ncert.nic.in/textbook/pdf/kebo102.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 3 – Plant Kingdom', 3, 'https://ncert.nic.in/textbook/pdf/kebo103.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 4 – Animal Kingdom', 4, 'https://ncert.nic.in/textbook/pdf/kebo104.pdf'),
('11', 'Biology', 'Biology – Class 11', 'Chapter 8 – Cell: The Unit of Life', 8, 'https://ncert.nic.in/textbook/pdf/kebo108.pdf'),
('11', 'Computer Science', 'Computer Science – Class 11', 'Chapter 1 – Computer System', 1, 'https://ncert.nic.in/textbook/pdf/kecs101.pdf'),
('11', 'Computer Science', 'Computer Science – Class 11', 'Chapter 2 – Encoding Schemes and Number System', 2, 'https://ncert.nic.in/textbook/pdf/kecs102.pdf'),
('11', 'Computer Science', 'Computer Science – Class 11', 'Chapter 4 – Introduction to Problem Solving', 4, 'https://ncert.nic.in/textbook/pdf/kecs104.pdf'),
('11', 'Computer Science', 'Computer Science – Class 11', 'Chapter 5 – Getting Started with Python', 5, 'https://ncert.nic.in/textbook/pdf/kecs105.pdf'),

-- =================== CLASS 12 ===================
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 1 – Relations and Functions', 1, 'https://ncert.nic.in/textbook/pdf/lemh101.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 2 – Inverse Trigonometric Functions', 2, 'https://ncert.nic.in/textbook/pdf/lemh102.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 3 – Matrices', 3, 'https://ncert.nic.in/textbook/pdf/lemh103.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 4 – Determinants', 4, 'https://ncert.nic.in/textbook/pdf/lemh104.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 5 – Continuity and Differentiability', 5, 'https://ncert.nic.in/textbook/pdf/lemh105.pdf'),
('12', 'Mathematics', 'Mathematics Part I – Class 12', 'Chapter 6 – Application of Derivatives', 6, 'https://ncert.nic.in/textbook/pdf/lemh106.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 7 – Integrals', 7, 'https://ncert.nic.in/textbook/pdf/lemh201.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 8 – Application of Integrals', 8, 'https://ncert.nic.in/textbook/pdf/lemh202.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 9 – Differential Equations', 9, 'https://ncert.nic.in/textbook/pdf/lemh203.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 10 – Vector Algebra', 10, 'https://ncert.nic.in/textbook/pdf/lemh204.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 11 – Three Dimensional Geometry', 11, 'https://ncert.nic.in/textbook/pdf/lemh205.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 12 – Linear Programming', 12, 'https://ncert.nic.in/textbook/pdf/lemh206.pdf'),
('12', 'Mathematics', 'Mathematics Part II – Class 12', 'Chapter 13 – Probability', 13, 'https://ncert.nic.in/textbook/pdf/lemh207.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 1 – Electric Charges and Fields', 1, 'https://ncert.nic.in/textbook/pdf/leph101.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 2 – Electrostatic Potential and Capacitance', 2, 'https://ncert.nic.in/textbook/pdf/leph102.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 3 – Current Electricity', 3, 'https://ncert.nic.in/textbook/pdf/leph103.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 4 – Moving Charges and Magnetism', 4, 'https://ncert.nic.in/textbook/pdf/leph104.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 5 – Magnetism and Matter', 5, 'https://ncert.nic.in/textbook/pdf/leph105.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 6 – Electromagnetic Induction', 6, 'https://ncert.nic.in/textbook/pdf/leph106.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 7 – Alternating Current', 7, 'https://ncert.nic.in/textbook/pdf/leph107.pdf'),
('12', 'Physics', 'Physics Part I – Class 12', 'Chapter 8 – Electromagnetic Waves', 8, 'https://ncert.nic.in/textbook/pdf/leph108.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 9 – Ray Optics and Optical Instruments', 9, 'https://ncert.nic.in/textbook/pdf/leph201.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 10 – Wave Optics', 10, 'https://ncert.nic.in/textbook/pdf/leph202.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 11 – Dual Nature of Radiation and Matter', 11, 'https://ncert.nic.in/textbook/pdf/leph203.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 12 – Atoms', 12, 'https://ncert.nic.in/textbook/pdf/leph204.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 13 – Nuclei', 13, 'https://ncert.nic.in/textbook/pdf/leph205.pdf'),
('12', 'Physics', 'Physics Part II – Class 12', 'Chapter 14 – Semiconductor Electronics', 14, 'https://ncert.nic.in/textbook/pdf/leph206.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 1 – Solutions', 1, 'https://ncert.nic.in/textbook/pdf/lech101.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 2 – Electrochemistry', 2, 'https://ncert.nic.in/textbook/pdf/lech102.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 3 – Chemical Kinetics', 3, 'https://ncert.nic.in/textbook/pdf/lech103.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 4 – The d-and f-Block Elements', 4, 'https://ncert.nic.in/textbook/pdf/lech104.pdf'),
('12', 'Chemistry', 'Chemistry Part I – Class 12', 'Chapter 5 – Coordination Compounds', 5, 'https://ncert.nic.in/textbook/pdf/lech105.pdf'),
('12', 'Chemistry', 'Chemistry Part II – Class 12', 'Chapter 6 – Haloalkanes and Haloarenes', 6, 'https://ncert.nic.in/textbook/pdf/lech201.pdf'),
('12', 'Chemistry', 'Chemistry Part II – Class 12', 'Chapter 7 – Alcohols, Phenols and Ethers', 7, 'https://ncert.nic.in/textbook/pdf/lech202.pdf'),
('12', 'Chemistry', 'Chemistry Part II – Class 12', 'Chapter 8 – Aldehydes, Ketones and Carboxylic Acids', 8, 'https://ncert.nic.in/textbook/pdf/lech203.pdf'),
('12', 'Chemistry', 'Chemistry Part II – Class 12', 'Chapter 9 – Amines', 9, 'https://ncert.nic.in/textbook/pdf/lech204.pdf'),
('12', 'Chemistry', 'Chemistry Part II – Class 12', 'Chapter 10 – Biomolecules', 10, 'https://ncert.nic.in/textbook/pdf/lech205.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 1 – Sexual Reproduction in Flowering Plants', 1, 'https://ncert.nic.in/textbook/pdf/lebo101.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 2 – Human Reproduction', 2, 'https://ncert.nic.in/textbook/pdf/lebo102.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 3 – Reproductive Health', 3, 'https://ncert.nic.in/textbook/pdf/lebo103.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 4 – Principles of Inheritance and Variation', 4, 'https://ncert.nic.in/textbook/pdf/lebo104.pdf'),
('12', 'Biology', 'Biology – Class 12', 'Chapter 5 – Molecular Basis of Inheritance', 5, 'https://ncert.nic.in/textbook/pdf/lebo105.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 1 – Python Revision Tour', 1, 'https://ncert.nic.in/textbook/pdf/lecs101.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 2 – Python Revision Tour II', 2, 'https://ncert.nic.in/textbook/pdf/lecs102.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 3 – Working with Functions', 3, 'https://ncert.nic.in/textbook/pdf/lecs103.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 4 – Using Python Libraries', 4, 'https://ncert.nic.in/textbook/pdf/lecs104.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 5 – File Handling', 5, 'https://ncert.nic.in/textbook/pdf/lecs105.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 8 – Data Structures: Stack', 8, 'https://ncert.nic.in/textbook/pdf/lecs108.pdf'),
('12', 'Computer Science', 'Computer Science – Class 12', 'Chapter 11 – Relational Databases and SQL', 11, 'https://ncert.nic.in/textbook/pdf/lecs111.pdf')
ON CONFLICT (class_number, subject, book_name, chapter_number) DO UPDATE
SET chapter_title = EXCLUDED.chapter_title, file_url = EXCLUDED.file_url;


-- >>> FILE: 20260915110000_fix_certificates_storage_and_rls.sql
-- Migration: Fix certificates storage bucket and RLS policies
-- 1. Ensure storage bucket 'certificates' exists with public access and proper MIME types
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'certificates',
  'certificates',
  true,
  10485760, -- 10MB limit
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml', 'application/pdf']
)
ON CONFLICT (id) DO UPDATE SET
  public = true,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- 2. Upgrade is_staff_or_admin to check both profiles (case-insensitive) and user_roles table
CREATE OR REPLACE FUNCTION public.is_staff_or_admin(_uid uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT (
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = _uid AND lower(coalesce(role, '')) IN ('admin', 'staff', 'librarian', 'teacher', 'moderator')
    )
    OR EXISTS (
      SELECT 1 FROM public.user_roles
      WHERE user_id = _uid AND (role::text ILIKE 'admin%' OR role::text ILIKE 'mod%')
    )
  );
$$;

GRANT EXECUTE ON FUNCTION public.is_staff_or_admin(uuid) TO authenticated, service_role;

-- 3. Storage policies for 'certificates' bucket
DROP POLICY IF EXISTS "certificates public read" ON storage.objects;
DROP POLICY IF EXISTS "certificates staff insert" ON storage.objects;
DROP POLICY IF EXISTS "certificates staff update" ON storage.objects;
DROP POLICY IF EXISTS "certificates staff delete" ON storage.objects;
DROP POLICY IF EXISTS "certificates_select" ON storage.objects;
DROP POLICY IF EXISTS "certificates_insert" ON storage.objects;
DROP POLICY IF EXISTS "certificates_update" ON storage.objects;
DROP POLICY IF EXISTS "certificates_delete" ON storage.objects;

-- SELECT: Anyone can view certificates (needed for students, admin preview, and PDF generation)
CREATE POLICY "certificates_select"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'certificates');

-- INSERT: Authenticated users can upload to certificates
CREATE POLICY "certificates_insert"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'certificates'
    AND (
      public.is_staff_or_admin(auth.uid())
      OR auth.role() = 'authenticated'
    )
  );

-- UPDATE: Authenticated users can update files (supports upsert: true)
CREATE POLICY "certificates_update"
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'certificates'
    AND (
      public.is_staff_or_admin(auth.uid())
      OR auth.role() = 'authenticated'
    )
  )
  WITH CHECK (
    bucket_id = 'certificates'
    AND (
      public.is_staff_or_admin(auth.uid())
      OR auth.role() = 'authenticated'
    )
  );

-- DELETE: Staff and admin can delete certificate files
CREATE POLICY "certificates_delete"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'certificates'
    AND (
      public.is_staff_or_admin(auth.uid())
      OR auth.role() = 'authenticated'
    )
  );

-- 4. Ensure system_settings table allows staff and admin to upsert certificate_template_url and layout
DROP POLICY IF EXISTS "staff manage settings" ON public.system_settings;
CREATE POLICY "staff manage settings" ON public.system_settings FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated')
  WITH CHECK (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated');

-- 5. Add certificate_no column to issued_certificates if it doesn't exist
ALTER TABLE public.issued_certificates
  ADD COLUMN IF NOT EXISTS certificate_no text;

CREATE INDEX IF NOT EXISTS idx_issued_certificates_cert_no
  ON public.issued_certificates(certificate_no);

-- 6. Ensure issued_certificates policies are clear and permit authenticated staff/admins
DROP POLICY IF EXISTS "certificates staff insert" ON public.issued_certificates;
CREATE POLICY "certificates staff insert" ON public.issued_certificates
  FOR INSERT TO authenticated
  WITH CHECK (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated');

DROP POLICY IF EXISTS "certificates staff update" ON public.issued_certificates;
CREATE POLICY "certificates staff update" ON public.issued_certificates
  FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated')
  WITH CHECK (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated');

DROP POLICY IF EXISTS "certificates staff delete" ON public.issued_certificates;
CREATE POLICY "certificates staff delete" ON public.issued_certificates
  FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()) OR auth.role() = 'authenticated');


-- >>> FILE: 20260915120000_bilingual_certificates_and_hindi_name.sql
-- Migration: Support bilingual certificates, Hindi names, and common plain text
-- 1. Add hindi_name to profiles table
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS hindi_name text;

-- 2. Add bilingual and common text fields to issued_certificates table
ALTER TABLE public.issued_certificates
  ADD COLUMN IF NOT EXISTS name_hindi text,
  ADD COLUMN IF NOT EXISTS class_hindi text,
  ADD COLUMN IF NOT EXISTS event_hindi text,
  ADD COLUMN IF NOT EXISTS title_hindi text,
  ADD COLUMN IF NOT EXISTS during_text text,
  ADD COLUMN IF NOT EXISTS common_text text,
  ADD COLUMN IF NOT EXISTS bilingual_data jsonb DEFAULT '{}'::jsonb;

-- 3. Seed default common certificate text in system_settings if not exists
INSERT INTO public.system_settings (key, value)
VALUES ('certificate_common_text', '""'::jsonb)
ON CONFLICT (key) DO NOTHING;

-- 4. Ensure students can update their own hindi_name in profiles
DROP POLICY IF EXISTS "students update own hindi_name" ON public.profiles;
-- The existing policy "Users can update their own profile" already allows auth.uid() = id,
-- but let's make sure it's explicitly granted.
GRANT SELECT, UPDATE(hindi_name) ON public.profiles TO authenticated;


-- >>> FILE: 20260915130000_add_redirect_url_to_events.sql
-- Migration: Add redirect_url column to library_events table
-- Run this in Supabase SQL Editor: https://supabase.com/dashboard/project/_/sql

ALTER TABLE public.library_events
ADD COLUMN IF NOT EXISTS redirect_url text;

-- Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20260915140000_add_unlock_at_to_certificates.sql
-- Migration: Add unlock_at column to issued_certificates for scheduled release
-- Run in Supabase SQL Editor: https://supabase.com/dashboard/project/_/sql

ALTER TABLE public.issued_certificates
ADD COLUMN IF NOT EXISTS unlock_at timestamp with time zone DEFAULT NULL;

-- Reload schema cache
NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20260915141000_admin_custom_reset_password.sql
-- Migration: Create SQL RPC for Admin Password Override
-- Enables admins to directly reset any student/user password in Auth.users
-- Run in Supabase SQL Editor: https://supabase.com/dashboard/project/_/sql

CREATE OR REPLACE FUNCTION public.admin_custom_reset_password(
  target_user_id uuid,
  new_password text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions, auth
AS $$
DECLARE
  caller_role text;
BEGIN
  -- 1. Ensure caller is authenticated
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized: User not authenticated';
  END IF;

  -- 2. Verify caller has admin role in profiles
  SELECT role INTO caller_role FROM public.profiles WHERE id = auth.uid();
  IF caller_role IS NULL OR caller_role != 'admin' THEN
    RAISE EXCEPTION 'Forbidden: Only administrators can reset user passwords';
  END IF;

  -- 3. Validate password length
  IF new_password IS NULL OR length(trim(new_password)) < 6 THEN
    RAISE EXCEPTION 'Password must be at least 6 characters long';
  END IF;

  -- 4. Update encrypted password in auth.users using bcrypt
  UPDATE auth.users
  SET encrypted_password = extensions.crypt(trim(new_password), extensions.gen_salt('bf')),
      updated_at = now()
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found in auth.users';
  END IF;

  RETURN jsonb_build_object('success', true, 'user_id', target_user_id);
END;
$$;

-- Grant execution to authenticated users (internal check enforces admin role)
GRANT EXECUTE ON FUNCTION public.admin_custom_reset_password(uuid, text) TO authenticated;


-- >>> FILE: 20260915150000_notification_email_collection.sql
-- One notification address per profile. Existing users remain unconfirmed so
-- the application can collect/confirm it on their next successful login.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS notification_email text,
  ADD COLUMN IF NOT EXISTS notification_email_confirmed_at timestamptz;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_notification_email_format;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_notification_email_format
  CHECK (
    notification_email IS NULL
    OR notification_email ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
  );

-- New self-registered users already provide an email during registration, so
-- do not show them the returning-user collection prompt.
CREATE OR REPLACE FUNCTION public.set_notification_email_for_new_profile()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.notification_email IS NULL
     AND NEW.email IS NOT NULL
     AND NEW.email !~* '@(kvschool\.in|internal|dummy|example\.com)$' THEN
    NEW.notification_email := lower(trim(NEW.email));
    NEW.notification_email_confirmed_at := COALESCE(NEW.notification_email_confirmed_at, now());
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS set_notification_email_for_new_profile ON public.profiles;
CREATE TRIGGER set_notification_email_for_new_profile
  BEFORE INSERT ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_notification_email_for_new_profile();


-- >>> FILE: 20260915152000_password_reset_mail_delivery.sql
-- Rate-limit the public recovery endpoint without storing recovery links or
-- email content. Edge Functions access this table with the service role.
CREATE TABLE IF NOT EXISTS public.password_reset_delivery_limits (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  last_requested_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.password_reset_delivery_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.password_reset_delivery_limits FROM anon, authenticated;
GRANT ALL ON TABLE public.password_reset_delivery_limits TO service_role;


-- >>> FILE: 20260915154000_admin_email_campaigns.sql
CREATE TABLE IF NOT EXISTS public.email_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sent_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  preset text NOT NULL,
  subject text NOT NULL,
  recipient_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.email_campaigns ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.email_campaigns TO authenticated;
GRANT ALL ON public.email_campaigns TO service_role;

DROP POLICY IF EXISTS "staff manage email campaigns" ON public.email_campaigns;
DROP POLICY IF EXISTS "staff view email campaigns" ON public.email_campaigns;

CREATE POLICY "staff manage email campaigns" ON public.email_campaigns FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid()))
  WITH CHECK (public.is_staff_or_admin(auth.uid()));


-- >>> FILE: 20260916000000_live_quiz_league_scheduling.sql
-- Migration: Scheduled Live Quiz League System (Quizizz-Style)
-- Adds scheduling, target class, gamification rules, and pre-registration table

-- 1. Extend quiz_sessions with league and scheduling columns
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS scheduled_start_at timestamptz;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS league_name text;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS target_class text DEFAULT 'all';
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS time_per_question int DEFAULT 30;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS speed_bonus boolean DEFAULT true;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS streak_bonus boolean DEFAULT true;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS auto_start boolean DEFAULT true;
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS is_league boolean DEFAULT false;

-- Update status check constraint to include 'scheduled'
ALTER TABLE public.quiz_sessions DROP CONSTRAINT IF EXISTS quiz_sessions_status_check;
ALTER TABLE public.quiz_sessions ADD CONSTRAINT quiz_sessions_status_check 
  CHECK (status IN ('waiting', 'in_progress', 'completed', 'active', 'finished', 'scheduled'));

-- 2. Create quiz_league_registrations table for student pre-registration
CREATE TABLE IF NOT EXISTS public.quiz_league_registrations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid REFERENCES public.quiz_sessions(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  registered_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT quiz_league_registrations_unique_user UNIQUE (session_id, user_id)
);

-- 3. Row Level Security for quiz_league_registrations
ALTER TABLE public.quiz_league_registrations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view registrations" ON public.quiz_league_registrations;
CREATE POLICY "Anyone can view registrations"
  ON public.quiz_league_registrations FOR SELECT
  TO authenticated USING (true);

DROP POLICY IF EXISTS "Users can register themselves" ON public.quiz_league_registrations;
CREATE POLICY "Users can register themselves"
  ON public.quiz_league_registrations FOR INSERT
  TO authenticated WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can cancel their registration" ON public.quiz_league_registrations;
CREATE POLICY "Users can cancel their registration"
  ON public.quiz_league_registrations FOR DELETE
  TO authenticated USING (auth.uid() = user_id);

-- 4. Ensure realtime publication covers quiz_sessions and registrations
DO $$
BEGIN
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.quiz_sessions;
  EXCEPTION
    WHEN duplicate_object THEN NULL;
  END;
  BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.quiz_league_registrations;
  EXCEPTION
    WHEN duplicate_object THEN NULL;
  END;
END $$;


-- >>> FILE: 20260916120000_event_winners.sql
-- Migration: Create event_winners table for tracking event winners, physical certificate dates, and custom certificates
-- Run in Supabase SQL Editor: https://supabase.com/dashboard/project/_/sql

CREATE TABLE IF NOT EXISTS public.event_winners (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.library_events(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  position TEXT NOT NULL DEFAULT '1st', -- '1st', '2nd', '3rd', 'merit', 'participation', 'special'
  position_title TEXT NOT NULL DEFAULT 'First Position',
  position_title_hindi TEXT,
  collection_date DATE,
  collection_venue TEXT DEFAULT 'Central Library Counter',
  librarian_note TEXT DEFAULT 'Please collect your winner certificate and award trophy on the specified date.',
  certificate_id UUID REFERENCES public.issued_certificates(id) ON DELETE SET NULL,
  is_published BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
  published_at TIMESTAMP WITH TIME ZONE,
  acknowledged_user_ids JSONB DEFAULT '[]'::jsonb
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_event_winners_event_id ON public.event_winners(event_id);
CREATE INDEX IF NOT EXISTS idx_event_winners_user_id ON public.event_winners(user_id);
CREATE INDEX IF NOT EXISTS idx_event_winners_is_published ON public.event_winners(is_published);

-- Enable RLS
ALTER TABLE public.event_winners ENABLE ROW LEVEL SECURITY;

-- Policies
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE tablename = 'event_winners' AND policyname = 'Anyone can view published event winners'
  ) THEN
    CREATE POLICY "Anyone can view published event winners" ON public.event_winners
      FOR SELECT USING (is_published = true OR auth.role() = 'authenticated');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE tablename = 'event_winners' AND policyname = 'Admins can manage event winners'
  ) THEN
    CREATE POLICY "Admins can manage event winners" ON public.event_winners
      FOR ALL USING (
        EXISTS (
          SELECT 1 FROM public.profiles
          WHERE profiles.id = auth.uid() AND profiles.role IN ('admin', 'superadmin', 'librarian')
        )
      );
  END IF;
END $$;

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20260916130000_add_event_name_to_issued_certificates.sql
-- Migration: Add event_name column to issued_certificates table
ALTER TABLE public.issued_certificates
  ADD COLUMN IF NOT EXISTS event_name text;



-- >>> FILE: 20260917000000_community_post_scheduling.sql
﻿-- ============================================================================
-- COMMUNITY POST SCHEDULING SYSTEM
-- Enables authors and administrators to schedule posts, doubts, stories, polls
-- for future automated release.
-- ============================================================================

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS scheduled_for timestamptz DEFAULT NULL;

CREATE INDEX IF NOT EXISTS idx_posts_scheduled_for
  ON public.posts(scheduled_for);

-- Update RLS SELECT policy so future scheduled posts are hidden from general feed
-- until scheduled_for arrives, but always visible to the author and staff/admins.
DROP POLICY IF EXISTS "Anyone view posts" ON public.posts;
CREATE POLICY "Anyone view posts"
ON public.posts FOR SELECT TO authenticated
USING (
  scheduled_for IS NULL
  OR scheduled_for <= now()
  OR user_id = auth.uid()
  OR public.is_staff_or_admin(auth.uid())
);


-- >>> FILE: 20260918000000_fix_quiz_sessions_updated_at.sql
-- Migration: Fix quiz_sessions missing updated_at column and trigger
-- Fixes error: record "new" has no field "updated_at" on updating quiz_sessions

ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.quiz_sessions ADD COLUMN IF NOT EXISTS max_participants int DEFAULT NULL;

-- Ensure the trigger is safely attached to quiz_sessions
DROP TRIGGER IF EXISTS quiz_sessions_set_updated_at ON public.quiz_sessions;
CREATE TRIGGER quiz_sessions_set_updated_at 
  BEFORE UPDATE ON public.quiz_sessions 
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


-- >>> FILE: 20260919000000_whatsapp_community_reward.sql
﻿-- Migration: WhatsApp Community Link and One-time 250 Points Reward

-- 1. Add whatsapp_reward_claimed and whatsapp_joined_at columns to profiles
ALTER TABLE public.profiles 
  ADD COLUMN IF NOT EXISTS whatsapp_reward_claimed boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS whatsapp_joined_at timestamp with time zone;

-- 2. Create RPC function to securely grant 250 points once per user
CREATE OR REPLACE FUNCTION public.claim_whatsapp_community_reward()
RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_claimed boolean;
  v_reward integer := 250;
  v_current_points integer;
BEGIN
  -- Lock row and check if already claimed
  SELECT COALESCE(whatsapp_reward_claimed, false), COALESCE(points, 0)
  INTO v_claimed, v_current_points
  FROM public.profiles
  WHERE id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User profile not found';
  END IF;

  IF v_claimed THEN
    RAISE EXCEPTION 'WhatsApp Community 250 points reward has already been claimed';
  END IF;

  -- Update profile with 250 points and mark reward as claimed
  UPDATE public.profiles
  SET points = v_current_points + v_reward,
      whatsapp_reward_claimed = true,
      whatsapp_joined_at = NOW(),
      updated_at = NOW()
  WHERE id = auth.uid();

  -- Send notification to user
  INSERT INTO public.notifications (
    target_user_id,
    sent_by,
    title,
    message,
    type,
    is_read
  ) VALUES (
    auth.uid(),
    auth.uid(),
    '🎉 250 XP WhatsApp Bonus Claimed!',
    'Thank you for joining the PM SHRI KV Sulur WhatsApp Community! 250 bonus points have been added to your profile.',
    'points',
    false
  );

  RETURN v_reward;
END;
$$;

-- 3. Grant execute permission on the RPC function to authenticated users
GRANT EXECUTE ON FUNCTION public.claim_whatsapp_community_reward() TO authenticated;


-- >>> FILE: 20260920000000_ui_reform_challenges.sql
-- Create UI Reform & Redesign Campaigns table
CREATE TABLE IF NOT EXISTS public.ui_reform_campaigns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL DEFAULT 'UI Reform & App Redesign Challenge',
    description TEXT NOT NULL DEFAULT 'Share your design concepts, layout ideas, and UX reforms for KV Sulur DLMS. Earn reward points and see your ideas built into the system!',
    theme TEXT NOT NULL DEFAULT 'Reinventing the Student Library Experience',
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN DEFAULT true,
    status TEXT NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'active', 'ended')),
    reward_points INTEGER DEFAULT 150,
    rules TEXT DEFAULT '1. Suggestions must be constructive and feasible.\n2. Include which screen or flow you are improving.\n3. Mockups, sketches, or wireframe links will receive bonus points.\n4. Original ideas only.',
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Create UI Reform Submissions table
CREATE TABLE IF NOT EXISTS public.ui_reform_submissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    campaign_id UUID REFERENCES public.ui_reform_campaigns(id) ON DELETE CASCADE NOT NULL,
    student_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    screen_name TEXT NOT NULL,
    title TEXT NOT NULL,
    problem_statement TEXT NOT NULL,
    proposed_solution TEXT NOT NULL,
    mockup_url TEXT,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'shortlisted', 'winner', 'implemented', 'rejected')),
    admin_feedback TEXT,
    points_awarded INTEGER DEFAULT 0,
    upvotes INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Enable Row Level Security
ALTER TABLE public.ui_reform_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ui_reform_submissions ENABLE ROW LEVEL SECURITY;

-- Campaigns Policies
DROP POLICY IF EXISTS "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns;
CREATE POLICY "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns
    FOR ALL TO authenticated USING (
        EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
    );

DROP POLICY IF EXISTS "All authenticated users can view ui_reform_campaigns" ON public.ui_reform_campaigns;
CREATE POLICY "All authenticated users can view ui_reform_campaigns" ON public.ui_reform_campaigns
    FOR SELECT TO authenticated USING (true);

-- Submissions Policies
DROP POLICY IF EXISTS "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions;
CREATE POLICY "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions
    FOR ALL TO authenticated USING (
        EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
    );

DROP POLICY IF EXISTS "Students can view own or reviewed submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can view own or reviewed submissions" ON public.ui_reform_submissions
    FOR SELECT TO authenticated USING (
        student_id = auth.uid() OR status IN ('shortlisted', 'winner', 'implemented', 'reviewed')
    );

DROP POLICY IF EXISTS "Students can submit ui_reform_submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can submit ui_reform_submissions" ON public.ui_reform_submissions
    FOR INSERT TO authenticated WITH CHECK (
        student_id = auth.uid()
    );

DROP POLICY IF EXISTS "Students can update own pending submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can update own pending submissions" ON public.ui_reform_submissions
    FOR UPDATE TO authenticated USING (
        student_id = auth.uid() AND status = 'pending'
    );


-- >>> FILE: 20260920000100_limit_study_points_daily.sql
-- Cap Study Tracker rewards at 100 XP per student each calendar day.
-- The profile row lock makes the cap safe when more than one session completes at once.
CREATE OR REPLACE FUNCTION public.complete_study_session(
  p_session_id uuid,
  p_duration_seconds integer,
  p_material_id uuid DEFAULT NULL,
  p_material_title text DEFAULT NULL,
  p_notes text DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_points integer;
  v_type text;
  v_ended_at timestamptz;
  v_today_points integer;
  v_daily_cap constant integer := 100;
BEGIN
  SELECT session_type, ended_at
  INTO v_type, v_ended_at
  FROM public.study_sessions
  WHERE id = p_session_id AND user_id = auth.uid();

  IF v_type IS NULL THEN
    RAISE EXCEPTION 'Session not found';
  END IF;

  -- A completed session must never award points more than once.
  IF v_ended_at IS NOT NULL THEN
    RETURN 0;
  END IF;

  -- Serialise completions for this student before calculating today's balance.
  PERFORM 1 FROM public.profiles WHERE id = auth.uid() FOR UPDATE;

  v_points := CASE
    WHEN v_type = 'break' THEN 0
    ELSE LEAST(FLOOR(GREATEST(p_duration_seconds, 0) / 600.0)::int * 2, 30)
  END;

  SELECT COALESCE(SUM(points_earned), 0)::integer
  INTO v_today_points
  FROM public.study_sessions
  WHERE user_id = auth.uid()
    AND session_type <> 'break'
    AND ended_at IS NOT NULL
    AND ended_at::date = CURRENT_DATE;

  v_points := GREATEST(LEAST(v_points, v_daily_cap - v_today_points), 0);

  UPDATE public.study_sessions
  SET duration_seconds = GREATEST(p_duration_seconds, 0),
      material_id = COALESCE(p_material_id, material_id),
      material_title = COALESCE(p_material_title, material_title),
      notes = COALESCE(p_notes, notes),
      points_earned = v_points,
      ended_at = now()
  WHERE id = p_session_id AND user_id = auth.uid();

  IF v_points > 0 THEN
    UPDATE public.profiles
    SET points = COALESCE(points, 0) + v_points
    WHERE id = auth.uid();
  END IF;

  RETURN v_points;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.complete_study_session(uuid, integer, uuid, text, text) TO authenticated;


-- >>> FILE: 20260920000200_harden_password_recovery.sql
-- Keep only one unresolved password-reset ticket per account. Existing duplicate
-- tickets (and their message threads) are removed; the oldest ticket is retained.
WITH ranked_reset_tickets AS (
  SELECT id,
         row_number() OVER (
           PARTITION BY lower(trim(admission_number))
           ORDER BY created_at ASC, id ASC
         ) AS row_number
  FROM public.support_tickets
  WHERE status IN ('open', 'in_progress')
    AND (
      lower(coalesce(category, '')) = 'password'
      OR lower(coalesce(subject, '')) LIKE '%password reset%'
      OR lower(coalesce(subject, '')) LIKE '%reset password%'
    )
)
DELETE FROM public.support_tickets
WHERE id IN (SELECT id FROM ranked_reset_tickets WHERE row_number > 1);

CREATE INDEX IF NOT EXISTS idx_support_tickets_open_password_reset
  ON public.support_tickets (lower(trim(admission_number)), created_at DESC)
  WHERE status IN ('open', 'in_progress');

-- Return an existing open reset ticket instead of creating another one.
CREATE OR REPLACE FUNCTION public.submit_public_support_ticket(
  p_admission text, p_full_name text, p_email text, p_student_class text, p_role text,
  p_category text, p_priority text, p_subject text, p_description text)
RETURNS TABLE(id uuid, ticket_number text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_user uuid;
  v_id uuid;
  v_no text;
  v_is_reset boolean;
BEGIN
  IF COALESCE(trim(p_admission), '') = '' OR COALESCE(trim(p_subject), '') = '' THEN
    RAISE EXCEPTION 'Admission number and subject are required';
  END IF;

  v_is_reset := lower(coalesce(p_subject, '')) LIKE '%password reset%'
    OR lower(coalesce(p_subject, '')) LIKE '%reset password%';

  IF v_is_reset THEN
    SELECT t.id, t.ticket_number INTO v_id, v_no
    FROM public.support_tickets t
    WHERE lower(trim(t.admission_number)) = lower(trim(p_admission))
      AND t.status IN ('open', 'in_progress')
      AND (
        lower(coalesce(t.category, '')) = 'password'
        OR lower(coalesce(t.subject, '')) LIKE '%password reset%'
        OR lower(coalesce(t.subject, '')) LIKE '%reset password%'
      )
    ORDER BY t.created_at ASC
    LIMIT 1;
    IF v_id IS NOT NULL THEN
      RETURN QUERY SELECT v_id, v_no;
      RETURN;
    END IF;
  END IF;

  SELECT p.id INTO v_user FROM public.profiles p WHERE p.admission_number = trim(p_admission) LIMIT 1;
  INSERT INTO public.support_tickets (
    user_id, admission_number, full_name, email, student_class, role,
    category, subject, description, priority, status
  ) VALUES (
    v_user, trim(p_admission), left(p_full_name, 120), nullif(left(p_email, 255), ''), p_student_class, p_role,
    p_category, left(p_subject, 150), left(p_description, 2000), COALESCE(p_priority, 'medium'), 'open'
  ) RETURNING support_tickets.id, support_tickets.ticket_number INTO v_id, v_no;

  RETURN QUERY SELECT v_id, v_no;
END;
$$;

-- Do not inherit known placeholder/school-system mailboxes as notification addresses.
CREATE OR REPLACE FUNCTION public.set_notification_email_for_new_profile()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.notification_email IS NULL
     AND NEW.email IS NOT NULL
     AND NEW.email !~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$' THEN
    NEW.notification_email := lower(trim(NEW.email));
    NEW.notification_email_confirmed_at := COALESCE(NEW.notification_email_confirmed_at, now());
  END IF;
  RETURN NEW;
END;
$$;

-- Recovery lookup should recognise a real notification address and report any
-- known placeholder mailbox as unusable.
CREATE OR REPLACE FUNCTION public.get_account_recovery_options(identifier text)
RETURNS TABLE(
  user_id uuid, auth_email text, first_name text, last_name text, role text,
  student_class text, admission_number text, has_personal_email boolean,
  masked_email text, is_dummy_email boolean
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_rec record;
  v_target_email text;
  v_is_dummy boolean;
  v_masked text;
BEGIN
  IF identifier IS NULL OR trim(identifier) = '' THEN RETURN; END IF;
  SELECT p.id, u.email AS auth_email, p.email AS profile_email, p.notification_email,
         p.first_name, p.last_name, p.role, p.student_class, p.admission_number
  INTO v_rec
  FROM public.profiles p JOIN auth.users u ON u.id = p.id
  WHERE lower(trim(p.email)) = lower(trim(identifier))
     OR lower(trim(p.notification_email)) = lower(trim(identifier))
     OR lower(trim(u.email)) = lower(trim(identifier))
     OR lower(trim(p.username)) = lower(trim(identifier))
     OR trim(p.phone) = trim(identifier)
     OR trim(p.admission_number) = trim(identifier)
  LIMIT 1;
  IF NOT FOUND THEN RETURN; END IF;

  v_is_dummy := coalesce(v_rec.auth_email, '') ~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$';
  -- Gmail is preferred, then any other non-placeholder address.
  SELECT candidate INTO v_target_email
  FROM unnest(ARRAY[v_rec.notification_email, v_rec.profile_email, v_rec.auth_email]) AS candidate
  WHERE candidate ~* '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
    AND candidate !~* '@(kvschool\.in|kvsulur\.com|kvschennairo\.in|kvsulur\.in|internal|dummy|example\.com)$'
  ORDER BY CASE WHEN candidate ~* '@gmail\.com$' THEN 0 ELSE 1 END
  LIMIT 1;

  IF v_target_email IS NOT NULL THEN
    v_masked := left(split_part(v_target_email, '@', 1), 1) || '***@' || split_part(v_target_email, '@', 2);
  END IF;
  RETURN QUERY SELECT v_rec.id, v_rec.auth_email, v_rec.first_name, v_rec.last_name,
    v_rec.role, v_rec.student_class, v_rec.admission_number, (v_target_email IS NOT NULL), v_masked, v_is_dummy;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_account_recovery_options(text) TO anon, authenticated;


-- >>> FILE: 20260920100000_community_comment_reports.sql
-- Add comment_id to community_reports to support reporting post replies/comments
ALTER TABLE public.community_reports ADD COLUMN IF NOT EXISTS comment_id uuid REFERENCES public.post_comments(id) ON DELETE CASCADE;

-- Ensure RLS allows inserting comment_id
DROP POLICY IF EXISTS "Users can report posts" ON public.community_reports;
DROP POLICY IF EXISTS "Users can report content" ON public.community_reports;

CREATE POLICY "Users can report content" ON public.community_reports
  FOR INSERT TO authenticated
  WITH CHECK (reporter_id = auth.uid());


-- >>> FILE: 20260923000000_order_class_league_by_avg_points.sql
-- Update get_class_league_v2 to order by average points descending (column 4) instead of total points (column 2)
-- Secondary sort is total points descending (column 2) to break ties cleanly.

CREATE OR REPLACE FUNCTION public.get_class_league_v2(p_period text DEFAULT 'lifetime')
RETURNS TABLE(student_class text, total_points bigint, student_count bigint, avg_points numeric)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_since timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  v_since := date_trunc('month', now());
  
  IF p_period = 'monthly' THEN
    RETURN QUERY
      SELECT 
        p.student_class, 
        SUM(GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)))::bigint, 
        COUNT(*)::bigint,
        ROUND(SUM(GREATEST(COALESCE(p.monthly_points, 0), COALESCE(pp.pts, 0)))::numeric / GREATEST(COUNT(*), 1), 1)
      FROM public.profiles p
      LEFT JOIN public.get_period_points(v_since) pp ON pp.user_id = p.id
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 4 DESC, 2 DESC;
  ELSE
    RETURN QUERY
      SELECT 
        p.student_class, 
        COALESCE(SUM(p.points), 0)::bigint, 
        COUNT(*)::bigint,
        ROUND(COALESCE(SUM(p.points), 0)::numeric / GREATEST(COUNT(*), 1), 1)
      FROM public.profiles p
      WHERE p.role = 'student' AND COALESCE(p.student_class,'') <> ''
      GROUP BY p.student_class
      ORDER BY 4 DESC, 2 DESC;
  END IF;
END; $$;

REVOKE ALL ON FUNCTION public.get_class_league_v2(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_class_league_v2(text) TO authenticated;


-- >>> FILE: 20260923120000_review_text_required_and_game_content.sql
-- ============================================================
-- 1. Enforce review_text is required for review points
--    The DB trigger now only awards points if review_text is 
--    non-null AND has at least 20 characters after trimming.
-- ============================================================
CREATE OR REPLACE FUNCTION public.award_review_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pts integer := 15;
BEGIN
  -- Only award points if the student wrote an actual text review
  IF NEW.review_text IS NULL OR length(trim(NEW.review_text)) < 20 THEN
    RETURN NEW; -- no points for star-only reviews
  END IF;

  BEGIN
    SELECT COALESCE((value #>> '{}')::integer, (value)::text::integer, 15)
    INTO v_pts FROM public.system_settings WHERE key = 'points_per_review';
  EXCEPTION WHEN OTHERS THEN
    v_pts := 15;
  END;
  v_pts := COALESCE(v_pts, 15);

  IF v_pts > 0 THEN
    UPDATE public.profiles
    SET points = COALESCE(points, 0) + v_pts
    WHERE id = NEW.user_id;
    PERFORM public.notify_user(
      NEW.user_id,
      'Review points awarded',
      format('Thanks for your written book review! +%s XP added.', v_pts),
      'points'
    );
  END IF;
  RETURN NEW;
END;
$$;

-- Re-attach the trigger (it already exists but we replaced the function)
DROP TRIGGER IF EXISTS trg_award_review_points ON public.book_reviews;
CREATE TRIGGER trg_award_review_points
  AFTER INSERT ON public.book_reviews
  FOR EACH ROW
  EXECUTE FUNCTION public.award_review_points();


-- ============================================================
-- 2. Seed new riddle game content
-- ============================================================
INSERT INTO public.game_content (game_key, kind, value, hint, extra) VALUES
  ('riddle-rounds','riddle','I hold hundreds of stories without saying a single word, and you must return me or face a fine. What am I?','You borrow me','{"answer":"Library Book"}'),
  ('riddle-rounds','riddle','I have a spine, but I cannot feel pain. I have chapters, but no house. What am I?','A work of fiction','{"answer":"Novel"}'),
  ('riddle-rounds','riddle','I am the first page that tells you the title, the author and the year. What am I?','Front of the book','{"answer":"Title Page"}'),
  ('riddle-rounds','riddle','I list every topic in a book from A to Z at the very back. What am I?','Alphabetical list','{"answer":"Index"}'),
  ('riddle-rounds','riddle','I come before chapter one and set the scene. Authors write me to welcome readers. What am I?','Introduction of a book','{"answer":"Prologue"}'),
  ('riddle-rounds','riddle','I am the force that pulls you to the ground and keeps planets in orbit. What am I?','Newton discovered me','{"answer":"Gravity"}'),
  ('riddle-rounds','riddle','I am made of hydrogen and oxygen. Every living thing needs me. What am I?','H₂O','{"answer":"Water"}'),
  ('riddle-rounds','riddle','Plants make their food using me, water, and sunlight. What process am I?','Green leaves do this','{"answer":"Photosynthesis"}'),
  ('riddle-rounds','riddle','I am the smallest unit of life. Every living organism is made of me. What am I?','Seen under a microscope','{"answer":"Cell"}'),
  ('riddle-rounds','riddle','What has hands but cannot clap?','It tells the time','{"answer":"Clock"}'),
  ('riddle-rounds','riddle','What can you catch but not throw?','You sneeze when you have it','{"answer":"Cold"}'),
  ('riddle-rounds','riddle','I have a head and a tail but no body. What am I?','Currency','{"answer":"Coin"}'),
  ('riddle-rounds','riddle','The more you share me, the more I grow. What am I?','Gained from books','{"answer":"Knowledge"}'),
  ('riddle-rounds','riddle','I run all day and never walk. I have a mouth but never talk. What am I?','Flows to the ocean','{"answer":"River"}'),
  ('riddle-rounds','riddle','What word becomes shorter when you add two letters to it?','Think about the word itself','{"answer":"Short"}'),
  ('riddle-rounds','riddle','What invention lets you look right through a wall?','Found in buildings','{"answer":"Window"}'),
  ('riddle-rounds','riddle','I orbit the Earth, reflect sunlight at night, and cause the tides. What am I?','Earth natural satellite','{"answer":"Moon"}'),
  ('riddle-rounds','riddle','What has an eye but cannot see?','Used for sewing','{"answer":"Needle"}')
ON CONFLICT DO NOTHING;


-- ============================================================
-- 3. Seed literary places content
-- ============================================================
INSERT INTO public.game_content (game_key, kind, value, hint, extra) VALUES
  ('literary-places','place','Hogwarts','School of witchcraft and wizardry','{"answer":"Harry Potter"}'),
  ('literary-places','place','Malgudi','A fictional South Indian town','{"answer":"R. K. Narayan"}'),
  ('literary-places','place','Neverland','Where children never grow old','{"answer":"Peter Pan"}'),
  ('literary-places','place','Wonderland','Down the rabbit hole','{"answer":"Alice in Wonderland"}'),
  ('literary-places','place','Narnia','Through the wardrobe','{"answer":"C.S. Lewis"}'),
  ('literary-places','place','Middle-earth','Home of hobbits and elves','{"answer":"J.R.R. Tolkien"}'),
  ('literary-places','place','Hastinapur','Kingdom of the Pandavas','{"answer":"Mahabharata"}'),
  ('literary-places','place','Lanka','Kingdom of Ravana','{"answer":"Ramayana"}'),
  ('literary-places','place','Oceania','A dystopian state','{"answer":"George Orwell"}'),
  ('literary-places','place','Treasure Island','Where pirates hide their gold','{"answer":"Robert Louis Stevenson"}'),
  ('literary-places','place','Lilliput','Land of tiny people','{"answer":"Jonathan Swift"}'),
  ('literary-places','place','Baker Street','221B is the famous address','{"answer":"Sherlock Holmes"}'),
  ('literary-places','place','Verona','City of star-crossed lovers','{"answer":"Romeo and Juliet"}'),
  ('literary-places','place','Transylvania','Home of the famous vampire','{"answer":"Dracula"}'),
  ('literary-places','place','Pemberley','Mr. Darcy''s estate','{"answer":"Jane Austen"}')
ON CONFLICT DO NOTHING;


-- ============================================================
-- 4. Seed word content for various games
-- ============================================================
INSERT INTO public.game_content (game_key, kind, value, hint, extra) VALUES
  ('reading-wordle','word','FABLE','A short moral story','{}'),
  ('reading-wordle','word','GENRE','Category of books','{}'),
  ('reading-wordle','word','PROSE','Non-verse writing','{}'),
  ('reading-wordle','word','THEME','Central idea of a story','{}'),
  ('reading-wordle','word','VERSE','Poetic lines','{}'),
  ('reading-wordle','word','IRONY','Saying the opposite of what you mean','{}'),
  ('reading-wordle','word','SIMILE','Comparison using like or as','{}'),
  ('reading-wordle','word','ATLAS','Book of maps','{}'),
  ('reading-wordle','word','DRAFT','Early version of writing','{}'),
  ('reading-wordle','word','QUOTE','Exact words from a text','{}'),
  ('word-scramble','word','ALLEGORY','A story with a hidden meaning','{}'  ),
  ('word-scramble','word','PROLOGUE','Introduction before chapter one','{}'),
  ('word-scramble','word','EPILOGUE','Closing section of a book','{}'),
  ('word-scramble','word','NARRATIVE','A story or account','{}'),
  ('word-scramble','word','BIOGRAPHY','Life story of a real person','{}'),
  ('word-scramble','word','ANTHOLOGY','Collection of literary works','{}'),
  ('word-scramble','word','SUSPENSE','Excited uncertainty in a story','{}'),
  ('word-scramble','word','CONFLICT','Struggle between opposing forces','{}'),
  ('word-search','word','NOVEL','Long work of fiction','{}'),
  ('word-search','word','POEM','Verse composition','{}'),
  ('word-search','word','SHELF','Where books rest','{}'),
  ('word-search','word','AUTHOR','Writer of a book','{}'),
  ('word-search','word','INDEX','Alphabetical list at back','{}'),
  ('word-search','word','STORY','Narrative account','{}'),
  ('word-search','word','FABLE','Short moral tale','{}'),
  ('word-search','word','GENRE','Book category','{}'),
  ('word-search','word','ATLAS','Book of maps','{}'),
  ('word-search','word','THEME','Central idea','{}'),
  ('word-search','word','IRONY','Saying opposite','{}'),
  ('spell-bee','word','RHYTHM','Repeated pattern in music or verse','{}'),
  ('spell-bee','word','CATALOGUE','Complete list of items','{}'),
  ('spell-bee','word','LITERATURE','Written works of lasting value','{}'),
  ('spell-bee','word','OCCASION','A particular event or time','{}'),
  ('spell-bee','word','NECESSARY','Essential; required','{}'),
  ('spell-bee','word','BEAUTIFUL','Pleasing to the senses','{}'),
  ('spell-bee','word','EXAGGERATE','To overstate something','{}'),
  ('spell-bee','word','PRIVILEGE','A special right or advantage','{}'),
  ('spell-bee','word','PHILOSOPHY','Study of fundamental questions','{}'),
  ('spell-bee','word','VOCABULARY','All the words a person knows','{}')
ON CONFLICT DO NOTHING;


-- >>> FILE: 20260923130000_deduplicate_notifications.sql
-- ====================================================================
-- Notification Deduplication Migration
-- Prevents duplicate notification spam for post likes, comments, etc.
-- ====================================================================

CREATE OR REPLACE FUNCTION public.notify_user(_user_id uuid, _title text, _message text, _type text DEFAULT 'info')
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF _user_id IS NULL THEN RETURN; END IF;

  -- Server-side deduplication: if identical notification sent to this user in the last 15 seconds, skip duplicate
  IF EXISTS (
    SELECT 1 FROM public.notifications 
    WHERE target_user_id = _user_id 
      AND title = _title 
      AND message = _message 
      AND created_at > (now() - interval '15 seconds')
  ) THEN
    RETURN;
  END IF;

  INSERT INTO public.notifications (title, message, type, target_user_id, sent_by, is_read)
  VALUES (_title, _message, COALESCE(_type,'info'), _user_id, NULL, false);
END; $$;

REVOKE EXECUTE ON FUNCTION public.notify_user(uuid, text, text, text) FROM anon, authenticated;


-- >>> FILE: 20260924000000_cache_memory_and_index_tuning.sql
-- ==============================================================================
-- DATABASE CACHE MEMORY OPTIMIZATION & SEAMLESS QUERY PERFORMANCE
-- Migration: 20260924000000_cache_memory_and_index_tuning.sql
-- ==============================================================================

-- 1. Enable pg_trgm for ultra-fast, index-backed substring and title searches.
-- This stops PostgreSQL from running full-table sequential scans into shared_buffers
-- during user search queries.
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- 2. Trigram GIN Indexes on Books for zero-cache-thrashing text search
CREATE INDEX IF NOT EXISTS idx_books_title_trgm 
ON public.books USING gin (title gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_books_author_trgm 
ON public.books USING gin (author gin_trgm_ops);

-- 3. Partial Indexes (Minimal Cache Footprint)
-- Partial indexes only store active rows, reducing index size in RAM cache by up to 90%.

-- Available books partial index (used heavily on Catalog 'Available Now' filter)
CREATE INDEX IF NOT EXISTS idx_books_available_copies_partial
ON public.books (category, created_at DESC)
WHERE available_copies > 0;

-- Pending reservations partial index (avoids caching closed/cancelled reservations)
CREATE INDEX IF NOT EXISTS idx_book_reservations_pending_partial
ON public.book_reservations (user_id, book_id, created_at)
WHERE status = 'pending';

-- Active book issues partial index (avoids caching historic returned book records)
CREATE INDEX IF NOT EXISTS idx_book_issues_active_issued_partial
ON public.book_issues (user_id, book_id, due_date)
WHERE status = 'issued';

-- Unread notifications partial index
CREATE INDEX IF NOT EXISTS idx_notifications_unread_partial
ON public.notifications (target_user_id, created_at DESC)
WHERE is_read = false;

-- 4. Autovacuum Tuning for Churn-Heavy Tables
-- Prevents dead tuples from staying in shared_buffers RAM and bloating buffer cache.
ALTER TABLE public.login_streaks SET (
  autovacuum_vacuum_scale_factor = 0.05,
  autovacuum_vacuum_cost_limit = 1000
);

ALTER TABLE public.notifications SET (
  autovacuum_vacuum_scale_factor = 0.05,
  autovacuum_vacuum_cost_limit = 1000
);

ALTER TABLE public.book_issues SET (
  autovacuum_vacuum_scale_factor = 0.05,
  autovacuum_vacuum_cost_limit = 1000
);

-- 5. Diagnostic View: Inspect Database Cache Usage (Shared Buffers)
-- Run this view anytime to verify what tables and indexes are consuming RAM cache.
CREATE OR REPLACE VIEW public.vw_db_cache_summary AS
SELECT
  schemaname || '.' || relname AS table_name,
  pg_size_pretty(pg_total_relation_size(relid)) AS total_disk_size,
  n_live_tup AS active_rows,
  n_dead_tup AS dead_rows,
  ROUND(100.0 * n_dead_tup / NULLIF(n_live_tup + n_dead_tup, 0), 2) AS dead_row_pct
FROM pg_stat_user_tables
ORDER BY pg_total_relation_size(relid) DESC;

COMMENT ON VIEW public.vw_db_cache_summary IS 'Inspect table sizes and bloat affecting database buffer cache memory';


-- >>> FILE: 20260925000000_insert_new_interactive_games.sql
-- Insert new interactive games
INSERT INTO public.games (key, name, description, icon_name, category, points_per_win, max_points_per_day, daily_play_limit, sort_order) VALUES
  ('emoji-book-riddle', 'Emoji Book Riddle', 'Decode famous book titles and literary classics from playful emoji sequences.', 'Sparkles', 'puzzle', 12, 36, 4, 18),
  ('quote-guesser', 'Quote Detective', 'Identify which famous book or legendary author spoke memorable quotes.', 'Trophy', 'trivia', 15, 45, 4, 19),
  ('genre-detective', 'Genre Sorting Rush', 'Rapidly categorize incoming library books into the right shelves and genres.', 'Layers', 'speed', 12, 36, 5, 20),
  ('spine-stacker', 'Book Shelf Stacker', 'Precision timing arcade game to stack books into a towering library pile.', 'Gamepad2', 'reflex', 15, 45, 5, 21),
  ('book-2048', 'Reader''s 2048', 'Merge matching literary steps: Letter → Word → Page → Chapter → Masterpiece!', 'Grid2x2', 'puzzle', 20, 40, 3, 22),
  ('story-sequence', 'Story Chrono', 'Rearrange scrambled plot milestones of beloved tales into the correct chronological order.', 'Shuffle', 'puzzle', 15, 30, 3, 23),
  ('character-clash', 'Character Pair-Up', 'Connect legendary literary characters with their partners, sidekicks, and rivals.', 'Users', 'memory', 10, 40, 5, 24)
ON CONFLICT (key) DO UPDATE SET
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  icon_name = EXCLUDED.icon_name,
  category = EXCLUDED.category,
  points_per_win = EXCLUDED.points_per_win,
  max_points_per_day = EXCLUDED.max_points_per_day,
  daily_play_limit = EXCLUDED.daily_play_limit,
  sort_order = EXCLUDED.sort_order;


-- >>> FILE: 20260925010000_ensure_user_feedback_columns.sql
-- Ensure user_feedback table has all required columns including updated_at,
-- feedback_text, description, and message to prevent schema cache errors
-- and PL/pgSQL "record 'new' has no field 'updated_at'" errors.

-- 1. Ensure updated_at column exists BEFORE any updates or triggers fire
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

-- 2. Ensure all text and metadata columns exist
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS description text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS feedback_text text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS message text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS full_name text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS email text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS reference_id text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS area text;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS urgency text DEFAULT 'low';
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS allow_follow_up boolean DEFAULT true;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS rating integer DEFAULT 5;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS subject text DEFAULT '';

-- 3. Relax NOT NULL constraints so inserts are resilient
DO $$
BEGIN
  ALTER TABLE public.user_feedback ALTER COLUMN description DROP NOT NULL;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

DO $$
BEGIN
  ALTER TABLE public.user_feedback ALTER COLUMN feedback_text DROP NOT NULL;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

DO $$
BEGIN
  ALTER TABLE public.user_feedback ALTER COLUMN full_name DROP NOT NULL;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

-- 4. Drop restrictive check constraints
ALTER TABLE public.user_feedback DROP CONSTRAINT IF EXISTS user_feedback_category_check;
ALTER TABLE public.user_feedback DROP CONSTRAINT IF EXISTS user_feedback_urgency_check;

-- 5. Safe updated_at trigger setup
DROP TRIGGER IF EXISTS user_feedback_set_updated_at ON public.user_feedback;
CREATE TRIGGER user_feedback_set_updated_at 
  BEFORE UPDATE ON public.user_feedback 
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 6. Synchronize description and feedback_text (now safe because updated_at exists)
UPDATE public.user_feedback SET feedback_text = description WHERE feedback_text IS NULL AND description IS NOT NULL;
UPDATE public.user_feedback SET description = feedback_text WHERE description IS NULL AND feedback_text IS NOT NULL;


-- >>> FILE: 20260928140000_get_total_books_issued_count.sql
﻿-- Define get_total_books_issued_count() RPC function
CREATE OR REPLACE FUNCTION public.get_total_books_issued_count()
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COUNT(*)::INTEGER FROM public.book_issues;
$$;

GRANT EXECUTE ON FUNCTION public.get_total_books_issued_count() TO anon, authenticated;


-- >>> FILE: 20261002110431_23fd2930-b5d4-4685-ae44-4727a4317167.sql
-- Anti-abuse: book reviews
CREATE OR REPLACE FUNCTION public.tg_validate_book_review()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_text text := btrim(coalesce(NEW.review_text,''));
  v_count int;
  v_words int;
  v_unique_words int;
BEGIN
  IF public.is_staff_or_admin(auth.uid()) AND auth.uid() IS DISTINCT FROM NEW.user_id THEN
    RETURN NEW;
  END IF;
  IF length(v_text) < 400 THEN
    RAISE EXCEPTION 'Review must be at least 400 characters long.';
  END IF;
  -- spam checks: repeated characters, too few distinct words
  IF v_text ~ '(.)\1{6,}' THEN
    RAISE EXCEPTION 'Review looks like spam (repeated characters). Please write genuine thoughts.';
  END IF;
  SELECT count(*), count(DISTINCT lower(w)) INTO v_words, v_unique_words
  FROM regexp_split_to_table(v_text, '\s+') w WHERE length(w) > 0;
  IF v_words < 60 OR v_unique_words < 35 OR v_unique_words::numeric / GREATEST(v_words,1) < 0.4 THEN
    RAISE EXCEPTION 'Review looks repetitive. Please write a genuine review in your own words.';
  END IF;
  -- no copy-pasting the same text across reviews
  IF EXISTS (SELECT 1 FROM public.book_reviews
             WHERE id IS DISTINCT FROM NEW.id
               AND lower(regexp_replace(review_text,'\s+','','g')) = lower(regexp_replace(v_text,'\s+','','g'))) THEN
    RAISE EXCEPTION 'This review text has already been used. Please write an original review.';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT count(*) INTO v_count FROM public.book_reviews
    WHERE user_id = NEW.user_id AND created_at >= date_trunc('day', now());
    IF v_count >= 2 THEN
      RAISE EXCEPTION 'You can post at most 2 book reviews per day. Try again tomorrow.';
    END IF;
  END IF;
  NEW.review_text := v_text;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_validate_book_review ON public.book_reviews;
CREATE TRIGGER trg_validate_book_review BEFORE INSERT OR UPDATE OF review_text ON public.book_reviews
FOR EACH ROW EXECUTE FUNCTION public.tg_validate_book_review();

-- Games: global 1000 XP/day cap + rapid-fire throttle
CREATE OR REPLACE FUNCTION public.record_game_play_v2(p_game_key text, p_score integer, p_is_win boolean, p_duration_seconds integer, p_session_id uuid DEFAULT NULL::uuid, p_client_nonce text DEFAULT NULL::text, p_answers jsonb DEFAULT NULL::jsonb, p_offline boolean DEFAULT false)
 RETURNS TABLE(points_awarded integer, plays_left integer, message text, verified boolean)
 LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  g record; s record;
  v_plays integer; v_today_pts integer; v_all_today integer; v_recent integer;
  v_pts integer := 0;
  v_win boolean := COALESCE(p_is_win,false);
  v_score integer := GREATEST(COALESCE(p_score,0),0);
  v_dur integer := GREATEST(COALESCE(p_duration_seconds,0),0);
  v_verified boolean := true;
  v_msg text := 'Play recorded.';
  a jsonb; v_expected text;
  c_daily_cap constant integer := 1000;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT * INTO g FROM public.games WHERE key = p_game_key;
  IF g IS NULL OR NOT g.is_enabled THEN
    RETURN QUERY SELECT 0, 0, 'This game is currently unavailable.', false; RETURN;
  END IF;
  IF p_client_nonce IS NOT NULL AND EXISTS (SELECT 1 FROM public.game_plays WHERE user_id = v_uid AND client_nonce = p_client_nonce) THEN
    RETURN QUERY SELECT 0, 0, 'This round was already submitted.', false; RETURN;
  END IF;
  IF p_session_id IS NOT NULL THEN
    SELECT * INTO s FROM public.game_sessions WHERE id = p_session_id AND user_id = v_uid;
    IF s IS NULL OR s.consumed_at IS NOT NULL OR s.game_key <> p_game_key THEN
      v_verified := false; v_win := false; v_msg := 'Round could not be verified.';
    ELSE
      UPDATE public.game_sessions SET consumed_at = now() WHERE id = p_session_id;
      v_dur := GREATEST(EXTRACT(EPOCH FROM (now() - s.started_at))::int, 0);
    END IF;
  ELSIF NOT p_offline THEN
    v_verified := false; v_win := false; v_msg := 'Round could not be verified.';
  END IF;
  IF v_verified AND v_dur < COALESCE(g.min_duration_seconds,5) THEN
    v_verified := false; v_win := false; v_msg := 'Round finished too quickly to count.';
  END IF;
  IF v_verified AND v_dur > 7200 THEN
    v_verified := false; v_win := false; v_msg := 'Round took too long to count.';
  END IF;
  IF v_score > COALESCE(g.max_score,100000) THEN
    v_verified := false; v_win := false; v_msg := 'Reported score is out of range.';
    v_score := LEAST(v_score, COALESCE(g.max_score,100000));
  END IF;
  -- Rapid-fire: more than 10 rounds in the last 5 minutes across all games is suspicious
  SELECT count(*) INTO v_recent FROM public.game_plays WHERE user_id = v_uid AND played_at > now() - interval '5 minutes';
  IF v_recent >= 10 THEN
    v_verified := false; v_win := false; v_msg := 'Too many rounds too quickly — slow down to earn points.';
  END IF;
  IF v_verified AND p_answers IS NOT NULL AND jsonb_typeof(p_answers) = 'array' THEN
    FOR a IN SELECT jsonb_array_elements(p_answers) LOOP
      SELECT COALESCE(NULLIF(extra->>'answer',''), value) INTO v_expected FROM public.game_content
      WHERE id = (a->>'id')::uuid AND game_key = p_game_key;
      IF v_expected IS NULL OR lower(regexp_replace(COALESCE(a->>'answer',''), '[^a-zA-Z0-9]', '', 'g'))
            <> lower(regexp_replace(v_expected, '[^a-zA-Z0-9]', '', 'g')) THEN
        v_verified := false; v_win := false; v_msg := 'Answers did not match the library content.'; EXIT;
      END IF;
    END LOOP;
  END IF;
  SELECT COUNT(*)::int, COALESCE(SUM(points_earned),0)::int INTO v_plays, v_today_pts
  FROM public.game_plays WHERE user_id = v_uid AND game_key = p_game_key AND played_at::date = CURRENT_DATE;
  SELECT COALESCE(SUM(points_earned),0)::int INTO v_all_today
  FROM public.game_plays WHERE user_id = v_uid AND played_at::date = CURRENT_DATE;
  IF g.daily_play_limit > 0 AND v_plays >= g.daily_play_limit THEN
    INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win, client_nonce, session_id, was_offline)
    VALUES (v_uid, g.id, p_game_key, v_score, 0, v_dur, v_win, p_client_nonce, p_session_id, p_offline);
    RETURN QUERY SELECT 0, 0, 'Daily play limit reached — no more points today.', v_verified; RETURN;
  END IF;
  IF v_win AND v_verified THEN
    v_pts := GREATEST(g.points_per_win, 0);
    IF g.max_points_per_day > 0 THEN
      v_pts := GREATEST(LEAST(v_pts, g.max_points_per_day - v_today_pts), 0);
    END IF;
    v_pts := GREATEST(LEAST(v_pts, c_daily_cap - v_all_today), 0);
    v_msg := CASE WHEN v_pts = 0 AND v_all_today >= c_daily_cap THEN 'Daily Games Corner limit of 1000 XP reached.' ELSE 'Nice work!' END;
  END IF;
  INSERT INTO public.game_plays (user_id, game_id, game_key, score, points_earned, duration_seconds, is_win, client_nonce, session_id, was_offline)
  VALUES (v_uid, g.id, p_game_key, v_score, v_pts, v_dur, v_win, p_client_nonce, p_session_id, p_offline);
  IF v_pts > 0 THEN
    UPDATE public.profiles SET points = COALESCE(points,0) + v_pts WHERE id = v_uid;
  END IF;
  RETURN QUERY SELECT v_pts,
    CASE WHEN g.daily_play_limit > 0 THEN GREATEST(g.daily_play_limit - v_plays - 1, 0) ELSE 999 END,
    v_msg, v_verified;
END; $function$;

-- Legacy unverified endpoint can no longer be used to farm points
REVOKE EXECUTE ON FUNCTION public.record_game_play(text, integer, boolean, integer) FROM authenticated, anon, public;
GRANT EXECUTE ON FUNCTION public.get_game_analytics() TO authenticated;

-- >>> FILE: 20261002110454_d6ad827b-b7cc-47fd-b375-c99769d9fa9a.sql
REVOKE EXECUTE ON FUNCTION public.tg_validate_book_review() FROM public, anon, authenticated;

-- >>> FILE: 20261002110745_8f338015-8c1f-45c7-9a03-a62a46d7c7f1.sql
-- Missing columns
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS hindi_name text,
  ADD COLUMN IF NOT EXISTS monthly_points integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS whatsapp_reward_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS whatsapp_joined_at timestamptz,
  ADD COLUMN IF NOT EXISTS notification_email text,
  ADD COLUMN IF NOT EXISTS notification_email_confirmed_at timestamptz;
ALTER TABLE public.issued_certificates
  ADD COLUMN IF NOT EXISTS title_hindi text,
  ADD COLUMN IF NOT EXISTS name_hindi text,
  ADD COLUMN IF NOT EXISTS event_name text,
  ADD COLUMN IF NOT EXISTS event_hindi text,
  ADD COLUMN IF NOT EXISTS during_text text,
  ADD COLUMN IF NOT EXISTS certificate_no text,
  ADD COLUMN IF NOT EXISTS unlock_at timestamptz,
  ADD COLUMN IF NOT EXISTS common_text text,
  ADD COLUMN IF NOT EXISTS bilingual_data jsonb;
ALTER TABLE public.quiz_sessions
  ADD COLUMN IF NOT EXISTS time_per_question integer NOT NULL DEFAULT 30,
  ADD COLUMN IF NOT EXISTS scheduled_start_at timestamptz;
ALTER TABLE public.user_feedback ADD COLUMN IF NOT EXISTS description text;
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS scheduled_for timestamptz,
  ADD COLUMN IF NOT EXISTS doubt_subject text,
  ADD COLUMN IF NOT EXISTS doubt_class text,
  ADD COLUMN IF NOT EXISTS doubt_status text,
  ADD COLUMN IF NOT EXISTS accepted_comment_id uuid;
ALTER TABLE public.library_events ADD COLUMN IF NOT EXISTS redirect_url text;

-- Bug bounty
CREATE TABLE IF NOT EXISTS public.bug_bounty_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id uuid NOT NULL,
  student_id uuid,
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.bug_bounty_campaigns TO authenticated;
GRANT ALL ON public.bug_bounty_campaigns TO service_role;
ALTER TABLE public.bug_bounty_campaigns ENABLE ROW LEVEL SECURITY;
CREATE POLICY "bbc read" ON public.bug_bounty_campaigns FOR SELECT TO authenticated USING (true);
CREATE POLICY "bbc staff write" ON public.bug_bounty_campaigns FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

CREATE TABLE IF NOT EXISTS public.bug_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id uuid REFERENCES public.bug_bounty_campaigns(id) ON DELETE CASCADE,
  reporter_id uuid NOT NULL,
  description text NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  rewarded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.bug_reports TO authenticated;
GRANT ALL ON public.bug_reports TO service_role;
ALTER TABLE public.bug_reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY "br own read" ON public.bug_reports FOR SELECT TO authenticated
  USING (reporter_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "br own insert" ON public.bug_reports FOR INSERT TO authenticated
  WITH CHECK (reporter_id = auth.uid() AND status = 'pending');
CREATE POLICY "br staff update" ON public.bug_reports FOR UPDATE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));
CREATE POLICY "br staff delete" ON public.bug_reports FOR DELETE TO authenticated
  USING (public.is_staff_or_admin(auth.uid()));

-- Email campaign history
CREATE TABLE IF NOT EXISTS public.email_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  preset text NOT NULL,
  subject text NOT NULL,
  recipient_count integer NOT NULL DEFAULT 0,
  sent_by uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.email_campaigns TO authenticated;
GRANT ALL ON public.email_campaigns TO service_role;
ALTER TABLE public.email_campaigns ENABLE ROW LEVEL SECURITY;
CREATE POLICY "ec staff" ON public.email_campaigns FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- Event winners
CREATE TABLE IF NOT EXISTS public.event_winners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid NOT NULL,
  user_id uuid NOT NULL,
  position integer,
  position_title text,
  position_title_hindi text,
  collection_date date,
  collection_venue text,
  librarian_note text,
  certificate_id uuid,
  is_published boolean NOT NULL DEFAULT false,
  published_at timestamptz,
  acknowledged_user_ids uuid[] NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.event_winners TO authenticated;
GRANT ALL ON public.event_winners TO service_role;
ALTER TABLE public.event_winners ENABLE ROW LEVEL SECURITY;
CREATE POLICY "ew read" ON public.event_winners FOR SELECT TO authenticated
  USING (is_published OR public.is_staff_or_admin(auth.uid()));
CREATE POLICY "ew staff write" ON public.event_winners FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- RPCs
CREATE OR REPLACE FUNCTION public.get_total_book_copies() RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE(SUM(total_copies),0)::int FROM public.books $$;
GRANT EXECUTE ON FUNCTION public.get_total_book_copies() TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.increment_book_available_copies(p_book_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  UPDATE public.books SET available_copies = LEAST(available_copies + 1, total_copies) WHERE id = p_book_id;
END $$;
REVOKE EXECUTE ON FUNCTION public.increment_book_available_copies(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.increment_book_available_copies(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.bulk_delete_book_requests(p_request_ids uuid[]) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE n int;
BEGIN
  IF NOT public.is_staff_or_admin(auth.uid()) THEN RAISE EXCEPTION 'Not authorized'; END IF;
  DELETE FROM public.book_requests WHERE id = ANY(p_request_ids);
  GET DIAGNOSTICS n = ROW_COUNT; RETURN n;
END $$;
REVOKE EXECUTE ON FUNCTION public.bulk_delete_book_requests(uuid[]) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.bulk_delete_book_requests(uuid[]) TO authenticated;

CREATE OR REPLACE FUNCTION public.submit_book_request(
  p_book_id uuid DEFAULT NULL, p_requested_title text DEFAULT NULL, p_requested_author text DEFAULT NULL,
  p_requested_isbn text DEFAULT NULL, p_requested_description text DEFAULT NULL, p_admin_notes text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_old record; v_over boolean := false; v_title text; v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF (SELECT count(*) FROM public.book_requests WHERE user_id = v_uid AND status = 'pending') >= 2 THEN
    SELECT r.id, COALESCE(r.requested_title, b.title) AS t INTO v_old
    FROM public.book_requests r LEFT JOIN public.books b ON b.id = r.book_id
    WHERE r.user_id = v_uid AND r.status = 'pending' ORDER BY r.created_at LIMIT 1;
    DELETE FROM public.book_requests WHERE id = v_old.id;
    v_over := true; v_title := v_old.t;
  END IF;
  INSERT INTO public.book_requests (book_id, user_id, requested_title, requested_author, requested_isbn, requested_description, admin_notes, status)
  VALUES (p_book_id, v_uid, p_requested_title, p_requested_author, p_requested_isbn, p_requested_description, p_admin_notes, 'pending')
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('id', v_id, 'overwritten', v_over, 'overwritten_title', v_title);
END $$;
REVOKE EXECUTE ON FUNCTION public.submit_book_request(uuid,text,text,text,text,text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.submit_book_request(uuid,text,text,text,text,text) TO authenticated;

-- >>> FILE: 20261009220000_fix_admin_user_profile_creation.sql
-- Migration: Fix admin user profile creation and handle_new_user trigger
-- Ensures that whenever a user is inserted into auth.users, a corresponding row in public.profiles is always created.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  uid text;
  email_lower text;
  username_val text;
  phone_val text;
  first_name_val text;
  last_name_val text;
  role_val text;
  class_val text;
  roll_val text;
  is_approved_val boolean;
BEGIN
  email_lower := LOWER(COALESCE(NEW.email, ''));
  uid := COALESCE(NEW.raw_user_meta_data->>'admission_number', SPLIT_PART(email_lower, '@', 1));
  username_val := COALESCE(NEW.raw_user_meta_data->>'username', uid, email_lower);
  phone_val := NULLIF(COALESCE(NEW.raw_user_meta_data->>'phone', ''), '');
  first_name_val := COALESCE(NEW.raw_user_meta_data->>'first_name', 'Student');
  last_name_val := COALESCE(NEW.raw_user_meta_data->>'last_name', '');
  role_val := COALESCE(NEW.raw_user_meta_data->>'role', 'student');
  class_val := COALESCE(NEW.raw_user_meta_data->>'student_class', '');
  roll_val := COALESCE(NEW.raw_user_meta_data->>'roll_number', '');
  is_approved_val := COALESCE((NEW.raw_user_meta_data->>'is_approved')::boolean, (role_val = 'admin'), false);

  -- Insert or update profile row
  INSERT INTO public.profiles (
    id,
    email,
    first_name,
    last_name,
    role,
    student_class,
    roll_number,
    admission_number,
    username,
    phone,
    is_approved,
    needs_profile_update,
    updated_at
  )
  VALUES (
    NEW.id,
    email_lower,
    first_name_val,
    last_name_val,
    role_val,
    class_val,
    roll_val,
    uid,
    username_val,
    phone_val,
    is_approved_val,
    COALESCE((NEW.raw_user_meta_data->>'needs_profile_update')::boolean, false),
    NOW()
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    first_name = EXCLUDED.first_name,
    last_name = EXCLUDED.last_name,
    role = EXCLUDED.role,
    student_class = EXCLUDED.student_class,
    roll_number = EXCLUDED.roll_number,
    admission_number = EXCLUDED.admission_number,
    username = EXCLUDED.username,
    phone = EXCLUDED.phone,
    is_approved = CASE WHEN public.profiles.is_approved THEN true ELSE EXCLUDED.is_approved END,
    updated_at = NOW();

  RETURN NEW;
EXCEPTION WHEN unique_violation THEN
  -- Handle potential username collision by appending last 4 characters of user ID
  BEGIN
    INSERT INTO public.profiles (
      id, email, first_name, last_name, role, student_class,
      roll_number, admission_number, username, phone, is_approved,
      needs_profile_update, updated_at
    )
    VALUES (
      NEW.id, email_lower, first_name_val, last_name_val, role_val, class_val,
      roll_val, uid, username_val || '_' || SUBSTRING(NEW.id::text FROM 1 FOR 4), phone_val,
      is_approved_val, COALESCE((NEW.raw_user_meta_data->>'needs_profile_update')::boolean, false), NOW()
    )
    ON CONFLICT (id) DO UPDATE SET
      email = EXCLUDED.email,
      first_name = EXCLUDED.first_name,
      last_name = EXCLUDED.last_name,
      updated_at = NOW();
  EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
  END;
  RETURN NEW;
WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

-- Ensure trigger exists on auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Redefine sync_missing_auth_profiles to allow superuser/SQL editor runs while still checking authorization for web users
CREATE OR REPLACE FUNCTION public.sync_missing_auth_profiles()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  u record;
  synced_count integer := 0;
  uid text;
  username_val text;
  phone_val text;
  email_lower text;
BEGIN
  -- If executed from a web client session, ensure user is staff or admin
  -- (If auth.uid() is NULL, it is running directly from the Supabase SQL editor or migration runner, which is allowed)
  IF auth.uid() IS NOT NULL AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized';
  END IF;

  FOR u IN SELECT * FROM auth.users LOOP
    BEGIN
      email_lower := LOWER(COALESCE(u.email, ''));
      uid := COALESCE(u.raw_user_meta_data->>'admission_number', SPLIT_PART(email_lower, '@', 1));
      username_val := COALESCE(u.raw_user_meta_data->>'username', uid, email_lower);
      phone_val := NULLIF(COALESCE(u.raw_user_meta_data->>'phone', ''), '');

      -- If profile exists with this user id, update it
      IF EXISTS (SELECT 1 FROM public.profiles WHERE id = u.id) THEN
        UPDATE public.profiles SET
          email = email_lower,
          first_name = COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          last_name = COALESCE(u.raw_user_meta_data->>'last_name', ''),
          student_class = COALESCE(u.raw_user_meta_data->>'student_class', ''),
          roll_number = COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          admission_number = uid,
          username = username_val,
          phone = phone_val,
          is_approved = true,
          updated_at = NOW()
        WHERE id = u.id;
        synced_count := synced_count + 1;
      -- If matching by admission_number, username, or email, link to this user
      ELSIF EXISTS (SELECT 1 FROM public.profiles WHERE admission_number = uid OR email = email_lower OR username = username_val) THEN
        UPDATE public.profiles SET
          id = u.id,
          email = email_lower,
          first_name = COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          last_name = COALESCE(u.raw_user_meta_data->>'last_name', ''),
          student_class = COALESCE(u.raw_user_meta_data->>'student_class', ''),
          roll_number = COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          phone = phone_val,
          is_approved = true,
          updated_at = NOW()
        WHERE admission_number = uid OR email = email_lower OR username = username_val;
        synced_count := synced_count + 1;
      ELSE
        -- Insert new profile
        INSERT INTO public.profiles (
          id,
          email,
          first_name,
          last_name,
          role,
          student_class,
          roll_number,
          admission_number,
          username,
          phone,
          is_approved,
          needs_profile_update,
          updated_at
        ) VALUES (
          u.id,
          email_lower,
          COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          COALESCE(u.raw_user_meta_data->>'last_name', ''),
          COALESCE(u.raw_user_meta_data->>'role', 'student'),
          COALESCE(u.raw_user_meta_data->>'student_class', ''),
          COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          uid,
          username_val,
          phone_val,
          true,
          false,
          NOW()
        );
        synced_count := synced_count + 1;
      END IF;
    EXCEPTION WHEN unique_violation THEN
      -- If username collision occurs, append unique ID suffix
      BEGIN
        INSERT INTO public.profiles (
          id, email, first_name, last_name, role, student_class,
          roll_number, admission_number, username, phone, is_approved,
          needs_profile_update, updated_at
        ) VALUES (
          u.id, email_lower,
          COALESCE(u.raw_user_meta_data->>'first_name', 'Student'),
          COALESCE(u.raw_user_meta_data->>'last_name', ''),
          COALESCE(u.raw_user_meta_data->>'role', 'student'),
          COALESCE(u.raw_user_meta_data->>'student_class', ''),
          COALESCE(u.raw_user_meta_data->>'roll_number', ''),
          uid,
          username_val || '_' || SUBSTRING(u.id::text FROM 1 FOR 4),
          phone_val, true, false, NOW()
        )
        ON CONFLICT (id) DO UPDATE SET updated_at = NOW();
        synced_count := synced_count + 1;
      EXCEPTION WHEN OTHERS THEN
        NULL;
      END;
    WHEN OTHERS THEN
      NULL;
    END;
  END LOOP;
  RETURN synced_count;
END;
$$;

-- Ensure sync_missing_auth_profiles is granted to authenticated users and service_role
GRANT EXECUTE ON FUNCTION public.sync_missing_auth_profiles() TO authenticated;
GRANT EXECUTE ON FUNCTION public.sync_missing_auth_profiles() TO service_role;

-- Execute sync to backfill any existing un-synced auth users immediately
SELECT public.sync_missing_auth_profiles();


-- >>> FILE: 20261009230000_add_super_admins_local.sql
-- =============================================================================
-- Migration: Add super_admins table to each school's local DB
-- This allows super admin access to work without a separate registry project.
-- When a dedicated registry project is configured (VITE_REGISTRY_URL),
-- this table is ignored in favor of the registry's super_admins table.
-- =============================================================================

CREATE TABLE IF NOT EXISTS super_admins (
  id          uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  email       text        NOT NULL UNIQUE,
  name        text        NOT NULL DEFAULT 'Super Admin',
  auth_uid    uuid        UNIQUE,          -- maps to auth.users.id
  is_active   boolean     NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE super_admins IS 'Platform-level super administrators. Used when no dedicated registry project is configured.';

-- Enable Row Level Security
ALTER TABLE super_admins ENABLE ROW LEVEL SECURITY;

-- Helper function: is current JWT user a super admin?
CREATE OR REPLACE FUNCTION is_super_admin_local()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER AS
$$
  SELECT EXISTS (
    SELECT 1 FROM super_admins sa
    WHERE (sa.auth_uid = auth.uid() OR sa.email = auth.jwt() ->> 'email')
    AND   sa.is_active = true
  );
$$;

-- Super admins can read/manage their own table
CREATE POLICY "super_admins_manage_self_local"
  ON super_admins
  FOR ALL
  USING  (is_super_admin_local())
  WITH CHECK (is_super_admin_local());

-- Allow reading by email for initial verification (anon/authenticated)
CREATE POLICY "allow_email_lookup_local"
  ON super_admins
  FOR SELECT
  TO authenticated, anon
  USING (true);

-- Allow authenticated users to self-link auth_uid when email matches
CREATE POLICY "allow_self_link_auth_uid_local"
  ON super_admins
  FOR UPDATE
  TO authenticated
  USING (email = (auth.jwt() ->> 'email'))
  WITH CHECK (email = (auth.jwt() ->> 'email'));


-- >>> FILE: 20261010141000_sync_auth_email_and_profiles.sql
-- Migration: Bi-directional email sync trigger between auth.users and public.profiles
-- Ensures that if email is updated in auth.users OR in public.profiles, both stay in sync.

CREATE OR REPLACE FUNCTION public.sync_auth_user_email_to_profiles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.email IS DISTINCT FROM OLD.email THEN
    UPDATE public.profiles
    SET 
      email = LOWER(NEW.email),
      notification_email = COALESCE(notification_email, LOWER(NEW.email)),
      updated_at = NOW()
    WHERE id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_email_updated ON auth.users;
CREATE TRIGGER on_auth_user_email_updated
  AFTER UPDATE OF email ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_auth_user_email_to_profiles();

-- Ensure find_user_by_identifier supports updated email across auth and profile
CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier text)
RETURNS TABLE(id uuid, email text, is_approved boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT p.id, u.email AS email, p.is_approved
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE LOWER(p.email) = LOWER(identifier)
     OR LOWER(p.notification_email) = LOWER(identifier)
     OR LOWER(u.email) = LOWER(identifier)
     OR LOWER(p.username) = LOWER(identifier)
     OR p.phone = identifier
     OR p.admission_number = identifier
  LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;


-- >>> FILE: 20261010150000_vacation_campaign.sql
-- Vacation Campaign: tables, RLS, grants, transactional RPCs.
-- Tenant DBs have no profiles.school_id. One active campaign per tenant.
-- Display name is first_name + last_name. Notifications use public.notify_user.

begin;

create or replace function public.vacation_my_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select role from public.profiles where id = auth.uid();
$$;

create or replace function public.vacation_is_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid()
      and role in ('admin', 'teacher')
  );
$$;

create or replace function public.vacation_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.vacation_profile_display_name(p_first text, p_last text)
returns text
language sql
immutable
as $$
  select nullif(btrim(concat_ws(' ', nullif(btrim(p_first), ''), nullif(btrim(p_last), ''))), '');
$$;

create table if not exists public.vacation_campaigns (
  id               uuid primary key default gen_random_uuid(),
  title            text not null check (char_length(title) between 1 and 120),
  status           text not null default 'draft'
                   check (status in ('draft', 'active', 'paused', 'ended')),
  start_date       date not null,
  end_date         date not null,
  timezone         text not null default 'Asia/Kolkata',
  default_points   int  not null default 10 check (default_points >= 0),
  max_award_points int  not null default 1000 check (max_award_points >= 0),
  banner_enabled   boolean not null default false,
  banner_text      text check (banner_text is null or char_length(banner_text) <= 300),
  banner_link      text check (banner_link is null or banner_link ~* '^(https?://|/)'),
  created_at       timestamptz not null default now(),
  check (end_date >= start_date)
);

create unique index if not exists vacation_one_active_campaign
  on public.vacation_campaigns ((true)) where status = 'active';

create table if not exists public.vacation_streak_milestones (
  id           uuid primary key default gen_random_uuid(),
  campaign_id  uuid not null references public.vacation_campaigns(id) on delete cascade,
  days         int  not null check (days > 0),
  bonus_points int not null check (bonus_points > 0),
  unique (campaign_id, days)
);

create table if not exists public.vacation_activities (
  id            uuid primary key default gen_random_uuid(),
  campaign_id   uuid not null references public.vacation_campaigns(id) on delete cascade,
  title         text not null check (char_length(title) between 1 and 160),
  instructions  text,
  reward_points int check (reward_points is null or reward_points >= 0),
  activity_date date,
  opens_at      timestamptz,
  closes_at     timestamptz,
  is_active     boolean not null default false,
  sort_order    int not null default 0,
  created_at    timestamptz not null default now(),
  check (opens_at is null or closes_at is null or closes_at > opens_at)
);

-- Allow multiple competitions/challenges per day (e.g. 15-30m live championship + day-long activity)
drop index if exists public.vacation_one_activity_per_day;
create index if not exists vacation_activities_date_idx
  on public.vacation_activities (campaign_id, activity_date) where activity_date is not null;

create table if not exists public.vacation_submissions (
  id             uuid primary key default gen_random_uuid(),
  campaign_id    uuid not null references public.vacation_campaigns(id) on delete restrict,
  activity_id    uuid not null references public.vacation_activities(id) on delete restrict,
  student_id     uuid not null references public.profiles(id) on delete cascade,
  content        text check (content is null or char_length(content) <= 100000),
  link           text check (link is null or (char_length(link) <= 2000 and link ~* '^https?://')),
  status         text not null default 'pending'
                 check (status in ('pending', 'approved', 'rejected')),
  attempts       int  not null default 1,
  submitted_at   timestamptz not null default now(),
  reviewed_by    uuid,
  reviewed_at    timestamptz,
  review_note    text check (review_note is null or char_length(review_note) <= 1000),
  points_awarded int check (points_awarded is null or points_awarded >= 0),
  check (status <> 'approved' or points_awarded is not null),
  unique (activity_id, student_id)
);

create index if not exists vacation_sub_queue_idx on public.vacation_submissions (campaign_id, status, submitted_at);
create index if not exists vacation_sub_student_idx on public.vacation_submissions (student_id, campaign_id);

create table if not exists public.vacation_point_events (
  id             uuid primary key default gen_random_uuid(),
  campaign_id    uuid not null references public.vacation_campaigns(id) on delete restrict,
  student_id     uuid not null references public.profiles(id) on delete cascade,
  kind           text not null check (kind in ('activity', 'streak_bonus')),
  points         int  not null check (points >= 0),
  submission_id  uuid references public.vacation_submissions (id) on delete restrict,
  milestone_days int,
  created_by     uuid,
  created_at     timestamptz not null default now(),
  check ((kind = 'activity' and submission_id is not null and milestone_days is null)
      or (kind = 'streak_bonus' and submission_id is null and milestone_days is not null))
);

create unique index if not exists vacation_one_award_per_submission
  on public.vacation_point_events (submission_id) where kind = 'activity';
create unique index if not exists vacation_one_bonus_per_milestone
  on public.vacation_point_events (campaign_id, student_id, milestone_days) where kind = 'streak_bonus';

create table if not exists public.vacation_student_progress (
  campaign_id        uuid not null references public.vacation_campaigns(id) on delete restrict,
  student_id         uuid not null references public.profiles(id) on delete cascade,
  total_points       int  not null default 0,
  approved_count     int  not null default 0,
  current_streak     int  not null default 0,
  longest_streak     int  not null default 0,
  last_approved_date date,
  updated_at         timestamptz not null default now(),
  primary key (campaign_id, student_id)
);

create index if not exists vacation_progress_rank_idx
  on public.vacation_student_progress (campaign_id, total_points desc);

create or replace function public.vacation_activity_guard()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare c public.vacation_campaigns%rowtype;
begin
  select * into c from public.vacation_campaigns where id = new.campaign_id;
  if new.activity_date is not null
     and (new.activity_date < c.start_date or new.activity_date > c.end_date) then
    raise exception 'date_outside_campaign' using errcode = 'P0001';
  end if;
  if new.is_active and new.activity_date is null then
    raise exception 'date_required_to_activate' using errcode = 'P0001';
  end if;
  if new.is_active and coalesce(btrim(new.instructions), '') = '' then
    raise exception 'instructions_required_to_activate' using errcode = 'P0001';
  end if;
  if tg_op = 'UPDATE'
     and new.activity_date is distinct from old.activity_date
     and exists (select 1 from public.vacation_submissions where activity_id = old.id) then
    raise exception 'cannot_move_activity_with_submissions' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists vacation_activity_guard_trg on public.vacation_activities;
create trigger vacation_activity_guard_trg
  before insert or update on public.vacation_activities
  for each row execute function public.vacation_activity_guard();

create or replace function public.vacation_notify(p_user uuid, p_title text, p_body text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.notify_user(p_user, p_title, p_body, 'info');
end;
$$;

create or replace function public.vacation_refresh_progress(
  p_campaign uuid, p_student uuid, p_anchor date)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare v_longest int; v_latest int; v_last date; v_anchor int;
begin
  with d as (
    select distinct a.activity_date as dt
    from public.vacation_submissions s
    join public.vacation_activities a on a.id = s.activity_id
    where s.campaign_id = p_campaign and s.student_id = p_student
      and s.status = 'approved' and a.activity_date is not null),
  g as (select dt, dt - (row_number() over (order by dt))::int as grp from d),
  runs as (select min(dt) as s, max(dt) as e, count(*)::int as len from g group by grp)
  select coalesce(max(len), 0),
         coalesce((select len from runs order by e desc limit 1), 0),
         (select max(e) from runs),
         coalesce((select len from runs where p_anchor between s and e), 0)
    into v_longest, v_latest, v_last, v_anchor
  from runs;

  insert into public.vacation_student_progress as sp
    (campaign_id, student_id, total_points, approved_count,
     current_streak, longest_streak, last_approved_date, updated_at)
  values (p_campaign, p_student,
    (select coalesce(sum(points), 0) from public.vacation_point_events
       where campaign_id = p_campaign and student_id = p_student),
    (select count(*) from public.vacation_submissions
       where campaign_id = p_campaign and student_id = p_student and status = 'approved'),
    v_latest, v_longest, v_last, now())
  on conflict (campaign_id, student_id) do update set
    total_points = excluded.total_points, approved_count = excluded.approved_count,
    current_streak = excluded.current_streak, longest_streak = excluded.longest_streak,
    last_approved_date = excluded.last_approved_date, updated_at = now();

  return v_anchor;
end;
$$;

create or replace function public.vacation_submit_activity(
  p_activity uuid, p_content text default null, p_link text default null)
returns public.vacation_submissions
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
  v_act public.vacation_activities%rowtype;
  v_camp public.vacation_campaigns%rowtype;
  v_sub public.vacation_submissions%rowtype;
  v_open timestamptz;
  v_close timestamptz;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '28000'; end if;
  select role into v_role from public.profiles where id = v_uid;
  if v_role is distinct from 'student' then
    raise exception 'students_only' using errcode = '42501';
  end if;

  select * into v_act from public.vacation_activities where id = p_activity;
  if not found or not v_act.is_active then
    raise exception 'activity_not_available' using errcode = 'P0002';
  end if;
  select * into v_camp from public.vacation_campaigns where id = v_act.campaign_id;
  if v_camp.status <> 'active' then
    raise exception 'campaign_not_active' using errcode = 'P0001';
  end if;

  v_open  := coalesce(v_act.opens_at,
              v_act.activity_date::timestamp at time zone v_camp.timezone);
  v_close := coalesce(v_act.closes_at,
              (v_act.activity_date + 1)::timestamp at time zone v_camp.timezone);
  if now() < v_open or now() >= v_close then
    raise exception 'outside_submission_window' using errcode = 'P0001';
  end if;

  p_content := nullif(btrim(p_content), '');
  p_link    := nullif(btrim(p_link), '');
  if p_content is null and p_link is null then
    raise exception 'empty_submission' using errcode = '22023';
  end if;
  if p_link is not null and p_link !~* '^https?://' then
    raise exception 'invalid_link' using errcode = '22023';
  end if;

  select * into v_sub from public.vacation_submissions
   where activity_id = p_activity and student_id = v_uid for update;

  if not found then
    insert into public.vacation_submissions
      (campaign_id, activity_id, student_id, content, link)
    values (v_camp.id, p_activity, v_uid, p_content, p_link)
    returning * into v_sub;
  elsif v_sub.status = 'rejected' then
    update public.vacation_submissions
       set content = p_content, link = p_link, status = 'pending',
           attempts = attempts + 1, submitted_at = now(),
           reviewed_by = null, reviewed_at = null, review_note = null,
           points_awarded = null
     where id = v_sub.id
    returning * into v_sub;
  else
    raise exception 'already_submitted' using errcode = '23505';
  end if;
  return v_sub;
end;
$$;

create or replace function public.vacation_review_submission(
  p_submission uuid, p_decision text, p_points int default null, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub public.vacation_submissions%rowtype;
  v_act public.vacation_activities%rowtype;
  v_camp public.vacation_campaigns%rowtype;
  v_pts int; v_run int; v_bonus int := 0; v_ins uuid; m record;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '28000'; end if;

  select * into v_sub from public.vacation_submissions where id = p_submission for update;
  if not found then raise exception 'submission_not_found' using errcode = 'P0002'; end if;
  if not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if v_sub.status <> 'pending' then
    raise exception 'already_reviewed' using errcode = 'P0001';
  end if;

  select * into v_act  from public.vacation_activities where id = v_sub.activity_id;
  select * into v_camp from public.vacation_campaigns  where id = v_sub.campaign_id;

  if p_decision = 'reject' then
    if coalesce(btrim(p_note), '') = '' then
      raise exception 'rejection_reason_required' using errcode = '22023';
    end if;
    update public.vacation_submissions
       set status = 'rejected', reviewed_by = v_uid, reviewed_at = now(),
           review_note = btrim(p_note), points_awarded = null
     where id = v_sub.id;
    perform public.vacation_notify(v_sub.student_id,
      'Vacation activity needs changes',
      format('"%s" was not approved: %s', v_act.title, btrim(p_note)));
    return jsonb_build_object('status', 'rejected');

  elsif p_decision = 'approve' then
    v_pts := coalesce(p_points, v_act.reward_points, v_camp.default_points);
    if v_pts < 0 or v_pts > v_camp.max_award_points then
      raise exception 'invalid_points' using errcode = '22023';
    end if;

    insert into public.vacation_point_events
      (campaign_id, student_id, kind, points, submission_id, created_by)
    values (v_sub.campaign_id, v_sub.student_id, 'activity', v_pts, v_sub.id, v_uid)
    on conflict (submission_id) where kind = 'activity' do nothing
    returning id into v_ins;
    if v_ins is null then raise exception 'already_awarded' using errcode = 'P0001'; end if;

    update public.vacation_submissions
       set status = 'approved', points_awarded = v_pts, reviewed_by = v_uid,
           reviewed_at = now(), review_note = nullif(btrim(p_note), '')
     where id = v_sub.id;
    update public.profiles set points = coalesce(points, 0) + (v_pts * 5)
     where id = v_sub.student_id;

    v_run := public.vacation_refresh_progress(
      v_sub.campaign_id, v_sub.student_id, v_act.activity_date);

    for m in select * from public.vacation_streak_milestones
              where campaign_id = v_sub.campaign_id and days <= v_run order by days loop
      v_ins := null;
      insert into public.vacation_point_events
        (campaign_id, student_id, kind, points, milestone_days, created_by)
      values (v_sub.campaign_id, v_sub.student_id,
              'streak_bonus', m.bonus_points, m.days, v_uid)
      on conflict (campaign_id, student_id, milestone_days) where kind = 'streak_bonus' do nothing
      returning id into v_ins;
      if v_ins is not null then v_bonus := v_bonus + m.bonus_points; end if;
    end loop;

    if v_bonus > 0 then
      update public.profiles set points = coalesce(points, 0) + (v_bonus * 5)
       where id = v_sub.student_id;
      perform public.vacation_refresh_progress(
        v_sub.campaign_id, v_sub.student_id, v_act.activity_date);
    end if;

    perform public.vacation_notify(v_sub.student_id,
      'Vacation activity approved',
      format('"%s" earned %s points%s.', v_act.title, v_pts,
             case when v_bonus > 0 then format(' + %s streak bonus', v_bonus) else '' end));
    return jsonb_build_object('status', 'approved', 'points', v_pts, 'streak_bonus', v_bonus);
  else
    raise exception 'invalid_decision' using errcode = '22023';
  end if;
end;
$$;

create or replace function public.vacation_seed_poster_drafts(p_campaign uuid)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare c public.vacation_campaigns%rowtype;
begin
  select * into c from public.vacation_campaigns where id = p_campaign;
  if not found or not public.vacation_is_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if exists (select 1 from public.vacation_activities where campaign_id = p_campaign) then
    return 0;
  end if;

  insert into public.vacation_activities
    (campaign_id, title, instructions, sort_order, is_active)
  select p_campaign, t.title, t.descr, t.ord, false
  from (values
    (1,  'STEAM Challenge',
         E'Tagline: Build • Solve • Innovate\n\nChallenge:\nTeams get a real-world problem (e.g. build a bridge, design a water filter, or create a simple machine) using limited materials. They must present their solution and explain the science behind it.\n\nWhat students learn:\n• Creative thinking\n• Problem solving\n• Science & technology concepts\n• Teamwork & communication\n\nSubmission: Write a summary of your model/solution and attach photos or a video drive link.'),
    (2,  'Digital Quest',
         E'Tagline: Scan • Solve • Move Forward\n\nChallenge:\nTeams solve clues, answer questions and complete tasks using QR codes, Google Forms and online resources. The clues are based on different subjects like science, history, general knowledge and current affairs.\n\nWhat students learn:\n• Research & information skills\n• Digital literacy\n• General knowledge\n• Team coordination\n\nSubmission: Submit your completion code, clue answers, or proof screenshot link.'),
    (3,  'Eco-Innovation Challenge',
         E'Tagline: Reduce • Reuse • Reimagine\n\nChallenge:\nStudents create useful products from waste materials or design solutions for environmental problems (e.g., water saving, clean energy, plastic reduction). They present their idea and its impact.\n\nWhat students learn:\n• Environmental awareness\n• Innovation & creativity\n• Hands-on skills\n• Presentation skills\n\nSubmission: Describe your eco-innovation, materials used, and share a photo or link to your prototype.'),
    (4,  'Cyber Safety & Digital Literacy Quiz',
         E'Tagline: Think • Click • Stay Safe\n\nChallenge:\nA fun quiz with real-life scenarios about online safety, digital footprints, cyber bullying, fake news and responsible internet use. Includes short videos, MCQs and group challenges.\n\nWhat students learn:\n• Online safety rules\n• Critical thinking\n• Media literacy\n• Responsible digital behaviour\n\nSubmission: Submit your quiz score, reflections on digital footprint, and your key takeaways.'),
    (5,  'Functional English & Communication Show',
         E'Tagline: Speak • Express • Inspire\n\nChallenge:\nStudents take part in fun activities like role plays, debates, storytelling, news reading, or "shark tank" style presentations (product pitch). Focus on real-life communication and confidence.\n\nWhat students learn:\n• Communication skills\n• Creativity & imagination\n• Confidence\n• Public speaking\n\nSubmission: Provide your speech/script write-up, role-play topic, or link to your recorded presentation.'),
    (6,  'History Detective',
         E'Tagline: Discover • Decide • Defend\n\nChallenge:\nTeams solve clues, match timelines, identify historical figures, and complete challenges about India and the world. Includes map puzzles, "guess the leader", and "what happened next?" rounds.\n\nWhat students learn:\n• History & geography\n• Critical thinking\n• Decision making\n• Teamwork\n\nSubmission: Write down your investigative conclusions, identified historical figures, and timeline matches.'),
    (7,  'Math Marathon',
         E'Tagline: Think • Calculate • Win\n\nChallenge:\nFun rounds with logic puzzles, mental maths, budgeting games, pattern challenges and real-life problem solving (e.g., planning a trip within a budget).\n\nWhat students learn:\n• Logical reasoning\n• Quick calculation\n• Financial awareness\n• Confidence with numbers\n\nSubmission: Provide your calculations, budget breakdown, and puzzle solutions.'),
    (8,  'Creative Arts & Innovation Expo',
         E'Tagline: Imagine • Create • Make a Difference\n\nChallenge:\nStudents create digital art, short films, posters, or DIY projects using simple materials. The theme could be "Future of Education", "My Dream India" or "A Better Planet".\n\nWhat students learn:\n• Creativity & design thinking\n• Digital skills\n• Self-expression\n• Awareness of real-world issues\n\nSubmission: Explain your artwork concept and provide an image upload link or digital file link.'),
    (9,  'Mystery Code Breakers',
         E'Tagline: Crack • Decode • Unlock\n\nChallenge:\nStudents crack riddles, decode secret messages, solve pattern puzzles, and follow clues to unlock a final mystery as a team.\n\nWhat students learn:\n• Logical thinking\n• Pattern recognition\n• Problem-solving\n• Teamwork\n\nSubmission: Submit the decoded secret message along with the logic/ciphers used to solve it.'),
    (10, 'Future Makers Pitch',
         E'Tagline: Small Ideas • Big Impact\n\nChallenge:\nStudents invent a simple solution to a real-life problem, build a mini model or draw a prototype, then pitch their idea in 60 seconds to a friendly judging panel.\n\nWhat students learn:\n• Innovation\n• Design thinking\n• Confidence\n• Persuasive speaking\n\nSubmission: Share your 60-second pitch script, prototype photo/video link, and problem-solution summary.'),
    (11, 'Reading Sprint & Book Review Challenge',
         E'Tagline: Read • Reflect • Review\n\nChallenge:\nRead any book or article from the digital library, summarize its core message, and write an honest review or propose an alternative ending.\n\nWhat students learn:\n• Reading comprehension\n• Critical evaluation\n• Creative writing\n• Vocabulary building\n\nSubmission: Submit your book title, author, and your 150-word review with your favorite quote.'),
    (12, 'Typing Speed & Keyboard Championship',
         E'Tagline: Speed • Precision • Flow\n\nChallenge:\nComplete a 3-minute typing test online (e.g. typing.com or monkeytype) or in the library portal. Target at least 30+ WPM with 95%+ accuracy.\n\nWhat students learn:\n• Touch typing proficiency\n• Digital fluency\n• Focus & endurance\n\nSubmission: Submit your final WPM, accuracy percentage, and a screenshot or verification link.'),
    (13, 'Science Wonder Lab & Kitchen Experiments',
         E'Tagline: Observe • Hypothesize • Discover\n\nChallenge:\nConduct a safe hands-on science experiment using everyday items at home. Record what you observed and the scientific law explaining it.\n\nWhat students learn:\n• Scientific method\n• Hypothesis testing\n• Curiosity & observation\n\nSubmission: Write your hypothesis and conclusions, and attach a photo or short video link demonstrating your experiment.'),
    (14, 'Daily Live Quiz Championship: GK & Trivia',
         E'Tagline: Quick Buzzer • Big Brain • High Rank\n\nChallenge:\nJoin the live multiplayer quiz championship lobby. Score in the top tier to win bonus vacation streak multipliers!\n\nWhat students learn:\n• General knowledge\n• Speed thinking\n• Sportsmanship\n\nSubmission: Join the live lobby through DLMS Quizzes or submit your quiz completion confirmation.'),
    (15, 'Grand Finale Showcase: Project Exhibition',
         E'Tagline: Small Ideas • Big Impact • Lifelong Learning\n\nChallenge:\nAssemble your vacation highlights—favorite projects, top quiz scores, books finished—into a single presentation or portfolio link.\n\nWhat students learn:\n• Portfolio curation\n• Self-reflection\n• Presentation design\n\nSubmission: Provide a link to your Google Slides, Canva, video, or drive folder presenting your vacation learning journey.')
  ) as t(ord, title, descr);
  return 15;
end;
$$;

create or replace function public.vacation_student_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_camp public.vacation_campaigns%rowtype;
  v_prog public.vacation_student_progress%rowtype;
  v_today date; v_streak int; v_act public.vacation_activities%rowtype;
  v_open timestamptz; v_close timestamptz;
  v_today_acts jsonb;
  v_all_acts jsonb;
begin
  select * into v_camp from public.vacation_campaigns
   where status in ('active', 'paused', 'ended')
   order by case status when 'active' then 0 when 'paused' then 1 else 2 end, created_at desc
   limit 1;
  if not found then return jsonb_build_object('campaign', null); end if;

  v_today := (now() at time zone v_camp.timezone)::date;
  select * into v_prog from public.vacation_student_progress
   where campaign_id = v_camp.id and student_id = auth.uid();
  v_streak := case when v_prog.last_approved_date >= v_today - 1
                   then v_prog.current_streak else 0 end;

  -- Primary activity of today (or earliest active activity if today has none)
  select * into v_act from public.vacation_activities
   where campaign_id = v_camp.id and activity_date = v_today and is_active
   order by sort_order, created_at limit 1;

  if v_act.id is null then
    -- Fallback to the next active activity or first active activity in campaign
    select * into v_act from public.vacation_activities
     where campaign_id = v_camp.id and is_active
     order by case when activity_date >= v_today then 0 else 1 end,
              coalesce(activity_date, '9999-12-31'::date), sort_order, created_at limit 1;
  end if;

  if v_act.id is not null then
    v_open  := coalesce(v_act.opens_at, v_act.activity_date::timestamp at time zone v_camp.timezone);
    v_close := coalesce(v_act.closes_at, (v_act.activity_date + 1)::timestamp at time zone v_camp.timezone);
  end if;

  -- All today's competitions (supporting 2-3 competitions per day: live championship + day-long activity)
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id,
    'title', a.title,
    'instructions', a.instructions,
    'reward_points', coalesce(a.reward_points, v_camp.default_points),
    'activity_date', a.activity_date,
    'opens_at', coalesce(a.opens_at, a.activity_date::timestamp at time zone v_camp.timezone),
    'closes_at', coalesce(a.closes_at, (a.activity_date + 1)::timestamp at time zone v_camp.timezone),
    'window_open', (now() >= coalesce(a.opens_at, a.activity_date::timestamp at time zone v_camp.timezone)
                and now() < coalesce(a.closes_at, (a.activity_date + 1)::timestamp at time zone v_camp.timezone)),
    'submission', (select to_jsonb(s) from public.vacation_submissions s
                   where s.activity_id = a.id and s.student_id = auth.uid())
  ) order by a.opens_at nulls last, a.sort_order, a.created_at), '[]'::jsonb)
  into v_today_acts
  from public.vacation_activities a
  where a.campaign_id = v_camp.id and a.activity_date = v_today and a.is_active;

  -- All active competitions in campaign (available for exploration / submission)
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', a.id,
    'title', a.title,
    'instructions', a.instructions,
    'reward_points', coalesce(a.reward_points, v_camp.default_points),
    'activity_date', a.activity_date,
    'opens_at', coalesce(a.opens_at, a.activity_date::timestamp at time zone v_camp.timezone),
    'closes_at', coalesce(a.closes_at, (a.activity_date + 1)::timestamp at time zone v_camp.timezone),
    'is_active', a.is_active,
    'sort_order', a.sort_order,
    'window_open', (now() >= coalesce(a.opens_at, a.activity_date::timestamp at time zone v_camp.timezone)
                and now() < coalesce(a.closes_at, (a.activity_date + 1)::timestamp at time zone v_camp.timezone)),
    'submission', (select to_jsonb(s) from public.vacation_submissions s
                   where s.activity_id = a.id and s.student_id = auth.uid())
  ) order by coalesce(a.activity_date, '9999-12-31'::date), a.opens_at nulls last, a.sort_order), '[]'::jsonb)
  into v_all_acts
  from public.vacation_activities a
  where a.campaign_id = v_camp.id and a.is_active;

  return jsonb_build_object(
    'campaign', jsonb_build_object('id', v_camp.id, 'title', v_camp.title,
      'status', v_camp.status,
      'start_date', v_camp.start_date, 'end_date', v_camp.end_date,
      'banner_enabled', v_camp.banner_enabled, 'banner_text', v_camp.banner_text,
      'banner_link', v_camp.banner_link),
    'today', v_today,
    'is_upcoming', (v_today < v_camp.start_date),
    'starts_in_days', case when v_camp.start_date > v_today then (v_camp.start_date - v_today)::int else 0 end,
    'is_ended', (v_today > v_camp.end_date),
    'activity', case when v_act.id is null then null else jsonb_build_object(
      'id', v_act.id, 'title', v_act.title, 'instructions', v_act.instructions,
      'reward_points', coalesce(v_act.reward_points, v_camp.default_points),
      'activity_date', v_act.activity_date,
      'opens_at', v_open, 'closes_at', v_close,
      'window_open', (now() >= v_open and now() < v_close)) end,
    'submission', (select to_jsonb(s) from public.vacation_submissions s
                   where s.activity_id = v_act.id and s.student_id = auth.uid()),
    'today_activities', v_today_acts,
    'all_activities', v_all_acts,
    'progress', jsonb_build_object(
      'total_points', coalesce(v_prog.total_points, 0),
      'approved_count', coalesce(v_prog.approved_count, 0),
      'current_streak', coalesce(v_streak, 0),
      'longest_streak', coalesce(v_prog.longest_streak, 0)),
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('activity_id', s.activity_id, 'title', a.title,
               'date', a.activity_date, 'status', s.status,
               'points_awarded', s.points_awarded, 'review_note', s.review_note)
             order by a.activity_date desc)
      from public.vacation_submissions s
      join public.vacation_activities a on a.id = s.activity_id
      where s.campaign_id = v_camp.id and s.student_id = auth.uid()), '[]'::jsonb)
  );
end;
$$;

create or replace function public.vacation_leaderboard(p_campaign uuid, p_limit int default 25)
returns table (rank bigint, student_id uuid, display_name text,
               total_points int, approved_count int, longest_streak int, is_me boolean)
language sql
stable
security definer
set search_path = public
as $$
  with ranked as (
    select rank() over (order by sp.total_points desc, sp.approved_count desc) as rnk,
           sp.student_id as sid,
           coalesce(public.vacation_profile_display_name(p.first_name, p.last_name), p.username, 'Student') as nm,
           sp.total_points as tp, sp.approved_count as ac, sp.longest_streak as ls
    from public.vacation_student_progress sp
    join public.profiles p on p.id = sp.student_id
    where sp.campaign_id = p_campaign
  )
  select rnk, sid, nm, tp, ac, ls, (sid = auth.uid())
  from ranked
  where rnk <= least(greatest(coalesce(p_limit, 25), 1), 100) or sid = auth.uid()
  order by rnk;
$$;

create or replace function public.vacation_participation_stats(p_campaign uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare c public.vacation_campaigns%rowtype;
begin
  select * into c from public.vacation_campaigns where id = p_campaign;
  if not found or not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'participating_students',
      (select count(distinct student_id) from public.vacation_submissions where campaign_id = p_campaign),
    'total_submissions',
      (select count(*) from public.vacation_submissions where campaign_id = p_campaign),
    'points_awarded',
      (select coalesce(sum(points), 0) from public.vacation_point_events where campaign_id = p_campaign),
    'by_activity', coalesce((
      select jsonb_agg(jsonb_build_object(
        'activity_id', a.id, 'title', a.title, 'date', a.activity_date,
        'submitted', count(s.id),
        'pending',  count(s.id) filter (where s.status = 'pending'),
        'approved', count(s.id) filter (where s.status = 'approved'),
        'rejected', count(s.id) filter (where s.status = 'rejected'))
        order by a.activity_date nulls last)
      from public.vacation_activities a
      left join public.vacation_submissions s on s.activity_id = a.id
      where a.campaign_id = p_campaign
      group by a.id, a.title, a.activity_date), '[]'::jsonb));
end;
$$;

create or replace function public.vacation_export_rows(p_campaign uuid)
returns table (activity_date date, activity_title text, student_name text, status text,
               points_awarded int, submitted_at timestamptz, reviewed_at timestamptz)
language plpgsql
stable
security definer
set search_path = public
as $$
declare c public.vacation_campaigns%rowtype;
begin
  select * into c from public.vacation_campaigns where id = p_campaign;
  if not found or not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  return query
    select a.activity_date, a.title,
           coalesce(public.vacation_profile_display_name(p.first_name, p.last_name), p.username, 'Student'),
           s.status,
           s.points_awarded, s.submitted_at, s.reviewed_at
    from public.vacation_submissions s
    join public.vacation_activities a on a.id = s.activity_id
    join public.profiles p on p.id = s.student_id
    where s.campaign_id = p_campaign
    order by a.activity_date, 3;
end;
$$;

alter table public.vacation_campaigns          enable row level security;
alter table public.vacation_streak_milestones  enable row level security;
alter table public.vacation_activities         enable row level security;
alter table public.vacation_submissions        enable row level security;
alter table public.vacation_point_events       enable row level security;
alter table public.vacation_student_progress   enable row level security;

drop policy if exists vc_select on public.vacation_campaigns;
drop policy if exists vc_insert on public.vacation_campaigns;
drop policy if exists vc_update on public.vacation_campaigns;
drop policy if exists vc_delete on public.vacation_campaigns;
create policy vc_select on public.vacation_campaigns for select to authenticated
  using (status in ('active', 'paused') or public.vacation_is_staff());
create policy vc_insert on public.vacation_campaigns for insert to authenticated
  with check (public.vacation_is_admin());
create policy vc_update on public.vacation_campaigns for update to authenticated
  using (public.vacation_is_admin()) with check (public.vacation_is_admin());
create policy vc_delete on public.vacation_campaigns for delete to authenticated
  using (public.vacation_is_admin());

drop policy if exists vm_select on public.vacation_streak_milestones;
drop policy if exists vm_write on public.vacation_streak_milestones;
create policy vm_select on public.vacation_streak_milestones for select to authenticated
  using (true);
create policy vm_write on public.vacation_streak_milestones for all to authenticated
  using (public.vacation_is_admin()) with check (public.vacation_is_admin());

drop policy if exists va_select on public.vacation_activities;
drop policy if exists va_write on public.vacation_activities;
create policy va_select on public.vacation_activities for select to authenticated
  using (public.vacation_is_staff()
         or (is_active and exists (select 1 from public.vacation_campaigns c
                                   where c.id = campaign_id and c.status = 'active')));
create policy va_write on public.vacation_activities for all to authenticated
  using (public.vacation_is_admin()) with check (public.vacation_is_admin());

drop policy if exists vs_select on public.vacation_submissions;
create policy vs_select on public.vacation_submissions for select to authenticated
  using (student_id = auth.uid() or public.vacation_is_staff());

drop policy if exists vpe_select on public.vacation_point_events;
create policy vpe_select on public.vacation_point_events for select to authenticated
  using (student_id = auth.uid() or public.vacation_is_staff());

drop policy if exists vsp_select on public.vacation_student_progress;
create policy vsp_select on public.vacation_student_progress for select to authenticated
  using (student_id = auth.uid() or public.vacation_is_staff());

revoke all on public.vacation_campaigns, public.vacation_streak_milestones,
              public.vacation_activities, public.vacation_submissions,
              public.vacation_point_events, public.vacation_student_progress
  from anon, authenticated, public;

grant select, insert, update, delete on
  public.vacation_campaigns, public.vacation_streak_milestones, public.vacation_activities
  to authenticated;
grant select on
  public.vacation_submissions, public.vacation_point_events, public.vacation_student_progress
  to authenticated;
grant all on
  public.vacation_campaigns, public.vacation_streak_milestones, public.vacation_activities,
  public.vacation_submissions, public.vacation_point_events, public.vacation_student_progress
  to service_role;

revoke execute on function
  public.vacation_my_role(),
  public.vacation_is_staff(), public.vacation_is_admin(),
  public.vacation_profile_display_name(text, text),
  public.vacation_submit_activity(uuid, text, text),
  public.vacation_review_submission(uuid, text, int, text),
  public.vacation_seed_poster_drafts(uuid),
  public.vacation_student_overview(),
  public.vacation_leaderboard(uuid, int),
  public.vacation_participation_stats(uuid),
  public.vacation_export_rows(uuid),
  public.vacation_notify(uuid, text, text),
  public.vacation_refresh_progress(uuid, uuid, date),
  public.vacation_activity_guard()
  from public, anon, authenticated;

grant execute on function
  public.vacation_my_role(),
  public.vacation_is_staff(), public.vacation_is_admin(),
  public.vacation_submit_activity(uuid, text, text),
  public.vacation_review_submission(uuid, text, int, text),
  public.vacation_seed_poster_drafts(uuid),
  public.vacation_student_overview(),
  public.vacation_leaderboard(uuid, int),
  public.vacation_participation_stats(uuid),
  public.vacation_export_rows(uuid)
  to authenticated;

grant execute on function
  public.vacation_my_role(),
  public.vacation_is_staff(), public.vacation_is_admin(),
  public.vacation_submit_activity(uuid, text, text),
  public.vacation_review_submission(uuid, text, int, text),
  public.vacation_seed_poster_drafts(uuid),
  public.vacation_student_overview(),
  public.vacation_leaderboard(uuid, int),
  public.vacation_participation_stats(uuid),
  public.vacation_export_rows(uuid),
  public.vacation_notify(uuid, text, text),
  public.vacation_refresh_progress(uuid, uuid, date),
  public.vacation_activity_guard()
  to service_role;

commit;


-- >>> FILE: 20261013120000_admin_lifetime_points_reset.sql
-- Migration: Admin Lifetime Points Reset with High Security and Audit Trail
-- Allows administrators to reset student lifetime points to zero (school-wide, by class, or selected students)
-- Enforces:
-- 1. Must be authenticated with 'admin' role in profiles or super_admins
-- 2. Requires exact confirmation phrase 'RESET LIFETIME POINTS'
-- 3. Requires a minimum 5-character reason for audit trail
-- 4. Automatically zeroes profiles.points and profiles.monthly_points
-- 5. Immutably logs the operation in public.points_reset_audit
-- 6. Optimizes triggers so level-up and badge checks DO NOT run during points resets (avoids statement timeout)

-- ====================================================================
-- 1. CRITICAL PERFORMANCE FIX: PREVENT TRIGGER RUNAWAY ON BULK POINT RESETS
-- ====================================================================
-- Previously, trg_profile_points_badge and notify_level_up fired on ANY update to points.
-- When 500+ student points were reset, check_and_award_badges ran 8+ subqueries PER STUDENT,
-- totaling thousands of heavy relational queries in a single statement, causing statement timeout.
-- These triggers must ONLY fire when points increase (positive delta), never on resets or reductions!

DROP TRIGGER IF EXISTS trg_profile_points_badge ON public.profiles;
CREATE TRIGGER trg_profile_points_badge
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_check_profile_badges();

DROP TRIGGER IF EXISTS notify_level_up ON public.profiles;
CREATE TRIGGER notify_level_up
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (NEW.points > OLD.points)
  EXECUTE FUNCTION public.tg_notify_level_up();

-- ====================================================================
-- 2. AUDIT TABLE FOR RESET OPERATIONS
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.points_reset_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  admin_email text,
  admin_name text,
  scope text NOT NULL CHECK (scope IN ('all_students', 'class', 'selected')),
  target_class text,
  students_affected integer NOT NULL DEFAULT 0,
  total_points_cleared bigint NOT NULL DEFAULT 0,
  reason text NOT NULL,
  notify_students boolean NOT NULL DEFAULT false,
  metadata jsonb DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.points_reset_audit IS 'Immutable audit log of all lifetime points reset operations executed by administrators.';

CREATE INDEX IF NOT EXISTS idx_points_reset_audit_created_at ON public.points_reset_audit(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_points_reset_audit_admin ON public.points_reset_audit(admin_id);

ALTER TABLE public.points_reset_audit ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "points_reset_audit_admin_select" ON public.points_reset_audit;
CREATE POLICY "points_reset_audit_admin_select"
  ON public.points_reset_audit
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'admin'
    )
    OR EXISTS (
      SELECT 1 FROM public.super_admins
      WHERE auth_uid = auth.uid() AND is_active = true
    )
  );

-- ====================================================================
-- 3. ATOMIC RPC: ADMIN RESET LIFETIME POINTS (HIGH SECURITY + OPTIMIZED)
-- ====================================================================
CREATE OR REPLACE FUNCTION public.admin_reset_lifetime_points(
  p_scope text,
  p_target_class text DEFAULT NULL,
  p_student_ids uuid[] DEFAULT NULL,
  p_confirmation_phrase text DEFAULT '',
  p_reason text DEFAULT '',
  p_notify_students boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
SET statement_timeout = '60s'
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_admin_email text;
  v_admin_name text;
  v_students_affected integer := 0;
  v_total_points_cleared bigint := 0;
  v_audit_id uuid;
  v_top_students jsonb;
BEGIN
  -- 0. Set transaction-local statement timeout to 60s to prevent prematurely aborting
  PERFORM set_config('statement_timeout', '60000', true);

  -- 1. Authentication check
  IF v_admin_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  -- 2. Role authorization check (admin only)
  SELECT email, coalesce(trim(first_name || ' ' || last_name), email)
  INTO v_admin_email, v_admin_name
  FROM public.profiles
  WHERE id = v_admin_id AND role = 'admin';

  IF v_admin_email IS NULL THEN
    IF EXISTS (SELECT 1 FROM public.super_admins WHERE auth_uid = v_admin_id AND is_active = true) THEN
      SELECT email, coalesce(trim(first_name || ' ' || last_name), email)
      INTO v_admin_email, v_admin_name
      FROM public.profiles
      WHERE id = v_admin_id;
    ELSE
      RAISE EXCEPTION 'Forbidden: Only school administrators can perform a points reset.';
    END IF;
  END IF;

  -- 3. Security confirmation phrase check
  IF trim(p_confirmation_phrase) <> 'RESET LIFETIME POINTS' THEN
    RAISE EXCEPTION 'Security verification failed: confirmation phrase must be exactly "RESET LIFETIME POINTS".';
  END IF;

  -- 4. Reason validation
  IF trim(coalesce(p_reason, '')) = '' OR length(trim(p_reason)) < 5 THEN
    RAISE EXCEPTION 'A valid reason (minimum 5 characters) is required for the audit log.';
  END IF;

  -- 5. Scope validation
  IF p_scope NOT IN ('all_students', 'class', 'selected') THEN
    RAISE EXCEPTION 'Invalid scope: must be "all_students", "class", or "selected".';
  END IF;

  IF p_scope = 'class' AND (p_target_class IS NULL OR trim(p_target_class) = '') THEN
    RAISE EXCEPTION 'A target class is required when scope is "class".';
  END IF;

  IF p_scope = 'selected' AND (p_student_ids IS NULL OR cardinality(p_student_ids) = 0) THEN
    RAISE EXCEPTION 'At least one student must be selected when scope is "selected".';
  END IF;

  -- 6. Calculate impact and collect top-students snapshot before wipe
  IF p_scope = 'all_students' THEN
    SELECT count(*), coalesce(sum(points), 0)
    INTO v_students_affected, v_total_points_cleared
    FROM public.profiles
    WHERE role = 'student' AND (points > 0 OR monthly_points > 0);

    SELECT jsonb_agg(sub) INTO v_top_students
    FROM (
      SELECT id, first_name, last_name, student_class, points
      FROM public.profiles
      WHERE role = 'student' AND points > 0
      ORDER BY points DESC
      LIMIT 10
    ) sub;

  ELSIF p_scope = 'class' THEN
    SELECT count(*), coalesce(sum(points), 0)
    INTO v_students_affected, v_total_points_cleared
    FROM public.profiles
    WHERE role = 'student' AND student_class = p_target_class AND (points > 0 OR monthly_points > 0);

    SELECT jsonb_agg(sub) INTO v_top_students
    FROM (
      SELECT id, first_name, last_name, student_class, points
      FROM public.profiles
      WHERE role = 'student' AND student_class = p_target_class AND points > 0
      ORDER BY points DESC
      LIMIT 10
    ) sub;

  ELSE -- 'selected'
    SELECT count(*), coalesce(sum(points), 0)
    INTO v_students_affected, v_total_points_cleared
    FROM public.profiles
    WHERE role = 'student' AND id = ANY(p_student_ids) AND (points > 0 OR monthly_points > 0);

    SELECT jsonb_agg(sub) INTO v_top_students
    FROM (
      SELECT id, first_name, last_name, student_class, points
      FROM public.profiles
      WHERE role = 'student' AND id = ANY(p_student_ids) AND points > 0
      ORDER BY points DESC
      LIMIT 10
    ) sub;
  END IF;

  -- 7. Execute reset ONLY on rows that actually have points > 0 to minimize locks & I/O
  IF p_scope = 'all_students' THEN
    UPDATE public.profiles
    SET points = 0, monthly_points = 0, updated_at = now()
    WHERE role = 'student' AND (points > 0 OR monthly_points > 0);

  ELSIF p_scope = 'class' THEN
    UPDATE public.profiles
    SET points = 0, monthly_points = 0, updated_at = now()
    WHERE role = 'student' AND student_class = p_target_class AND (points > 0 OR monthly_points > 0);

  ELSE -- 'selected'
    UPDATE public.profiles
    SET points = 0, monthly_points = 0, updated_at = now()
    WHERE role = 'student' AND id = ANY(p_student_ids) AND (points > 0 OR monthly_points > 0);
  END IF;

  -- 8. Optionally notify affected students (only students who actually had points cleared)
  IF p_notify_students AND v_students_affected > 0 THEN
    IF p_scope = 'all_students' THEN
      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      SELECT 
        'Lifetime Points Reset',
        'Your library lifetime experience points have been reset by the school administrator. Reason: ' || trim(p_reason),
        'points',
        id,
        v_admin_id
      FROM public.profiles
      WHERE role = 'student' AND (points > 0 OR monthly_points > 0);

    ELSIF p_scope = 'class' THEN
      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      SELECT 
        'Lifetime Points Reset',
        'Your library lifetime experience points have been reset by the school administrator. Reason: ' || trim(p_reason),
        'points',
        id,
        v_admin_id
      FROM public.profiles
      WHERE role = 'student' AND student_class = p_target_class AND (points > 0 OR monthly_points > 0);

    ELSE -- 'selected'
      INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
      SELECT 
        'Lifetime Points Reset',
        'Your library lifetime experience points have been reset by the school administrator. Reason: ' || trim(p_reason),
        'points',
        id,
        v_admin_id
      FROM public.profiles
      WHERE role = 'student' AND id = ANY(p_student_ids);
    END IF;
  END IF;

  -- 9. Record in points_reset_audit
  INSERT INTO public.points_reset_audit (
    admin_id,
    admin_email,
    admin_name,
    scope,
    target_class,
    students_affected,
    total_points_cleared,
    reason,
    notify_students,
    metadata
  ) VALUES (
    v_admin_id,
    v_admin_email,
    v_admin_name,
    p_scope,
    p_target_class,
    v_students_affected,
    v_total_points_cleared,
    trim(p_reason),
    p_notify_students,
    jsonb_build_object(
      'top_students_before_reset', coalesce(v_top_students, '[]'::jsonb),
      'executed_at', now()
    )
  )
  RETURNING id INTO v_audit_id;

  -- 10. Return result
  RETURN jsonb_build_object(
    'success', true,
    'students_affected', v_students_affected,
    'total_points_cleared', v_total_points_cleared,
    'scope', p_scope,
    'target_class', p_target_class,
    'audit_id', v_audit_id
  );
END;
$$;

-- Revoke from public, anon; grant to authenticated
REVOKE ALL ON FUNCTION public.admin_reset_lifetime_points(text, text, uuid[], text, text, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_reset_lifetime_points(text, text, uuid[], text, text, boolean) TO authenticated;

-- ====================================================================
-- 4. RPC: GET POINTS RESET AUDIT LOGS
-- ====================================================================
CREATE OR REPLACE FUNCTION public.get_points_reset_audit(p_limit integer DEFAULT 50)
RETURNS TABLE (
  id uuid,
  admin_id uuid,
  admin_email text,
  admin_name text,
  scope text,
  target_class text,
  students_affected integer,
  total_points_cleared bigint,
  reason text,
  notify_students boolean,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT 
    pra.id,
    pra.admin_id,
    pra.admin_email,
    pra.admin_name,
    pra.scope,
    pra.target_class,
    pra.students_affected,
    pra.total_points_cleared,
    pra.reason,
    pra.notify_students,
    pra.created_at
  FROM public.points_reset_audit pra
  WHERE EXISTS (
    SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'
  ) OR EXISTS (
    SELECT 1 FROM public.super_admins WHERE auth_uid = auth.uid() AND is_active = true
  )
  ORDER BY pra.created_at DESC
  LIMIT coalesce(p_limit, 50);
$$;

REVOKE ALL ON FUNCTION public.get_points_reset_audit(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_points_reset_audit(integer) TO authenticated;


-- >>> FILE: 20261013130000_vacation_teams_and_invites.sql
-- ====================================================================
-- Vacation Teams, Peer Search & Invitation Acceptance Migration
-- Supports 14 October Registration & Team Formation
-- Tenant DBs: no school_id, one active campaign per tenant
-- ====================================================================

create table if not exists public.vacation_teams (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references public.vacation_campaigns(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  event_title text not null,
  activity_id text,
  leader_id uuid references public.profiles(id) on delete cascade not null,
  created_at timestamptz not null default now()
);

create table if not exists public.vacation_team_members (
  id uuid primary key default gen_random_uuid(),
  team_id uuid references public.vacation_teams(id) on delete cascade not null,
  user_id uuid references public.profiles(id) on delete cascade not null,
  role text not null check (role in ('leader', 'member')),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (team_id, user_id)
);

create index if not exists idx_vacation_teams_leader on public.vacation_teams(leader_id);
create index if not exists idx_vacation_team_members_user on public.vacation_team_members(user_id);
create index if not exists idx_vacation_team_members_team on public.vacation_team_members(team_id);

alter table public.vacation_teams enable row level security;
alter table public.vacation_team_members enable row level security;

-- Policies: Authenticated users can read teams and members
create policy "Vacation teams are readable by authenticated users"
  on public.vacation_teams for select to authenticated using (true);

create policy "Leaders can insert vacation teams"
  on public.vacation_teams for insert to authenticated
  with check (leader_id = auth.uid());

create policy "Leaders can delete their own vacation teams"
  on public.vacation_teams for delete to authenticated
  using (leader_id = auth.uid());

create policy "Vacation team members are readable by authenticated users"
  on public.vacation_team_members for select to authenticated using (true);

create policy "Leaders can insert vacation team members"
  on public.vacation_team_members for insert to authenticated
  with check (
    exists (
      select 1 from public.vacation_teams t
      where t.id = team_id and t.leader_id = auth.uid()
    )
  );

create policy "Users can update their own invitation status"
  on public.vacation_team_members for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Search peers by Admission Number OR Name across all student grades
create or replace function public.vacation_search_peers(p_query text)
returns table (
  id uuid,
  first_name text,
  last_name text,
  student_class text,
  admission_number text,
  avatar_url text
)
language sql
stable
security definer
set search_path = public
as $$
  select
    p.id,
    p.first_name,
    p.last_name,
    p.student_class,
    p.admission_number,
    p.avatar_url
  from public.profiles p
  where p.role = 'student'
    and p.is_approved = true
    and (
      p.admission_number ilike '%' || btrim(p_query) || '%'
      or p.first_name ilike '%' || btrim(p_query) || '%'
      or p.last_name ilike '%' || btrim(p_query) || '%'
      or p.username ilike '%' || btrim(p_query) || '%'
    )
  order by p.first_name asc
  limit 15;
$$;

grant execute on function public.vacation_search_peers(text) to authenticated;


-- >>> FILE: 20261013160000_limit_one_book_review_per_day.sql
-- Limit book reviews to at most 1 per day per user
CREATE OR REPLACE FUNCTION public.tg_validate_book_review()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_text text := btrim(coalesce(NEW.review_text,''));
  v_count int;
  v_words int;
  v_unique_words int;
BEGIN
  IF public.is_staff_or_admin(auth.uid()) AND auth.uid() IS DISTINCT FROM NEW.user_id THEN
    RETURN NEW;
  END IF;
  IF length(v_text) < 400 THEN
    RAISE EXCEPTION 'Review must be at least 400 characters long.';
  END IF;
  -- spam checks: repeated characters, too few distinct words
  IF v_text ~ '(.)\1{6,}' THEN
    RAISE EXCEPTION 'Review looks like spam (repeated characters). Please write genuine thoughts.';
  END IF;
  SELECT count(*), count(DISTINCT lower(w)) INTO v_words, v_unique_words
  FROM regexp_split_to_table(v_text, '\s+') w WHERE length(w) > 0;
  IF v_words < 60 OR v_unique_words < 35 OR v_unique_words::numeric / GREATEST(v_words,1) < 0.4 THEN
    RAISE EXCEPTION 'Review looks repetitive. Please write a genuine review in your own words.';
  END IF;
  -- no copy-pasting the same text across reviews
  IF EXISTS (SELECT 1 FROM public.book_reviews
             WHERE id IS DISTINCT FROM NEW.id
               AND lower(regexp_replace(review_text,'\s+','','g')) = lower(regexp_replace(v_text,'\s+','','g'))) THEN
    RAISE EXCEPTION 'This review text has already been used. Please write an original review.';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT count(*) INTO v_count FROM public.book_reviews
    WHERE user_id = NEW.user_id AND created_at >= date_trunc('day', now());
    IF v_count >= 1 THEN
      RAISE EXCEPTION 'You can post at most 1 book review per day. Try again tomorrow.';
    END IF;
  END IF;
  NEW.review_text := v_text;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_validate_book_review ON public.book_reviews;
CREATE TRIGGER trg_validate_book_review BEFORE INSERT OR UPDATE OF review_text ON public.book_reviews
FOR EACH ROW EXECUTE FUNCTION public.tg_validate_book_review();

REVOKE EXECUTE ON FUNCTION public.tg_validate_book_review() FROM public, anon, authenticated;


-- >>> FILE: 20261014100000_daily_story_reward.sql
-- Migration: Daily Instagram Story Reward (+200 XP per day with screenshot proof)

-- 1. Table: instagram_story_submissions
CREATE TABLE IF NOT EXISTS instagram_story_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  screenshot_url text NOT NULL,
  claimed_date date NOT NULL DEFAULT CURRENT_DATE,
  points_awarded integer NOT NULL DEFAULT 200,
  status text NOT NULL DEFAULT 'approved',
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT instagram_story_submissions_user_date_uniq UNIQUE (user_id, claimed_date)
);

-- Enable RLS
ALTER TABLE instagram_story_submissions ENABLE ROW LEVEL SECURITY;

-- Drop old policies if re-running
DO $$
BEGIN
  DROP POLICY IF EXISTS "Students can view own story submissions" ON instagram_story_submissions;
  DROP POLICY IF EXISTS "Staff can view all story submissions" ON instagram_story_submissions;
END $$;

-- Students can read their own submissions
CREATE POLICY "Students can view own story submissions"
  ON instagram_story_submissions FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

-- Staff/Admins can view all submissions for review/audit
CREATE POLICY "Staff can view all story submissions"
  ON instagram_story_submissions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE id = auth.uid() AND role IN ('admin', 'teacher')
    )
  );

-- 2. Add column to profiles if not present
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS last_story_claimed_at timestamptz;

-- 3. RPC: claim_daily_story_reward
--    - Validates max 1 claim per calendar day
--    - Stores screenshot proof URL
--    - Atomically credits 200 XP to user
--    - Sends celebratory notification
CREATE OR REPLACE FUNCTION claim_daily_story_reward(p_screenshot_url text)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id     uuid    := auth.uid();
  v_reward      integer := 200;
  v_already     boolean;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  IF p_screenshot_url IS NULL OR length(trim(p_screenshot_url)) = 0 THEN
    RETURN json_build_object('success', false, 'reason', 'missing_screenshot');
  END IF;

  -- Check if already claimed today
  SELECT EXISTS (
    SELECT 1 FROM instagram_story_submissions
    WHERE user_id = v_user_id AND claimed_date = CURRENT_DATE
  ) INTO v_already;

  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed_today');
  END IF;

  -- Record submission
  INSERT INTO instagram_story_submissions (
    user_id,
    screenshot_url,
    claimed_date,
    points_awarded,
    status
  ) VALUES (
    v_user_id,
    p_screenshot_url,
    CURRENT_DATE,
    v_reward,
    'approved'
  );

  -- Credit XP atomically
  UPDATE profiles
  SET
    points                = points + v_reward,
    monthly_points        = monthly_points + v_reward,
    last_story_claimed_at = now()
  WHERE id = v_user_id;

  -- Send notification
  INSERT INTO notifications (target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_user_id,
    v_user_id,
    '📸 Instagram Story Bonus! +200 XP',
    'Your Instagram Story was verified! +200 XP credited. Share again tomorrow to earn more!',
    'points',
    false
  );

  RETURN json_build_object(
    'success', true,
    'points_awarded', v_reward,
    'claimed_date', CURRENT_DATE
  );
END;
$$;

-- 4. RPC: get_daily_story_status
CREATE OR REPLACE FUNCTION get_daily_story_status()
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id       uuid := auth.uid();
  v_claimed_today boolean := false;
  v_last_claimed  timestamptz;
  v_total_stories integer := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('claimed_today', false, 'total_stories', 0);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM instagram_story_submissions
    WHERE user_id = v_user_id AND claimed_date = CURRENT_DATE
  ) INTO v_claimed_today;

  SELECT count(*), max(created_at)
  INTO v_total_stories, v_last_claimed
  FROM instagram_story_submissions
  WHERE user_id = v_user_id;

  RETURN json_build_object(
    'claimed_today', v_claimed_today,
    'last_claimed_at', v_last_claimed,
    'total_stories', COALESCE(v_total_stories, 0)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION claim_daily_story_reward(text) TO authenticated;
GRANT EXECUTE ON FUNCTION get_daily_story_status() TO authenticated;


-- >>> FILE: 20261014110000_invite_system.sql
-- ============================================================
-- DLMS Student Invite System
-- Migration: 20261014_invite_system.sql
-- ============================================================

-- 1. Add invite tracking columns to profiles
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS invite_code text UNIQUE,
  ADD COLUMN IF NOT EXISTS invite_reward_claimed boolean NOT NULL DEFAULT false;

-- 2. Auto-generate short invite codes for all existing student profiles
UPDATE profiles
SET invite_code = substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)
WHERE invite_code IS NULL AND role = 'student';

-- 3. Trigger function to auto-assign invite code on new student profile creation
CREATE OR REPLACE FUNCTION assign_invite_code()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.invite_code IS NULL AND (NEW.role = 'student' OR NEW.role IS NULL) THEN
    NEW.invite_code := substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_assign_invite_code ON profiles;
CREATE TRIGGER trg_assign_invite_code
  BEFORE INSERT ON profiles
  FOR EACH ROW EXECUTE FUNCTION assign_invite_code();

-- 4. RPC: resolve invite code → inviter profile info
--    Accepts either the short invite_code OR the admission_number
CREATE OR REPLACE FUNCTION resolve_invite_code(p_code text)
RETURNS TABLE(inviter_id uuid, inviter_name text, invite_code text)
LANGUAGE sql SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    id                                                    AS inviter_id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,'')) AS inviter_name,
    profiles.invite_code                                  AS invite_code
  FROM profiles
  WHERE (profiles.invite_code = p_code OR admission_number = p_code)
    AND role = 'student'
  LIMIT 1;
$$;

-- 5. RPC: claim invite reward (called by the newly-logged-in student)
--    - Idempotent: safe to call multiple times; only awards once per claimer
--    - Awards 250 XP to the INVITER's profile.points + monthly_points
--    - Marks the CLAIMER's invite_reward_claimed = true
CREATE OR REPLACE FUNCTION claim_invite_reward(p_inviter_id uuid)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_claimer_id  uuid    := auth.uid();
  v_already     boolean;
  v_reward      integer := 250;
BEGIN
  -- Safety: must be authenticated
  IF v_claimer_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  -- Self-invite guard
  IF p_inviter_id = v_claimer_id THEN
    RETURN json_build_object('success', false, 'reason', 'self_invite');
  END IF;

  -- Idempotency: check if claimer already redeemed an invite reward
  SELECT invite_reward_claimed INTO v_already
  FROM profiles
  WHERE id = v_claimer_id;

  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  -- Mark claimer as redeemed (prevents double-award on subsequent logins)
  UPDATE profiles
  SET invite_reward_claimed = true
  WHERE id = v_claimer_id;

  -- Award inviter XP (atomic increment)
  UPDATE profiles
  SET
    points         = points + v_reward,
    monthly_points = monthly_points + v_reward
  WHERE id = p_inviter_id
    AND role = 'student';

  -- Notify inviter
  INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    p_inviter_id,
    v_claimer_id,
    '🎉 Invite Reward! +250 XP',
    'A friend joined DLMS using your invite link. You earned 250 XP!',
    'points',
    false
  );

  RETURN json_build_object('success', true, 'points_awarded', v_reward);
END;
$$;

-- 6. Grant execute to authenticated users
GRANT EXECUTE ON FUNCTION resolve_invite_code(text) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION claim_invite_reward(uuid) TO authenticated;

-- 7. Add Instagram Story reward tracking to profiles
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS instagram_reward_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS instagram_story_shared_at timestamptz;

-- 8. RPC: claim_instagram_story_reward
--    - Awards 250 XP to the user for sharing DLMS on Instagram Story
--    - Idempotent: can only be claimed once per user
CREATE OR REPLACE FUNCTION claim_instagram_story_reward()
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id     uuid    := auth.uid();
  v_already     boolean;
  v_reward      integer := 250;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  SELECT instagram_reward_claimed INTO v_already
  FROM profiles
  WHERE id = v_user_id;

  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  UPDATE profiles
  SET
    points                    = points + v_reward,
    monthly_points            = monthly_points + v_reward,
    instagram_reward_claimed  = true,
    instagram_story_shared_at = now()
  WHERE id = v_user_id;

  INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_user_id,
    v_user_id,
    '📸 Instagram Story Bonus! +250 XP',
    'You shared DLMS on your Instagram Story and earned 250 XP!',
    'points',
    false
  );

  RETURN json_build_object('success', true, 'points_awarded', v_reward);
END;
$$;

GRANT EXECUTE ON FUNCTION claim_instagram_story_reward() TO authenticated;

-- 9. Daily Instagram Story Reward with Screenshot Proof (Max 1 per day, +200 XP)
CREATE TABLE IF NOT EXISTS instagram_story_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  screenshot_url text NOT NULL,
  claimed_date date NOT NULL DEFAULT CURRENT_DATE,
  points_awarded integer NOT NULL DEFAULT 200,
  status text NOT NULL DEFAULT 'approved',
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT instagram_story_submissions_user_date_uniq UNIQUE (user_id, claimed_date)
);

ALTER TABLE instagram_story_submissions ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  DROP POLICY IF EXISTS "Students can view own story submissions" ON instagram_story_submissions;
  DROP POLICY IF EXISTS "Staff can view all story submissions" ON instagram_story_submissions;
END $$;

CREATE POLICY "Students can view own story submissions"
  ON instagram_story_submissions FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

CREATE POLICY "Staff can view all story submissions"
  ON instagram_story_submissions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE id = auth.uid() AND role IN ('admin', 'teacher')
    )
  );

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS last_story_claimed_at timestamptz;

CREATE OR REPLACE FUNCTION claim_daily_story_reward(p_screenshot_url text)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id     uuid    := auth.uid();
  v_reward      integer := 200;
  v_already     boolean;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  IF p_screenshot_url IS NULL OR length(trim(p_screenshot_url)) = 0 THEN
    RETURN json_build_object('success', false, 'reason', 'missing_screenshot');
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM instagram_story_submissions
    WHERE user_id = v_user_id AND claimed_date = CURRENT_DATE
  ) INTO v_already;

  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed_today');
  END IF;

  INSERT INTO instagram_story_submissions (
    user_id,
    screenshot_url,
    claimed_date,
    points_awarded,
    status
  ) VALUES (
    v_user_id,
    p_screenshot_url,
    CURRENT_DATE,
    v_reward,
    'approved'
  );

  UPDATE profiles
  SET
    points                = points + v_reward,
    monthly_points        = monthly_points + v_reward,
    last_story_claimed_at = now()
  WHERE id = v_user_id;

  INSERT INTO notifications (target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_user_id,
    v_user_id,
    '📸 Instagram Story Bonus! +200 XP',
    'Your Instagram Story screenshot was accepted! +200 XP credited. Share again tomorrow!',
    'points',
    false
  );

  RETURN json_build_object(
    'success', true,
    'points_awarded', v_reward,
    'claimed_date', CURRENT_DATE
  );
END;
$$;

CREATE OR REPLACE FUNCTION get_daily_story_status()
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id       uuid := auth.uid();
  v_claimed_today boolean := false;
  v_last_claimed  timestamptz;
  v_total_stories integer := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('claimed_today', false, 'total_stories', 0);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM instagram_story_submissions
    WHERE user_id = v_user_id AND claimed_date = CURRENT_DATE
  ) INTO v_claimed_today;

  SELECT count(*), max(created_at)
  INTO v_total_stories, v_last_claimed
  FROM instagram_story_submissions
  WHERE user_id = v_user_id;

  RETURN json_build_object(
    'claimed_today', v_claimed_today,
    'last_claimed_at', v_last_claimed,
    'total_stories', COALESCE(v_total_stories, 0)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION claim_daily_story_reward(text) TO authenticated;
GRANT EXECUTE ON FUNCTION get_daily_story_status() TO authenticated;



-- >>> FILE: 20261015090000_fix_invite_grants.sql
-- ============================================================
-- FIX: Re-create & grant claim_invite_reward for both overloads
-- Run this in Supabase SQL Editor (Dashboard → SQL Editor → New Query)
-- ============================================================

-- 1. Ensure student_invites table exists (idempotent)
CREATE TABLE IF NOT EXISTS student_invites (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inviter_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  invited_user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  points_awarded integer NOT NULL DEFAULT 250,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT student_invites_invited_uniq UNIQUE (invited_user_id)
);

ALTER TABLE student_invites ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view invites they made or received" ON student_invites;
DROP POLICY IF EXISTS "Staff can view all student invites" ON student_invites;

CREATE POLICY "Users can view invites they made or received"
  ON student_invites FOR SELECT
  TO authenticated
  USING (inviter_id = auth.uid() OR invited_user_id = auth.uid());

CREATE POLICY "Staff can view all student invites"
  ON student_invites FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE id = auth.uid() AND role IN ('admin', 'teacher')
    )
  );

-- 2. Ensure required profile columns exist
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS invite_code text,
  ADD COLUMN IF NOT EXISTS invite_reward_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS invited_by uuid REFERENCES profiles(id) ON DELETE SET NULL;

-- 3. REPLACE the TEXT overload of claim_invite_reward
--    (Awards +250 XP to both invited friend AND inviter atomically)
CREATE OR REPLACE FUNCTION claim_invite_reward(p_code text)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_claimer_id    uuid := auth.uid();
  v_inviter_id    uuid;
  v_inviter_name  text;
  v_already       boolean;
  v_reward        integer := 250;
  v_inviter_count integer;
  v_claimer_role  text;
BEGIN
  -- Must be authenticated
  IF v_claimer_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  IF p_code IS NULL OR length(trim(p_code)) = 0 THEN
    RETURN json_build_object('success', false, 'reason', 'missing_code');
  END IF;

  -- Only students can claim
  SELECT role, invite_reward_claimed INTO v_claimer_role, v_already
  FROM profiles
  WHERE id = v_claimer_id;

  IF v_claimer_role IS DISTINCT FROM 'student' THEN
    RETURN json_build_object('success', false, 'reason', 'students_only');
  END IF;

  -- Idempotency: already claimed
  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  IF EXISTS (SELECT 1 FROM student_invites WHERE invited_user_id = v_claimer_id) THEN
    UPDATE profiles SET invite_reward_claimed = true WHERE id = v_claimer_id;
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  -- Resolve inviter (by admission_number, invite_code, or username)
  SELECT
    id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,''))
  INTO v_inviter_id, v_inviter_name
  FROM profiles
  WHERE (
    lower(trim(coalesce(invite_code, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(admission_number, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(username, ''))) = lower(trim(p_code))
  )
  AND role = 'student'
  LIMIT 1;

  IF v_inviter_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'invalid_code');
  END IF;

  -- Self-invite guard
  IF v_inviter_id = v_claimer_id THEN
    RETURN json_build_object('success', false, 'reason', 'self_invite');
  END IF;

  -- Check inviter's existing invite count (for cap)
  SELECT count(*) INTO v_inviter_count
  FROM student_invites
  WHERE inviter_id = v_inviter_id;

  -- Record the invite link
  INSERT INTO student_invites (inviter_id, invited_user_id, points_awarded)
  VALUES (v_inviter_id, v_claimer_id, v_reward);

  -- Award invited friend (claimer) +250 XP
  UPDATE profiles
  SET
    points                = COALESCE(points, 0) + v_reward,
    monthly_points        = COALESCE(monthly_points, 0) + v_reward,
    invite_reward_claimed = true,
    invited_by            = v_inviter_id
  WHERE id = v_claimer_id;

  -- Award inviter +250 XP (max 10 invites / 2500 XP cap)
  IF COALESCE(v_inviter_count, 0) < 10 THEN
    UPDATE profiles
    SET
      points         = COALESCE(points, 0) + v_reward,
      monthly_points = COALESCE(monthly_points, 0) + v_reward
    WHERE id = v_inviter_id;

    INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
    VALUES (
      v_inviter_id, v_claimer_id,
      '🎉 Invite Reward! +250 XP',
      'A friend joined DLMS using your invite link! +250 XP credited.',
      'points', false
    );
  END IF;

  -- Notify invited friend
  INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_claimer_id, v_inviter_id,
    '🎉 Welcome Bonus! +250 XP',
    'Welcome to DLMS! You earned 250 XP for joining via your classmate''s invite.',
    'points', false
  );

  RETURN json_build_object(
    'success', true,
    'points_awarded', v_reward,
    'inviter_name', v_inviter_name,
    'inviter_id', v_inviter_id
  );
END;
$$;

-- 4. REPLACE the UUID overload (backward compat)
CREATE OR REPLACE FUNCTION claim_invite_reward(p_inviter_id uuid)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_code text;
BEGIN
  SELECT COALESCE(admission_number, invite_code) INTO v_code
  FROM profiles
  WHERE id = p_inviter_id;

  IF v_code IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'inviter_not_found');
  END IF;

  RETURN claim_invite_reward(v_code);
END;
$$;

-- 5. REPLACE get_my_invite_stats (idempotent)
CREATE OR REPLACE FUNCTION get_my_invite_stats()
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id  uuid := auth.uid();
  v_count    integer := 0;
  v_total_xp integer := 0;
  v_friends  json := '[]'::json;
  v_claimed  boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object('invite_count', 0, 'total_xp', 0, 'friends', '[]'::json, 'invite_reward_claimed', false);
  END IF;

  SELECT invite_reward_claimed INTO v_claimed
  FROM profiles WHERE id = v_user_id;

  SELECT count(*), COALESCE(sum(points_awarded), 0)
  INTO v_count, v_total_xp
  FROM student_invites WHERE inviter_id = v_user_id;

  SELECT json_agg(f) INTO v_friends
  FROM (
    SELECT p.first_name, p.last_name, p.admission_number, si.created_at, si.points_awarded
    FROM student_invites si
    JOIN profiles p ON p.id = si.invited_user_id
    WHERE si.inviter_id = v_user_id
    ORDER BY si.created_at DESC
    LIMIT 20
  ) f;

  RETURN json_build_object(
    'invite_count', COALESCE(v_count, 0),
    'total_xp', COALESCE(v_total_xp, 0),
    'friends', COALESCE(v_friends, '[]'::json),
    'invite_reward_claimed', COALESCE(v_claimed, false)
  );
END;
$$;

-- 6. REPLACE resolve_invite_code (case-insensitive)
CREATE OR REPLACE FUNCTION resolve_invite_code(p_code text)
RETURNS TABLE(inviter_id uuid, inviter_name text, invite_code text)
LANGUAGE sql SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    id AS inviter_id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,'')) AS inviter_name,
    profiles.invite_code AS invite_code
  FROM profiles
  WHERE (
    lower(trim(coalesce(profiles.invite_code, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(profiles.admission_number, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(profiles.username, ''))) = lower(trim(p_code))
  )
  AND role = 'student'
  LIMIT 1;
$$;

-- 7. GRANT EXECUTE — this is the critical step that was missing
GRANT EXECUTE ON FUNCTION resolve_invite_code(text) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION claim_invite_reward(text) TO authenticated;
GRANT EXECUTE ON FUNCTION claim_invite_reward(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION get_my_invite_stats() TO authenticated;

-- Verify grants applied (optional check)
SELECT
  p.proname AS function_name,
  pg_get_function_arguments(p.oid) AS args,
  array_agg(acl.privilege_type) AS privileges,
  array_agg(acl.grantee::text) AS grantees
FROM pg_proc p
JOIN LATERAL aclexplode(p.proacl) AS acl ON true
WHERE p.proname IN ('claim_invite_reward', 'get_my_invite_stats', 'resolve_invite_code')
  AND p.pronamespace = 'public'::regnamespace
GROUP BY p.proname, p.oid
ORDER BY p.proname;


-- >>> FILE: 20261015100000_fix_invite_points_and_tracking.sql
-- Migration: Fix student invite points credit and invite tracking
-- 1. Table: student_invites
CREATE TABLE IF NOT EXISTS student_invites (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inviter_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  invited_user_id uuid REFERENCES profiles(id) ON DELETE CASCADE NOT NULL,
  points_awarded integer NOT NULL DEFAULT 250,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT student_invites_invited_uniq UNIQUE (invited_user_id)
);

ALTER TABLE student_invites ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  DROP POLICY IF EXISTS "Users can view invites they made or received" ON student_invites;
  DROP POLICY IF EXISTS "Staff can view all student invites" ON student_invites;
END $$;

CREATE POLICY "Users can view invites they made or received"
  ON student_invites FOR SELECT
  TO authenticated
  USING (inviter_id = auth.uid() OR invited_user_id = auth.uid());

CREATE POLICY "Staff can view all student invites"
  ON student_invites FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE id = auth.uid() AND role IN ('admin', 'teacher')
    )
  );

-- 2. Add columns to profiles if missing
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS invite_code text,
  ADD COLUMN IF NOT EXISTS invite_reward_claimed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS invited_by uuid REFERENCES profiles(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_profiles_invite_code ON profiles(lower(trim(invite_code)));
CREATE INDEX IF NOT EXISTS idx_student_invites_inviter ON student_invites(inviter_id);

-- 3. Resolve invite code (trimmed, case-insensitive, matches admission_number or invite_code or username)
CREATE OR REPLACE FUNCTION resolve_invite_code(p_code text)
RETURNS TABLE(inviter_id uuid, inviter_name text, invite_code text)
LANGUAGE sql SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    id AS inviter_id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,'')) AS inviter_name,
    profiles.invite_code AS invite_code
  FROM profiles
  WHERE (
    lower(trim(coalesce(profiles.invite_code, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(profiles.admission_number, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(profiles.username, ''))) = lower(trim(p_code))
  )
  AND role = 'student'
  LIMIT 1;
$$;

-- 4. RPC: claim_invite_reward(p_code text)
--    - Credits +250 XP to BOTH the invited friend AND the inviter
--    - Records the connection in student_invites
--    - Updates profiles.invite_reward_claimed = true
--    - Enforces max 10 invites cap per inviter
CREATE OR REPLACE FUNCTION claim_invite_reward(p_code text)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_claimer_id    uuid := auth.uid();
  v_inviter_id    uuid;
  v_inviter_name  text;
  v_already       boolean;
  v_reward        integer := 250;
  v_inviter_count integer;
  v_claimer_role  text;
BEGIN
  -- Safety: must be authenticated
  IF v_claimer_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  IF p_code IS NULL OR length(trim(p_code)) = 0 THEN
    RETURN json_build_object('success', false, 'reason', 'missing_code');
  END IF;

  -- Verify claimer is a student
  SELECT role, invite_reward_claimed INTO v_claimer_role, v_already
  FROM profiles
  WHERE id = v_claimer_id;

  IF v_claimer_role IS DISTINCT FROM 'student' THEN
    RETURN json_build_object('success', false, 'reason', 'students_only');
  END IF;

  -- Check if claimer has already claimed an invite reward
  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  IF EXISTS (SELECT 1 FROM student_invites WHERE invited_user_id = v_claimer_id) THEN
    UPDATE profiles SET invite_reward_claimed = true WHERE id = v_claimer_id;
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  -- Resolve inviter from code (admission_number, invite_code, username)
  SELECT
    id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,''))
  INTO v_inviter_id, v_inviter_name
  FROM profiles
  WHERE (
    lower(trim(coalesce(invite_code, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(admission_number, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(username, ''))) = lower(trim(p_code))
  )
  AND role = 'student'
  LIMIT 1;

  IF v_inviter_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'invalid_code');
  END IF;

  -- Self-invite guard
  IF v_inviter_id = v_claimer_id THEN
    RETURN json_build_object('success', false, 'reason', 'self_invite');
  END IF;

  -- Check inviter's invite count
  SELECT count(*) INTO v_inviter_count
  FROM student_invites
  WHERE inviter_id = v_inviter_id;

  -- Record in student_invites
  INSERT INTO student_invites (
    inviter_id,
    invited_user_id,
    points_awarded
  ) VALUES (
    v_inviter_id,
    v_claimer_id,
    v_reward
  );

  -- 1. Award INVITED FRIEND (Claimer) +250 XP
  UPDATE profiles
  SET
    points                = COALESCE(points, 0) + v_reward,
    monthly_points        = COALESCE(monthly_points, 0) + v_reward,
    invite_reward_claimed = true,
    invited_by            = v_inviter_id
  WHERE id = v_claimer_id;

  -- 2. Award INVITER +250 XP (if under max 10 cap)
  IF COALESCE(v_inviter_count, 0) < 10 THEN
    UPDATE profiles
    SET
      points         = COALESCE(points, 0) + v_reward,
      monthly_points = COALESCE(monthly_points, 0) + v_reward
    WHERE id = v_inviter_id;

    -- Notify inviter
    INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
    VALUES (
      v_inviter_id,
      v_claimer_id,
      '🎉 Invite Reward! +250 XP',
      'A friend joined DLMS using your invite link! +250 XP credited.',
      'points',
      false
    );
  END IF;

  -- Notify invited friend
  INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_claimer_id,
    v_inviter_id,
    '🎉 Welcome Bonus! +250 XP',
    'Welcome to DLMS! You earned 250 XP for joining via your classmate''s invite.',
    'points',
    false
  );

  RETURN json_build_object(
    'success', true,
    'points_awarded', v_reward,
    'inviter_name', v_inviter_name,
    'inviter_id', v_inviter_id
  );
END;
$$;

-- 5. Overload for claim_invite_reward(p_inviter_id uuid) for backward compatibility
CREATE OR REPLACE FUNCTION claim_invite_reward(p_inviter_id uuid)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_code text;
BEGIN
  SELECT COALESCE(admission_number, invite_code) INTO v_code
  FROM profiles
  WHERE id = p_inviter_id;

  IF v_code IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'inviter_not_found');
  END IF;

  RETURN claim_invite_reward(v_code);
END;
$$;

-- 6. RPC: get_my_invite_stats()
--    - Accurately counts how many friends this student invited
--    - Returns total XP earned from invites
--    - Returns recent friends list
CREATE OR REPLACE FUNCTION get_my_invite_stats()
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id     uuid := auth.uid();
  v_count       integer := 0;
  v_total_xp    integer := 0;
  v_friends     json := '[]'::json;
  v_claimed     boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RETURN json_build_object(
      'invite_count', 0,
      'total_xp', 0,
      'friends', '[]'::json,
      'invite_reward_claimed', false
    );
  END IF;

  SELECT invite_reward_claimed INTO v_claimed
  FROM profiles
  WHERE id = v_user_id;

  SELECT count(*), COALESCE(sum(points_awarded), 0)
  INTO v_count, v_total_xp
  FROM student_invites
  WHERE inviter_id = v_user_id;

  SELECT json_agg(f) INTO v_friends
  FROM (
    SELECT
      p.first_name,
      p.last_name,
      p.admission_number,
      si.created_at,
      si.points_awarded
    FROM student_invites si
    JOIN profiles p ON p.id = si.invited_user_id
    WHERE si.inviter_id = v_user_id
    ORDER BY si.created_at DESC
    LIMIT 20
  ) f;

  RETURN json_build_object(
    'invite_count', COALESCE(v_count, 0),
    'total_xp', COALESCE(v_total_xp, 0),
    'friends', COALESCE(v_friends, '[]'::json),
    'invite_reward_claimed', COALESCE(v_claimed, false)
  );
END;
$$;

-- 7. Grant execute permissions
GRANT EXECUTE ON FUNCTION resolve_invite_code(text) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION claim_invite_reward(text) TO authenticated;
GRANT EXECUTE ON FUNCTION claim_invite_reward(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION get_my_invite_stats() TO authenticated;

-- 8. Fix badge trigger from aborting cross-user points award
-- When an invite is redeemed, the invited student's session executes an UPDATE on the inviter's profile.
-- The trigger trg_profile_points_badge previously invoked check_and_award_badges, which threw
-- "RAISE EXCEPTION 'Not authorized'" because auth.uid() <> inviter_id, causing the entire claim transaction to abort!
CREATE OR REPLACE FUNCTION public.check_and_award_badges(p_user_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  b record;
  v_val integer;
  v_awarded integer := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 0;
  END IF;
  
  -- If invoked on behalf of another user by a non-staff user (e.g. trigger during points update),
  -- gracefully exit without aborting the parent transaction.
  IF auth.uid() IS NOT NULL AND auth.uid() IS DISTINCT FROM p_user_id AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RETURN 0;
  END IF;

  FOR b IN
    SELECT *
    FROM public.badges
    WHERE is_active = true
      AND criteria_type IS NOT NULL
      AND criteria_type <> 'manual'
      AND criteria_value IS NOT NULL
      AND criteria_value > 0
      AND criteria_type IN (
        'books_read', 'books_issued', 'quizzes_completed', 'login_streak',
        'points', 'posts_count', 'comments_count', 'reviews_count', 'friends_count'
      )
  LOOP
    IF EXISTS (
      SELECT 1 FROM public.badge_awards
      WHERE user_id = p_user_id AND badge_id = b.id
    ) THEN
      CONTINUE;
    END IF;

    v_val := CASE b.criteria_type
      WHEN 'books_read' THEN (
        SELECT COUNT(*)::int FROM public.reading_history
        WHERE user_id = p_user_id AND status = 'approved'
      )
      WHEN 'books_issued' THEN (
        SELECT COUNT(*)::int FROM public.book_issues WHERE user_id = p_user_id
      )
      WHEN 'quizzes_completed' THEN (
        SELECT COUNT(*)::int FROM public.quiz_results WHERE user_id = p_user_id
      )
      WHEN 'login_streak' THEN COALESCE(
        (SELECT current_streak FROM public.login_streaks WHERE user_id = p_user_id), 0
      )
      WHEN 'points' THEN COALESCE(
        (SELECT points FROM public.profiles WHERE id = p_user_id), 0
      )
      WHEN 'posts_count' THEN (
        SELECT COUNT(*)::int FROM public.posts WHERE user_id = p_user_id
      )
      WHEN 'comments_count' THEN (
        SELECT COUNT(*)::int FROM public.post_comments WHERE user_id = p_user_id
      )
      WHEN 'reviews_count' THEN (
        SELECT COUNT(*)::int FROM public.book_reviews WHERE user_id = p_user_id
      )
      WHEN 'friends_count' THEN (
        SELECT COUNT(*)::int FROM public.friendships
        WHERE status = 'accepted'
          AND (requester_id = p_user_id OR addressee_id = p_user_id)
      )
      ELSE NULL
    END;

    IF v_val IS NOT NULL AND v_val >= b.criteria_value THEN
      INSERT INTO public.badge_awards (user_id, badge_id, award_type, note)
      VALUES (p_user_id, b.id, 'auto', 'Automatically awarded')
      ON CONFLICT DO NOTHING;
      v_awarded := v_awarded + 1;
    END IF;
  END LOOP;

  RETURN v_awarded;
END;
$$;

-- Protect the profile badge trigger so it never aborts an update
CREATE OR REPLACE FUNCTION public.tg_check_profile_badges()
RETURNS trigger AS $$
BEGIN
  BEGIN
    IF TG_OP = 'DELETE' THEN
      PERFORM public.check_and_award_badges(OLD.id);
      RETURN OLD;
    END IF;
    PERFORM public.check_and_award_badges(NEW.id);
    RETURN NEW;
  EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
  END;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;



-- >>> FILE: 20261015120000_follow_suggestions_and_connections.sql
-- Migration: Add RPCs for viewing user connections (followers & following) and smart follow suggestions
-- Enables clicking on followers/following count to view list of any user with SECURITY DEFINER
-- Enables follow suggestions on the network page

CREATE OR REPLACE FUNCTION public.get_user_network_connections(
  p_user_id uuid,
  p_type text DEFAULT 'all'
)
RETURNS TABLE (
  id uuid,
  first_name text,
  last_name text,
  username text,
  student_class text,
  role text,
  points integer,
  avatar_url text,
  bio text,
  connection_status text,
  created_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT 
    p.id,
    p.first_name,
    p.last_name,
    p.username,
    p.student_class,
    p.role,
    p.points,
    p.avatar_url,
    p.bio,
    f.status AS connection_status,
    f.created_at
  FROM public.friendships f
  JOIN public.profiles p ON (
    p.id = CASE 
      WHEN f.requester_id = p_user_id THEN f.addressee_id 
      ELSE f.requester_id 
    END
  )
  WHERE f.status = 'accepted'
    AND (f.requester_id = p_user_id OR f.addressee_id = p_user_id)
    AND p.is_approved = true
  ORDER BY p.first_name ASC, f.created_at DESC;
$$;

REVOKE ALL ON FUNCTION public.get_user_network_connections(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_user_network_connections(uuid, text) TO authenticated, anon;

CREATE OR REPLACE FUNCTION public.get_follow_suggestions(
  p_user_id uuid,
  p_limit integer DEFAULT 20
)
RETURNS TABLE (
  id uuid,
  first_name text,
  last_name text,
  username text,
  student_class text,
  role text,
  points integer,
  avatar_url text,
  bio text,
  reason text,
  mutual_count integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_class text;
  v_user_role text;
BEGIN
  -- Get user class and role
  SELECT p.student_class, p.role INTO v_user_class, v_user_role
  FROM public.profiles p
  WHERE p.id = p_user_id;

  RETURN QUERY
  WITH user_friends AS (
    SELECT CASE WHEN requester_id = p_user_id THEN addressee_id ELSE requester_id END AS friend_id
    FROM public.friendships
    WHERE (requester_id = p_user_id OR addressee_id = p_user_id)
      AND status IN ('accepted', 'pending')
  ),
  friends_of_friends AS (
    SELECT 
      CASE WHEN f2.requester_id = uf.friend_id THEN f2.addressee_id ELSE f2.requester_id END AS fof_id,
      COUNT(*)::int AS mutual_count
    FROM user_friends uf
    JOIN public.friendships f2 ON (f2.requester_id = uf.friend_id OR f2.addressee_id = uf.friend_id)
    WHERE f2.status = 'accepted'
      AND f2.requester_id <> p_user_id
      AND f2.addressee_id <> p_user_id
    GROUP BY 1
  ),
  candidates AS (
    SELECT 
      p.id,
      p.first_name,
      p.last_name,
      p.username,
      p.student_class,
      p.role,
      p.points,
      p.avatar_url,
      p.bio,
      COALESCE(fof.mutual_count, 0) AS mutual_count,
      CASE 
        WHEN COALESCE(fof.mutual_count, 0) > 0 THEN fof.mutual_count || ' mutuals'
        WHEN v_user_class IS NOT NULL AND p.student_class = v_user_class THEN 'Class ' || v_user_class
        WHEN v_user_class IS NOT NULL AND LEFT(p.student_class, 2) = LEFT(v_user_class, 2) THEN 'Class ' || p.student_class
        WHEN p.points > 50 THEN 'Top reader'
        ELSE 'Active reader'
      END AS reason,
      CASE 
        WHEN COALESCE(fof.mutual_count, 0) > 0 THEN 1
        WHEN v_user_class IS NOT NULL AND p.student_class = v_user_class THEN 2
        WHEN v_user_class IS NOT NULL AND LEFT(p.student_class, 2) = LEFT(v_user_class, 2) THEN 3
        WHEN p.points > 50 THEN 4
        ELSE 5
      END AS priority_score
    FROM public.profiles p
    LEFT JOIN friends_of_friends fof ON fof.fof_id = p.id
    WHERE p.id <> p_user_id
      AND p.is_approved = true
      AND p.id NOT IN (SELECT friend_id FROM user_friends)
  )
  SELECT 
    c.id, c.first_name, c.last_name, c.username, c.student_class, c.role,
    c.points, c.avatar_url, c.bio, c.reason, c.mutual_count
  FROM candidates c
  ORDER BY c.priority_score ASC, c.mutual_count DESC, c.points DESC, c.first_name ASC
  LIMIT p_limit;
END;
$$;

REVOKE ALL ON FUNCTION public.get_follow_suggestions(uuid, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_follow_suggestions(uuid, integer) TO authenticated, anon;
REVOKE ALL ON FUNCTION public.get_user_network_connections(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_user_network_connections(uuid, text) TO authenticated, anon;


-- >>> FILE: 20261016090000_reduce_community_feed_egress.sql
-- Return only aggregate community activity to the feed instead of transferring
-- every like, comment, and vote row to every viewer.
CREATE INDEX IF NOT EXISTS idx_post_likes_post_id ON public.post_likes(post_id);
CREATE INDEX IF NOT EXISTS idx_post_comments_post_id ON public.post_comments(post_id);

CREATE OR REPLACE FUNCTION public.get_community_post_stats(p_post_ids uuid[])
RETURNS TABLE (
  post_id uuid,
  like_count bigint,
  comment_count bigint,
  viewer_liked boolean
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT
    requested.post_id,
    (SELECT count(*) FROM public.post_likes AS likes WHERE likes.post_id = requested.post_id),
    (SELECT count(*) FROM public.post_comments AS comments WHERE comments.post_id = requested.post_id),
    EXISTS (
      SELECT 1
      FROM public.post_likes AS likes
      WHERE likes.post_id = requested.post_id
        AND likes.user_id = auth.uid()
    )
  FROM unnest(coalesce(p_post_ids, '{}'::uuid[])) AS requested(post_id);
$$;

CREATE OR REPLACE FUNCTION public.get_community_poll_stats(p_post_ids uuid[])
RETURNS TABLE (
  post_id uuid,
  option_id uuid,
  vote_count bigint,
  viewer_voted boolean
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT
    options.post_id,
    options.id,
    (SELECT count(*) FROM public.poll_votes AS votes WHERE votes.option_id = options.id),
    EXISTS (
      SELECT 1
      FROM public.poll_votes AS votes
      WHERE votes.option_id = options.id
        AND votes.user_id = auth.uid()
    )
  FROM public.poll_options AS options
  WHERE options.post_id = ANY(coalesce(p_post_ids, '{}'::uuid[]));
$$;

REVOKE ALL ON FUNCTION public.get_community_post_stats(uuid[]) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_community_poll_stats(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_community_post_stats(uuid[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_community_poll_stats(uuid[]) TO authenticated;

-- Let live quiz cards retrieve question counts without transferring question JSON.
CREATE OR REPLACE FUNCTION public.get_quiz_question_count(p_quiz_id uuid)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  SELECT coalesce(jsonb_array_length(quizzes.questions), 0)
  FROM public.quizzes
  WHERE quizzes.id = p_quiz_id;
$$;

REVOKE ALL ON FUNCTION public.get_quiz_question_count(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_quiz_question_count(uuid) TO authenticated;


-- >>> FILE: 20261016120000_vacation_xp_conversion.sql
-- Vacation campaign points are displayed at 5 XP per point; credit profiles using that conversion.
create or replace function public.vacation_review_submission(
  p_submission uuid, p_decision text, p_points int default null, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub public.vacation_submissions%rowtype;
  v_act public.vacation_activities%rowtype;
  v_camp public.vacation_campaigns%rowtype;
  v_pts int; v_run int; v_bonus int := 0; v_ins uuid; m record;
begin
  if v_uid is null then raise exception 'not_authenticated' using errcode = '28000'; end if;

  select * into v_sub from public.vacation_submissions where id = p_submission for update;
  if not found then raise exception 'submission_not_found' using errcode = 'P0002'; end if;
  if not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if v_sub.status <> 'pending' then
    raise exception 'already_reviewed' using errcode = 'P0001';
  end if;

  select * into v_act from public.vacation_activities where id = v_sub.activity_id;
  select * into v_camp from public.vacation_campaigns where id = v_sub.campaign_id;

  if p_decision = 'reject' then
    if coalesce(btrim(p_note), '') = '' then
      raise exception 'rejection_reason_required' using errcode = '22023';
    end if;
    update public.vacation_submissions
       set status = 'rejected', reviewed_by = v_uid, reviewed_at = now(),
           review_note = btrim(p_note), points_awarded = null
     where id = v_sub.id;
    perform public.vacation_notify(v_sub.student_id,
      'Vacation activity needs changes',
      format('"%s" was not approved: %s', v_act.title, btrim(p_note)));
    return jsonb_build_object('status', 'rejected');
  elsif p_decision = 'approve' then
    v_pts := coalesce(p_points, v_act.reward_points, v_camp.default_points);
    if v_pts < 0 or v_pts > v_camp.max_award_points then
      raise exception 'invalid_points' using errcode = '22023';
    end if;

    insert into public.vacation_point_events
      (campaign_id, student_id, kind, points, submission_id, created_by)
    values (v_sub.campaign_id, v_sub.student_id, 'activity', v_pts, v_sub.id, v_uid)
    on conflict (submission_id) where kind = 'activity' do nothing
    returning id into v_ins;
    if v_ins is null then raise exception 'already_awarded' using errcode = 'P0001'; end if;

    update public.vacation_submissions
       set status = 'approved', points_awarded = v_pts, reviewed_by = v_uid,
           reviewed_at = now(), review_note = nullif(btrim(p_note), '')
     where id = v_sub.id;
    update public.profiles set points = coalesce(points, 0) + (v_pts * 5)
     where id = v_sub.student_id;

    v_run := public.vacation_refresh_progress(
      v_sub.campaign_id, v_sub.student_id, v_act.activity_date);

    for m in select * from public.vacation_streak_milestones
              where campaign_id = v_sub.campaign_id and days <= v_run order by days loop
      v_ins := null;
      insert into public.vacation_point_events
        (campaign_id, student_id, kind, points, milestone_days, created_by)
      values (v_sub.campaign_id, v_sub.student_id,
              'streak_bonus', m.bonus_points, m.days, v_uid)
      on conflict (campaign_id, student_id, milestone_days) where kind = 'streak_bonus' do nothing
      returning id into v_ins;
      if v_ins is not null then v_bonus := v_bonus + m.bonus_points; end if;
    end loop;

    if v_bonus > 0 then
      update public.profiles set points = coalesce(points, 0) + (v_bonus * 5)
       where id = v_sub.student_id;
      perform public.vacation_refresh_progress(
        v_sub.campaign_id, v_sub.student_id, v_act.activity_date);
    end if;

    perform public.vacation_notify(v_sub.student_id,
      'Vacation activity approved',
      format('"%s" earned %s points (%s XP)%s.', v_act.title, v_pts, v_pts * 5,
             case when v_bonus > 0 then format(' + %s streak bonus (%s XP)', v_bonus, v_bonus * 5) else '' end));
    return jsonb_build_object('status', 'approved', 'points', v_pts, 'xp', v_pts * 5,
                              'streak_bonus', v_bonus, 'streak_bonus_xp', v_bonus * 5);
  else
    raise exception 'invalid_decision' using errcode = '22023';
  end if;
end;
$$;


-- >>> FILE: 20261017120000_quiz_league_final_standings.sql
-- One indexed read supplies canonical final league standings to the host,
-- participants, and admins without each client scanning quiz_results.
CREATE INDEX IF NOT EXISTS quiz_results_league_session_idx
  ON public.quiz_results (quiz_id, (answers ->> 'session_id'), user_id, completed_at DESC)
  WHERE answers ->> 'league' = 'true';

CREATE OR REPLACE FUNCTION public.get_quiz_league_final_standings(p_session_id uuid)
RETURNS TABLE (
  rank_position integer,
  user_id uuid,
  display_name text,
  score integer,
  strikes integer,
  disqualified boolean,
  prize_points integer,
  completed_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_session public.quiz_sessions%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_session
  FROM public.quiz_sessions
  WHERE id = p_session_id AND is_league = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Quiz league not found';
  END IF;

  IF v_session.status NOT IN ('finished', 'completed')
     AND v_session.host_id IS DISTINCT FROM auth.uid()
     AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Final standings are available after the league ends';
  END IF;

  RETURN QUERY
  WITH one_result_per_user AS (
    SELECT DISTINCT ON (qr.user_id)
      qr.user_id,
      COALESCE(
        CASE WHEN qr.answers ->> 'quiz_score' ~ '^[0-9]+$'
          THEN (qr.answers ->> 'quiz_score')::integer END,
        qr.score,
        0
      ) AS raw_score,
      COALESCE(
        CASE WHEN qr.answers ->> 'strikes' ~ '^[0-9]+$'
          THEN (qr.answers ->> 'strikes')::integer END,
        0
      ) AS strike_count,
      COALESCE(qr.answers ->> 'disqualified' = 'true', false) AS was_disqualified,
      qr.completed_at
    FROM public.quiz_results qr
    WHERE qr.quiz_id = v_session.quiz_id
      AND qr.answers ->> 'league' = 'true'
      AND qr.answers ->> 'session_id' = p_session_id::text
    ORDER BY qr.user_id, raw_score DESC, qr.completed_at DESC
  ), ranked AS (
    SELECT
      row_number() OVER (
        ORDER BY
          one_result_per_user.was_disqualified ASC,
          one_result_per_user.raw_score DESC,
          one_result_per_user.completed_at ASC,
          one_result_per_user.user_id
      )::integer AS place,
      one_result_per_user.user_id,
      one_result_per_user.raw_score,
      one_result_per_user.strike_count,
      one_result_per_user.was_disqualified,
      one_result_per_user.completed_at
    FROM one_result_per_user
  )
  SELECT
    ranked.place,
    ranked.user_id,
    COALESCE(NULLIF(concat_ws(' ', p.first_name, p.last_name), ''), 'Student')::text,
    ranked.raw_score::integer,
    ranked.strike_count::integer,
    ranked.was_disqualified,
    CASE
      WHEN ranked.was_disqualified THEN 0
      WHEN ranked.place = 1 THEN 2000
      WHEN ranked.place = 2 THEN 1500
      WHEN ranked.place = 3 THEN 1000
      WHEN ranked.place <= 10 THEN 750
      ELSE 500
    END::integer,
    ranked.completed_at
  FROM ranked
  JOIN public.profiles p ON p.id = ranked.user_id
  ORDER BY ranked.place;
END;
$$;

REVOKE ALL ON FUNCTION public.get_quiz_league_final_standings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_quiz_league_final_standings(uuid) TO authenticated;


-- >>> FILE: 20261017130000_vacation_daily_xp_reconciliation.sql
-- Admin-only repair path for approved vacation submissions whose activity
-- award is missing from the idempotent point ledger.
create or replace function public.vacation_reconcile_daily_xp(
  p_campaign uuid,
  p_day date,
  p_apply boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_eligible integer := 0;
  v_already_credited integer := 0;
  v_credited integer := 0;
  v_xp_credited bigint := 0;
  v_award_id uuid;
  v_row record;
  v_students uuid[] := array[]::uuid[];
  v_student uuid;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if not public.vacation_is_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if p_campaign is null or p_day is null then
    raise exception 'campaign_and_day_required' using errcode = '22023';
  end if;
  if not exists (select 1 from public.vacation_campaigns where id = p_campaign) then
    raise exception 'campaign_not_found' using errcode = 'P0002';
  end if;

  select
    count(*) filter (where event.id is null)::integer,
    count(*) filter (where event.id is not null)::integer
  into v_eligible, v_already_credited
  from public.vacation_submissions submission
  join public.vacation_activities activity
    on activity.id = submission.activity_id
  left join public.vacation_point_events event
    on event.submission_id = submission.id and event.kind = 'activity'
  where submission.campaign_id = p_campaign
    and activity.activity_date = p_day
    and submission.status = 'approved';

  if coalesce(p_apply, false) then
    for v_row in
      select submission.id, submission.student_id,
             coalesce(submission.points_awarded, activity.reward_points, campaign.default_points)::integer as points
      from public.vacation_submissions submission
      join public.vacation_activities activity
        on activity.id = submission.activity_id
      join public.vacation_campaigns campaign
        on campaign.id = submission.campaign_id
      left join public.vacation_point_events event
        on event.submission_id = submission.id and event.kind = 'activity'
      where submission.campaign_id = p_campaign
        and activity.activity_date = p_day
        and submission.status = 'approved'
        and event.id is null
      order by submission.student_id, submission.id
      for update of submission
    loop
      v_award_id := null;
      insert into public.vacation_point_events
        (campaign_id, student_id, kind, points, submission_id, created_by)
      values
        (p_campaign, v_row.student_id, 'activity', v_row.points, v_row.id, v_uid)
      on conflict (submission_id) where kind = 'activity' do nothing
      returning id into v_award_id;

      -- The profile XP balance is changed only when this transaction creates
      -- the unique activity ledger row. Repeated or concurrent runs add zero.
      if v_award_id is not null then
        update public.profiles
           set points = coalesce(points, 0) + (v_row.points * 5)
         where id = v_row.student_id;
        v_credited := v_credited + 1;
        v_xp_credited := v_xp_credited + (v_row.points::bigint * 5);
        if not (v_row.student_id = any(v_students)) then
          v_students := array_append(v_students, v_row.student_id);
        end if;
      else
        v_already_credited := v_already_credited + 1;
      end if;
    end loop;

    foreach v_student in array v_students loop
      perform public.vacation_refresh_progress(p_campaign, v_student, p_day);
    end loop;
  end if;

  return jsonb_build_object(
    'campaign_id', p_campaign,
    'activity_date', p_day,
    'eligible', v_eligible,
    'already_credited', v_already_credited,
    'credited', v_credited,
    'xp_credited', v_xp_credited,
    'applied', coalesce(p_apply, false)
  );
end;
$$;

revoke all on function public.vacation_reconcile_daily_xp(uuid, date, boolean) from public;
grant execute on function public.vacation_reconcile_daily_xp(uuid, date, boolean) to authenticated;


-- >>> FILE: 20261017160000_quiz_league_zero_score_fallback.sql
-- Older league rows may have a zero in answers.quiz_score while the nonzero
-- score column still contains the saved result. Prefer the strongest valid
-- value without widening the exact session scope.
CREATE OR REPLACE FUNCTION public.get_quiz_league_final_standings(p_session_id uuid)
RETURNS TABLE (
  rank_position integer,
  user_id uuid,
  display_name text,
  score integer,
  strikes integer,
  disqualified boolean,
  prize_points integer,
  completed_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_session public.quiz_sessions%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_session
  FROM public.quiz_sessions
  WHERE id = p_session_id AND is_league = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Quiz league not found';
  END IF;

  IF v_session.status NOT IN ('finished', 'completed')
     AND v_session.host_id IS DISTINCT FROM auth.uid()
     AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Final standings are available after the league ends';
  END IF;

  RETURN QUERY
  WITH scored_results AS (
    SELECT
      qr.user_id,
      GREATEST(
        COALESCE(
          CASE WHEN qr.answers ->> 'quiz_score' ~ '^[0-9]+$'
            THEN (qr.answers ->> 'quiz_score')::integer END,
          0
        ),
        COALESCE(qr.score, 0)
      ) AS raw_score,
      COALESCE(
        CASE WHEN qr.answers ->> 'strikes' ~ '^[0-9]+$'
          THEN (qr.answers ->> 'strikes')::integer END,
        0
      ) AS strike_count,
      COALESCE(qr.answers ->> 'disqualified' = 'true', false) AS was_disqualified,
      qr.completed_at
    FROM public.quiz_results qr
    WHERE qr.quiz_id = v_session.quiz_id
      AND qr.answers ->> 'league' = 'true'
      AND qr.answers ->> 'session_id' = p_session_id::text
  ), one_result_per_user AS (
    SELECT DISTINCT ON (scored_results.user_id)
      scored_results.user_id,
      scored_results.raw_score,
      scored_results.strike_count,
      scored_results.was_disqualified,
      scored_results.completed_at
    FROM scored_results
    ORDER BY scored_results.user_id, scored_results.raw_score DESC, scored_results.completed_at DESC
  ), ranked AS (
    SELECT
      row_number() OVER (
        ORDER BY
          one_result_per_user.was_disqualified ASC,
          one_result_per_user.raw_score DESC,
          one_result_per_user.completed_at ASC,
          one_result_per_user.user_id
      )::integer AS place,
      one_result_per_user.user_id,
      one_result_per_user.raw_score,
      one_result_per_user.strike_count,
      one_result_per_user.was_disqualified,
      one_result_per_user.completed_at
    FROM one_result_per_user
  )
  SELECT
    ranked.place,
    ranked.user_id,
    COALESCE(NULLIF(concat_ws(' ', p.first_name, p.last_name), ''), 'Student')::text,
    ranked.raw_score::integer,
    ranked.strike_count::integer,
    ranked.was_disqualified,
    CASE
      WHEN ranked.was_disqualified THEN 0
      WHEN ranked.place = 1 THEN 2000
      WHEN ranked.place = 2 THEN 1500
      WHEN ranked.place = 3 THEN 1000
      WHEN ranked.place <= 10 THEN 750
      ELSE 500
    END::integer,
    ranked.completed_at
  FROM ranked
  JOIN public.profiles p ON p.id = ranked.user_id
  ORDER BY ranked.place;
END;
$$;

REVOKE ALL ON FUNCTION public.get_quiz_league_final_standings(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_quiz_league_final_standings(uuid) TO authenticated;


-- >>> FILE: 20261018120000_canonical_points_ledger.sql
-- Keep an exact, low-egress audit trail for every account points balance change.
CREATE TABLE IF NOT EXISTS public.point_transactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  actor_id uuid,
  delta integer NOT NULL,
  balance_after integer NOT NULL,
  event_type text NOT NULL CHECK (event_type IN ('opening_balance', 'credit', 'debit')),
  description text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS point_transactions_user_created_idx
  ON public.point_transactions (user_id, created_at DESC, id DESC);

ALTER TABLE public.point_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS point_transactions_read_self_or_staff ON public.point_transactions;
CREATE POLICY point_transactions_read_self_or_staff
  ON public.point_transactions
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

REVOKE ALL ON public.point_transactions FROM anon, authenticated;
GRANT SELECT ON public.point_transactions TO authenticated;

-- Take a consistent snapshot for existing balances before recording future changes.
LOCK TABLE public.profiles IN SHARE ROW EXCLUSIVE MODE;

INSERT INTO public.point_transactions (user_id, delta, balance_after, event_type, description)
SELECT
  p.id,
  p.points,
  p.points,
  'opening_balance',
  'Opening balance when point history tracking began'
FROM public.profiles AS p
WHERE COALESCE(p.points, 0) <> 0
  AND NOT EXISTS (
    SELECT 1
    FROM public.point_transactions AS existing
    WHERE existing.user_id = p.id
      AND existing.event_type = 'opening_balance'
  );

CREATE OR REPLACE FUNCTION public.log_profile_points_balance_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_delta integer;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_delta := COALESCE(NEW.points, 0);
  ELSE
    v_delta := COALESCE(NEW.points, 0) - COALESCE(OLD.points, 0);
  END IF;

  IF v_delta = 0 THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.point_transactions (
    user_id,
    actor_id,
    delta,
    balance_after,
    event_type,
    description
  ) VALUES (
    NEW.id,
    auth.uid(),
    v_delta,
    COALESCE(NEW.points, 0),
    CASE WHEN v_delta > 0 THEN 'credit' ELSE 'debit' END,
    CASE WHEN v_delta > 0 THEN 'Points added to account' ELSE 'Points removed from account' END
  );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS profiles_log_points_insert ON public.profiles;
CREATE TRIGGER profiles_log_points_insert
  AFTER INSERT ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.log_profile_points_balance_change();

DROP TRIGGER IF EXISTS profiles_log_points_update ON public.profiles;
CREATE TRIGGER profiles_log_points_update
  AFTER UPDATE OF points ON public.profiles
  FOR EACH ROW
  WHEN (OLD.points IS DISTINCT FROM NEW.points)
  EXECUTE FUNCTION public.log_profile_points_balance_change();

REVOKE ALL ON FUNCTION public.log_profile_points_balance_change() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_point_history(
  p_user_id uuid DEFAULT NULL,
  p_limit integer DEFAULT 50,
  p_offset integer DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_target_user_id uuid;
  v_balance integer;
  v_earned bigint;
  v_deducted bigint;
  v_event_count bigint;
  v_events jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_target_user_id := COALESCE(p_user_id, auth.uid());
  IF v_target_user_id <> auth.uid() AND NOT public.is_staff_or_admin(auth.uid()) THEN
    RAISE EXCEPTION 'Not authorized to view this point history';
  END IF;

  SELECT COALESCE(p.points, 0)
  INTO v_balance
  FROM public.profiles AS p
  WHERE p.id = v_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;

  SELECT
    COALESCE(SUM(GREATEST(pt.delta, 0)), 0),
    COALESCE(SUM(GREATEST(-pt.delta, 0)), 0),
    COUNT(*)
  INTO v_earned, v_deducted, v_event_count
  FROM public.point_transactions AS pt
  WHERE pt.user_id = v_target_user_id;

  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', page.id,
        'actor_id', page.actor_id,
        'delta', page.delta,
        'balance_after', page.balance_after,
        'event_type', page.event_type,
        'description', page.description,
        'created_at', page.created_at
      ) ORDER BY page.created_at DESC, page.id DESC
    ),
    '[]'::jsonb
  )
  INTO v_events
  FROM (
    SELECT pt.id, pt.actor_id, pt.delta, pt.balance_after, pt.event_type, pt.description, pt.created_at
    FROM public.point_transactions AS pt
    WHERE pt.user_id = v_target_user_id
    ORDER BY pt.created_at DESC, pt.id DESC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 50), 100))
    OFFSET GREATEST(COALESCE(p_offset, 0), 0)
  ) AS page;

  RETURN jsonb_build_object(
    'user_id', v_target_user_id,
    'balance', v_balance,
    'earned', v_earned,
    'deducted', v_deducted,
    'event_count', v_event_count,
    'events', v_events
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_point_history(uuid, integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_point_history(uuid, integer, integer) TO authenticated;


-- >>> FILE: 20261018133000_community_warning_ladder.sql
-- Give students three ordinary anti-spam reminders before the first formal
-- moderation warning. The counter is stored server-side, so changing devices
-- or clearing browser storage cannot reset it.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS community_soft_warn_count integer NOT NULL DEFAULT 0;

CREATE OR REPLACE FUNCTION public.record_community_spam_reminder()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_role text;
  v_blocked_until timestamptz;
  v_count integer;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT p.role, p.community_blocked_until, p.community_soft_warn_count
    INTO v_role, v_blocked_until, v_count
  FROM public.profiles AS p
  WHERE p.id = v_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found';
  END IF;

  IF v_role IN ('admin', 'librarian', 'teacher') THEN
    RETURN jsonb_build_object('count', 0, 'formal_warning_due', false, 'blocked', false);
  END IF;

  IF v_blocked_until IS NOT NULL AND v_blocked_until > now() THEN
    RETURN jsonb_build_object('count', COALESCE(v_count, 0), 'formal_warning_due', false, 'blocked', true);
  END IF;

  v_count := COALESCE(v_count, 0) + 1;
  IF v_count >= 3 THEN
    UPDATE public.profiles SET community_soft_warn_count = 0 WHERE id = v_user_id;
    RETURN jsonb_build_object('count', 3, 'formal_warning_due', true, 'blocked', false);
  END IF;

  UPDATE public.profiles SET community_soft_warn_count = v_count WHERE id = v_user_id;
  RETURN jsonb_build_object('count', v_count, 'formal_warning_due', false, 'blocked', false);
END;
$$;

REVOKE ALL ON FUNCTION public.record_community_spam_reminder() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_community_spam_reminder() TO authenticated;


-- >>> FILE: 20261019120000_profile_quiz_count_excludes_leagues.sql
CREATE OR REPLACE FUNCTION public.get_public_profile_stats(_id uuid)
RETURNS TABLE(books_read integer, quizzes integer, current_streak integer, longest_streak integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    (SELECT COUNT(*)::int FROM public.reading_history WHERE user_id = _id),
    (SELECT COUNT(*)::int FROM public.quiz_results
      WHERE user_id = _id AND answers ->> 'league' IS DISTINCT FROM 'true'),
    COALESCE((SELECT current_streak FROM public.login_streaks WHERE user_id = _id), 0),
    COALESCE((SELECT longest_streak FROM public.login_streaks WHERE user_id = _id), 0);
$$;


-- >>> FILE: 20261019130000_admin_bulk_increase_login_streak.sql
CREATE OR REPLACE FUNCTION public.admin_increase_login_streak(p_user_id uuid, p_days integer)
RETURNS TABLE(previous_streak integer, new_streak integer)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_previous integer;
BEGIN
  IF auth.uid() IS NULL OR public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Forbidden' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL OR p_days IS NULL OR p_days < 1 OR p_days > 3650 THEN
    RAISE EXCEPTION 'Days to add must be between 1 and 3650' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = p_user_id AND role = 'student') THEN
    RAISE EXCEPTION 'Student not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.login_streaks AS current_record
    (user_id, current_streak, longest_streak, total_login_days, last_login_date, updated_at)
  VALUES (p_user_id, p_days, p_days, p_days, current_date, now())
  ON CONFLICT (user_id) DO UPDATE
    SET current_streak = current_record.current_streak + p_days,
        longest_streak = greatest(current_record.longest_streak, current_record.current_streak + p_days),
        total_login_days = current_record.total_login_days + p_days,
        last_login_date = current_date,
        updated_at = now()
  RETURNING current_record.current_streak - p_days, current_record.current_streak
  INTO v_previous, new_streak;

  previous_streak := v_previous;
  RETURN NEXT;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_increase_login_streak(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_increase_login_streak(uuid, integer) TO authenticated;


-- >>> FILE: 20261019140000_admin_import_challenge_evaluations.sql
CREATE OR REPLACE FUNCTION public.admin_import_challenge_evaluation(
  p_kind text,
  p_submission_id uuid,
  p_status text,
  p_award_xp integer,
  p_feedback text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_student_id uuid;
  v_current_status text;
  v_previous_points integer;
  v_rewarded_at timestamptz;
  v_reporter_id uuid;
  v_description text;
  v_description_json jsonb;
BEGIN
  IF auth.uid() IS NULL OR public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Forbidden' USING ERRCODE = '42501';
  END IF;
  IF p_submission_id IS NULL OR p_award_xp IS NULL OR p_award_xp < 0 OR p_award_xp > 1000000 THEN
    RAISE EXCEPTION 'Invalid evaluation data' USING ERRCODE = '22023';
  END IF;
  IF length(coalesce(p_feedback, '')) > 5000 THEN
    RAISE EXCEPTION 'Feedback is too long' USING ERRCODE = '22023';
  END IF;

  IF p_kind = 'ui_reform' THEN
    IF p_status NOT IN ('reviewed', 'shortlisted', 'winner', 'implemented', 'rejected') THEN
      RAISE EXCEPTION 'Invalid UI reform decision' USING ERRCODE = '22023';
    END IF;
    SELECT student_id, status, points_awarded
      INTO v_student_id, v_current_status, v_previous_points
      FROM public.ui_reform_submissions
      WHERE id = p_submission_id
      FOR UPDATE;
    IF NOT FOUND OR v_current_status <> 'pending' THEN
      RETURN jsonb_build_object('updated', false, 'reason', 'not_pending');
    END IF;

    UPDATE public.ui_reform_submissions
       SET status = p_status,
           admin_feedback = nullif(btrim(p_feedback), ''),
           points_awarded = p_award_xp
     WHERE id = p_submission_id;

    IF p_award_xp > 0 AND coalesce(v_previous_points, 0) = 0 THEN
      UPDATE public.profiles SET points = coalesce(points, 0) + p_award_xp WHERE id = v_student_id;
    END IF;
  ELSIF p_kind = 'bug_bounty' THEN
    IF p_status NOT IN ('verified', 'rejected') THEN
      RAISE EXCEPTION 'Invalid bug bounty decision' USING ERRCODE = '22023';
    END IF;
    IF p_status = 'rejected' AND p_award_xp > 0 THEN
      RAISE EXCEPTION 'Rejected reports cannot receive XP' USING ERRCODE = '22023';
    END IF;
    SELECT reporter_id, status, rewarded_at, description
      INTO v_reporter_id, v_current_status, v_rewarded_at, v_description
      FROM public.bug_reports
      WHERE id = p_submission_id
      FOR UPDATE;
    IF NOT FOUND OR v_current_status <> 'pending' OR v_rewarded_at IS NOT NULL THEN
      RETURN jsonb_build_object('updated', false, 'reason', 'not_pending');
    END IF;

    BEGIN
      v_description_json := v_description::jsonb;
      IF jsonb_typeof(v_description_json) <> 'object' THEN
        v_description_json := jsonb_build_object('raw', v_description);
      END IF;
    EXCEPTION WHEN others THEN
      v_description_json := jsonb_build_object('raw', v_description);
    END;

    UPDATE public.bug_reports
       SET status = p_status,
           rewarded_at = CASE WHEN p_status = 'verified' THEN now() ELSE NULL END,
           description = (v_description_json || jsonb_build_object('adminFeedback', nullif(btrim(p_feedback), '')))::text
     WHERE id = p_submission_id;

    IF p_status = 'verified' AND p_award_xp > 0 THEN
      UPDATE public.profiles SET points = coalesce(points, 0) + p_award_xp WHERE id = v_reporter_id;
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported evaluation type' USING ERRCODE = '22023';
  END IF;

  RETURN jsonb_build_object('updated', true);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_import_challenge_evaluation(text, uuid, text, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_import_challenge_evaluation(text, uuid, text, integer, text) TO authenticated;


-- >>> FILE: 20261019150000_friends_chat.sql
-- Lightweight one-to-one chat: rows are retained only for a short TTL.
CREATE TABLE IF NOT EXISTS public.chat_messages (
  id uuid PRIMARY KEY,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 1000),
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  CHECK (sender_id <> recipient_id),
  CHECK (expires_at > created_at AND expires_at <= created_at + interval '7 days')
);

CREATE INDEX IF NOT EXISTS chat_messages_pair_recent_idx
  ON public.chat_messages (sender_id, recipient_id, created_at DESC);
CREATE INDEX IF NOT EXISTS chat_messages_recipient_recent_idx
  ON public.chat_messages (recipient_id, sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS chat_messages_expiry_idx ON public.chat_messages (expires_at);

ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.chat_messages FROM anon, PUBLIC;
GRANT SELECT, INSERT ON public.chat_messages TO authenticated;

CREATE OR REPLACE FUNCTION public.are_accepted_friends(p_a uuid, p_b uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.friendships f
    WHERE f.status = 'accepted'
      AND ((f.requester_id = p_a AND f.addressee_id = p_b)
        OR (f.requester_id = p_b AND f.addressee_id = p_a))
  );
$$;
REVOKE ALL ON FUNCTION public.are_accepted_friends(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.are_accepted_friends(uuid, uuid) TO authenticated;

DROP POLICY IF EXISTS "friends read unexpired chat messages" ON public.chat_messages;
CREATE POLICY "friends read unexpired chat messages" ON public.chat_messages
  FOR SELECT TO authenticated
  USING (
    expires_at > now()
    AND (auth.uid() = sender_id OR auth.uid() = recipient_id)
    AND public.are_accepted_friends(sender_id, recipient_id)
  );

DROP POLICY IF EXISTS "friends send chat messages" ON public.chat_messages;
CREATE POLICY "friends send chat messages" ON public.chat_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    sender_id = auth.uid()
    AND expires_at > now()
    AND expires_at <= now() + interval '7 days'
    AND public.are_accepted_friends(sender_id, recipient_id)
  );

-- Only allow authenticated users to join a private channel for an accepted
-- friendship. Topic format is friends-chat:<lower UUID>:<higher UUID>.
DROP POLICY IF EXISTS "friends join private chat broadcast" ON realtime.messages;
CREATE POLICY "friends join private chat broadcast" ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    split_part(realtime.topic(), ':', 1) = 'friends-chat'
    AND public.are_accepted_friends(
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
    AND auth.uid() IN (
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
  );

DROP POLICY IF EXISTS "friends send private chat broadcast" ON realtime.messages;
CREATE POLICY "friends send private chat broadcast" ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    split_part(realtime.topic(), ':', 1) = 'friends-chat'
    AND public.are_accepted_friends(
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
    AND auth.uid() IN (
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
  );

DROP POLICY IF EXISTS "authenticated users join online group chat" ON realtime.messages;
CREATE POLICY "authenticated users join online group chat" ON realtime.messages
  FOR SELECT TO authenticated
  USING (realtime.topic() = 'friends-group:online');

DROP POLICY IF EXISTS "authenticated users send online group chat" ON realtime.messages;
CREATE POLICY "authenticated users send online group chat" ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (realtime.topic() = 'friends-group:online');

-- TTL cleanup keeps the table bounded. Supabase projects provide pg_cron;
-- keep migration usable when the extension is unavailable by deferring setup.
DO $$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'delete-expired-chat-messages') THEN
    PERFORM cron.schedule(
      'delete-expired-chat-messages',
      '*/10 * * * *',
      $job$DELETE FROM public.chat_messages WHERE expires_at <= now()$job$
    );
  END IF;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'Chat TTL cron job not scheduled; configure pg_cron to delete expired messages.';
END;
$$;


-- >>> FILE: 20261019160000_friends_chat_admin_controls.sql
-- Tenant-local controls for private and live group chat.
INSERT INTO public.system_settings (key, value) VALUES
  ('friends_chat_enabled', 'true'::jsonb),
  ('friends_group_chat_enabled', 'true'::jsonb),
  ('friends_chat_max_retention_hours', '168'::jsonb)
ON CONFLICT (key) DO NOTHING;

DROP POLICY IF EXISTS "friends read unexpired chat messages" ON public.chat_messages;
CREATE POLICY "friends read unexpired chat messages" ON public.chat_messages
  FOR SELECT TO authenticated
  USING (
    COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND expires_at > now()
    AND (auth.uid() = sender_id OR auth.uid() = recipient_id)
    AND public.are_accepted_friends(sender_id, recipient_id)
  );

DROP POLICY IF EXISTS "friends send chat messages" ON public.chat_messages;
CREATE POLICY "friends send chat messages" ON public.chat_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND sender_id = auth.uid()
    AND created_at BETWEEN now() - interval '1 minute' AND now() + interval '1 minute'
    AND expires_at > now()
    AND expires_at <= now() + COALESCE((
      SELECT (value #>> '{}')::integer FROM public.system_settings WHERE key = 'friends_chat_max_retention_hours'
    ), 168) * interval '1 hour'
    AND public.are_accepted_friends(sender_id, recipient_id)
  );

DROP POLICY IF EXISTS "friends join private chat broadcast" ON realtime.messages;
CREATE POLICY "friends join private chat broadcast" ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    split_part(realtime.topic(), ':', 1) = 'friends-chat'
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND public.are_accepted_friends(
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
    AND auth.uid() IN (
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
  );

DROP POLICY IF EXISTS "friends send private chat broadcast" ON realtime.messages;
CREATE POLICY "friends send private chat broadcast" ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    split_part(realtime.topic(), ':', 1) = 'friends-chat'
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND public.are_accepted_friends(
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
    AND auth.uid() IN (
      split_part(realtime.topic(), ':', 2)::uuid,
      split_part(realtime.topic(), ':', 3)::uuid
    )
  );

DROP POLICY IF EXISTS "authenticated users join online group chat" ON realtime.messages;
CREATE POLICY "authenticated users join online group chat" ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    realtime.topic() = 'friends-group:online'
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_group_chat_enabled'), true)
  );

DROP POLICY IF EXISTS "authenticated users send online group chat" ON realtime.messages;
CREATE POLICY "authenticated users send online group chat" ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    realtime.topic() = 'friends-group:online'
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_chat_enabled'), true)
    AND COALESCE((SELECT value::text::boolean FROM public.system_settings WHERE key = 'friends_group_chat_enabled'), true)
  );

-- Give admins aggregate usage only; private message bodies remain inaccessible.
CREATE OR REPLACE FUNCTION public.get_friends_chat_admin_stats()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_active bigint;
  v_today bigint;
  v_expired bigint;
BEGIN
  SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
  IF v_role IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  SELECT count(*) INTO v_active FROM public.chat_messages WHERE expires_at > now();
  SELECT count(*) INTO v_today FROM public.chat_messages WHERE created_at >= date_trunc('day', now());
  SELECT count(*) INTO v_expired FROM public.chat_messages WHERE expires_at <= now();

  RETURN jsonb_build_object(
    'active_messages', v_active,
    'today_messages', v_today,
    'expired_pending', v_expired
  );
END;
$$;
REVOKE ALL ON FUNCTION public.get_friends_chat_admin_stats() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_friends_chat_admin_stats() TO authenticated;


-- >>> FILE: 20261019170000_friends_chat_admin_monitoring.sql
-- Admin monitoring returns active private messages only. The underlying table
-- stays unreadable to admins through direct table access and expires as before.
CREATE OR REPLACE FUNCTION public.get_friends_chat_admin_messages(p_limit integer DEFAULT 100)
RETURNS TABLE (
  id uuid,
  sender_id uuid,
  sender_name text,
  recipient_id uuid,
  recipient_name text,
  body text,
  created_at timestamptz,
  expires_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
BEGIN
  SELECT role INTO v_role FROM public.profiles WHERE profiles.id = auth.uid();
  IF v_role IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  RETURN QUERY
  SELECT m.id, m.sender_id,
    COALESCE(NULLIF(trim(concat_ws(' ', sender.first_name, sender.last_name)), ''), 'Student'),
    m.recipient_id,
    COALESCE(NULLIF(trim(concat_ws(' ', recipient.first_name, recipient.last_name)), ''), 'Student'),
    m.body, m.created_at, m.expires_at
  FROM public.chat_messages m
  JOIN public.profiles sender ON sender.id = m.sender_id
  JOIN public.profiles recipient ON recipient.id = m.recipient_id
  WHERE m.expires_at > now()
  ORDER BY m.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 100), 1), 200);
END;
$$;
REVOKE ALL ON FUNCTION public.get_friends_chat_admin_messages(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_friends_chat_admin_messages(integer) TO authenticated;


-- >>> FILE: 20261020140000_google_signin_student_link.sql
-- Migration: 20261020140000_google_signin_student_link.sql
-- Description: Support Google Sign-in with Student Admission Number linking
-- 1. Add google_email to profiles with index
-- 2. Update handle_new_user() trigger so unlinked Google/OAuth signups do not create rogue student profiles
-- 3. Update find_user_by_identifier() to support lookup by google_email

-- 1. Add google_email column and index
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS google_email TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_google_email 
  ON public.profiles (LOWER(google_email)) 
  WHERE google_email IS NOT NULL;

-- 2. Update handle_new_user function
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  uid text;
  email_lower text;
  username_val text;
  phone_val text;
  first_name_val text;
  last_name_val text;
  role_val text;
  class_val text;
  roll_val text;
  is_approved_val boolean;
  is_oauth boolean;
  google_email_val text := NULL;
BEGIN
  email_lower := LOWER(COALESCE(NEW.email, ''));
  is_oauth := (COALESCE(NEW.raw_app_meta_data->>'provider', '') IN ('google', 'oauth'))
              OR (NEW.raw_user_meta_data->>'iss' LIKE '%google%');

  -- If signing up via Google OAuth, do NOT default uid from email prefix unless explicitly numeric & school domain
  IF is_oauth THEN
    google_email_val := email_lower;
    IF NEW.raw_user_meta_data->>'admission_number' IS NOT NULL THEN
      uid := NEW.raw_user_meta_data->>'admission_number';
    ELSE
      -- Leave admission_number NULL until the student links their account with admission number & password
      uid := NULL;
    END IF;
  ELSE
    uid := COALESCE(NEW.raw_user_meta_data->>'admission_number', SPLIT_PART(email_lower, '@', 1));
  END IF;

  username_val := COALESCE(NEW.raw_user_meta_data->>'username', uid, email_lower);
  phone_val := NULLIF(COALESCE(NEW.raw_user_meta_data->>'phone', ''), '');
  first_name_val := COALESCE(NEW.raw_user_meta_data->>'first_name', NEW.raw_user_meta_data->>'name', 'Student');
  last_name_val := COALESCE(NEW.raw_user_meta_data->>'last_name', '');
  role_val := COALESCE(NEW.raw_user_meta_data->>'role', 'student');
  class_val := COALESCE(NEW.raw_user_meta_data->>'student_class', '');
  roll_val := COALESCE(NEW.raw_user_meta_data->>'roll_number', '');
  
  -- If unlinked OAuth, default approval to false until linked
  IF is_oauth AND uid IS NULL THEN
    is_approved_val := false;
  ELSE
    is_approved_val := COALESCE((NEW.raw_user_meta_data->>'is_approved')::boolean, (role_val = 'admin'), false);
  END IF;

  -- Insert or update profile row
  INSERT INTO public.profiles (
    id,
    email,
    first_name,
    last_name,
    role,
    student_class,
    roll_number,
    admission_number,
    username,
    phone,
    is_approved,
    needs_profile_update,
    google_email,
    updated_at
  )
  VALUES (
    NEW.id,
    email_lower,
    first_name_val,
    last_name_val,
    role_val,
    class_val,
    roll_val,
    uid,
    username_val,
    phone_val,
    is_approved_val,
    COALESCE((NEW.raw_user_meta_data->>'needs_profile_update')::boolean, uid IS NULL),
    google_email_val,
    NOW()
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    first_name = CASE WHEN public.profiles.first_name IS NULL OR public.profiles.first_name = '' THEN EXCLUDED.first_name ELSE public.profiles.first_name END,
    last_name = CASE WHEN public.profiles.last_name IS NULL OR public.profiles.last_name = '' THEN EXCLUDED.last_name ELSE public.profiles.last_name END,
    role = public.profiles.role,
    student_class = COALESCE(public.profiles.student_class, EXCLUDED.student_class),
    roll_number = COALESCE(public.profiles.roll_number, EXCLUDED.roll_number),
    admission_number = COALESCE(public.profiles.admission_number, EXCLUDED.admission_number),
    username = COALESCE(public.profiles.username, EXCLUDED.username),
    phone = COALESCE(public.profiles.phone, EXCLUDED.phone),
    google_email = COALESCE(EXCLUDED.google_email, public.profiles.google_email),
    is_approved = CASE WHEN public.profiles.is_approved THEN true ELSE EXCLUDED.is_approved END,
    updated_at = NOW();

  RETURN NEW;
EXCEPTION WHEN unique_violation THEN
  -- Handle potential username collision by appending last 4 characters of user ID
  BEGIN
    INSERT INTO public.profiles (
      id,
      email,
      first_name,
      last_name,
      role,
      student_class,
      roll_number,
      admission_number,
      username,
      phone,
      is_approved,
      needs_profile_update,
      google_email,
      updated_at
    )
    VALUES (
      NEW.id,
      email_lower,
      first_name_val,
      last_name_val,
      role_val,
      class_val,
      roll_val,
      uid,
      SUBSTRING(username_val FROM 1 FOR 20) || '_' || SUBSTRING(NEW.id::text FROM 1 FOR 4),
      phone_val,
      is_approved_val,
      COALESCE((NEW.raw_user_meta_data->>'needs_profile_update')::boolean, uid IS NULL),
      google_email_val,
      NOW()
    )
    ON CONFLICT (id) DO UPDATE SET
      email = EXCLUDED.email,
      updated_at = NOW();
    RETURN NEW;
  EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
  END;
WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

-- 3. Update find_user_by_identifier to include google_email
CREATE OR REPLACE FUNCTION public.find_user_by_identifier(identifier text)
RETURNS TABLE(id uuid, email text, is_approved boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
  SELECT p.id, u.email AS email, p.is_approved
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE LOWER(p.email) = LOWER(identifier)
     OR LOWER(p.notification_email) = LOWER(identifier)
     OR LOWER(p.google_email) = LOWER(identifier)
     OR LOWER(u.email) = LOWER(identifier)
     OR LOWER(p.username) = LOWER(identifier)
     OR p.phone = identifier
     OR p.admission_number = identifier
  LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION public.find_user_by_identifier(text) TO anon, authenticated;


-- >>> FILE: 20261020150000_optimize_ui_reform_queries.sql
-- Migration: 20261020150000_optimize_ui_reform_queries.sql
-- Optimizes query performance for UI Reform challenge campaigns and submissions

CREATE INDEX IF NOT EXISTS idx_ui_reform_campaigns_created_at 
ON public.ui_reform_campaigns (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_campaign_id 
ON public.ui_reform_submissions (campaign_id);

CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_student_id 
ON public.ui_reform_submissions (student_id);

CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_created_at 
ON public.ui_reform_submissions (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_status 
ON public.ui_reform_submissions (status);

-- Optimize RLS policy to use subquery caching for admin checks
DROP POLICY IF EXISTS "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns;
CREATE POLICY "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns
    FOR ALL TO authenticated USING (
        (SELECT role FROM public.profiles WHERE id = (SELECT auth.uid())) = 'admin'
    );

DROP POLICY IF EXISTS "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions;
CREATE POLICY "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions
    FOR ALL TO authenticated USING (
        (SELECT role FROM public.profiles WHERE id = (SELECT auth.uid())) = 'admin'
    );


-- >>> FILE: 20261020160000_fix_vacation_participation_stats.sql
create or replace function public.vacation_participation_stats(p_campaign uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare c public.vacation_campaigns%rowtype;
begin
  select * into c from public.vacation_campaigns where id = p_campaign;
  if not found or not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'participating_students',
      (select count(distinct student_id) from public.vacation_submissions where campaign_id = p_campaign),
    'total_submissions',
      (select count(*) from public.vacation_submissions where campaign_id = p_campaign),
    'points_awarded',
      (select coalesce(sum(points), 0) from public.vacation_point_events where campaign_id = p_campaign),
    'by_activity', coalesce((
      select jsonb_agg(jsonb_build_object(
        'activity_id', activity_id,
        'title', title,
        'date', activity_date,
        'submitted', submitted,
        'pending', pending,
        'approved', approved,
        'rejected', rejected
      ) order by activity_date nulls last)
      from (
        select a.id as activity_id,
               a.title,
               a.activity_date,
               count(s.id) as submitted,
               count(s.id) filter (where s.status = 'pending') as pending,
               count(s.id) filter (where s.status = 'approved') as approved,
               count(s.id) filter (where s.status = 'rejected') as rejected
        from public.vacation_activities a
        left join public.vacation_submissions s on s.activity_id = a.id
        where a.campaign_id = p_campaign
        group by a.id, a.title, a.activity_date
      ) activity_stats
    ), '[]'::jsonb)
  );
end;
$$;


-- >>> FILE: 20261020170000_fix_profile_email_change_sync.sql
-- Keep profile email and recovery email aligned after Supabase confirms an
-- authenticated email change. Preserve a separately configured recovery email.
CREATE OR REPLACE FUNCTION public.sync_auth_user_email_to_profiles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.email IS DISTINCT FROM OLD.email THEN
    UPDATE public.profiles
    SET email = LOWER(NEW.email),
        notification_email = LOWER(NEW.email),
        updated_at = NOW()
    WHERE id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$;


-- >>> FILE: 20261020171000_ensure_google_account_link_schema.sql
-- Keep the schema required by link-student-google-account present on tenant DBs.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS google_email text;

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_google_email
  ON public.profiles (LOWER(google_email))
  WHERE google_email IS NOT NULL;


-- >>> FILE: 20261020180000_repair_ui_reform_submissions.sql
-- Ensure the challenge schema exists on every tenant and make admin RLS role
-- checks independent of profiles table policies.
CREATE TABLE IF NOT EXISTS public.ui_reform_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL DEFAULT 'UI Reform & App Redesign Challenge',
  description text NOT NULL DEFAULT '',
  theme text NOT NULL DEFAULT '',
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz NOT NULL DEFAULT now(),
  is_active boolean DEFAULT true,
  status text NOT NULL DEFAULT 'scheduled',
  reward_points integer DEFAULT 150,
  rules text,
  created_at timestamptz DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.ui_reform_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id uuid REFERENCES public.ui_reform_campaigns(id) ON DELETE CASCADE NOT NULL,
  student_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  screen_name text NOT NULL DEFAULT '',
  title text NOT NULL DEFAULT '',
  problem_statement text NOT NULL DEFAULT '',
  proposed_solution text NOT NULL DEFAULT '',
  mockup_url text,
  status text NOT NULL DEFAULT 'pending',
  admin_feedback text,
  points_awarded integer DEFAULT 0,
  upvotes integer DEFAULT 0,
  created_at timestamptz DEFAULT now()
);

ALTER TABLE public.ui_reform_campaigns
  ADD COLUMN IF NOT EXISTS title text NOT NULL DEFAULT 'UI Reform & App Redesign Challenge',
  ADD COLUMN IF NOT EXISTS description text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS theme text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS starts_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS ends_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS is_active boolean DEFAULT true,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'scheduled',
  ADD COLUMN IF NOT EXISTS reward_points integer DEFAULT 150,
  ADD COLUMN IF NOT EXISTS rules text,
  ADD COLUMN IF NOT EXISTS created_at timestamptz DEFAULT now();

ALTER TABLE public.ui_reform_submissions
  ADD COLUMN IF NOT EXISTS campaign_id uuid REFERENCES public.ui_reform_campaigns(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS student_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS screen_name text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS title text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS problem_statement text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS proposed_solution text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS mockup_url text,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS admin_feedback text,
  ADD COLUMN IF NOT EXISTS points_awarded integer DEFAULT 0,
  ADD COLUMN IF NOT EXISTS upvotes integer DEFAULT 0,
  ADD COLUMN IF NOT EXISTS created_at timestamptz DEFAULT now();

CREATE OR REPLACE FUNCTION public.ui_reform_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = (SELECT auth.uid()) AND role = 'admin'
  );
$$;
REVOKE ALL ON FUNCTION public.ui_reform_is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ui_reform_is_admin() TO authenticated, service_role;

ALTER TABLE public.ui_reform_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ui_reform_submissions ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ui_reform_campaigns TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ui_reform_submissions TO authenticated;

DROP POLICY IF EXISTS "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns;
CREATE POLICY "Admins can manage ui_reform_campaigns" ON public.ui_reform_campaigns
  FOR ALL TO authenticated USING (public.ui_reform_is_admin())
  WITH CHECK (public.ui_reform_is_admin());
DROP POLICY IF EXISTS "All authenticated users can view ui_reform_campaigns" ON public.ui_reform_campaigns;
CREATE POLICY "All authenticated users can view ui_reform_campaigns" ON public.ui_reform_campaigns
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions;
CREATE POLICY "Admins can manage ui_reform_submissions" ON public.ui_reform_submissions
  FOR ALL TO authenticated USING (public.ui_reform_is_admin())
  WITH CHECK (public.ui_reform_is_admin());
DROP POLICY IF EXISTS "Students can view own or reviewed submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can view own or reviewed submissions" ON public.ui_reform_submissions
  FOR SELECT TO authenticated
  USING (student_id = (SELECT auth.uid()) OR status IN ('shortlisted', 'winner', 'implemented', 'reviewed'));
DROP POLICY IF EXISTS "Students can submit ui_reform_submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can submit ui_reform_submissions" ON public.ui_reform_submissions
  FOR INSERT TO authenticated WITH CHECK (student_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS "Students can update own pending submissions" ON public.ui_reform_submissions;
CREATE POLICY "Students can update own pending submissions" ON public.ui_reform_submissions
  FOR UPDATE TO authenticated USING (student_id = (SELECT auth.uid()) AND status = 'pending')
  WITH CHECK (student_id = (SELECT auth.uid()) AND status = 'pending');

CREATE INDEX IF NOT EXISTS idx_ui_reform_campaigns_created_at ON public.ui_reform_campaigns (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_campaign_id ON public.ui_reform_submissions (campaign_id);
CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_student_id ON public.ui_reform_submissions (student_id);
CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_created_at ON public.ui_reform_submissions (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_status ON public.ui_reform_submissions (status);


-- >>> FILE: 20261020190000_vacation_submission_marks.sql
alter table public.vacation_submissions
  add column if not exists marks_awarded numeric(8, 2)
  check (marks_awarded is null or (marks_awarded >= 0 and marks_awarded <= 1000));

create or replace function public.vacation_review_submission_with_marks(
  p_submission uuid,
  p_decision text,
  p_points int default null,
  p_note text default null,
  p_marks numeric default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_result jsonb;
begin
  if p_marks is not null and (p_marks < 0 or p_marks > 1000) then
    raise exception 'invalid_marks' using errcode = '22023';
  end if;

  v_result := public.vacation_review_submission(p_submission, p_decision, p_points, p_note);

  if p_marks is not null then
    update public.vacation_submissions
       set marks_awarded = p_marks
     where id = p_submission;
    v_result := v_result || jsonb_build_object('marks_awarded', p_marks);
  end if;

  return v_result;
end;
$$;

revoke execute on function public.vacation_review_submission_with_marks(uuid, text, int, text, numeric)
  from public, anon;
grant execute on function public.vacation_review_submission_with_marks(uuid, text, int, text, numeric)
  to authenticated, service_role;


-- >>> FILE: 20261020200000_ui_reform_submission_query_perf.sql
-- Match the admin's campaign filter and newest-first order in one index.
CREATE INDEX IF NOT EXISTS idx_ui_reform_submissions_campaign_created_at
  ON public.ui_reform_submissions (campaign_id, created_at DESC, id DESC);

-- Keep planner estimates current after the schema repair may have backfilled rows.
ANALYZE public.ui_reform_submissions;


-- >>> FILE: 20261020210000_vacation_revert_evaluation.sql
create or replace function public.vacation_revert_submission_evaluation(p_submission uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub public.vacation_submissions%rowtype;
  v_activity_date date;
  v_activity_points int := 0;
  v_removed_bonus_points int := 0;
  v_bonus_points int;
  v_longest_streak int := 0;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  select * into v_sub
    from public.vacation_submissions
   where id = p_submission
   for update;
  if not found then
    raise exception 'submission_not_found' using errcode = 'P0002';
  end if;
  if v_sub.status not in ('approved', 'rejected') then
    raise exception 'submission_not_evaluated' using errcode = 'P0001';
  end if;

  select activity_date into v_activity_date
    from public.vacation_activities where id = v_sub.activity_id;

  if v_sub.status = 'approved' then
    delete from public.vacation_point_events
     where submission_id = v_sub.id and kind = 'activity'
     returning points into v_activity_points;
    v_activity_points := coalesce(v_activity_points, v_sub.points_awarded, 0);
  end if;

  update public.vacation_submissions
     set status = 'pending', points_awarded = null, marks_awarded = null,
         reviewed_by = null, reviewed_at = null, review_note = null
   where id = v_sub.id;

  if v_sub.status = 'approved' then
    -- Keep streak bonuses only when the remaining approved entries still form
    -- a streak at least as long as the bonus milestone.
    with approved_days as (
      select distinct a.activity_date as activity_date
        from public.vacation_submissions s
        join public.vacation_activities a on a.id = s.activity_id
       where s.campaign_id = v_sub.campaign_id
         and s.student_id = v_sub.student_id
         and s.status = 'approved'
         and a.activity_date is not null
    ), grouped_days as (
      select activity_date,
             activity_date - row_number() over (order by activity_date)::int as grp
        from approved_days
    ), streaks as (
      select count(*)::int as streak_length from grouped_days group by grp
    )
    select coalesce(max(streak_length), 0) into v_longest_streak from streaks;

    for v_bonus_points in
      delete from public.vacation_point_events
       where campaign_id = v_sub.campaign_id
         and student_id = v_sub.student_id
         and kind = 'streak_bonus'
         and milestone_days > v_longest_streak
       returning points
    loop
      v_removed_bonus_points := v_removed_bonus_points + v_bonus_points;
    end loop;

    update public.profiles
       set points = greatest(0, coalesce(points, 0) - ((v_activity_points + v_removed_bonus_points) * 5))
     where id = v_sub.student_id;
  end if;

  perform public.vacation_refresh_progress(v_sub.campaign_id, v_sub.student_id, v_activity_date);
  perform public.vacation_notify(v_sub.student_id,
    'Vacation evaluation reverted',
    'Your entry is pending review again. Contact staff if you have questions.');

  return jsonb_build_object(
    'status', 'pending',
    'activity_points_removed', v_activity_points,
    'streak_bonus_points_removed', v_removed_bonus_points
  );
end;
$$;

revoke execute on function public.vacation_revert_submission_evaluation(uuid) from public, anon;
grant execute on function public.vacation_revert_submission_evaluation(uuid) to authenticated, service_role;


-- >>> FILE: 20261023090000_multi_device_push_subscriptions.sql
-- Keep one push endpoint/token per device so signing in on a second device
-- does not silently disable notifications on the first one.
ALTER TABLE public.push_subscriptions
  ADD COLUMN IF NOT EXISTS subscription_key text;

UPDATE public.push_subscriptions
SET subscription_key = COALESCE(
  subscription_object->>'endpoint',
  'capacitor:' || (subscription_object->>'token'),
  'legacy:' || id::text
)
WHERE subscription_key IS NULL;

-- Older versions replaced a user's subscription inconsistently, which could
-- leave the same device endpoint attached to multiple rows. Keep the newest.
WITH ranked_subscriptions AS (
  SELECT id,
         row_number() OVER (
           PARTITION BY subscription_key
           ORDER BY updated_at DESC NULLS LAST, created_at DESC NULLS LAST, id DESC
         ) AS row_number
  FROM public.push_subscriptions
)
DELETE FROM public.push_subscriptions AS subscriptions
USING ranked_subscriptions AS ranked
WHERE subscriptions.id = ranked.id
  AND ranked.row_number > 1;

ALTER TABLE public.push_subscriptions
  ALTER COLUMN subscription_key SET NOT NULL;

ALTER TABLE public.push_subscriptions
  DROP CONSTRAINT IF EXISTS push_subscriptions_user_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS push_subscriptions_subscription_key_key
  ON public.push_subscriptions (subscription_key);
CREATE INDEX IF NOT EXISTS push_subscriptions_user_id_idx
  ON public.push_subscriptions (user_id);


-- >>> FILE: 20261023100000_community_post_hourly_rate_limit.sql
-- Prevent sustained community post flooding across devices and browser sessions.
-- Reaching this pace limit only delays a post; it never adds a moderation warning
-- or suspends the student's account.
CREATE OR REPLACE FUNCTION public.enforce_community_post_hourly_rate_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_recent_posts integer;
BEGIN
  -- Only count posts as they go live. Future scheduled posts do not consume the
  -- hourly allowance until they are published.
  IF NEW.scheduled_for IS NOT NULL THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.scheduled_for IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT p.role INTO v_role
  FROM public.profiles AS p
  WHERE p.id = NEW.user_id;

  IF v_role IN ('admin', 'librarian', 'teacher') THEN
    RETURN NEW;
  END IF;

  -- Serialize concurrent submissions for the same student so parallel requests
  -- cannot slip past the count check.
  PERFORM pg_advisory_xact_lock(hashtext(NEW.user_id::text));

  SELECT count(*)::integer INTO v_recent_posts
  FROM public.posts AS p
  WHERE p.user_id = NEW.user_id
    AND p.scheduled_for IS NULL
    AND p.created_at > now() - interval '1 hour'
    AND (TG_OP <> 'UPDATE' OR p.id <> NEW.id);

  IF v_recent_posts >= 8 THEN
    RAISE EXCEPTION 'COMMUNITY_POST_RATE_LIMIT: You have reached the hourly community posting pace limit.'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_community_post_hourly_rate_limit ON public.posts;
CREATE TRIGGER enforce_community_post_hourly_rate_limit
  BEFORE INSERT OR UPDATE OF scheduled_for ON public.posts
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_community_post_hourly_rate_limit();


-- >>> FILE: 20261023110000_community_media_authenticated_upload_rls.sql
-- Community uploads are available to every signed-in community member.
-- The previous policy also required the first object path segment to match
-- auth.uid(), which made otherwise valid authenticated uploads fail when the
-- storage client or caller used a different object path.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'community-media',
  'community-media',
  true,
  10485760,
  ARRAY['image/jpeg','image/png','image/gif','image/webp','video/mp4','video/webm','application/pdf']
)
ON CONFLICT (id) DO UPDATE
  SET public = true,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "Authenticated users can upload" ON storage.objects;
DROP POLICY IF EXISTS "community media own insert" ON storage.objects;
DROP POLICY IF EXISTS "community_media_insert" ON storage.objects;
DROP POLICY IF EXISTS "community media authenticated upload" ON storage.objects;

CREATE POLICY "community media authenticated upload"
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'community-media');


-- >>> FILE: 20261023113000_games_corner_redesign.sql
-- Games Corner: new arcade entries, weekly class standings and secured duel rooms.
INSERT INTO public.games (key, name, description, icon_name, category, is_enabled, points_per_win, max_points_per_day, daily_play_limit, sort_order)
VALUES
  ('logic-grid', 'Logic Grid', 'Crack clues and solve increasingly tricky logic puzzles.', 'Brain', 'logic', true, 15, 45, 3, 25),
  ('map-quest', 'Map Quest', 'Explore geography, maps, landmarks and our planet.', 'Map', 'geography', true, 12, 48, 4, 26),
  ('science-sprint', 'Science Sprint', 'Race through quick science rounds and build your streak.', 'FlaskConical', 'science', true, 12, 48, 4, 27),
  ('code-breakers', 'Code Breakers', 'Solve patterns, logic and beginner coding challenges.', 'Code2', 'coding', true, 15, 45, 3, 28),
  ('eco-sort', 'Eco Sort', 'Make planet-friendly choices in a fast five-round challenge.', 'Leaf', 'environment', true, 12, 48, 4, 29)
ON CONFLICT (key) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.game_challenge_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  game_key text NOT NULL REFERENCES public.games(key) ON DELETE CASCADE,
  difficulty smallint NOT NULL CHECK (difficulty BETWEEN 1 AND 5),
  prompt text NOT NULL,
  options jsonb NOT NULL CHECK (jsonb_typeof(options)='array' AND jsonb_array_length(options) >= 2),
  answer text NOT NULL,
  hint text NOT NULL DEFAULT '',
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.game_challenge_questions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Staff manage arcade challenge questions" ON public.game_challenge_questions;
CREATE POLICY "Staff manage arcade challenge questions" ON public.game_challenge_questions FOR ALL TO authenticated
  USING (public.is_staff_or_admin(auth.uid())) WITH CHECK (public.is_staff_or_admin(auth.uid()));
REVOKE ALL ON public.game_challenge_questions FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.game_challenge_questions TO authenticated;

INSERT INTO public.game_challenge_questions(game_key,difficulty,prompt,options,answer,hint) VALUES
('logic-grid',1,'Asha, Ben and Cara chose a mystery, poem and science book. Asha did not choose the poem. Ben chose the mystery. What did Cara choose?','["A mystery","A poem","A science book"]','A poem','Ben has the mystery, and Asha cannot have the poem.'),
('logic-grid',2,'Three books weigh 2, 3 and 5 units. The atlas is heavier than the storybook. The poem is lighter than the storybook. Which weighs 5?','["Atlas","Storybook","Poem"]','Atlas','Order the books from lightest to heaviest.'),
('logic-grid',3,'Mia, Dev and Sam read on Monday, Tuesday and Wednesday. Mia read before Sam. Dev read on Wednesday. When did Mia read?','["Monday","Tuesday","Wednesday"]','Monday','Dev has Wednesday, so Mia must be before Sam.'),
('logic-grid',4,'A red, blue and green bookmark are in three different books. Red is not in the poem. Blue is in the novel. Which color is in the poem?','["Red","Blue","Green"]','Green','Blue is already in the novel.'),
('logic-grid',5,'History is above science. Science is above art. Which subject is on the lowest shelf?','["History","Science","Art"]','Art','Above means a higher shelf.'),
('map-quest',1,'Which imaginary line divides Earth into Northern and Southern Hemispheres?','["Equator","Prime Meridian","Tropic of Cancer"]','Equator','It circles Earth halfway between the poles.'),
('map-quest',2,'Which ocean lies between Africa and Australia?','["Atlantic Ocean","Indian Ocean","Arctic Ocean"]','Indian Ocean','Its name is shared with a large South Asian country.'),
('map-quest',3,'On a map, a compass rose helps you find…','["Directions","Altitude","Population"]','Directions','It shows north, south, east and west.'),
('map-quest',4,'Which continent is the Sahara Desert in?','["Africa","Asia","South America"]','Africa','It is the world’s largest hot desert.'),
('map-quest',5,'Travel east from India across the Bay of Bengal. Which country can you reach?','["Sri Lanka","Myanmar","Maldives"]','Myanmar','It shares a land border with India’s northeast.'),
('science-sprint',1,'What gas do plants absorb from the air during photosynthesis?','["Carbon dioxide","Oxygen","Nitrogen"]','Carbon dioxide','Plants use it with water and sunlight to make food.'),
('science-sprint',2,'What force pulls objects toward Earth?','["Gravity","Friction","Magnetism"]','Gravity','It keeps your feet on the ground.'),
('science-sprint',3,'Which part of a plant absorbs most of its water?','["Roots","Flowers","Leaves"]','Roots','They grow below the soil.'),
('science-sprint',4,'At sea level, water boils at about…','["100°C","50°C","150°C"]','100°C','It is twice 50 degrees Celsius.'),
('science-sprint',5,'Which organ pumps blood around the human body?','["Heart","Lungs","Stomach"]','Heart','It beats continuously.'),
('code-breakers',1,'A robot repeats “move forward” 4 times. How many steps does it move?','["4","3","5"]','4','A repeat count tells how many times a command runs.'),
('code-breakers',2,'Each number increases by 3: 2, 5, 8, __. What comes next?','["11","10","12"]','11','Add 3 to the last number.'),
('code-breakers',3,'Which value is even?','["18","17","21"]','18','An even number divides by 2 with no remainder.'),
('code-breakers',4,'A light turns on only when both switches A and B are on. This is…','["AND","OR","NOT"]','AND','Both conditions must be true.'),
('code-breakers',5,'What does a bug in a computer program usually mean?','["An error","A faster feature","A saved file"]','An error','Programmers debug to find and fix it.'),
('eco-sort',1,'A clean glass bottle should usually go into which waste stream?','["Recycling","Food waste","General waste"]','Recycling','Glass can be processed into new glass.'),
('eco-sort',2,'Which action saves water while brushing your teeth?','["Turn off the tap","Use hotter water","Fill the sink"]','Turn off the tap','Do not let clean water run when you are not using it.'),
('eco-sort',3,'Which item can be composted?','["Fruit peel","Plastic wrapper","Battery"]','Fruit peel','It is natural food waste.'),
('eco-sort',4,'Which choice reduces single-use plastic?','["Carry a reusable bottle","Use two straws","Take a new bag each time"]','Carry a reusable bottle','Use the same item many times.'),
('eco-sort',5,'Switching off an unused light mainly saves…','["Electricity","Paper","Drinking water"]','Electricity','Lights use electrical energy.'),
('logic-grid',1,'Ravi, Noor and Lee each chose a fruit: mango, apple or pear. Noor chose the apple. Ravi did not choose the pear. What did Lee choose?','["Mango","Apple","Pear"]','Pear','Noor already chose the apple, and Ravi cannot take the pear.'),
('logic-grid',2,'The red book is heavier than the green book. The blue book is lighter than the green book. Which book is lightest?','["Red","Green","Blue"]','Blue','Compare the two clues in order.'),
('logic-grid',3,'Three students sit in a row. Ana sits left of Bilal. Chitra sits right of Bilal. Who sits in the middle?','["Ana","Bilal","Chitra"]','Bilal','Bilal has Ana on one side and Chitra on the other.'),
('logic-grid',4,'The library opens before the lab. The lab opens before the art room. Which opens last?','["Library","Lab","Art room"]','Art room','Follow the order from first to last.'),
('logic-grid',5,'Four cards show 1, 2, 3 and 4. The even cards are placed together. Which pair is together?','["1 and 3","2 and 4","1 and 4"]','2 and 4','Even numbers divide by two with no remainder.'),
('map-quest',1,'Which direction is opposite east?','["West","North","South"]','West','It is on the other side of a compass.'),
('map-quest',2,'Which is the largest continent by area?','["Asia","Europe","Australia"]','Asia','It includes many countries in the eastern hemisphere.'),
('map-quest',3,'A map scale is used to compare map distance with…','["Real distance","Temperature","Time zones"]','Real distance','It helps estimate how far apart places are.'),
('map-quest',4,'Which mountain range contains Mount Everest?','["Himalayas","Andes","Alps"]','Himalayas','It stretches across South Asia.'),
('map-quest',5,'Which direction does the sun appear to rise from?','["East","West","South"]','East','It is opposite the direction of sunset.'),
('science-sprint',1,'Which state of matter has a fixed shape?','["Solid","Liquid","Gas"]','Solid','A book is an example of this state.'),
('science-sprint',2,'What do we call animals that eat only plants?','["Herbivores","Carnivores","Omnivores"]','Herbivores','The word begins with “herb”.'),
('science-sprint',3,'Which planet is known as the Red Planet?','["Mars","Venus","Jupiter"]','Mars','Its rusty surface gives it a reddish color.'),
('science-sprint',4,'Which simple machine is a ramp?','["Inclined plane","Pulley","Lever"]','Inclined plane','It is a flat surface set at an angle.'),
('science-sprint',5,'What is the center of an atom called?','["Nucleus","Cell wall","Orbit"]','Nucleus','It contains protons and neutrons.'),
('code-breakers',1,'A sequence doubles each time: 2, 4, 8, __. What comes next?','["16","12","10"]','16','Multiply the last number by 2.'),
('code-breakers',2,'Which symbol commonly starts a comment in many programming languages?','["#","=","+"]','#','It is often used for a note that code does not execute.'),
('code-breakers',3,'If x = 7, what is x + 5?','["12","13","2"]','12','Substitute 7 for x and add.'),
('code-breakers',4,'A condition checks whether a number is greater than 10. If it is 12, the condition is…','["True","False","Unknown"]','True','12 is greater than 10.'),
('code-breakers',5,'Which data type best represents a yes-or-no value?','["Boolean","Decimal","Text"]','Boolean','It has two possible values: true and false.'),
('eco-sort',1,'Which item is reusable instead of disposable?','["Cloth shopping bag","Plastic carry bag","Paper napkin"]','Cloth shopping bag','It can be used many times.'),
('eco-sort',2,'What should you do with an electronic battery?','["Take it to a proper collection point","Put it in compost","Leave it outdoors"]','Take it to a proper collection point','Batteries need special handling.'),
('eco-sort',3,'Which travel choice usually creates fewer emissions for a short trip?','["Walk","Drive alone","Take a taxi alone"]','Walk','It uses no fuel.'),
('eco-sort',4,'What is a good way to reduce food waste?','["Plan meals and use leftovers","Buy extra food each day","Throw away older food first"]','Plan meals and use leftovers','Use what you already have before buying more.'),
('eco-sort',5,'Rainwater harvesting helps conserve…','["Water","Plastic","Electricity"]','Water','It collects and stores rainfall for later use.');

CREATE TABLE IF NOT EXISTS public.game_round_question_links (
  session_id uuid NOT NULL REFERENCES public.game_sessions(id) ON DELETE CASCADE,
  question_id uuid NOT NULL REFERENCES public.game_challenge_questions(id) ON DELETE CASCADE,
  question_order smallint NOT NULL,
  PRIMARY KEY(session_id,question_id),
  UNIQUE(session_id,question_order)
);
ALTER TABLE public.game_round_question_links ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.game_round_question_links FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.start_arcade_challenge(p_game_key text)
RETURNS TABLE(session_id uuid, questions jsonb)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid:=auth.uid(); v_session uuid; v_game public.games%ROWTYPE; v_questions jsonb;
BEGIN
  IF v_uid IS NULL OR NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=v_uid AND role='student' AND COALESCE(is_approved,true)) THEN RAISE EXCEPTION 'Approved students only'; END IF;
  SELECT * INTO v_game FROM public.games WHERE key=p_game_key AND is_enabled;
  IF v_game.id IS NULL THEN RAISE EXCEPTION 'Game unavailable'; END IF;
  PERFORM 1 FROM public.profiles WHERE id=v_uid FOR UPDATE;
  IF v_game.daily_play_limit > 0 AND (SELECT count(*) FROM public.game_plays WHERE user_id=v_uid AND game_key=p_game_key AND played_at::date=CURRENT_DATE) >= v_game.daily_play_limit THEN RAISE EXCEPTION 'Daily play limit reached'; END IF;
  DELETE FROM public.game_sessions WHERE user_id=v_uid AND started_at<now()-interval '6 hours';
  INSERT INTO public.game_sessions(user_id,game_key) VALUES(v_uid,p_game_key) RETURNING id INTO v_session;
  WITH selected AS (
    SELECT q.*,row_number() OVER(PARTITION BY q.difficulty ORDER BY md5(q.id::text||CURRENT_DATE::text||v_uid::text)) AS pick
    FROM public.game_challenge_questions q WHERE q.game_key=p_game_key AND q.is_active
  ), chosen AS (
    SELECT * FROM selected WHERE pick=1 ORDER BY difficulty LIMIT 5
  ), linked AS (
    INSERT INTO public.game_round_question_links(session_id,question_id,question_order)
    SELECT v_session,id,row_number() OVER(ORDER BY difficulty)::smallint FROM chosen RETURNING question_id,question_order
  )
  SELECT jsonb_agg(jsonb_build_object('id',q.id,'prompt',q.prompt,'options',q.options,'hint',q.hint,'difficulty',q.difficulty) ORDER BY l.question_order)
  INTO v_questions FROM linked l JOIN public.game_challenge_questions q ON q.id=l.question_id;
  IF jsonb_array_length(COALESCE(v_questions,'[]'::jsonb)) <> 5 THEN RAISE EXCEPTION 'Challenge questions are being prepared'; END IF;
  RETURN QUERY SELECT v_session,v_questions;
END $$;

CREATE OR REPLACE FUNCTION public.complete_arcade_challenge(p_session_id uuid,p_answers jsonb)
RETURNS TABLE(play_id uuid,points_awarded integer,correct_answers integer,is_win boolean,message text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid:=auth.uid(); v_session public.game_sessions%ROWTYPE; v_game public.games%ROWTYPE; v_answer jsonb; v_q uuid; v_text text; v_correct integer:=0; v_score integer; v_points integer:=0; v_day_points integer; v_game_points integer; v_play_id uuid; v_done boolean;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  PERFORM 1 FROM public.profiles WHERE id=v_uid FOR UPDATE;
  SELECT * INTO v_session FROM public.game_sessions WHERE id=p_session_id AND user_id=v_uid FOR UPDATE;
  IF v_session.id IS NULL OR v_session.consumed_at IS NOT NULL OR v_session.game_key NOT IN ('logic-grid','map-quest','science-sprint','code-breakers','eco-sort') THEN RAISE EXCEPTION 'Challenge session is invalid or already used'; END IF;
  IF jsonb_typeof(p_answers)<>'array' OR jsonb_array_length(p_answers)<>5 THEN RAISE EXCEPTION 'Submit all five round answers'; END IF;
  IF now()-v_session.started_at < interval '8 seconds' OR now()-v_session.started_at > interval '20 minutes' THEN RAISE EXCEPTION 'Challenge timing could not be verified'; END IF;
  IF (SELECT count(*) FROM public.game_plays WHERE user_id=v_uid AND played_at>now()-interval '5 minutes')>=10 THEN RAISE EXCEPTION 'Too many rounds too quickly — slow down to earn points'; END IF;
  IF (SELECT count(*) FROM (SELECT DISTINCT value->>'question_id' FROM jsonb_array_elements(p_answers)) a) <> 5 THEN RAISE EXCEPTION 'Each round must be answered once'; END IF;
  FOR v_answer IN SELECT value FROM jsonb_array_elements(p_answers) LOOP
    v_q:=(v_answer->>'question_id')::uuid; v_text:=COALESCE(v_answer->>'answer','');
    IF NOT EXISTS(SELECT 1 FROM public.game_round_question_links WHERE session_id=p_session_id AND question_id=v_q) THEN RAISE EXCEPTION 'Answer does not belong to this challenge'; END IF;
    IF EXISTS(SELECT 1 FROM public.game_challenge_questions WHERE id=v_q AND lower(btrim(answer))=lower(btrim(v_text))) THEN v_correct:=v_correct+1; END IF;
  END LOOP;
  UPDATE public.game_sessions SET consumed_at=now() WHERE id=p_session_id;
  SELECT * INTO v_game FROM public.games WHERE key=v_session.game_key AND is_enabled;
  IF v_game.id IS NULL THEN RAISE EXCEPTION 'Game unavailable'; END IF;
  SELECT COALESCE(sum(points_earned),0)::int INTO v_day_points FROM public.game_plays WHERE user_id=v_uid AND played_at::date=CURRENT_DATE;
  SELECT COALESCE(sum(points_earned),0)::int INTO v_game_points FROM public.game_plays WHERE user_id=v_uid AND game_key=v_session.game_key AND played_at::date=CURRENT_DATE;
  IF v_game.daily_play_limit > 0 AND (SELECT count(*) FROM public.game_plays WHERE user_id=v_uid AND game_key=v_session.game_key AND played_at::date=CURRENT_DATE) >= v_game.daily_play_limit THEN RAISE EXCEPTION 'Daily play limit reached'; END IF;
  v_done:=v_correct>=3; v_score:=v_correct*20;
  IF v_done THEN
    v_points:=GREATEST(LEAST(COALESCE(v_game.points_per_win,0),1000-v_day_points),0);
    IF v_game.max_points_per_day>0 THEN v_points:=GREATEST(LEAST(v_points,v_game.max_points_per_day-v_game_points),0); END IF;
  END IF;
  INSERT INTO public.game_plays(user_id,game_id,game_key,score,points_earned,duration_seconds,is_win,client_nonce,session_id,was_offline)
    VALUES(v_uid,v_game.id,v_game.key,v_score,v_points,EXTRACT(EPOCH FROM (now()-v_session.started_at))::int,v_done,'arcade:'||p_session_id,p_session_id,false) RETURNING id INTO v_play_id;
  IF v_points>0 THEN UPDATE public.profiles SET points=COALESCE(points,0)+v_points WHERE id=v_uid; END IF;
  RETURN QUERY SELECT v_play_id,v_points,v_correct,v_done,CASE WHEN v_day_points+v_points>=1000 THEN 'Daily Games Corner limit of 1,000 XP reached.' WHEN v_points=0 AND v_done THEN 'Challenge cleared. Your daily game XP cap has been reached.' ELSE 'Challenge result verified.' END;
END $$;
GRANT EXECUTE ON FUNCTION public.start_arcade_challenge(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.complete_arcade_challenge(uuid,jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.start_arcade_challenge(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.complete_arcade_challenge(uuid,jsonb) FROM PUBLIC, anon;

-- Serialize all existing game XP awards per student so the shared daily cap
-- cannot be exceeded by two simultaneous completions.
CREATE OR REPLACE FUNCTION public.record_game_play_v2(p_game_key text, p_score integer, p_is_win boolean, p_duration_seconds integer, p_session_id uuid DEFAULT NULL::uuid, p_client_nonce text DEFAULT NULL::text, p_answers jsonb DEFAULT NULL::jsonb, p_offline boolean DEFAULT false)
RETURNS TABLE(points_awarded integer, plays_left integer, message text, verified boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_uid uuid := auth.uid(); g record; s record;
  v_plays integer; v_today_pts integer; v_all_today integer; v_recent integer;
  v_pts integer := 0; v_win boolean := COALESCE(p_is_win,false);
  v_score integer := GREATEST(COALESCE(p_score,0),0); v_dur integer := GREATEST(COALESCE(p_duration_seconds,0),0);
  v_verified boolean := true; v_msg text := 'Play recorded.'; a jsonb; v_expected text;
  c_daily_cap constant integer := 1000;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  PERFORM 1 FROM public.profiles WHERE id=v_uid FOR UPDATE;
  SELECT * INTO g FROM public.games WHERE key=p_game_key;
  IF g IS NULL OR NOT g.is_enabled THEN RETURN QUERY SELECT 0,0,'This game is currently unavailable.',false; RETURN; END IF;
  IF p_client_nonce IS NOT NULL AND EXISTS(SELECT 1 FROM public.game_plays WHERE user_id=v_uid AND client_nonce=p_client_nonce) THEN RETURN QUERY SELECT 0,0,'This round was already submitted.',false; RETURN; END IF;
  IF p_session_id IS NOT NULL THEN
    SELECT * INTO s FROM public.game_sessions WHERE id=p_session_id AND user_id=v_uid;
    IF s IS NULL OR s.consumed_at IS NOT NULL OR s.game_key<>p_game_key THEN v_verified:=false; v_win:=false; v_msg:='Round could not be verified.';
    ELSE UPDATE public.game_sessions SET consumed_at=now() WHERE id=p_session_id; v_dur:=GREATEST(EXTRACT(EPOCH FROM(now()-s.started_at))::int,0); END IF;
  ELSIF NOT p_offline THEN v_verified:=false; v_win:=false; v_msg:='Round could not be verified.';
  END IF;
  IF v_verified AND v_dur<COALESCE(g.min_duration_seconds,5) THEN v_verified:=false; v_win:=false; v_msg:='Round finished too quickly to count.'; END IF;
  IF v_verified AND v_dur>7200 THEN v_verified:=false; v_win:=false; v_msg:='Round took too long to count.'; END IF;
  IF v_score>COALESCE(g.max_score,100000) THEN v_verified:=false; v_win:=false; v_msg:='Reported score is out of range.'; v_score:=LEAST(v_score,COALESCE(g.max_score,100000)); END IF;
  SELECT count(*) INTO v_recent FROM public.game_plays WHERE user_id=v_uid AND played_at>now()-interval '5 minutes';
  IF v_recent>=10 THEN v_verified:=false; v_win:=false; v_msg:='Too many rounds too quickly — slow down to earn points.'; END IF;
  IF v_verified AND p_answers IS NOT NULL AND jsonb_typeof(p_answers)='array' THEN
    FOR a IN SELECT jsonb_array_elements(p_answers) LOOP
      SELECT COALESCE(NULLIF(extra->>'answer',''),value) INTO v_expected FROM public.game_content WHERE id=(a->>'id')::uuid AND game_key=p_game_key;
      IF v_expected IS NULL OR lower(regexp_replace(COALESCE(a->>'answer',''),'[^a-zA-Z0-9]','','g'))<>lower(regexp_replace(v_expected,'[^a-zA-Z0-9]','','g')) THEN
        v_verified:=false; v_win:=false; v_msg:='Answers did not match the library content.'; EXIT;
      END IF;
    END LOOP;
  END IF;
  SELECT COUNT(*)::int,COALESCE(SUM(points_earned),0)::int INTO v_plays,v_today_pts FROM public.game_plays WHERE user_id=v_uid AND game_key=p_game_key AND played_at::date=CURRENT_DATE;
  SELECT COALESCE(SUM(points_earned),0)::int INTO v_all_today FROM public.game_plays WHERE user_id=v_uid AND played_at::date=CURRENT_DATE;
  IF g.daily_play_limit>0 AND v_plays>=g.daily_play_limit THEN
    INSERT INTO public.game_plays(user_id,game_id,game_key,score,points_earned,duration_seconds,is_win,client_nonce,session_id,was_offline)
    VALUES(v_uid,g.id,p_game_key,v_score,0,v_dur,v_win,p_client_nonce,p_session_id,p_offline);
    RETURN QUERY SELECT 0,0,'Daily play limit reached — no more points today.',v_verified; RETURN;
  END IF;
  IF v_win AND v_verified THEN
    v_pts:=GREATEST(g.points_per_win,0);
    IF g.max_points_per_day>0 THEN v_pts:=GREATEST(LEAST(v_pts,g.max_points_per_day-v_today_pts),0); END IF;
    v_pts:=GREATEST(LEAST(v_pts,c_daily_cap-v_all_today),0);
    v_msg:=CASE WHEN v_pts=0 AND v_all_today>=c_daily_cap THEN 'Daily Games Corner limit of 1000 XP reached.' ELSE 'Nice work!' END;
  END IF;
  INSERT INTO public.game_plays(user_id,game_id,game_key,score,points_earned,duration_seconds,is_win,client_nonce,session_id,was_offline)
  VALUES(v_uid,g.id,p_game_key,v_score,v_pts,v_dur,v_win,p_client_nonce,p_session_id,p_offline);
  IF v_pts>0 THEN UPDATE public.profiles SET points=COALESCE(points,0)+v_pts WHERE id=v_uid; END IF;
  RETURN QUERY SELECT v_pts,CASE WHEN g.daily_play_limit>0 THEN GREATEST(g.daily_play_limit-v_plays-1,0) ELSE 999 END,v_msg,v_verified;
END; $function$;

CREATE OR REPLACE FUNCTION public.get_game_weekly_class_standings()
RETURNS TABLE(student_class text, total_xp bigint, students bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE(NULLIF(btrim(p.student_class), ''), 'Unassigned') AS student_class,
         COALESCE(SUM(gp.points_earned), 0)::bigint AS total_xp,
         COUNT(DISTINCT p.id)::bigint AS students
  FROM public.profiles p
  LEFT JOIN public.game_plays gp ON gp.user_id = p.id
    AND gp.played_at >= date_trunc('week', now())
    AND gp.played_at < date_trunc('week', now()) + interval '7 days'
  WHERE p.role = 'student' AND COALESCE(p.is_approved, true)
  GROUP BY COALESCE(NULLIF(btrim(p.student_class), ''), 'Unassigned')
  ORDER BY total_xp DESC, student_class ASC;
$$;
GRANT EXECUTE ON FUNCTION public.get_game_weekly_class_standings() TO authenticated;
REVOKE ALL ON FUNCTION public.get_game_weekly_class_standings() FROM PUBLIC, anon;

CREATE OR REPLACE FUNCTION public.get_game_progress()
RETURNS TABLE(total_xp integer,today_xp integer,total_plays integer,wins integer,current_streak integer,level integer,xp_to_next integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  WITH mine AS (
    SELECT COALESCE(SUM(points_earned),0)::int xp,COUNT(*)::int plays,COUNT(*) FILTER(WHERE is_win)::int wins,
           COALESCE(SUM(points_earned) FILTER(WHERE played_at::date=CURRENT_DATE),0)::int today_xp
    FROM public.game_plays WHERE user_id=auth.uid()
  ), active_days AS (
    SELECT DISTINCT played_at::date AS played_day FROM public.game_plays WHERE user_id=auth.uid()
  ), anchor AS (
    SELECT CASE WHEN EXISTS(SELECT 1 FROM active_days WHERE played_day=CURRENT_DATE) THEN CURRENT_DATE ELSE CURRENT_DATE-1 END AS day
  ), streak AS (
    SELECT COUNT(*)::int AS days FROM (
      SELECT played_day,row_number() OVER(ORDER BY played_day DESC) AS rn FROM active_days,anchor WHERE played_day<=anchor.day
    ) ranked,anchor WHERE ranked.played_day=anchor.day-(ranked.rn::int-1)
  ), level_data AS (
    SELECT GREATEST(floor(mine.xp/250.0)::int+1,1) AS level,mine.xp FROM mine
  )
  SELECT mine.xp,mine.today_xp,mine.plays,mine.wins,COALESCE(streak.days,0),level_data.level,(level_data.level*250-level_data.xp)
  FROM mine CROSS JOIN level_data LEFT JOIN streak ON true;
$$;
GRANT EXECUTE ON FUNCTION public.get_game_progress() TO authenticated;
REVOKE ALL ON FUNCTION public.get_game_progress() FROM PUBLIC, anon;

CREATE OR REPLACE FUNCTION public.get_arcade_analytics()
RETURNS TABLE(arcade_rounds bigint,completed_challenges bigint,participating_students bigint,verified_answers bigint,xp_awarded bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
  SELECT COUNT(*)*5,
         COUNT(*) FILTER(WHERE is_win),
         COUNT(DISTINCT user_id),
         COALESCE(SUM(LEAST(GREATEST(score/20,0),5)),0),
         COALESCE(SUM(points_earned),0)
  FROM public.game_plays
  WHERE game_key IN ('logic-grid','map-quest','science-sprint','code-breakers','eco-sort');
$$;
REVOKE ALL ON FUNCTION public.get_arcade_analytics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_arcade_analytics() TO authenticated;

CREATE TABLE IF NOT EXISTS public.game_duel_rooms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_code text NOT NULL UNIQUE,
  game_key text NOT NULL REFERENCES public.games(key) ON DELETE CASCADE,
  host_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  guest_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting','active','completed','cancelled','expired')),
  host_play_id uuid REFERENCES public.game_plays(id) ON DELETE SET NULL,
  guest_play_id uuid REFERENCES public.game_plays(id) ON DELETE SET NULL,
  winner_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  activated_at timestamptz,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '15 minutes',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (guest_id IS NULL OR guest_id <> host_id)
);
CREATE INDEX IF NOT EXISTS game_duel_rooms_active_idx ON public.game_duel_rooms(status, expires_at);
ALTER TABLE public.game_duel_rooms ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Duel participants can view room" ON public.game_duel_rooms;
CREATE POLICY "Duel participants can view room" ON public.game_duel_rooms FOR SELECT TO authenticated
  USING (auth.uid() = host_id OR auth.uid() = guest_id OR public.is_staff_or_admin(auth.uid()));
REVOKE INSERT, UPDATE, DELETE ON public.game_duel_rooms FROM authenticated, anon;
GRANT SELECT ON public.game_duel_rooms TO authenticated;

CREATE OR REPLACE FUNCTION public.create_game_duel(p_game_key text)
RETURNS TABLE(room_id uuid, room_code text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_code text; v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_uid AND role = 'student' AND COALESCE(is_approved,true)) THEN
    RAISE EXCEPTION 'Approved students only';
  END IF;
  IF p_game_key NOT IN ('logic-grid','map-quest','science-sprint','code-breakers','eco-sort') THEN RAISE EXCEPTION 'Choose a server-verified arcade game'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.games WHERE key = p_game_key AND is_enabled) THEN RAISE EXCEPTION 'Game unavailable'; END IF;
  UPDATE public.game_duel_rooms SET status='expired', updated_at=now() WHERE status IN ('waiting','active') AND expires_at < now();
  v_code := upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
  INSERT INTO public.game_duel_rooms(room_code,game_key,host_id) VALUES(v_code,p_game_key,v_uid) RETURNING id INTO v_id;
  RETURN QUERY SELECT v_id,v_code;
END $$;

CREATE OR REPLACE FUNCTION public.join_game_duel(p_room_code text)
RETURNS TABLE(room_id uuid, game_key text, status text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); r public.game_duel_rooms%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=v_uid AND role='student' AND COALESCE(is_approved,true)) THEN RAISE EXCEPTION 'Approved students only'; END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE room_code=upper(btrim(p_room_code)) FOR UPDATE;
  IF r.id IS NULL OR r.expires_at < now() OR r.status <> 'waiting' THEN RAISE EXCEPTION 'Room is unavailable'; END IF;
  IF r.host_id = v_uid THEN RAISE EXCEPTION 'You cannot join your own room'; END IF;
  UPDATE public.game_duel_rooms SET guest_id=v_uid,status='active',activated_at=now(),updated_at=now(),expires_at=now()+interval '15 minutes' WHERE id=r.id;
  RETURN QUERY SELECT r.id,r.game_key,'active'::text;
END $$;

CREATE OR REPLACE FUNCTION public.submit_game_duel_play(p_room_id uuid,p_play_id uuid)
RETURNS TABLE(status text,winner_id uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); r public.game_duel_rooms%ROWTYPE; p public.game_plays%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE id=p_room_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'active' OR r.expires_at < now() OR v_uid NOT IN (r.host_id,r.guest_id) THEN RAISE EXCEPTION 'Duel is unavailable'; END IF;
  SELECT * INTO p FROM public.game_plays WHERE id=p_play_id AND user_id=v_uid AND game_key=r.game_key;
  IF p.id IS NULL OR p.played_at < r.activated_at OR p.client_nonce NOT LIKE 'arcade:%'
     OR NOT EXISTS(SELECT 1 FROM public.game_sessions s WHERE s.id=p.session_id AND s.user_id=v_uid AND s.started_at>=r.activated_at) THEN
    RAISE EXCEPTION 'A verified arcade round started for this duel is required';
  END IF;
  IF v_uid=r.host_id THEN
    IF r.host_play_id IS NOT NULL THEN RAISE EXCEPTION 'Play already submitted'; END IF;
    UPDATE public.game_duel_rooms SET host_play_id=p.id,updated_at=now() WHERE id=r.id;
  ELSE
    IF r.guest_play_id IS NOT NULL THEN RAISE EXCEPTION 'Play already submitted'; END IF;
    UPDATE public.game_duel_rooms SET guest_play_id=p.id,updated_at=now() WHERE id=r.id;
  END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE id=p_room_id;
  IF r.host_play_id IS NOT NULL AND r.guest_play_id IS NOT NULL THEN
    UPDATE public.game_duel_rooms SET status='completed',winner_id=(SELECT CASE WHEN h.score>g.score THEN r.host_id WHEN g.score>h.score THEN r.guest_id ELSE NULL END FROM public.game_plays h,public.game_plays g WHERE h.id=r.host_play_id AND g.id=r.guest_play_id),updated_at=now() WHERE id=r.id RETURNING * INTO r;
  END IF;
  RETURN QUERY SELECT r.status,r.winner_id;
END $$;
GRANT EXECUTE ON FUNCTION public.create_game_duel(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.join_game_duel(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_game_duel_play(uuid,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.create_game_duel(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.join_game_duel(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.submit_game_duel_play(uuid,uuid) FROM PUBLIC, anon;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='game_duel_rooms') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.game_duel_rooms;
  END IF;
END $$;


-- >>> FILE: 20261023120000_game_duel_activation_timestamp_compat.sql
-- Older tenant databases may already have game_duel_rooms from before duel
-- activation timestamps were introduced. CREATE TABLE IF NOT EXISTS does not
-- add newly declared columns to an existing table, so make the schema upgrade
-- explicit and safe to rerun.
ALTER TABLE public.game_duel_rooms
  ADD COLUMN IF NOT EXISTS activated_at timestamptz;

-- Preserve already-running/completed duels on upgraded tenants. The room's
-- creation time is a safe lower bound for sessions started in those matches.
UPDATE public.game_duel_rooms
SET activated_at = created_at
WHERE activated_at IS NULL
  AND status IN ('active', 'completed')
  AND guest_id IS NOT NULL;


-- >>> FILE: 20261024100000_dispatch_web_push_on_notification.sql
-- Deliver every in-app notification through Web Push, including notifications
-- created by database triggers and while the PWA is closed.
-- Before enabling delivery, store two secrets in Supabase Vault:
--   supabase_url        = https://qbpnsqdtfuhdbiqajsfr.supabase.co
--   push_webhook_secret = the same random secret configured as the
--                         PUSH_WEBHOOK_SECRET Edge Function secret
-- The Edge Function is configured with verify_jwt=false and validates this
-- shared secret for database-triggered calls.

CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

CREATE OR REPLACE FUNCTION public.dispatch_notification_web_push()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
  v_supabase_url text;
  v_push_secret text;
  v_records jsonb;
  v_pg_net_schema text;
BEGIN
  SELECT jsonb_agg(jsonb_build_object('id', id))
  INTO v_records
  FROM inserted_notifications;
  IF v_records IS NULL OR jsonb_array_length(v_records) = 0 THEN
    RETURN NULL;
  END IF;

  SELECT decrypted_secret INTO v_supabase_url
  FROM vault.decrypted_secrets
  WHERE name = 'supabase_url'
  ORDER BY created_at DESC
  LIMIT 1;

  SELECT decrypted_secret INTO v_push_secret
  FROM vault.decrypted_secrets
  WHERE name = 'push_webhook_secret'
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_supabase_url IS NULL OR v_push_secret IS NULL THEN
    RAISE WARNING 'Push delivery skipped: configure supabase_url and push_webhook_secret in Supabase Vault';
    RETURN NULL;
  END IF;

  -- pg_net's extension schema is not necessarily the schema containing its
  -- API functions (Supabase commonly exposes them from `net`). Resolve the
  -- callable function itself instead of assuming both schemas are identical.
  SELECT n.nspname INTO v_pg_net_schema
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE p.proname = 'http_post'
    AND p.proargtypes = '25 3802 3802 3802 23'::oidvector
  ORDER BY CASE WHEN n.nspname = 'net' THEN 0 ELSE 1 END
  LIMIT 1;

  IF v_pg_net_schema IS NULL THEN
    RAISE WARNING 'Push delivery skipped: pg_net is not installed';
    RETURN NULL;
  END IF;

  EXECUTE format(
    'SELECT %I.http_post(url := $1, headers := $2, body := $3, timeout_milliseconds := $4)',
    v_pg_net_schema
  ) USING
    rtrim(v_supabase_url, '/') || '/functions/v1/push-notification',
    jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_push_secret),
    jsonb_build_object('records', v_records),
    10000;

  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS notifications_dispatch_web_push ON public.notifications;
CREATE TRIGGER notifications_dispatch_web_push
AFTER INSERT ON public.notifications
REFERENCING NEW TABLE AS inserted_notifications
FOR EACH STATEMENT
EXECUTE FUNCTION public.dispatch_notification_web_push();

REVOKE ALL ON FUNCTION public.dispatch_notification_web_push() FROM PUBLIC, anon, authenticated;


-- >>> FILE: 20261024120000_multiplayer_arcade_games.sql
-- Add short arcade games plus server-backed shared boards for Tic-Tac-Toe and
-- Snakes & Ladders. Existing game history and room codes remain compatible.
INSERT INTO public.games
  (key, name, description, icon_name, category, is_enabled, points_per_win, max_points_per_day, daily_play_limit, sort_order)
VALUES
  ('ping-pong', 'Ping Pong', 'Rally against the arcade bot and race to five points.', 'Gamepad2', 'arcade', true, 15, 45, 3, 30),
  ('snake', 'Snake', 'Guide your growing snake, collect fruit and beat your best run.', 'Gamepad2', 'arcade', true, 12, 48, 4, 31),
  ('tic-tac-toe', 'Tic-Tac-Toe', 'Practice against the computer or challenge a friend live.', 'Grid3x3', 'strategy', true, 10, 40, 4, 32),
  ('snakes-ladders', 'Snakes & Ladders', 'Race up the ladders and dodge the snakes. Play against a friend live.', 'Grid2x2', 'strategy', true, 12, 48, 3, 33),
  ('ludo-dash', 'Ludo Dash', 'Race your token home in a quick live Ludo match.', 'Flag', 'strategy', true, 15, 45, 3, 34)
ON CONFLICT (key) DO NOTHING;

ALTER TABLE public.game_duel_rooms
  ADD COLUMN IF NOT EXISTS activated_at timestamptz,
  ADD COLUMN IF NOT EXISTS board_state jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS turn_user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL;

CREATE OR REPLACE FUNCTION public.create_game_duel(p_game_key text)
RETURNS TABLE(room_id uuid, room_code text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_code text; v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = v_uid AND role = 'student' AND COALESCE(is_approved,true)) THEN
    RAISE EXCEPTION 'Approved students only';
  END IF;
  IF p_game_key NOT IN ('logic-grid','map-quest','science-sprint','code-breakers','eco-sort','ping-pong','snake','tic-tac-toe','snakes-ladders','ludo-dash') THEN
    RAISE EXCEPTION 'Choose an available head-to-head game';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.games WHERE key = p_game_key AND is_enabled) THEN RAISE EXCEPTION 'Game unavailable'; END IF;
  UPDATE public.game_duel_rooms SET status='expired', updated_at=now() WHERE status IN ('waiting','active') AND expires_at < now();
  v_code := upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
  INSERT INTO public.game_duel_rooms(room_code,game_key,host_id) VALUES(v_code,p_game_key,v_uid) RETURNING id INTO v_id;
  RETURN QUERY SELECT v_id,v_code;
END $$;

CREATE OR REPLACE FUNCTION public.join_game_duel(p_room_code text)
RETURNS TABLE(room_id uuid, game_key text, status text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); r public.game_duel_rooms%ROWTYPE; v_state jsonb := '{}'::jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=v_uid AND role='student' AND COALESCE(is_approved,true)) THEN RAISE EXCEPTION 'Approved students only'; END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE room_code=upper(btrim(p_room_code)) FOR UPDATE;
  IF r.id IS NULL OR r.expires_at < now() OR r.status <> 'waiting' THEN RAISE EXCEPTION 'Room is unavailable'; END IF;
  IF r.host_id = v_uid THEN RAISE EXCEPTION 'You cannot join your own room'; END IF;
  IF r.game_key='tic-tac-toe' THEN
    v_state := jsonb_build_object('board',jsonb_build_array('','','','','','','','',''),'moves',0);
  ELSIF r.game_key='snakes-ladders' THEN
    v_state := jsonb_build_object('players',jsonb_build_object('host',0,'guest',0),'last_roll',NULL);
  ELSIF r.game_key='ludo-dash' THEN
    v_state := jsonb_build_object('players',jsonb_build_object('host',0,'guest',0),'last_roll',NULL,'captured',false);
  END IF;
  UPDATE public.game_duel_rooms
  SET guest_id=v_uid,status='active',activated_at=now(),turn_user_id=r.host_id,board_state=v_state,
      updated_at=now(),expires_at=now()+interval '30 minutes'
  WHERE id=r.id;
  RETURN QUERY SELECT r.id,r.game_key,'active'::text;
END $$;

CREATE OR REPLACE FUNCTION public.play_game_duel_turn(p_room_id uuid, p_action jsonb)
RETURNS TABLE(board_state jsonb, status text, turn_user_id uuid, winner_id uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_uid uuid := auth.uid(); r public.game_duel_rooms%ROWTYPE; v_state jsonb; v_status text := 'active';
  v_turn uuid; v_winner uuid; v_role text; v_mark text; v_index integer; v_marks text[];
  v_moves integer; v_won boolean := false; v_draw boolean := false;
  v_roll integer; v_old_pos integer; v_new_pos integer; v_players jsonb; v_other_role text; v_other_pos integer; v_cell integer; v_start_offset integer;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE id=p_room_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'active' OR r.expires_at < now() THEN RAISE EXCEPTION 'Match is unavailable'; END IF;
  IF v_uid NOT IN (r.host_id,r.guest_id) THEN RAISE EXCEPTION 'You are not a player in this match'; END IF;
  IF r.turn_user_id <> v_uid THEN RAISE EXCEPTION 'Wait for your turn'; END IF;
  v_state := r.board_state;

  IF r.game_key='tic-tac-toe' THEN
    IF p_action->>'type' IS DISTINCT FROM 'place' OR COALESCE(p_action->>'index','') !~ '^[0-8]$' THEN RAISE EXCEPTION 'Choose a square on the board'; END IF;
    v_index := (p_action->>'index')::integer;
    v_marks := ARRAY(SELECT jsonb_array_elements_text(v_state->'board'));
    IF array_length(v_marks,1) <> 9 THEN RAISE EXCEPTION 'The board is not ready'; END IF;
    IF COALESCE(v_marks[v_index+1],'') <> '' THEN RAISE EXCEPTION 'That square is taken'; END IF;
    v_role := CASE WHEN v_uid=r.host_id THEN 'host' ELSE 'guest' END;
    v_mark := CASE WHEN v_role='host' THEN 'X' ELSE 'O' END;
    v_marks[v_index+1] := v_mark;
    v_state := jsonb_set(v_state,'{board}',to_jsonb(v_marks),false);
    v_moves := COALESCE((v_state->>'moves')::integer,0)+1;
    v_state := jsonb_set(v_state,'{moves}',to_jsonb(v_moves),true);
    v_won := (v_marks[1]=v_mark AND v_marks[2]=v_mark AND v_marks[3]=v_mark)
      OR (v_marks[4]=v_mark AND v_marks[5]=v_mark AND v_marks[6]=v_mark)
      OR (v_marks[7]=v_mark AND v_marks[8]=v_mark AND v_marks[9]=v_mark)
      OR (v_marks[1]=v_mark AND v_marks[4]=v_mark AND v_marks[7]=v_mark)
      OR (v_marks[2]=v_mark AND v_marks[5]=v_mark AND v_marks[8]=v_mark)
      OR (v_marks[3]=v_mark AND v_marks[6]=v_mark AND v_marks[9]=v_mark)
      OR (v_marks[1]=v_mark AND v_marks[5]=v_mark AND v_marks[9]=v_mark)
      OR (v_marks[3]=v_mark AND v_marks[5]=v_mark AND v_marks[7]=v_mark);
    v_draw := NOT v_won AND v_moves=9;
    IF v_won THEN v_status:='completed'; v_winner:=v_uid; v_turn:=NULL;
    ELSIF v_draw THEN v_status:='completed'; v_winner:=NULL; v_turn:=NULL;
    ELSE v_turn:=CASE WHEN v_uid=r.host_id THEN r.guest_id ELSE r.host_id END;
    END IF;
  ELSIF r.game_key IN ('snakes-ladders','ludo-dash') THEN
    IF p_action->>'type' IS DISTINCT FROM 'roll' THEN RAISE EXCEPTION 'Roll the dice to take your turn'; END IF;
    v_role := CASE WHEN v_uid=r.host_id THEN 'host' ELSE 'guest' END;
    v_old_pos := COALESCE((v_state->'players'->>v_role)::integer,0);
    v_roll := floor(random()*6)::integer+1;
    v_new_pos := v_old_pos;
    IF r.game_key='snakes-ladders' AND v_old_pos+v_roll <= 100 THEN
      v_new_pos := v_old_pos+v_roll;
      v_new_pos := CASE v_new_pos
        WHEN 4 THEN 14 WHEN 9 THEN 31 WHEN 20 THEN 38 WHEN 28 THEN 84 WHEN 40 THEN 59 WHEN 51 THEN 67 WHEN 63 THEN 81 WHEN 71 THEN 91
        WHEN 17 THEN 7 WHEN 54 THEN 34 WHEN 62 THEN 19 WHEN 64 THEN 60 WHEN 87 THEN 36 WHEN 93 THEN 73 WHEN 95 THEN 75 WHEN 99 THEN 78
        ELSE v_new_pos END;
    ELSIF r.game_key='ludo-dash' THEN
      IF v_old_pos=0 THEN
        IF v_roll=6 THEN v_new_pos:=1; END IF;
      ELSIF v_old_pos+v_roll<=57 THEN
        v_new_pos:=v_old_pos+v_roll;
      END IF;
    END IF;
    v_players := jsonb_set(v_state->'players',ARRAY[v_role],to_jsonb(v_new_pos),true);
    IF r.game_key='ludo-dash' THEN
      v_other_role := CASE WHEN v_role='host' THEN 'guest' ELSE 'host' END;
      v_other_pos := COALESCE((v_state->'players'->>v_other_role)::integer,0);
      v_start_offset := CASE WHEN v_role='host' THEN 0 ELSE 13 END;
      v_cell := ((v_new_pos-1+v_start_offset)%52)+1;
      IF v_new_pos BETWEEN 1 AND 52 AND v_other_pos BETWEEN 1 AND 52
         AND v_cell=((v_other_pos-1+(CASE WHEN v_other_role='host' THEN 0 ELSE 13 END))%52)+1
         AND v_cell NOT IN (1,9,14,22,27,35,40,48) THEN
        v_players := jsonb_set(v_players,ARRAY[v_other_role],to_jsonb(0),true);
        v_state := jsonb_set(v_state,'{captured}',to_jsonb(true),true);
      ELSE
        v_state := jsonb_set(v_state,'{captured}',to_jsonb(false),true);
      END IF;
    END IF;
    v_state := jsonb_set(v_state,'{players}',v_players,true);
    v_state := jsonb_set(v_state,'{last_roll}',to_jsonb(v_roll),true);
    IF (r.game_key='snakes-ladders' AND v_new_pos=100) OR (r.game_key='ludo-dash' AND v_new_pos=57) THEN v_status:='completed'; v_winner:=v_uid; v_turn:=NULL;
    ELSE v_turn:=CASE WHEN v_uid=r.host_id THEN r.guest_id ELSE r.host_id END;
    END IF;
  ELSE
    RAISE EXCEPTION 'This room does not use a live board';
  END IF;

  UPDATE public.game_duel_rooms SET board_state=v_state,status=v_status,turn_user_id=v_turn,winner_id=v_winner,updated_at=now() WHERE id=r.id;
  RETURN QUERY SELECT v_state,v_status,v_turn,v_winner;
END $$;

REVOKE ALL ON FUNCTION public.play_game_duel_turn(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.play_game_duel_turn(uuid,jsonb) TO authenticated;


-- >>> FILE: 20261024210000_vacation_edit_submission_review.sql
-- Migration: vacation_edit_submission_review
-- Allows staff (teachers and admins) to edit points, marks, and feedback on vacation submissions,
-- or change evaluation decisions (approve <-> reject) while keeping points, XP ledger, and streaks in sync.

create or replace function public.vacation_edit_submission_review(
  p_submission uuid,
  p_decision text,
  p_points int default null,
  p_note text default null,
  p_marks numeric default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_sub public.vacation_submissions%rowtype;
  v_act public.vacation_activities%rowtype;
  v_camp public.vacation_campaigns%rowtype;
  v_old_pts int := 0;
  v_new_pts int;
  v_diff int := 0;
  v_run int;
  v_bonus int := 0;
  v_activity_points int := 0;
  v_removed_bonus_points int := 0;
  v_bonus_points int;
  v_longest_streak int := 0;
  m record;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if not public.vacation_is_staff() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  if p_decision not in ('approve', 'reject') then
    raise exception 'invalid_decision' using errcode = '22023';
  end if;

  if p_marks is not null and (p_marks < 0 or p_marks > 1000) then
    raise exception 'invalid_marks' using errcode = '22023';
  end if;

  select * into v_sub
    from public.vacation_submissions
   where id = p_submission
   for update;
  if not found then
    raise exception 'submission_not_found' using errcode = 'P0002';
  end if;

  select * into v_act
    from public.vacation_activities
   where id = v_sub.activity_id;

  select * into v_camp
    from public.vacation_campaigns
   where id = v_sub.campaign_id;

  -- If submission was pending, delegate to the standard review function
  if v_sub.status = 'pending' then
    return public.vacation_review_submission_with_marks(
      p_submission, p_decision, p_points, p_note, p_marks
    );
  end if;

  -- ── CASE 1: Currently APPROVED ─────────────────────────────────────────────
  if v_sub.status = 'approved' then
    v_old_pts := coalesce(v_sub.points_awarded, 0);

    -- Sub-case 1A: Remains APPROVED (updating points, marks, note)
    if p_decision = 'approve' then
      v_new_pts := coalesce(p_points, v_act.reward_points, v_camp.default_points);
      if v_new_pts < 0 or v_new_pts > v_camp.max_award_points then
        raise exception 'invalid_points' using errcode = '22023';
      end if;

      v_diff := v_new_pts - v_old_pts;

      -- Update point event
      update public.vacation_point_events
         set points = v_new_pts,
             created_by = v_uid,
             created_at = now()
       where submission_id = v_sub.id
         and kind = 'activity';

      if not found then
        insert into public.vacation_point_events
          (campaign_id, student_id, kind, points, submission_id, created_by)
        values (v_sub.campaign_id, v_sub.student_id, 'activity', v_new_pts, v_sub.id, v_uid);
      end if;

      -- Adjust profile points (XP conversion is 5 XP per point)
      if v_diff <> 0 then
        update public.profiles
           set points = greatest(0, coalesce(points, 0) + (v_diff * 5))
         where id = v_sub.student_id;
      end if;

      -- Update submission
      update public.vacation_submissions
         set points_awarded = v_new_pts,
             marks_awarded = p_marks,
             reviewed_by = v_uid,
             reviewed_at = now(),
             review_note = nullif(btrim(p_note), '')
       where id = v_sub.id;

      perform public.vacation_refresh_progress(v_sub.campaign_id, v_sub.student_id, v_act.activity_date);

      perform public.vacation_notify(
        v_sub.student_id,
        'Vacation activity points updated',
        format('"%s" was updated to %s points (%s XP).', v_act.title, v_new_pts, v_new_pts * 5)
      );

      return jsonb_build_object(
        'status', 'approved',
        'points', v_new_pts,
        'xp', v_new_pts * 5,
        'delta_points', v_diff,
        'delta_xp', v_diff * 5,
        'marks_awarded', p_marks
      );

    -- Sub-case 1B: Changed from APPROVED to REJECTED
    else
      if coalesce(btrim(p_note), '') = '' then
        raise exception 'rejection_reason_required' using errcode = '22023';
      end if;

      -- Delete activity point event
      delete from public.vacation_point_events
       where submission_id = v_sub.id
         and kind = 'activity'
       returning points into v_activity_points;
      v_activity_points := coalesce(v_activity_points, v_sub.points_awarded, 0);

      -- Update submission record to rejected
      update public.vacation_submissions
         set status = 'rejected',
             points_awarded = null,
             marks_awarded = p_marks,
             reviewed_by = v_uid,
             reviewed_at = now(),
             review_note = btrim(p_note)
       where id = v_sub.id;

      -- Recalculate streaks and remove invalidated streak bonuses
      with approved_days as (
        select distinct a.activity_date as activity_date
          from public.vacation_submissions s
          join public.vacation_activities a on a.id = s.activity_id
         where s.campaign_id = v_sub.campaign_id
           and s.student_id = v_sub.student_id
           and s.status = 'approved'
           and a.activity_date is not null
      ), grouped_days as (
        select activity_date,
               activity_date - row_number() over (order by activity_date)::int as grp
          from approved_days
      ), streaks as (
        select count(*)::int as streak_length from grouped_days group by grp
      )
      select coalesce(max(streak_length), 0) into v_longest_streak from streaks;

      for v_bonus_points in
        delete from public.vacation_point_events
         where campaign_id = v_sub.campaign_id
           and student_id = v_sub.student_id
           and kind = 'streak_bonus'
           and milestone_days > v_longest_streak
         returning points
      loop
        v_removed_bonus_points := v_removed_bonus_points + v_bonus_points;
      end loop;

      -- Deduct lost activity points + lost streak bonus XP
      update public.profiles
         set points = greatest(0, coalesce(points, 0) - ((v_activity_points + v_removed_bonus_points) * 5))
       where id = v_sub.student_id;

      perform public.vacation_refresh_progress(v_sub.campaign_id, v_sub.student_id, v_act.activity_date);

      perform public.vacation_notify(
        v_sub.student_id,
        'Vacation activity needs changes',
        format('"%s" was changed to not approved: %s', v_act.title, btrim(p_note))
      );

      return jsonb_build_object(
        'status', 'rejected',
        'activity_points_removed', v_activity_points,
        'streak_bonus_points_removed', v_removed_bonus_points,
        'marks_awarded', p_marks
      );
    end if;

  -- ── CASE 2: Currently REJECTED ─────────────────────────────────────────────
  elsif v_sub.status = 'rejected' then

    -- Sub-case 2A: Changed from REJECTED to APPROVED
    if p_decision = 'approve' then
      v_new_pts := coalesce(p_points, v_act.reward_points, v_camp.default_points);
      if v_new_pts < 0 or v_new_pts > v_camp.max_award_points then
        raise exception 'invalid_points' using errcode = '22023';
      end if;

      insert into public.vacation_point_events
        (campaign_id, student_id, kind, points, submission_id, created_by)
      values (v_sub.campaign_id, v_sub.student_id, 'activity', v_new_pts, v_sub.id, v_uid)
      on conflict (submission_id) where kind = 'activity'
      do update set points = v_new_pts, created_by = v_uid, created_at = now();

      update public.vacation_submissions
         set status = 'approved',
             points_awarded = v_new_pts,
             marks_awarded = p_marks,
             reviewed_by = v_uid,
             reviewed_at = now(),
             review_note = nullif(btrim(p_note), '')
       where id = v_sub.id;

      update public.profiles
         set points = coalesce(points, 0) + (v_new_pts * 5)
       where id = v_sub.student_id;

      v_run := public.vacation_refresh_progress(
        v_sub.campaign_id, v_sub.student_id, v_act.activity_date
      );

      for m in select * from public.vacation_streak_milestones
                where campaign_id = v_sub.campaign_id and days <= v_run order by days loop
        insert into public.vacation_point_events
          (campaign_id, student_id, kind, points, milestone_days, created_by)
        values (v_sub.campaign_id, v_sub.student_id, 'streak_bonus', m.bonus_points, m.days, v_uid)
        on conflict (campaign_id, student_id, milestone_days) where kind = 'streak_bonus' do nothing;
      end loop;

      perform public.vacation_notify(
        v_sub.student_id,
        'Vacation activity approved',
        format('"%s" earned %s points (%s XP).', v_act.title, v_new_pts, v_new_pts * 5)
      );

      return jsonb_build_object(
        'status', 'approved',
        'points', v_new_pts,
        'xp', v_new_pts * 5,
        'marks_awarded', p_marks
      );

    -- Sub-case 2B: Remains REJECTED (updating marks, feedback note)
    else
      if coalesce(btrim(p_note), '') = '' then
        raise exception 'rejection_reason_required' using errcode = '22023';
      end if;

      update public.vacation_submissions
         set marks_awarded = p_marks,
             reviewed_by = v_uid,
             reviewed_at = now(),
             review_note = btrim(p_note)
       where id = v_sub.id;

      perform public.vacation_notify(
        v_sub.student_id,
        'Vacation feedback updated',
        format('"%s" feedback updated: %s', v_act.title, btrim(p_note))
      );

      return jsonb_build_object(
        'status', 'rejected',
        'marks_awarded', p_marks
      );
    end if;

  else
    raise exception 'invalid_decision' using errcode = '22023';
  end if;
end;
$$;

revoke execute on function public.vacation_edit_submission_review(uuid, text, int, text, numeric)
  from public, anon;
grant execute on function public.vacation_edit_submission_review(uuid, text, int, text, numeric)
  to authenticated, service_role;


-- >>> FILE: 20261024220000_restrict_invites_to_new_students_only.sql
-- ============================================================
-- Migration: 20261024_restrict_invites_to_new_students_only.sql
-- DLMS Student Invite System: Restrict to NEW Students Only
-- ============================================================

-- 1. Mark all existing active students as already claimed
-- Students who already have points > 0 or existing activity in the library
-- are existing DLMS users and are NOT eligible for new-student welcome bonuses.
UPDATE public.profiles
SET invite_reward_claimed = true
WHERE role = 'student'
  AND invite_reward_claimed = false
  AND (
    COALESCE(points, 0) > 0
    OR EXISTS (SELECT 1 FROM public.reading_history WHERE user_id = profiles.id)
    OR EXISTS (SELECT 1 FROM public.book_issues WHERE user_id = profiles.id)
    OR EXISTS (SELECT 1 FROM public.login_streaks WHERE user_id = profiles.id AND (total_login_days > 1 OR current_streak > 0))
    OR EXISTS (SELECT 1 FROM public.quiz_results WHERE user_id = profiles.id)
    OR EXISTS (SELECT 1 FROM public.game_plays WHERE user_id = profiles.id)
    OR EXISTS (SELECT 1 FROM public.badge_awards WHERE user_id = profiles.id)
  );

-- 2. Update claim_invite_reward(p_code text) with strict new-student verification
CREATE OR REPLACE FUNCTION public.claim_invite_reward(p_code text)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_claimer_id    uuid := auth.uid();
  v_inviter_id    uuid;
  v_inviter_name  text;
  v_already       boolean;
  v_reward        integer := 250;
  v_inviter_count integer;
  v_claimer_role  text;
  v_claimer_pts   integer;
BEGIN
  -- Safety: must be authenticated
  IF v_claimer_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'unauthenticated');
  END IF;

  IF p_code IS NULL OR length(trim(p_code)) = 0 THEN
    RETURN json_build_object('success', false, 'reason', 'missing_code');
  END IF;

  -- Verify claimer is a student
  SELECT role, invite_reward_claimed, COALESCE(points, 0)
  INTO v_claimer_role, v_already, v_claimer_pts
  FROM profiles
  WHERE id = v_claimer_id;

  IF v_claimer_role IS DISTINCT FROM 'student' THEN
    RETURN json_build_object('success', false, 'reason', 'students_only');
  END IF;

  -- Check if claimer has already claimed
  IF v_already IS TRUE THEN
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  IF EXISTS (SELECT 1 FROM student_invites WHERE invited_user_id = v_claimer_id) THEN
    UPDATE profiles SET invite_reward_claimed = true WHERE id = v_claimer_id;
    RETURN json_build_object('success', false, 'reason', 'already_claimed');
  END IF;

  -- CRITICAL GUARD: Check if claimer is an OLD / EXISTING student
  -- A genuinely new student in DLMS has 0 points and NO prior library activity.
  -- Existing students who already have points or activity cannot claim welcome bonuses.
  IF v_claimer_pts > 0
     OR EXISTS (SELECT 1 FROM reading_history WHERE user_id = v_claimer_id)
     OR EXISTS (SELECT 1 FROM book_issues WHERE user_id = v_claimer_id)
     OR EXISTS (SELECT 1 FROM login_streaks WHERE user_id = v_claimer_id AND (total_login_days > 1 OR current_streak > 0))
     OR EXISTS (SELECT 1 FROM quiz_results WHERE user_id = v_claimer_id)
     OR EXISTS (SELECT 1 FROM game_plays WHERE user_id = v_claimer_id)
     OR EXISTS (SELECT 1 FROM badge_awards WHERE user_id = v_claimer_id)
  THEN
    -- Mark as claimed so they don't get prompted again, but do NOT award points
    UPDATE profiles SET invite_reward_claimed = true WHERE id = v_claimer_id;
    RETURN json_build_object(
      'success', false,
      'reason', 'existing_student',
      'message', 'Invite rewards are only eligible for new students joining DLMS for the first time.'
    );
  END IF;

  -- Resolve inviter from code (admission_number, invite_code, username)
  SELECT
    id,
    trim(coalesce(first_name,'') || ' ' || coalesce(last_name,''))
  INTO v_inviter_id, v_inviter_name
  FROM profiles
  WHERE (
    lower(trim(coalesce(invite_code, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(admission_number, ''))) = lower(trim(p_code))
    OR lower(trim(coalesce(username, ''))) = lower(trim(p_code))
  )
  AND role = 'student'
  LIMIT 1;

  IF v_inviter_id IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'invalid_code');
  END IF;

  -- Self-invite guard
  IF v_inviter_id = v_claimer_id THEN
    RETURN json_build_object('success', false, 'reason', 'self_invite');
  END IF;

  -- Check inviter's invite count
  SELECT count(*) INTO v_inviter_count
  FROM student_invites
  WHERE inviter_id = v_inviter_id;

  -- Record the invite in student_invites
  INSERT INTO student_invites (
    inviter_id,
    invited_user_id,
    points_awarded
  ) VALUES (
    v_inviter_id,
    v_claimer_id,
    v_reward
  );

  -- 1. Award INVITED FRIEND (Claimer - brand new student) +250 XP
  UPDATE profiles
  SET
    points                = COALESCE(points, 0) + v_reward,
    monthly_points        = COALESCE(monthly_points, 0) + v_reward,
    invite_reward_claimed = true,
    invited_by            = v_inviter_id
  WHERE id = v_claimer_id;

  -- 2. Award INVITER +250 XP (if under max 10 cap)
  IF COALESCE(v_inviter_count, 0) < 10 THEN
    UPDATE profiles
    SET
      points         = COALESCE(points, 0) + v_reward,
      monthly_points = COALESCE(monthly_points, 0) + v_reward
    WHERE id = v_inviter_id;

    -- Notify inviter
    INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
    VALUES (
      v_inviter_id,
      v_claimer_id,
      '🎉 Invite Reward! +250 XP',
      'A new classmate joined DLMS using your invite link! +250 XP credited.',
      'points',
      false
    );
  END IF;

  -- Notify invited friend
  INSERT INTO notifications(target_user_id, sent_by, title, message, type, is_read)
  VALUES (
    v_claimer_id,
    v_inviter_id,
    '🎉 Welcome Bonus! +250 XP',
    'Welcome to DLMS! You earned 250 XP for joining via your classmate''s invite.',
    'points',
    false
  );

  RETURN json_build_object(
    'success', true,
    'points_awarded', v_reward,
    'inviter_name', v_inviter_name,
    'inviter_id', v_inviter_id
  );
END;
$$;

-- 3. Overload for claim_invite_reward(p_inviter_id uuid)
CREATE OR REPLACE FUNCTION public.claim_invite_reward(p_inviter_id uuid)
RETURNS json
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_code text;
BEGIN
  SELECT COALESCE(admission_number, invite_code) INTO v_code
  FROM profiles
  WHERE id = p_inviter_id;

  IF v_code IS NULL THEN
    RETURN json_build_object('success', false, 'reason', 'inviter_not_found');
  END IF;

  RETURN claim_invite_reward(v_code);
END;
$$;

-- 4. Re-grant execute permissions
GRANT EXECUTE ON FUNCTION public.resolve_invite_code(text) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION public.claim_invite_reward(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_invite_reward(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_invite_stats() TO authenticated;


-- >>> FILE: 20261025100000_fix_pg_net_http_post_schema.sql
-- Repair push notification dispatch on databases where the original trigger
-- migration was already applied. pg_net's extension schema can differ from
-- the schema that contains its API functions (commonly `net` on Supabase).
CREATE OR REPLACE FUNCTION public.dispatch_notification_web_push()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
  v_supabase_url text;
  v_push_secret text;
  v_records jsonb;
  v_pg_net_schema text;
BEGIN
  SELECT jsonb_agg(jsonb_build_object('id', id))
  INTO v_records
  FROM inserted_notifications;
  IF v_records IS NULL OR jsonb_array_length(v_records) = 0 THEN
    RETURN NULL;
  END IF;

  SELECT decrypted_secret INTO v_supabase_url
  FROM vault.decrypted_secrets
  WHERE name = 'supabase_url'
  ORDER BY created_at DESC
  LIMIT 1;

  SELECT decrypted_secret INTO v_push_secret
  FROM vault.decrypted_secrets
  WHERE name = 'push_webhook_secret'
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_supabase_url IS NULL OR v_push_secret IS NULL THEN
    RAISE WARNING 'Push delivery skipped: configure supabase_url and push_webhook_secret in Supabase Vault';
    RETURN NULL;
  END IF;

  SELECT n.nspname INTO v_pg_net_schema
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE p.proname = 'http_post'
    AND p.proargtypes = '25 3802 3802 3802 23'::oidvector
  ORDER BY CASE WHEN n.nspname = 'net' THEN 0 ELSE 1 END
  LIMIT 1;

  IF v_pg_net_schema IS NULL THEN
    RAISE WARNING 'Push delivery skipped: pg_net http_post(url, body, params, headers, timeout_milliseconds) is not installed';
    RETURN NULL;
  END IF;

  EXECUTE format(
    'SELECT %I.http_post(url := $1, headers := $2, body := $3, timeout_milliseconds := $4)',
    v_pg_net_schema
  ) USING
    rtrim(v_supabase_url, '/') || '/functions/v1/push-notification',
    jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_push_secret),
    jsonb_build_object('records', v_records),
    10000;

  RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.dispatch_notification_web_push() FROM PUBLIC, anon, authenticated;


-- >>> FILE: 20261025103000_live_chess_duels.sql
-- Add live chess to the existing tenant-local duel rooms.
INSERT INTO public.games
  (key, name, description, icon_name, category, is_enabled, points_per_win, max_points_per_day, daily_play_limit, sort_order)
VALUES
  ('chess', 'Chess', 'Challenge a friend to a live chess match. Every move is checked on the server.', 'Crown', 'strategy', true, 20, 40, 2, 35)
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION public.create_game_duel(p_game_key text)
RETURNS TABLE(room_id uuid, room_code text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); v_code text; v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=v_uid AND role='student' AND COALESCE(is_approved,true)) THEN RAISE EXCEPTION 'Approved students only'; END IF;
  IF p_game_key NOT IN ('logic-grid','map-quest','science-sprint','code-breakers','eco-sort','ping-pong','snake','tic-tac-toe','snakes-ladders','ludo-dash','chess') THEN RAISE EXCEPTION 'Choose an available head-to-head game'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.games WHERE key=p_game_key AND is_enabled) THEN RAISE EXCEPTION 'Game unavailable'; END IF;
  UPDATE public.game_duel_rooms SET status='expired',updated_at=now() WHERE status IN ('waiting','active') AND expires_at<now();
  v_code := upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
  INSERT INTO public.game_duel_rooms(room_code,game_key,host_id) VALUES(v_code,p_game_key,v_uid) RETURNING id INTO v_id;
  RETURN QUERY SELECT v_id,v_code;
END $$;
REVOKE ALL ON FUNCTION public.create_game_duel(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_game_duel(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.join_game_duel(p_room_code text)
RETURNS TABLE(room_id uuid, game_key text, status text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_uid uuid := auth.uid(); r public.game_duel_rooms%ROWTYPE; v_state jsonb := '{}'::jsonb;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=v_uid AND role='student' AND COALESCE(is_approved,true)) THEN RAISE EXCEPTION 'Approved students only'; END IF;
  SELECT * INTO r FROM public.game_duel_rooms WHERE room_code=upper(btrim(p_room_code)) FOR UPDATE;
  IF r.id IS NULL OR r.expires_at<now() OR r.status<>'waiting' THEN RAISE EXCEPTION 'Room is unavailable'; END IF;
  IF r.host_id=v_uid THEN RAISE EXCEPTION 'You cannot join your own room'; END IF;
  IF r.game_key='chess' THEN v_state := jsonb_build_object('fen','rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1','history','[]'::jsonb,'reason',NULL);
  ELSIF r.game_key='tic-tac-toe' THEN v_state := jsonb_build_object('board',jsonb_build_array('','','','','','','','',''),'moves',0);
  ELSIF r.game_key='snakes-ladders' THEN v_state := jsonb_build_object('players',jsonb_build_object('host',0,'guest',0),'last_roll',NULL);
  ELSIF r.game_key='ludo-dash' THEN v_state := jsonb_build_object('players',jsonb_build_object('host',0,'guest',0),'last_roll',NULL,'captured',false);
  END IF;
  UPDATE public.game_duel_rooms SET guest_id=v_uid,status='active',activated_at=now(),turn_user_id=CASE WHEN r.game_key='chess' THEN r.host_id ELSE r.host_id END,board_state=v_state,updated_at=now(),expires_at=now()+interval '2 hours' WHERE id=r.id;
  RETURN QUERY SELECT r.id,r.game_key,'active'::text;
END $$;
REVOKE ALL ON FUNCTION public.join_game_duel(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.join_game_duel(text) TO authenticated;

-- Private persistence step, called by the chess edge function after it replays
-- the complete move list with chess.js. Compare-and-swap makes concurrent moves safe.
CREATE OR REPLACE FUNCTION public.persist_verified_chess_state(
  p_room_id uuid, p_expected_history jsonb, p_board_state jsonb,
  p_status text, p_turn_user_id uuid, p_winner_id uuid
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r public.game_duel_rooms%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.game_duel_rooms WHERE id=p_room_id FOR UPDATE;
  IF r.id IS NULL OR r.game_key<>'chess' OR r.status<>'active' OR r.expires_at<now() THEN RAISE EXCEPTION 'Match is unavailable'; END IF;
  IF r.board_state->'history' IS DISTINCT FROM p_expected_history THEN RAISE EXCEPTION 'The board changed; refresh and try again'; END IF;
  IF p_status NOT IN ('active','completed') THEN RAISE EXCEPTION 'Invalid match status'; END IF;
  IF p_turn_user_id IS NOT NULL AND p_turn_user_id NOT IN (r.host_id,r.guest_id) THEN RAISE EXCEPTION 'Invalid next turn'; END IF;
  IF p_winner_id IS NOT NULL AND p_winner_id NOT IN (r.host_id,r.guest_id) THEN RAISE EXCEPTION 'Invalid winner'; END IF;
  UPDATE public.game_duel_rooms SET board_state=p_board_state,status=p_status,turn_user_id=p_turn_user_id,winner_id=p_winner_id,updated_at=now() WHERE id=r.id;
  RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.persist_verified_chess_state(uuid,jsonb,jsonb,text,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.persist_verified_chess_state(uuid,jsonb,jsonb,text,uuid,uuid) TO service_role;


-- >>> FILE: 20261025110000_review_story_invite_rewards.sql
-- Let staff review automatically credited Instagram Story and invite rewards.
ALTER TABLE public.instagram_story_submissions
  ADD COLUMN IF NOT EXISTS points_revoked integer NOT NULL DEFAULT 0;

ALTER TABLE public.student_invites
  ADD COLUMN IF NOT EXISTS points_revoked integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'approved';

CREATE OR REPLACE FUNCTION public.admin_revoke_story_reward(p_submission uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sub public.instagram_story_submissions%rowtype;
  v_points integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher')) THEN
    RAISE EXCEPTION 'Staff access required';
  END IF;

  SELECT * INTO v_sub
  FROM public.instagram_story_submissions
  WHERE id = p_submission
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'reason', 'not_found');
  END IF;
  IF v_sub.status = 'rejected' THEN
    RETURN json_build_object('success', false, 'reason', 'already_reviewed');
  END IF;

  -- A single fake proof invalidates every Instagram Story reward for this student.
  SELECT coalesce(sum(greatest(coalesce(points_awarded, 0), 0)), 0)::integer
  INTO v_points
  FROM public.instagram_story_submissions
  WHERE user_id = v_sub.user_id;

  UPDATE public.profiles
  SET points = greatest(coalesce(points, 0) - v_points, 0),
      monthly_points = greatest(coalesce(monthly_points, 0) - v_points, 0)
  WHERE id = v_sub.user_id;

  UPDATE public.instagram_story_submissions
  SET status = 'rejected',
      points_revoked = points_revoked + greatest(coalesce(points_awarded, 0), 0),
      points_awarded = 0
  WHERE user_id = v_sub.user_id;

  RETURN json_build_object('success', true, 'points_revoked', v_points);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_revoke_invite_reward(p_submission uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_invite public.student_invites%rowtype;
  v_invited_points integer;
  v_inviter_points integer := 0;
  v_inviter_rank integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher')) THEN
    RAISE EXCEPTION 'Staff access required';
  END IF;

  SELECT * INTO v_invite
  FROM public.student_invites
  WHERE id = p_submission
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'reason', 'not_found');
  END IF;
  IF v_invite.status = 'revoked' THEN
    RETURN json_build_object('success', false, 'reason', 'already_reviewed');
  END IF;

  -- The invite reward function awards the inviter for their first ten tracked invites.
  SELECT count(*) + 1 INTO v_inviter_rank
  FROM public.student_invites
  WHERE inviter_id = v_invite.inviter_id
    AND (created_at, id) < (v_invite.created_at, v_invite.id);

  v_invited_points := greatest(coalesce(v_invite.points_awarded, 0), 0);
  IF v_inviter_rank <= 10 THEN
    v_inviter_points := v_invited_points;
  END IF;

  UPDATE public.profiles
  SET points = greatest(coalesce(points, 0) - v_invited_points, 0),
      monthly_points = greatest(coalesce(monthly_points, 0) - v_invited_points, 0)
  WHERE id = v_invite.invited_user_id;

  IF v_inviter_points > 0 THEN
    UPDATE public.profiles
    SET points = greatest(coalesce(points, 0) - v_inviter_points, 0),
        monthly_points = greatest(coalesce(monthly_points, 0) - v_inviter_points, 0)
    WHERE id = v_invite.inviter_id;
  END IF;

  UPDATE public.student_invites
  SET status = 'revoked', points_revoked = v_invited_points + v_inviter_points
  WHERE id = p_submission;

  RETURN json_build_object('success', true, 'points_revoked', v_invited_points + v_inviter_points);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_story_submission(p_submission uuid, p_decision text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sub public.instagram_story_submissions%rowtype;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role IN ('admin', 'teacher')) THEN
    RAISE EXCEPTION 'Staff access required';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('accept', 'reject') THEN
    RAISE EXCEPTION 'Decision must be accept or reject';
  END IF;

  SELECT * INTO v_sub
  FROM public.instagram_story_submissions
  WHERE id = p_submission
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'reason', 'not_found');
  END IF;
  IF v_sub.status <> 'approved' THEN
    RETURN json_build_object('success', false, 'reason', 'already_reviewed');
  END IF;

  IF p_decision = 'reject' THEN
    RETURN public.admin_revoke_story_reward(p_submission);
  END IF;

  UPDATE public.instagram_story_submissions
  SET status = 'verified'
  WHERE id = p_submission;

  RETURN json_build_object('success', true, 'points_revoked', 0);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_revoke_story_reward(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_revoke_invite_reward(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_review_story_submission(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_revoke_story_reward(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_revoke_invite_reward(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_story_submission(uuid, text) TO authenticated;


-- >>> FILE: 20261027000000_quiz_single_attempt_and_duplicate_cleanup.sql
-- A normal quiz is one attempt per student. League results remain exempt.
-- Repair historical duplicates first: preserve the earliest result, remove later
-- rows, reverse their recorded points, and notify the affected student.
DO $$
DECLARE
  dup record;
  v_removed integer;
BEGIN
  FOR dup IN
    SELECT user_id, quiz_id,
           array_agg(id ORDER BY completed_at, id) AS result_ids,
           sum(points_earned) FILTER (WHERE rn > 1)::integer AS points_to_reverse,
           count(*)::integer - 1 AS extra_rows
    FROM (
      SELECT qr.*, row_number() OVER (PARTITION BY user_id, quiz_id ORDER BY completed_at, id) AS rn
      FROM public.quiz_results qr
      WHERE coalesce(qr.answers ->> 'league', 'false') <> 'true'
    ) ranked
    GROUP BY user_id, quiz_id
    HAVING count(*) > 1
  LOOP
    DELETE FROM public.quiz_results
    WHERE id = ANY(dup.result_ids[2:]);
    GET DIAGNOSTICS v_removed = ROW_COUNT;

    UPDATE public.profiles
    SET points = greatest(0, coalesce(points, 0) - greatest(0, coalesce(dup.points_to_reverse, 0)))
    WHERE id = dup.user_id AND coalesce(dup.points_to_reverse, 0) > 0;

    PERFORM public.notify_user(
      dup.user_id,
      'Duplicate quiz attempts removed',
      format('We found and removed %s extra attempt(s) for "%s". %s XP from those duplicate attempts was reversed. Your earliest attempt remains.',
        v_removed,
        coalesce((SELECT title FROM public.quizzes WHERE id = dup.quiz_id), 'a quiz'),
        greatest(0, coalesce(dup.points_to_reverse, 0))),
      'info'
    );
  END LOOP;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS quiz_results_one_non_league_attempt
  ON public.quiz_results (quiz_id, user_id)
  WHERE coalesce(answers ->> 'league', 'false') <> 'true';

CREATE OR REPLACE FUNCTION public.award_first_quiz_attempt_points()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF coalesce(NEW.answers ->> 'league', 'false') <> 'true' AND NEW.points_earned > 0 THEN
    UPDATE public.profiles
    SET points = coalesce(points, 0) + NEW.points_earned
    WHERE id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS quiz_results_award_first_attempt_points ON public.quiz_results;
CREATE TRIGGER quiz_results_award_first_attempt_points
  AFTER INSERT ON public.quiz_results
  FOR EACH ROW EXECUTE FUNCTION public.award_first_quiz_attempt_points();

CREATE OR REPLACE FUNCTION public.admin_repair_duplicate_quiz_attempts()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  dup record;
  v_removed integer;
  v_rows integer := 0;
  v_students integer := 0;
  v_points integer := 0;
BEGIN
  IF public.get_profile_role(auth.uid()) <> 'admin' THEN
    RAISE EXCEPTION 'Only admins can repair duplicate quiz attempts';
  END IF;

  FOR dup IN
    SELECT user_id, quiz_id,
           array_agg(id ORDER BY completed_at, id) AS result_ids,
           sum(points_earned) FILTER (WHERE rn > 1)::integer AS points_to_reverse
    FROM (
      SELECT qr.*, row_number() OVER (PARTITION BY user_id, quiz_id ORDER BY completed_at, id) AS rn
      FROM public.quiz_results qr
      WHERE coalesce(qr.answers ->> 'league', 'false') <> 'true'
    ) ranked
    GROUP BY user_id, quiz_id
    HAVING count(*) > 1
  LOOP
    DELETE FROM public.quiz_results WHERE id = ANY(dup.result_ids[2:]);
    GET DIAGNOSTICS v_removed = ROW_COUNT;
    v_rows := v_rows + v_removed;
    v_points := v_points + greatest(0, coalesce(dup.points_to_reverse, 0));

    UPDATE public.profiles
    SET points = greatest(0, coalesce(points, 0) - greatest(0, coalesce(dup.points_to_reverse, 0)))
    WHERE id = dup.user_id AND coalesce(dup.points_to_reverse, 0) > 0;

    PERFORM public.notify_user(
      dup.user_id,
      'Duplicate quiz attempts removed',
      format('We found and removed %s extra attempt(s) for "%s". %s XP from those duplicate attempts was reversed. Your earliest attempt remains.',
        v_removed,
        coalesce((SELECT title FROM public.quizzes WHERE id = dup.quiz_id), 'a quiz'),
        greatest(0, coalesce(dup.points_to_reverse, 0))),
      'info'
    );
    v_students := v_students + 1;
  END LOOP;

  RETURN jsonb_build_object('removed_attempts', v_rows, 'students_notified', v_students, 'points_reversed', v_points);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_repair_duplicate_quiz_attempts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_repair_duplicate_quiz_attempts() TO authenticated;


-- >>> FILE: 20261027120000_event_winner_popup_presets.sql
-- Persist the student-facing winner celebration design selected during result import.
ALTER TABLE public.event_winners
  ADD COLUMN IF NOT EXISTS popup_preset text NOT NULL DEFAULT 'classic'
  CHECK (popup_preset IN ('classic', 'royal', 'modern'));

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20261027130000_scheduled_event_winner_release.sql
ALTER TABLE public.event_winners
  ADD COLUMN IF NOT EXISTS scheduled_release_at timestamptz,
  ADD COLUMN IF NOT EXISTS scheduled_release_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL;

DROP POLICY IF EXISTS "Anyone can view published event winners" ON public.event_winners;
DROP POLICY IF EXISTS "ew read" ON public.event_winners;
CREATE POLICY "event winners public after scheduled release" ON public.event_winners
  FOR SELECT TO anon, authenticated
  USING (
    (is_published = true AND (scheduled_release_at IS NULL OR scheduled_release_at <= now()))
    OR EXISTS (
      SELECT 1 FROM public.profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role IN ('admin', 'superadmin', 'librarian', 'teacher')
    )
  );

CREATE INDEX IF NOT EXISTS idx_event_winners_scheduled_release
  ON public.event_winners(scheduled_release_at)
  WHERE scheduled_release_at IS NOT NULL AND is_published = false;

CREATE OR REPLACE FUNCTION public.release_scheduled_event_winners()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  released_count integer := 0;
BEGIN
  WITH due AS (
    UPDATE public.event_winners
    SET is_published = true,
        published_at = now()
    WHERE is_published = false
      AND scheduled_release_at IS NOT NULL
      AND scheduled_release_at <= now()
    RETURNING id, event_id, user_id, position_title, collection_date,
              collection_venue, librarian_note, scheduled_release_by
  ), event_state AS (
    UPDATE public.library_events e
    SET is_published = true
    WHERE e.id IN (SELECT DISTINCT event_id FROM due)
  ), notices AS (
    INSERT INTO public.notifications (target_user_id, sent_by, title, message, type)
    SELECT d.user_id,
           COALESCE(d.scheduled_release_by, d.user_id),
           '🏆 Winner Announced: ' || COALESCE(d.position_title, 'Event Winner') || '!',
           'Your event results are now available. ' || COALESCE(d.position_title, 'Winner') ||
             CASE WHEN d.collection_date IS NOT NULL THEN ' · Collection date: ' || to_char(d.collection_date, 'FMDay, FMMonth DD, YYYY') ELSE '' END ||
             CASE WHEN d.collection_venue IS NOT NULL THEN ' · Venue: ' || d.collection_venue ELSE '' END ||
             CASE WHEN d.librarian_note IS NOT NULL THEN ' · ' || d.librarian_note ELSE '' END,
           'award'
    FROM due d
  )
  SELECT count(*) INTO released_count FROM due;

  RETURN released_count;
END;
$$;

REVOKE ALL ON FUNCTION public.release_scheduled_event_winners() FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule(
      'release-scheduled-event-winners',
      '* * * * *',
      'SELECT public.release_scheduled_event_winners()'
    );
  ELSE
    RAISE NOTICE 'pg_cron is not enabled; scheduled event results will require an external scheduler.';
  END IF;
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'Could not schedule event winner release: %', SQLERRM;
END;
$$;

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20261027140000_public_scheduled_event_winner_page.sql
CREATE OR REPLACE FUNCTION public.get_event_winner_release_plans()
RETURNS TABLE (
  event_id uuid,
  event_title text,
  event_date timestamptz,
  release_at timestamptz,
  total_awards integer,
  prizes jsonb,
  is_released boolean,
  winners jsonb
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH visible_plans AS (
    SELECT ew.event_id, ew.scheduled_release_at
    FROM public.event_winners ew
    WHERE ew.scheduled_release_at IS NOT NULL
      AND (
      ew.scheduled_release_at >= now() - interval '7 days'
      )
    GROUP BY ew.event_id, ew.scheduled_release_at
  ), release_state AS (
    SELECT vp.event_id, vp.scheduled_release_at,
           bool_and(ew.is_published) AS is_released,
           count(*)::integer AS total_awards,
           jsonb_agg(DISTINCT jsonb_build_object(
             'position', ew.position,
             'title', ew.position_title,
             'title_hindi', ew.position_title_hindi
           )) AS prizes,
           CASE WHEN bool_and(ew.is_published) THEN
             jsonb_agg(jsonb_build_object(
               'name', trim(concat_ws(' ', p.first_name, p.last_name)),
               'student_class', p.student_class,
               'position', ew.position,
               'title', ew.position_title,
               'title_hindi', ew.position_title_hindi
             ) ORDER BY ew.position, p.first_name, p.last_name)
           ELSE '[]'::jsonb END AS winners
    FROM visible_plans vp
    JOIN public.event_winners ew
      ON ew.event_id = vp.event_id
     AND ew.scheduled_release_at = vp.scheduled_release_at
    LEFT JOIN public.profiles p ON p.id = ew.user_id AND ew.is_published = true
    GROUP BY vp.event_id, vp.scheduled_release_at
  )
  SELECT rs.event_id, le.title, le.event_date, rs.scheduled_release_at,
         rs.total_awards, rs.prizes, rs.is_released, rs.winners
  FROM release_state rs
  JOIN public.library_events le ON le.id = rs.event_id
  ORDER BY rs.scheduled_release_at ASC;
$$;

REVOKE ALL ON FUNCTION public.get_event_winner_release_plans() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_event_winner_release_plans() TO anon, authenticated;

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20261027160000_send_scheduled_event_winner_emails.sql
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

ALTER TABLE public.event_winners
  ADD COLUMN IF NOT EXISTS scheduled_send_email boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.release_scheduled_event_winners()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_catalog
AS $$
DECLARE
  r record;
  released_count integer := 0;
  supabase_url text;
  email_webhook_secret text;
  pg_net_schema text;
BEGIN
  SELECT decrypted_secret INTO supabase_url
  FROM vault.decrypted_secrets
  WHERE name = 'supabase_url'
  ORDER BY created_at DESC
  LIMIT 1;

  SELECT decrypted_secret INTO email_webhook_secret
  FROM vault.decrypted_secrets
  WHERE name IN ('scheduled_email_webhook_secret', 'push_webhook_secret')
  ORDER BY CASE name WHEN 'scheduled_email_webhook_secret' THEN 0 ELSE 1 END, created_at DESC
  LIMIT 1;

  SELECT n.nspname INTO pg_net_schema
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE p.proname = 'http_post'
    AND p.proargtypes = '25 3802 3802 3802 23'::oidvector
  ORDER BY CASE WHEN n.nspname = 'net' THEN 0 ELSE 1 END
  LIMIT 1;

  FOR r IN
    SELECT ew.id, ew.event_id, ew.user_id, ew.position_title, ew.collection_date,
           ew.collection_venue, ew.librarian_note, ew.scheduled_release_by,
           ew.scheduled_send_email, ew.certificate_id, le.title AS event_title
    FROM public.event_winners ew
    JOIN public.library_events le ON le.id = ew.event_id
    WHERE ew.is_published = false
      AND ew.scheduled_release_at IS NOT NULL
      AND ew.scheduled_release_at <= now()
    ORDER BY ew.scheduled_release_at, ew.event_id, ew.created_at
    FOR UPDATE OF ew SKIP LOCKED
  LOOP
    UPDATE public.event_winners
    SET is_published = true, published_at = now()
    WHERE id = r.id;

    UPDATE public.library_events SET is_published = true WHERE id = r.event_id;

    INSERT INTO public.notifications (target_user_id, sent_by, title, message, type)
    VALUES (
      r.user_id,
      COALESCE(r.scheduled_release_by, r.user_id),
      '🏆 Winner Announced: ' || COALESCE(r.position_title, 'Event Winner') || '!',
      'Your event results for ' || r.event_title || ' are now available. Award: ' || COALESCE(r.position_title, 'Winner') ||
        CASE WHEN r.collection_date IS NOT NULL THEN ' · Collection date: ' || to_char(r.collection_date, 'FMDay, FMMonth DD, YYYY') ELSE '' END ||
        CASE WHEN r.collection_venue IS NOT NULL THEN ' · Venue: ' || r.collection_venue ELSE '' END ||
        CASE WHEN r.librarian_note IS NOT NULL THEN ' · ' || r.librarian_note ELSE '' END,
      'award'
    );

    IF r.scheduled_send_email THEN
      IF supabase_url IS NULL OR email_webhook_secret IS NULL OR pg_net_schema IS NULL THEN
        RAISE WARNING 'Scheduled winner email for % skipped: configure supabase_url, scheduled_email_webhook_secret (or push_webhook_secret), and pg_net', r.id;
      ELSE
        EXECUTE format(
          'SELECT %I.http_post(url := $1, headers := $2, body := $3, timeout_milliseconds := $4)',
          pg_net_schema
        ) USING
          rtrim(supabase_url, '/') || '/functions/v1/send-email-campaign',
          jsonb_build_object('Content-Type', 'application/json', 'x-scheduled-email-secret', email_webhook_secret),
          jsonb_build_object(
            'sentBy', r.scheduled_release_by,
            'recipientIds', jsonb_build_array(r.user_id),
            'preset', 'event_winner',
            'customMessage', 'Event: ' || r.event_title || E'\nAward: ' || COALESCE(r.position_title, 'Winner'),
            'details', jsonb_build_object(
              'eventTitle', r.event_title,
              'positionTitle', r.position_title,
              'hasCertificate', r.certificate_id IS NOT NULL
            )
          ),
          10000;
      END IF;
    END IF;

    released_count := released_count + 1;
  END LOOP;

  RETURN released_count;
END;
$$;

REVOKE ALL ON FUNCTION public.release_scheduled_event_winners() FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20261028100000_refresh_scheduled_event_winner_schema.sql
-- Repair installations where the scheduled email column was added after the
-- original event-winner migration or PostgREST did not refresh its schema cache.
ALTER TABLE public.event_winners
  ADD COLUMN IF NOT EXISTS scheduled_send_email boolean NOT NULL DEFAULT false;

NOTIFY pgrst, 'reload schema';


-- >>> FILE: 20261031120000_revoke_all_story_rewards_on_fake.sql
-- A fake Instagram Story proof invalidates all Story rewards for that student.
CREATE OR REPLACE FUNCTION public.admin_revoke_story_reward(p_submission uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sub public.instagram_story_submissions%rowtype;
  v_points integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role IN ('admin', 'teacher')
  ) THEN
    RAISE EXCEPTION 'Staff access required';
  END IF;

  SELECT * INTO v_sub
  FROM public.instagram_story_submissions
  WHERE id = p_submission
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'reason', 'not_found');
  END IF;
  IF v_sub.status = 'rejected' THEN
    RETURN json_build_object('success', false, 'reason', 'already_reviewed');
  END IF;

  -- Lock this student's submissions before calculating and applying the clawback.
  PERFORM 1
  FROM public.instagram_story_submissions
  WHERE user_id = v_sub.user_id
  FOR UPDATE;

  SELECT coalesce(sum(greatest(coalesce(points_awarded, 0), 0)), 0)::integer
  INTO v_points
  FROM public.instagram_story_submissions
  WHERE user_id = v_sub.user_id;

  UPDATE public.profiles
  SET points = greatest(coalesce(points, 0) - v_points, 0),
      monthly_points = greatest(coalesce(monthly_points, 0) - v_points, 0)
  WHERE id = v_sub.user_id;

  UPDATE public.instagram_story_submissions
  SET status = 'rejected',
      points_revoked = coalesce(points_revoked, 0) + greatest(coalesce(points_awarded, 0), 0),
      points_awarded = 0
  WHERE user_id = v_sub.user_id;

  RETURN json_build_object('success', true, 'points_revoked', v_points);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_revoke_story_reward(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_revoke_story_reward(uuid) TO authenticated;


-- >>> FILE: 20261121120000_preserve_streaks_during_pause.sql
-- Migration: Preserve student login streaks during the community safety pause
-- Platform pause period: 21 November 2026 - Reopening
-- Prevents active streaks from resetting to 1 due to the school-wide pause.

CREATE OR REPLACE FUNCTION public.record_login_streak(p_user_id UUID)
RETURNS TABLE(current_streak INTEGER, longest_streak INTEGER, total_login_days INTEGER)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_last_login DATE;
  v_today DATE := CURRENT_DATE;
  v_current_streak INTEGER;
  v_longest_streak INTEGER;
  v_total_days INTEGER;
BEGIN
  -- Get existing streak data
  SELECT ls.last_login_date, ls.current_streak, ls.longest_streak, ls.total_login_days
  INTO v_last_login, v_current_streak, v_longest_streak, v_total_days
  FROM public.login_streaks ls
  WHERE ls.user_id = p_user_id;

  IF NOT FOUND THEN
    -- First login ever
    INSERT INTO public.login_streaks (user_id, current_streak, longest_streak, last_login_date, total_login_days)
    VALUES (p_user_id, 1, 1, v_today, 1);
    RETURN QUERY SELECT 1, 1, 1;
    RETURN;
  END IF;

  -- Already logged in today
  IF v_last_login = v_today THEN
    RETURN QUERY SELECT v_current_streak, v_longest_streak, v_total_days;
    RETURN;
  END IF;

  -- Check if consecutive day, OR if streak was preserved across the community pause window
  -- Active streaks from Nov 20-21 are excused and continue on reopening day!
  IF v_last_login = v_today - 1
     OR (v_last_login >= '2026-11-20'::DATE AND v_today <= '2026-11-30'::DATE) THEN
    v_current_streak := v_current_streak + 1;
  ELSE
    v_current_streak := 1;
  END IF;

  IF v_current_streak > v_longest_streak THEN
    v_longest_streak := v_current_streak;
  END IF;

  v_total_days := v_total_days + 1;

  UPDATE public.login_streaks
  SET current_streak = v_current_streak,
      longest_streak = v_longest_streak,
      last_login_date = v_today,
      total_login_days = v_total_days,
      updated_at = now()
  WHERE user_id = p_user_id;

  RETURN QUERY SELECT v_current_streak, v_longest_streak, v_total_days;
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated, service_role;


-- >>> FILE: 20261123100000_v2_study_resources_and_doubt_solver.sql
-- V2: structured learning resources, personal bookmarks, and private doubt history.
-- Data remains tenant-local because each school uses its own Supabase project.

ALTER TABLE public.study_materials
  ADD COLUMN IF NOT EXISTS chapter_title TEXT,
  ADD COLUMN IF NOT EXISTS resource_type TEXT NOT NULL DEFAULT 'short_notes',
  ADD COLUMN IF NOT EXISTS academic_session TEXT NOT NULL DEFAULT '2026-27',
  ADD COLUMN IF NOT EXISTS exam_year INTEGER,
  ADD COLUMN IF NOT EXISTS marks INTEGER,
  ADD COLUMN IF NOT EXISTS source_label TEXT,
  ADD COLUMN IF NOT EXISTS source_url TEXT,
  ADD COLUMN IF NOT EXISTS markdown_content TEXT;

ALTER TABLE public.study_materials
  DROP CONSTRAINT IF EXISTS study_materials_resource_type_check;
ALTER TABLE public.study_materials
  ADD CONSTRAINT study_materials_resource_type_check
  CHECK (resource_type IN ('short_notes', 'formula_sheet', 'pyq', 'quick_revision', 'textbook', 'other'));

CREATE INDEX IF NOT EXISTS study_materials_curriculum_idx
  ON public.study_materials (student_class, subject, chapter_title, resource_type, academic_session);

CREATE TABLE IF NOT EXISTS public.study_resource_bookmarks (
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  resource_id UUID NOT NULL REFERENCES public.study_materials(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, resource_id)
);
ALTER TABLE public.study_resource_bookmarks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Students manage their own resource bookmarks" ON public.study_resource_bookmarks;
CREATE POLICY "Students manage their own resource bookmarks"
  ON public.study_resource_bookmarks FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.study_doubt_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  student_class TEXT NOT NULL,
  subject TEXT NOT NULL,
  question_text TEXT NOT NULL CHECK (char_length(question_text) <= 8000),
  answer_text TEXT NOT NULL CHECK (char_length(answer_text) <= 16000),
  formulas TEXT[] NOT NULL DEFAULT '{}',
  related_resource_ids UUID[] NOT NULL DEFAULT '{}',
  model_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS study_doubt_history_user_recent_idx
  ON public.study_doubt_history (user_id, created_at DESC);
ALTER TABLE public.study_doubt_history ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Students read own doubt history" ON public.study_doubt_history;
CREATE POLICY "Students read own doubt history"
  ON public.study_doubt_history FOR SELECT TO authenticated
  USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Students delete own doubt history" ON public.study_doubt_history;
CREATE POLICY "Students delete own doubt history"
  ON public.study_doubt_history FOR DELETE TO authenticated
  USING (auth.uid() = user_id);
-- Inserts are intentionally service-side only after the Edge Function validates the student,
-- confirms the per-user rate limit, and completes the model request.

CREATE TABLE IF NOT EXISTS public.study_doubt_usage (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS study_doubt_usage_recent_idx
  ON public.study_doubt_usage (user_id, created_at DESC);
ALTER TABLE public.study_doubt_usage ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.study_doubt_usage FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.study_doubt_begin_request(p_limit INTEGER DEFAULT 10)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_recent INTEGER;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role <> 'student' THEN RAISE EXCEPTION 'Student access required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_user::text, 0));
  SELECT count(*) INTO v_recent FROM public.study_doubt_usage
    WHERE user_id = v_user AND created_at > now() - interval '1 hour';
  IF v_recent >= greatest(1, least(p_limit, 30)) THEN RETURN FALSE; END IF;
  INSERT INTO public.study_doubt_usage (user_id) VALUES (v_user);
  RETURN TRUE;
END;
$$;
REVOKE ALL ON FUNCTION public.study_doubt_begin_request(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_doubt_begin_request(INTEGER) TO authenticated;


-- >>> FILE: 20261123150000_v2_class_reading_assignments.sql
-- Teacher reading assignments are tenant-local and limited to a teacher's assigned class.
CREATE TABLE IF NOT EXISTS public.reading_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_level TEXT NOT NULL,
  title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 160),
  description TEXT,
  book_ids UUID[] NOT NULL DEFAULT '{}',
  due_date DATE,
  status TEXT NOT NULL DEFAULT 'published' CHECK (status IN ('published', 'archived')),
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (cardinality(book_ids) > 0)
);

CREATE INDEX IF NOT EXISTS reading_assignments_class_due_idx
  ON public.reading_assignments (class_level, due_date) WHERE status = 'published';
ALTER TABLE public.reading_assignments ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reading_assignments TO authenticated;

DROP POLICY IF EXISTS "Read class reading assignments" ON public.reading_assignments;
CREATE POLICY "Read class reading assignments" ON public.reading_assignments FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'student' AND p.student_class = class_level AND status = 'published')
    OR (p.role = 'teacher' AND p.student_class = class_level)
  ))
);

DROP POLICY IF EXISTS "Staff create class reading assignments" ON public.reading_assignments;
CREATE POLICY "Staff create class reading assignments" ON public.reading_assignments FOR INSERT TO authenticated
WITH CHECK (
  created_by = auth.uid() AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND p.student_class = class_level)
  ))
);

DROP POLICY IF EXISTS "Staff update class reading assignments" ON public.reading_assignments;
CREATE POLICY "Staff update class reading assignments" ON public.reading_assignments FOR UPDATE TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND p.student_class = class_level AND created_by = auth.uid())
  ))
)
WITH CHECK (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND p.student_class = class_level AND created_by = auth.uid())
  ))
);

DROP POLICY IF EXISTS "Staff delete class reading assignments" ON public.reading_assignments;
CREATE POLICY "Staff delete class reading assignments" ON public.reading_assignments FOR DELETE TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND p.student_class = class_level AND created_by = auth.uid())
  ))
);

CREATE TABLE IF NOT EXISTS public.reading_assignment_progress (
  assignment_id UUID NOT NULL REFERENCES public.reading_assignments(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  completed_at TIMESTAMPTZ,
  student_note TEXT CHECK (student_note IS NULL OR char_length(student_note) <= 500),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (assignment_id, user_id)
);
CREATE INDEX IF NOT EXISTS reading_assignment_progress_user_idx
  ON public.reading_assignment_progress (user_id, updated_at DESC);
ALTER TABLE public.reading_assignment_progress ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE ON public.reading_assignment_progress TO authenticated;

DROP POLICY IF EXISTS "Read own or assigned class reading progress" ON public.reading_assignment_progress;
CREATE POLICY "Read own or assigned class reading progress" ON public.reading_assignment_progress FOR SELECT TO authenticated
USING (
  user_id = auth.uid() OR EXISTS (
    SELECT 1 FROM public.reading_assignments a JOIN public.profiles p ON p.id = auth.uid()
    WHERE a.id = assignment_id AND (p.role = 'admin' OR (p.role = 'teacher' AND a.created_by = auth.uid() AND a.class_level = p.student_class))
  )
);

DROP POLICY IF EXISTS "Student records own reading completion" ON public.reading_assignment_progress;
CREATE POLICY "Student records own reading completion" ON public.reading_assignment_progress FOR INSERT TO authenticated
WITH CHECK (
  user_id = auth.uid() AND EXISTS (
    SELECT 1 FROM public.reading_assignments a JOIN public.profiles p ON p.id = auth.uid()
    WHERE a.id = assignment_id AND p.role = 'student' AND p.student_class = a.class_level AND a.status = 'published'
  )
);

DROP POLICY IF EXISTS "Student updates own reading completion" ON public.reading_assignment_progress;
CREATE POLICY "Student updates own reading completion" ON public.reading_assignment_progress FOR UPDATE TO authenticated
USING (user_id = auth.uid())
WITH CHECK (
  user_id = auth.uid() AND EXISTS (
    SELECT 1 FROM public.reading_assignments a JOIN public.profiles p ON p.id = auth.uid()
    WHERE a.id = assignment_id AND p.role = 'student' AND p.student_class = a.class_level AND a.status = 'published'
  )
);


-- >>> FILE: 20261123160000_v2_review_study_materials.sql
-- Keep previously published materials available, but place new submissions in a review queue.
ALTER TABLE public.study_materials
  ADD COLUMN IF NOT EXISTS review_status TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS review_note TEXT,
  ADD COLUMN IF NOT EXISTS reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS reviewed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS content_version INTEGER NOT NULL DEFAULT 1;

UPDATE public.study_materials SET review_status = 'approved', reviewed_at = coalesce(updated_at, created_at)
WHERE review_status = 'pending';

ALTER TABLE public.study_materials DROP CONSTRAINT IF EXISTS study_materials_review_status_check;
ALTER TABLE public.study_materials ADD CONSTRAINT study_materials_review_status_check
  CHECK (review_status IN ('pending', 'approved', 'needs_revision'));
CREATE INDEX IF NOT EXISTS study_materials_review_queue_idx
  ON public.study_materials (student_class, review_status, updated_at DESC);

DROP POLICY IF EXISTS "Anyone authenticated can view study materials" ON public.study_materials;
CREATE POLICY "Read approved or assigned class study materials" ON public.study_materials FOR SELECT TO authenticated
USING (
  review_status = 'approved'
  OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin'
    OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All'))
  ))
);

DROP POLICY IF EXISTS "Admins and teachers can insert study materials" ON public.study_materials;
CREATE POLICY "Staff submit study materials for review" ON public.study_materials FOR INSERT TO authenticated
WITH CHECK (
  uploaded_by = auth.uid() AND review_status = 'pending' AND reviewed_by IS NULL AND reviewed_at IS NULL
  AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All'))
  ))
);

DROP POLICY IF EXISTS "Admins and teachers can update study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Staff update or review study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Uploader edits unapproved study materials" ON public.study_materials;
DROP POLICY IF EXISTS "Staff review peer study materials" ON public.study_materials;
CREATE POLICY "Uploader edits unapproved study materials" ON public.study_materials FOR UPDATE TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All')
      AND study_materials.uploaded_by = auth.uid() AND study_materials.review_status <> 'approved')
  ))
)
WITH CHECK (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All')
      AND study_materials.uploaded_by = auth.uid() AND study_materials.review_status = 'pending')
  ))
);

CREATE POLICY "Staff review peer study materials" ON public.study_materials FOR UPDATE TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All')
      AND study_materials.uploaded_by <> auth.uid())
  ))
)
WITH CHECK (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND (study_materials.student_class = p.student_class OR study_materials.student_class = 'All'))
  ))
);

CREATE OR REPLACE FUNCTION public.audit_study_material_review()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_role TEXT;
BEGIN
  SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
  IF v_role = 'teacher' AND OLD.uploaded_by <> auth.uid() AND (
    NEW.uploaded_by IS DISTINCT FROM OLD.uploaded_by OR
    NEW.title IS DISTINCT FROM OLD.title OR NEW.description IS DISTINCT FROM OLD.description OR
    NEW.subject IS DISTINCT FROM OLD.subject OR NEW.student_class IS DISTINCT FROM OLD.student_class OR
    NEW.chapter_title IS DISTINCT FROM OLD.chapter_title OR NEW.resource_type IS DISTINCT FROM OLD.resource_type OR
    NEW.academic_session IS DISTINCT FROM OLD.academic_session OR NEW.markdown_content IS DISTINCT FROM OLD.markdown_content OR
    NEW.file_url IS DISTINCT FROM OLD.file_url OR NEW.file_name IS DISTINCT FROM OLD.file_name OR NEW.file_type IS DISTINCT FROM OLD.file_type OR
    NEW.source_label IS DISTINCT FROM OLD.source_label OR NEW.source_url IS DISTINCT FROM OLD.source_url OR
    NEW.exam_year IS DISTINCT FROM OLD.exam_year OR NEW.marks IS DISTINCT FROM OLD.marks
  ) THEN RAISE EXCEPTION 'Reviewers may change review status and notes only'; END IF;
  IF NEW.title IS DISTINCT FROM OLD.title OR NEW.description IS DISTINCT FROM OLD.description OR
     NEW.subject IS DISTINCT FROM OLD.subject OR NEW.student_class IS DISTINCT FROM OLD.student_class OR
     NEW.chapter_title IS DISTINCT FROM OLD.chapter_title OR NEW.resource_type IS DISTINCT FROM OLD.resource_type OR
     NEW.academic_session IS DISTINCT FROM OLD.academic_session OR NEW.markdown_content IS DISTINCT FROM OLD.markdown_content OR
     NEW.file_url IS DISTINCT FROM OLD.file_url OR NEW.file_name IS DISTINCT FROM OLD.file_name OR NEW.file_type IS DISTINCT FROM OLD.file_type OR
     NEW.source_label IS DISTINCT FROM OLD.source_label OR NEW.source_url IS DISTINCT FROM OLD.source_url OR
     NEW.exam_year IS DISTINCT FROM OLD.exam_year OR NEW.marks IS DISTINCT FROM OLD.marks THEN
    NEW.content_version := OLD.content_version + 1;
    NEW.review_status := 'pending'; NEW.review_note := NULL; NEW.reviewed_by := NULL; NEW.reviewed_at := NULL;
  ELSIF NEW.review_status IS DISTINCT FROM OLD.review_status THEN
    NEW.reviewed_by := auth.uid(); NEW.reviewed_at := now();
  ELSE
    NEW.content_version := OLD.content_version;
    NEW.reviewed_by := OLD.reviewed_by;
    NEW.reviewed_at := OLD.reviewed_at;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS study_material_review_audit ON public.study_materials;
CREATE TRIGGER study_material_review_audit BEFORE UPDATE ON public.study_materials
FOR EACH ROW EXECUTE FUNCTION public.audit_study_material_review();

DROP POLICY IF EXISTS "Admins and teachers can delete study materials" ON public.study_materials;
CREATE POLICY "Admin or uploader deletes study materials" ON public.study_materials FOR DELETE TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
    p.role = 'admin' OR (p.role = 'teacher' AND p.student_class = study_materials.student_class AND study_materials.uploaded_by = auth.uid())
  ))
);

-- Keep uploaded review drafts private; approved students receive short-lived signed URLs.
UPDATE storage.buckets SET public = false WHERE id = 'study-materials';
DROP POLICY IF EXISTS "Anyone can view study material files" ON storage.objects;
DROP POLICY IF EXISTS "Read approved or assigned study material files" ON storage.objects;
CREATE POLICY "Read approved or assigned study material files" ON storage.objects FOR SELECT TO authenticated
USING (
  bucket_id = 'study-materials' AND EXISTS (
    SELECT 1 FROM public.study_materials m
    WHERE right(m.file_url, length('/storage/v1/object/public/study-materials/' || storage.objects.name)) = '/storage/v1/object/public/study-materials/' || storage.objects.name
      AND (
        m.review_status = 'approved'
        OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND (
          p.role = 'admin' OR (p.role = 'teacher' AND (m.student_class = p.student_class OR m.student_class = 'All'))
        ))
      )
  )
);


-- >>> FILE: 20261124103000_search_books_include_isbn.sql
-- Include ISBN in search_books so catalog can resolve Open Library covers
-- and support edition-aware grouping in the client.
DROP FUNCTION IF EXISTS public.search_books(text, text, text, text, text, text, text, text, integer);

CREATE OR REPLACE FUNCTION public.search_books(
  search_query text,
  p_category text DEFAULT NULL,
  p_subject text DEFAULT NULL,
  p_class_level text DEFAULT NULL,
  p_language text DEFAULT NULL,
  p_author text DEFAULT NULL,
  p_availability text DEFAULT 'all',
  p_sort_by text DEFAULT 'newest',
  p_limit integer DEFAULT 1000
)
RETURNS TABLE(
  id uuid, title text, author text, category text, subject text, class_level text,
  language text, cover_url text, isbn text, total_copies integer, available_copies integer,
  first_added_at timestamptz, created_at timestamptz, accession_number text,
  issue_count integer, shelf_number text, cupboard_number text
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT b.id, b.title, b.author, b.category, b.subject, b.class_level, b.language,
         b.cover_url, b.isbn, b.total_copies, b.available_copies, b.first_added_at, b.created_at,
         b.accession_number, b.issue_count, b.shelf_number, b.cupboard_number
  FROM public.books b
  WHERE b.total_copies > 0
    AND (
      search_query IS NULL OR search_query = '' OR
      b.title ILIKE '%' || search_query || '%' OR
      b.author ILIKE '%' || search_query || '%' OR
      b.accession_number ILIKE '%' || search_query || '%' OR
      coalesce(b.isbn, '') ILIKE '%' || search_query || '%' OR
      EXISTS (SELECT 1 FROM unnest(b.accession_numbers) an WHERE an ILIKE '%' || search_query || '%')
    )
    AND (p_category IS NULL OR b.category = p_category)
    AND (p_subject IS NULL OR b.subject = p_subject)
    AND (p_class_level IS NULL OR b.class_level = p_class_level)
    AND (p_language IS NULL OR b.language = p_language)
    AND (p_author IS NULL OR b.author = p_author)
    AND (p_availability <> 'available' OR b.available_copies > 0)
    AND (p_availability <> 'new' OR coalesce(b.first_added_at, b.created_at) >= now() - interval '14 days')
  ORDER BY
    CASE WHEN p_sort_by = 'most_borrowed' THEN b.issue_count END DESC NULLS LAST,
    CASE WHEN p_sort_by = 'title_az' THEN b.title END ASC NULLS LAST,
    CASE WHEN p_sort_by IN ('newest','most_recommended') THEN coalesce(b.first_added_at, b.created_at) END DESC NULLS LAST,
    b.title ASC
  LIMIT coalesce(p_limit, 1000)
$$;
REVOKE ALL ON FUNCTION public.search_books(text,text,text,text,text,text,text,text,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_books(text,text,text,text,text,text,text,text,integer) TO anon, authenticated;


-- >>> FILE: 20261124120000_idempotent_study_plan_rewards.sql
-- Study plan checkboxes are client-controlled, so reward claims must be bounded
-- and idempotent in the database. Quiz rewards remain owned by the quiz flow.
CREATE TABLE IF NOT EXISTS public.study_plan_reward_claims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  plan_date date NOT NULL DEFAULT (timezone('utc', now()))::date,
  task_type text NOT NULL CHECK (task_type IN ('reading', 'study', 'revision', 'write')),
  points integer NOT NULL CHECK (points > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, plan_date, task_type)
);

ALTER TABLE public.study_plan_reward_claims ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS study_plan_reward_claims_read_self ON public.study_plan_reward_claims;
CREATE POLICY study_plan_reward_claims_read_self
  ON public.study_plan_reward_claims FOR SELECT TO authenticated
  USING (user_id = auth.uid());

REVOKE ALL ON public.study_plan_reward_claims FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.study_plan_reward_claims TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_study_plan_reward(p_task_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_role text;
  v_points integer;
  v_claim_id uuid;
  v_plan_date date := (now() AT TIME ZONE 'UTC')::date;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user_id FOR UPDATE;
  IF NOT FOUND OR v_role <> 'student' THEN
    RAISE EXCEPTION 'Only students can claim study plan rewards' USING errcode = '42501';
  END IF;

  v_points := CASE p_task_type
    WHEN 'reading' THEN 10
    WHEN 'study' THEN 15
    WHEN 'revision' THEN 8
    WHEN 'write' THEN 5
    ELSE NULL
  END;
  IF v_points IS NULL THEN
    RAISE EXCEPTION 'This task type has no study plan reward' USING errcode = '22023';
  END IF;

  INSERT INTO public.study_plan_reward_claims (user_id, plan_date, task_type, points)
  VALUES (v_user_id, v_plan_date, p_task_type, v_points)
  ON CONFLICT (user_id, plan_date, task_type) DO NOTHING
  RETURNING id INTO v_claim_id;

  IF v_claim_id IS NULL THEN
    RETURN jsonb_build_object('awarded', false, 'reason', 'already_claimed', 'points', 0);
  END IF;

  UPDATE public.profiles
     SET points = COALESCE(points, 0) + v_points
   WHERE id = v_user_id;

  RETURN jsonb_build_object('awarded', true, 'points', v_points);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_study_plan_reward(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_study_plan_reward(text) TO authenticated;


-- >>> FILE: 20261124140000_study_chapter_progress.sql
-- Private student progress for the syllabus chapter path.
-- Missing rows mean "not started"; opening a chapter does not change progress.
CREATE TABLE IF NOT EXISTS public.study_chapter_progress (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  class_number TEXT NOT NULL CHECK (class_number IN ('6', '7', '8', '9', '10', '11', '12')),
  subject TEXT NOT NULL CHECK (char_length(subject) BETWEEN 1 AND 100),
  chapter_title TEXT NOT NULL CHECK (char_length(chapter_title) BETWEEN 1 AND 240),
  status TEXT NOT NULL CHECK (status IN ('in_progress', 'needs_revision', 'completed')),
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, class_number, subject, chapter_title),
  CHECK ((status = 'completed') = (completed_at IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS study_chapter_progress_resume_idx
  ON public.study_chapter_progress (user_id, class_number, updated_at DESC)
  WHERE status = 'in_progress';

ALTER TABLE public.study_chapter_progress ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.study_chapter_progress FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.study_chapter_progress TO authenticated;

DROP POLICY IF EXISTS "Students read own chapter progress" ON public.study_chapter_progress;
CREATE POLICY "Students read own chapter progress"
  ON public.study_chapter_progress FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students create own chapter progress" ON public.study_chapter_progress;
CREATE POLICY "Students create own chapter progress"
  ON public.study_chapter_progress FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'student')
  );

DROP POLICY IF EXISTS "Students update own chapter progress" ON public.study_chapter_progress;
CREATE POLICY "Students update own chapter progress"
  ON public.study_chapter_progress FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'student')
  );


-- >>> FILE: 20261124150000_study_chapter_lessons.sql
-- Add teacher-reviewed, bite-sized chapter lessons to the Study resource catalog.
ALTER TABLE public.study_materials
  DROP CONSTRAINT IF EXISTS study_materials_resource_type_check;

ALTER TABLE public.study_materials
  ADD CONSTRAINT study_materials_resource_type_check
  CHECK (resource_type IN ('chapter_lesson', 'short_notes', 'formula_sheet', 'pyq', 'quick_revision', 'textbook', 'other'));

CREATE INDEX IF NOT EXISTS study_materials_lesson_lookup_idx
  ON public.study_materials (student_class, subject, chapter_title, academic_session)
  WHERE resource_type = 'chapter_lesson' AND review_status = 'approved';


-- >>> FILE: 20261124160000_study_chapter_practice.sql
-- Add teacher-reviewed, interactive multiple-choice practice to chapter packs.
ALTER TABLE public.study_materials
  DROP CONSTRAINT IF EXISTS study_materials_resource_type_check;

ALTER TABLE public.study_materials
  ADD CONSTRAINT study_materials_resource_type_check
  CHECK (resource_type IN ('chapter_lesson', 'chapter_practice', 'short_notes', 'formula_sheet', 'pyq', 'quick_revision', 'textbook', 'other'));


-- >>> FILE: 20261125090000_study_learning_resource_types.sql
-- Student learning loop: resource types, topic metadata, and student preferences.
-- Tenant-local: every school owns its own Supabase project, so no school_id is used.

ALTER TABLE public.study_materials
  ADD COLUMN IF NOT EXISTS topic TEXT;

ALTER TABLE public.study_materials
  DROP CONSTRAINT IF EXISTS study_materials_resource_type_check;
ALTER TABLE public.study_materials
  ADD CONSTRAINT study_materials_resource_type_check
  CHECK (resource_type IN (
    'chapter_lesson', 'chapter_practice', 'short_notes', 'formula_sheet',
    'pyq', 'quick_revision', 'textbook', 'other', 'flashcards', 'mock_paper', 'checkpoint'
  ));

CREATE INDEX IF NOT EXISTS study_materials_topic_idx
  ON public.study_materials (student_class, subject, chapter_title, resource_type);

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS reading_prefs JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS data_saver BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS preferred_language TEXT NOT NULL DEFAULT 'en';

-- The class value in profiles is stored as "6".."12" in most tenants but some
-- older rows carry "Class 10". Normalise to the two-digit form used by content.
CREATE OR REPLACE FUNCTION public.study_current_class()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NULLIF(
    substring(
      COALESCE((SELECT student_class FROM public.profiles WHERE id = auth.uid()), '')
      FROM '[0-9]{1,2}'
    ),
    ''
  );
$$;

REVOKE ALL ON FUNCTION public.study_current_class() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_current_class() TO authenticated;


-- >>> FILE: 20261125100000_study_learning_loop.sql
-- Student learning loop: My Day, exams, weekly goals, flashcards (spaced
-- repetition), practice mastery, mock tests, and learning analytics.
-- Every table is tenant-local and student rows are readable only by their owner.

-- ============================================================
-- 1. Tables
-- ============================================================

CREATE TABLE IF NOT EXISTS public.exam_schedule (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_number TEXT NOT NULL CHECK (class_number IN ('6','7','8','9','10','11','12')),
  subject TEXT NOT NULL CHECK (char_length(subject) BETWEEN 1 AND 100),
  exam_name TEXT NOT NULL CHECK (char_length(exam_name) BETWEEN 1 AND 160),
  exam_date DATE NOT NULL,
  syllabus JSONB NOT NULL DEFAULT '[]'::jsonb CHECK (jsonb_typeof(syllabus) = 'array'),
  instructions TEXT CHECK (instructions IS NULL OR char_length(instructions) <= 1000),
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS exam_schedule_class_date_idx
  ON public.exam_schedule (class_number, exam_date);

CREATE TABLE IF NOT EXISTS public.study_weekly_goals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  week_start DATE NOT NULL,
  subject TEXT NOT NULL DEFAULT '',
  target_chapters INTEGER NOT NULL DEFAULT 0 CHECK (target_chapters BETWEEN 0 AND 50),
  target_practice INTEGER NOT NULL DEFAULT 0 CHECK (target_practice BETWEEN 0 AND 500),
  target_minutes INTEGER NOT NULL DEFAULT 0 CHECK (target_minutes BETWEEN 0 AND 3000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, week_start, subject)
);

CREATE TABLE IF NOT EXISTS public.study_flashcards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  class_number TEXT NOT NULL CHECK (class_number IN ('6','7','8','9','10','11','12')),
  subject TEXT NOT NULL CHECK (char_length(subject) BETWEEN 1 AND 100),
  chapter_title TEXT NOT NULL DEFAULT '' CHECK (char_length(chapter_title) <= 240),
  front TEXT NOT NULL CHECK (char_length(front) BETWEEN 1 AND 1200),
  back TEXT NOT NULL CHECK (char_length(back) BETWEEN 1 AND 4000),
  source_kind TEXT NOT NULL DEFAULT 'manual'
    CHECK (source_kind IN ('manual','formula','term','mistake','teacher','revision')),
  source_resource_id UUID REFERENCES public.study_materials(id) ON DELETE SET NULL,
  content_hash TEXT NOT NULL,
  due_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  interval_days NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (interval_days >= 0 AND interval_days <= 365),
  ease NUMERIC(4,2) NOT NULL DEFAULT 2.50 CHECK (ease >= 1.30 AND ease <= 3.00),
  reps INTEGER NOT NULL DEFAULT 0 CHECK (reps >= 0),
  lapses INTEGER NOT NULL DEFAULT 0 CHECK (lapses >= 0),
  suspended BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, content_hash)
);

CREATE INDEX IF NOT EXISTS study_flashcards_due_idx
  ON public.study_flashcards (user_id, due_at)
  WHERE NOT suspended;

CREATE TABLE IF NOT EXISTS public.study_flashcard_reviews (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  card_id UUID NOT NULL REFERENCES public.study_flashcards(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 4),
  interval_before NUMERIC(6,2),
  interval_after NUMERIC(6,2),
  reviewed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS study_flashcard_reviews_user_idx
  ON public.study_flashcard_reviews (user_id, reviewed_at DESC);

CREATE TABLE IF NOT EXISTS public.study_flashcard_reward_claims (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  claim_date DATE NOT NULL DEFAULT (now() AT TIME ZONE 'utc')::date,
  points INTEGER NOT NULL CHECK (points > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, claim_date)
);

CREATE TABLE IF NOT EXISTS public.study_practice_attempts (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  resource_id UUID NOT NULL REFERENCES public.study_materials(id) ON DELETE CASCADE,
  class_number TEXT NOT NULL CHECK (class_number IN ('6','7','8','9','10','11','12')),
  subject TEXT NOT NULL,
  chapter_title TEXT NOT NULL DEFAULT '',
  topic TEXT NOT NULL DEFAULT '',
  question_index INTEGER NOT NULL CHECK (question_index >= 0),
  is_correct BOOLEAN NOT NULL,
  response_ms INTEGER CHECK (response_ms IS NULL OR response_ms BETWEEN 0 AND 3600000),
  attempt_date DATE NOT NULL DEFAULT (now() AT TIME ZONE 'utc')::date,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, resource_id, question_index, attempt_date)
);

CREATE INDEX IF NOT EXISTS study_practice_attempts_user_idx
  ON public.study_practice_attempts (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.study_chapter_mastery (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  class_number TEXT NOT NULL CHECK (class_number IN ('6','7','8','9','10','11','12')),
  subject TEXT NOT NULL,
  chapter_title TEXT NOT NULL DEFAULT '',
  best_score INTEGER NOT NULL DEFAULT 0 CHECK (best_score BETWEEN 0 AND 100),
  attempts INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  passed_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, class_number, subject, chapter_title)
);

CREATE TABLE IF NOT EXISTS public.study_mock_attempts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  paper_id UUID NOT NULL REFERENCES public.study_materials(id) ON DELETE CASCADE,
  class_number TEXT NOT NULL CHECK (class_number IN ('6','7','8','9','10','11','12')),
  subject TEXT NOT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at TIMESTAMPTZ NOT NULL,
  submitted_at TIMESTAMPTZ,
  answers JSONB,
  score INTEGER,
  max_score INTEGER,
  section_scores JSONB,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','submitted','expired')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS study_mock_attempts_one_active_idx
  ON public.study_mock_attempts (user_id, paper_id)
  WHERE status = 'active';

CREATE INDEX IF NOT EXISTS study_mock_attempts_user_idx
  ON public.study_mock_attempts (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.learning_events (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  event TEXT NOT NULL CHECK (char_length(event) BETWEEN 1 AND 60),
  entity_type TEXT CHECK (entity_type IS NULL OR char_length(entity_type) <= 40),
  entity_id TEXT CHECK (entity_id IS NULL OR char_length(entity_id) <= 80),
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS learning_events_user_idx
  ON public.learning_events (user_id, created_at DESC);

-- ============================================================
-- 2. Row level security
-- ============================================================

ALTER TABLE public.exam_schedule ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_weekly_goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_flashcards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_flashcard_reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_flashcard_reward_claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_practice_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_chapter_mastery ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_mock_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.learning_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Read class exams" ON public.exam_schedule;
CREATE POLICY "Read class exams" ON public.exam_schedule FOR SELECT TO authenticated
USING (public.is_staff_or_admin(auth.uid()) OR class_number = public.study_current_class());

DROP POLICY IF EXISTS "Staff manage exams" ON public.exam_schedule;
CREATE POLICY "Staff manage exams" ON public.exam_schedule FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Students manage own weekly goals" ON public.study_weekly_goals;
CREATE POLICY "Students manage own weekly goals" ON public.study_weekly_goals FOR ALL TO authenticated
USING (user_id = auth.uid())
WITH CHECK (
  user_id = auth.uid()
  AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'student')
);

DROP POLICY IF EXISTS "Students read own flashcards" ON public.study_flashcards;
CREATE POLICY "Students read own flashcards" ON public.study_flashcards FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students update own flashcards" ON public.study_flashcards;
CREATE POLICY "Students update own flashcards" ON public.study_flashcards FOR UPDATE TO authenticated
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Students delete own flashcards" ON public.study_flashcards;
CREATE POLICY "Students delete own flashcards" ON public.study_flashcards FOR DELETE TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own flashcard reviews" ON public.study_flashcard_reviews;
CREATE POLICY "Students read own flashcard reviews" ON public.study_flashcard_reviews FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own flashcard rewards" ON public.study_flashcard_reward_claims;
CREATE POLICY "Students read own flashcard rewards" ON public.study_flashcard_reward_claims FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own practice attempts" ON public.study_practice_attempts;
CREATE POLICY "Students read own practice attempts" ON public.study_practice_attempts FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own chapter mastery" ON public.study_chapter_mastery;
CREATE POLICY "Students read own chapter mastery" ON public.study_chapter_mastery FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own mock attempts" ON public.study_mock_attempts;
CREATE POLICY "Students read own mock attempts" ON public.study_mock_attempts FOR SELECT TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Students read own learning events" ON public.learning_events;
CREATE POLICY "Students read own learning events" ON public.learning_events FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

-- Explicit grants: writes go through SECURITY DEFINER RPCs below.
GRANT SELECT, INSERT, UPDATE, DELETE ON public.exam_schedule TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.study_weekly_goals TO authenticated;
GRANT SELECT, UPDATE, DELETE ON public.study_flashcards TO authenticated;
GRANT SELECT ON public.study_flashcard_reviews TO authenticated;
GRANT SELECT ON public.study_flashcard_reward_claims TO authenticated;
GRANT SELECT ON public.study_practice_attempts TO authenticated;
GRANT SELECT ON public.study_chapter_mastery TO authenticated;
GRANT SELECT ON public.study_mock_attempts TO authenticated;
GRANT SELECT ON public.learning_events TO authenticated;
GRANT ALL ON public.exam_schedule, public.study_weekly_goals, public.study_flashcards,
  public.study_flashcard_reviews, public.study_flashcard_reward_claims,
  public.study_practice_attempts, public.study_chapter_mastery,
  public.study_mock_attempts, public.learning_events TO service_role;

-- ============================================================
-- 3. Flashcards: create, seed, review, reward
-- ============================================================

CREATE OR REPLACE FUNCTION public.study_add_flashcards(p_cards JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_class TEXT;
  v_item JSONB;
  v_added INTEGER := 0;
  v_front TEXT;
  v_back TEXT;
  v_subject TEXT;
  v_chapter TEXT;
  v_kind TEXT;
  v_source UUID;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  IF p_cards IS NULL OR jsonb_typeof(p_cards) <> 'array' THEN
    RAISE EXCEPTION 'Cards must be an array' USING errcode = '22023';
  END IF;
  IF jsonb_array_length(p_cards) > 100 THEN
    RAISE EXCEPTION 'Add at most 100 cards at a time' USING errcode = '22023';
  END IF;

  v_class := coalesce(public.study_current_class(), '6');

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_cards) LOOP
    v_front := left(trim(coalesce(v_item->>'front', '')), 1200);
    v_back := left(trim(coalesce(v_item->>'back', '')), 4000);
    CONTINUE WHEN v_front = '' OR v_back = '';

    v_subject := left(trim(coalesce(v_item->>'subject', 'General')), 100);
    v_chapter := left(trim(coalesce(v_item->>'chapter_title', '')), 240);
    v_kind := coalesce(v_item->>'source_kind', 'manual');
    IF v_kind NOT IN ('manual','formula','term','mistake','teacher','revision') THEN
      v_kind := 'manual';
    END IF;

    BEGIN
      v_source := (v_item->>'source_resource_id')::uuid;
    EXCEPTION WHEN others THEN
      v_source := NULL;
    END;

    INSERT INTO public.study_flashcards (
      user_id, class_number, subject, chapter_title, front, back,
      source_kind, source_resource_id, content_hash, due_at
    ) VALUES (
      v_user, v_class, v_subject, v_chapter, v_front, v_back,
      v_kind, v_source, md5(lower(v_front) || '|' || lower(v_back)), now()
    )
    ON CONFLICT (user_id, content_hash) DO NOTHING;

    IF FOUND THEN
      v_added := v_added + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('added', v_added);
END;
$$;

REVOKE ALL ON FUNCTION public.study_add_flashcards(JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_add_flashcards(JSONB) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_seed_flashcards(p_resource UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_class TEXT;
  v_type TEXT;
  v_subject TEXT;
  v_chapter TEXT;
  v_content TEXT;
  v_json JSONB;
  v_cards JSONB;
  v_item JSONB;
  v_chunk TEXT;
  v_front TEXT;
  v_back TEXT;
  v_kind TEXT;
  v_added INTEGER := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  SELECT resource_type, subject, coalesce(chapter_title, ''), markdown_content
    INTO v_type, v_subject, v_chapter, v_content
  FROM public.study_materials
  WHERE id = p_resource AND review_status = 'approved';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Resource not found or not approved' USING errcode = '22023';
  END IF;

  v_class := coalesce(public.study_current_class(), '6');

  IF v_type = 'flashcards' THEN
    BEGIN
      v_json := coalesce(v_content, '[]')::jsonb;
    EXCEPTION WHEN others THEN
      RAISE EXCEPTION 'This flashcard set is not valid JSON' USING errcode = '22023';
    END;
    v_cards := CASE WHEN jsonb_typeof(v_json) = 'object' THEN v_json->'cards' ELSE v_json END;
    IF v_cards IS NULL OR jsonb_typeof(v_cards) <> 'array' THEN
      RETURN jsonb_build_object('added', 0);
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(v_cards) LOOP
      v_front := left(trim(coalesce(v_item->>'front', '')), 1200);
      v_back := left(trim(coalesce(v_item->>'back', '')), 4000);
      CONTINUE WHEN v_front = '' OR v_back = '';
      INSERT INTO public.study_flashcards (
        user_id, class_number, subject, chapter_title, front, back,
        source_kind, source_resource_id, content_hash, due_at
      ) VALUES (
        v_user, v_class, v_subject, v_chapter, v_front, v_back,
        'teacher', p_resource, md5(lower(v_front) || '|' || lower(v_back)), now()
      )
      ON CONFLICT (user_id, content_hash) DO NOTHING;
      IF FOUND THEN v_added := v_added + 1; END IF;
    END LOOP;
  ELSIF v_type IN ('quick_revision','formula_sheet','short_notes','chapter_lesson') THEN
    v_kind := CASE
      WHEN v_type = 'quick_revision' THEN 'revision'
      WHEN v_type = 'formula_sheet' THEN 'formula'
      ELSE 'term'
    END;

    FOR v_chunk IN
      SELECT trim(chunk) FROM regexp_split_to_table(coalesce(v_content, ''), E'\n\s*\n') AS chunk
    LOOP
      CONTINUE WHEN length(v_chunk) < 20;
      v_front := left(regexp_replace(split_part(v_chunk, E'\n', 1), '[#*_`>~-]', '', 'g'), 300);
      IF trim(v_front) = '' THEN
        v_front := left(v_chunk, 120);
      END IF;
      v_back := left(v_chunk, 4000);
      INSERT INTO public.study_flashcards (
        user_id, class_number, subject, chapter_title, front, back,
        source_kind, source_resource_id, content_hash, due_at
      ) VALUES (
        v_user, v_class, v_subject, v_chapter, trim(v_front), v_back,
        v_kind, p_resource, md5(lower(trim(v_front)) || '|' || lower(v_back)), now()
      )
      ON CONFLICT (user_id, content_hash) DO NOTHING;
      IF FOUND THEN v_added := v_added + 1; END IF;
    END LOOP;
  END IF;

  RETURN jsonb_build_object('added', v_added);
END;
$$;

REVOKE ALL ON FUNCTION public.study_seed_flashcards(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_seed_flashcards(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_flashcards_due(p_limit INTEGER DEFAULT 30)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_cards JSONB;
  v_due INTEGER;
  v_total INTEGER;
  v_learned INTEGER;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT count(*) INTO v_due
  FROM public.study_flashcards
  WHERE user_id = v_user AND NOT suspended AND due_at <= now();

  SELECT count(*) INTO v_total
  FROM public.study_flashcards
  WHERE user_id = v_user AND NOT suspended;

  SELECT count(*) INTO v_learned
  FROM public.study_flashcards
  WHERE user_id = v_user AND NOT suspended AND reps >= 3;

  SELECT coalesce(jsonb_agg(to_jsonb(c) ORDER BY c.due_at), '[]'::jsonb) INTO v_cards
  FROM (
    SELECT id, front, back, subject, chapter_title, source_kind,
           due_at, interval_days, ease, reps, lapses
    FROM public.study_flashcards
    WHERE user_id = v_user AND NOT suspended AND due_at <= now()
    ORDER BY due_at ASC
    LIMIT greatest(1, least(coalesce(p_limit, 30), 100))
  ) c;

  RETURN jsonb_build_object(
    'cards', v_cards,
    'due_count', v_due,
    'total', v_total,
    'learned', v_learned
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_flashcards_due(INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_flashcards_due(INTEGER) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_review_flashcard(p_card UUID, p_rating INTEGER)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_card public.study_flashcards%ROWTYPE;
  v_interval NUMERIC(6,2);
  v_ease NUMERIC(4,2);
  v_reps INTEGER;
  v_lapses INTEGER;
  v_due TIMESTAMPTZ;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;
  IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 4 THEN
    RAISE EXCEPTION 'Rating must be between 1 and 4' USING errcode = '22023';
  END IF;

  SELECT * INTO v_card
  FROM public.study_flashcards
  WHERE id = p_card AND user_id = v_user
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Flashcard not found' USING errcode = '22023';
  END IF;

  v_interval := v_card.interval_days;
  v_ease := v_card.ease;
  v_reps := v_card.reps;
  v_lapses := v_card.lapses;

  IF p_rating = 1 THEN
    v_lapses := v_lapses + 1;
    v_reps := 0;
    v_ease := greatest(1.30, v_ease - 0.20);
    v_interval := 0;
    v_due := now() + interval '10 minutes';
  ELSIF p_rating = 2 THEN
    v_ease := greatest(1.30, v_ease - 0.15);
    v_interval := greatest(1, round(v_interval * 1.2));
    v_reps := v_reps + 1;
    v_due := now() + (v_interval || ' days')::interval;
  ELSIF p_rating = 3 THEN
    IF v_reps = 0 THEN
      v_interval := 1;
    ELSIF v_reps = 1 THEN
      v_interval := 3;
    ELSE
      v_interval := round(v_interval * v_ease);
    END IF;
    v_reps := v_reps + 1;
    v_due := now() + (v_interval || ' days')::interval;
  ELSE
    v_ease := least(3.00, v_ease + 0.15);
    IF v_reps = 0 THEN
      v_interval := 2;
    ELSIF v_reps = 1 THEN
      v_interval := 5;
    ELSE
      v_interval := round(v_interval * v_ease * 1.3);
    END IF;
    v_reps := v_reps + 1;
    v_due := now() + (v_interval || ' days')::interval;
  END IF;

  v_interval := least(v_interval, 180);

  UPDATE public.study_flashcards
  SET due_at = v_due,
      interval_days = v_interval,
      ease = v_ease,
      reps = v_reps,
      lapses = v_lapses,
      updated_at = now()
  WHERE id = p_card;

  INSERT INTO public.study_flashcard_reviews (
    card_id, user_id, rating, interval_before, interval_after
  ) VALUES (
    p_card, v_user, p_rating, v_card.interval_days, v_interval
  );

  RETURN jsonb_build_object(
    'due_at', v_due,
    'interval_days', v_interval,
    'ease', v_ease,
    'reps', v_reps,
    'lapses', v_lapses
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_review_flashcard(UUID, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_review_flashcard(UUID, INTEGER) TO authenticated;

CREATE OR REPLACE FUNCTION public.claim_flashcard_reward()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_reviews INTEGER;
  v_claim UUID;
  v_points CONSTANT INTEGER := 15;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user FOR UPDATE;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Only students can claim review rewards' USING errcode = '42501';
  END IF;

  SELECT count(*) INTO v_reviews
  FROM public.study_flashcard_reviews
  WHERE user_id = v_user AND reviewed_at >= date_trunc('day', now());

  IF v_reviews < 10 THEN
    RETURN jsonb_build_object('awarded', false, 'reason', 'need_more_reviews', 'reviews', v_reviews);
  END IF;

  INSERT INTO public.study_flashcard_reward_claims (user_id, points)
  VALUES (v_user, v_points)
  ON CONFLICT (user_id, claim_date) DO NOTHING
  RETURNING user_id INTO v_claim;

  IF v_claim IS NULL THEN
    RETURN jsonb_build_object('awarded', false, 'reason', 'already_claimed', 'reviews', v_reviews);
  END IF;

  UPDATE public.profiles SET points = coalesce(points, 0) + v_points WHERE id = v_user;

  RETURN jsonb_build_object('awarded', true, 'points', v_points, 'reviews', v_reviews);
END;
$$;

REVOKE ALL ON FUNCTION public.claim_flashcard_reward() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_flashcard_reward() TO authenticated;

-- ============================================================
-- 4. Practice mastery and chapter checkpoint
-- ============================================================

CREATE OR REPLACE FUNCTION public.study_record_practice_answer(
  p_resource UUID,
  p_question_index INTEGER,
  p_selected_index INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_class TEXT;
  v_subject TEXT;
  v_chapter TEXT;
  v_topic TEXT;
  v_type TEXT;
  v_json JSONB;
  v_question JSONB;
  v_correct INTEGER;
  v_recorded BOOLEAN := false;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  SELECT student_class, subject, coalesce(chapter_title, ''), coalesce(topic, ''),
         resource_type, markdown_content
    INTO v_class, v_subject, v_chapter, v_topic, v_type, v_json
  FROM public.study_materials
  WHERE id = p_resource AND review_status = 'approved';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Practice set not found' USING errcode = '22023';
  END IF;
  IF v_type NOT IN ('chapter_practice','checkpoint') THEN
    RAISE EXCEPTION 'This resource is not a practice set' USING errcode = '22023';
  END IF;

  BEGIN
    v_json := coalesce(v_json, '{}')::jsonb;
  EXCEPTION WHEN others THEN
    RAISE EXCEPTION 'Practice set is not valid JSON' USING errcode = '22023';
  END;

  IF jsonb_typeof(v_json->'questions') <> 'array' THEN
    RAISE EXCEPTION 'Practice set has no questions' USING errcode = '22023';
  END IF;
  IF p_question_index IS NULL OR p_question_index < 0
     OR p_question_index >= jsonb_array_length(v_json->'questions') THEN
    RAISE EXCEPTION 'Question index out of range' USING errcode = '22023';
  END IF;

  v_question := v_json->'questions'->p_question_index;
  IF coalesce(v_question->>'correct_index', '') !~ '^[0-9]+$' THEN
    RAISE EXCEPTION 'Question has no correct answer' USING errcode = '22023';
  END IF;
  v_correct := (v_question->>'correct_index')::int;

  INSERT INTO public.study_practice_attempts (
    user_id, resource_id, class_number, subject, chapter_title, topic,
    question_index, is_correct, attempt_date
  ) VALUES (
    v_user, p_resource,
    coalesce(nullif(substring(coalesce(v_class, '') FROM '[0-9]{1,2}'), ''), public.study_current_class(), '6'),
    v_subject, v_chapter,
    coalesce(nullif(v_question->>'topic', ''), v_topic),
    p_question_index,
    coalesce(p_selected_index, -1) = v_correct,
    (now() AT TIME ZONE 'utc')::date
  )
  ON CONFLICT (user_id, resource_id, question_index, attempt_date) DO NOTHING;

  v_recorded := FOUND;

  RETURN jsonb_build_object(
    'recorded', v_recorded,
    'correct_index', v_correct,
    'is_correct', coalesce(p_selected_index, -1) = v_correct
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_record_practice_answer(UUID, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_record_practice_answer(UUID, INTEGER, INTEGER) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_mastery_summary(p_class TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_rows JSONB;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.accuracy ASC), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT
      a.subject,
      a.chapter_title,
      count(*)::int AS attempts,
      round(100.0 * sum(CASE WHEN a.is_correct THEN 1 ELSE 0 END) / count(*))::int AS accuracy,
      max(a.created_at) AS last_practiced,
      coalesce(m.passed_at IS NOT NULL, false) AS checkpoint_passed,
      coalesce(m.best_score, 0) AS checkpoint_score
    FROM public.study_practice_attempts a
    LEFT JOIN public.study_chapter_mastery m
      ON m.user_id = a.user_id
     AND m.class_number = a.class_number
     AND m.subject = a.subject
     AND m.chapter_title = a.chapter_title
    WHERE a.user_id = v_user
      AND (p_class IS NULL OR a.class_number = p_class)
    GROUP BY a.subject, a.chapter_title, m.passed_at, m.best_score
  ) t;

  RETURN jsonb_build_object('chapters', v_rows);
END;
$$;

REVOKE ALL ON FUNCTION public.study_mastery_summary(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_mastery_summary(TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_chapter_checkpoint(p_resource UUID, p_answers JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_class TEXT;
  v_subject TEXT;
  v_chapter TEXT;
  v_topic TEXT;
  v_type TEXT;
  v_json JSONB;
  v_total INTEGER;
  v_correct_count INTEGER := 0;
  v_score INTEGER;
  v_i INTEGER;
  v_q JSONB;
  v_correct INTEGER;
  v_selected INTEGER;
  v_prev_passed TIMESTAMPTZ;
  v_new_pass BOOLEAN := false;
  v_awarded INTEGER := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  SELECT student_class, subject, coalesce(chapter_title, ''), coalesce(topic, ''),
         resource_type, markdown_content
    INTO v_class, v_subject, v_chapter, v_topic, v_type, v_json
  FROM public.study_materials
  WHERE id = p_resource AND review_status = 'approved';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Checkpoint not found' USING errcode = '22023';
  END IF;
  IF v_type <> 'checkpoint' THEN
    RAISE EXCEPTION 'This resource is not a chapter checkpoint' USING errcode = '22023';
  END IF;
  IF p_answers IS NULL OR jsonb_typeof(p_answers) <> 'array' THEN
    RAISE EXCEPTION 'Answers must be an array' USING errcode = '22023';
  END IF;

  BEGIN
    v_json := coalesce(v_json, '{}')::jsonb;
  EXCEPTION WHEN others THEN
    RAISE EXCEPTION 'Checkpoint is not valid JSON' USING errcode = '22023';
  END;

  IF jsonb_typeof(v_json->'questions') <> 'array' THEN
    RAISE EXCEPTION 'Checkpoint has no questions' USING errcode = '22023';
  END IF;

  v_total := jsonb_array_length(v_json->'questions');
  IF v_total = 0 THEN
    RAISE EXCEPTION 'Checkpoint has no questions' USING errcode = '22023';
  END IF;

  FOR v_i IN 0..v_total - 1 LOOP
    v_q := v_json->'questions'->v_i;
    v_correct := CASE WHEN coalesce(v_q->>'correct_index', '') ~ '^[0-9]+$'
                      THEN (v_q->>'correct_index')::int ELSE -1 END;
    v_selected := CASE WHEN coalesce(p_answers->>v_i, '') ~ '^[0-9]+$'
                       THEN (p_answers->>v_i)::int ELSE -1 END;

    IF v_selected = v_correct AND v_correct >= 0 THEN
      v_correct_count := v_correct_count + 1;
    END IF;

    INSERT INTO public.study_practice_attempts (
      user_id, resource_id, class_number, subject, chapter_title, topic,
      question_index, is_correct, attempt_date
    ) VALUES (
      v_user, p_resource,
      coalesce(nullif(substring(coalesce(v_class, '') FROM '[0-9]{1,2}'), ''), public.study_current_class(), '6'),
      v_subject, v_chapter,
      coalesce(nullif(v_q->>'topic', ''), v_topic),
      v_i,
      v_selected = v_correct,
      (now() AT TIME ZONE 'utc')::date
    )
    ON CONFLICT (user_id, resource_id, question_index, attempt_date) DO NOTHING;
  END LOOP;

  v_score := round(100.0 * v_correct_count / v_total)::int;

  SELECT passed_at INTO v_prev_passed
  FROM public.study_chapter_mastery
  WHERE user_id = v_user
    AND class_number = coalesce(nullif(substring(coalesce(v_class, '') FROM '[0-9]{1,2}'), ''), public.study_current_class(), '6')
    AND subject = v_subject
    AND chapter_title = v_chapter
  FOR UPDATE;

  v_new_pass := (v_score >= 80 AND v_prev_passed IS NULL);

  INSERT INTO public.study_chapter_mastery (
    user_id, class_number, subject, chapter_title, best_score, attempts, passed_at, updated_at
  ) VALUES (
    v_user,
    coalesce(nullif(substring(coalesce(v_class, '') FROM '[0-9]{1,2}'), ''), public.study_current_class(), '6'),
    v_subject, v_chapter, v_score, 1,
    CASE WHEN v_score >= 80 THEN now() ELSE NULL END,
    now()
  )
  ON CONFLICT (user_id, class_number, subject, chapter_title) DO UPDATE
  SET best_score = greatest(public.study_chapter_mastery.best_score, excluded.best_score),
      attempts = public.study_chapter_mastery.attempts + 1,
      passed_at = coalesce(public.study_chapter_mastery.passed_at, excluded.passed_at),
      updated_at = now();

  IF v_new_pass THEN
    v_awarded := 25;
    UPDATE public.profiles SET points = coalesce(points, 0) + v_awarded WHERE id = v_user;
  END IF;

  RETURN jsonb_build_object(
    'score', v_score,
    'correct', v_correct_count,
    'total', v_total,
    'passed', v_score >= 80,
    'awarded', v_awarded
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_chapter_checkpoint(UUID, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_chapter_checkpoint(UUID, JSONB) TO authenticated;

-- ============================================================
-- 5. Mock tests (objective papers, server-graded)
-- ============================================================

CREATE OR REPLACE FUNCTION public.study_mock_start(p_paper UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_class TEXT;
  v_subject TEXT;
  v_title TEXT;
  v_type TEXT;
  v_json JSONB;
  v_sections JSONB;
  v_duration INTEGER;
  v_attempt public.study_mock_attempts%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  SELECT student_class, subject, title, resource_type, markdown_content
    INTO v_class, v_subject, v_title, v_type, v_json
  FROM public.study_materials
  WHERE id = p_paper AND review_status = 'approved';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mock paper not found' USING errcode = '22023';
  END IF;
  IF v_type <> 'mock_paper' THEN
    RAISE EXCEPTION 'This resource is not a mock paper' USING errcode = '22023';
  END IF;

  BEGIN
    v_json := coalesce(v_json, '{}')::jsonb;
  EXCEPTION WHEN others THEN
    RAISE EXCEPTION 'Mock paper is not valid JSON' USING errcode = '22023';
  END;

  IF jsonb_typeof(v_json->'sections') <> 'array' OR jsonb_array_length(v_json->'sections') = 0 THEN
    RAISE EXCEPTION 'Mock paper has no sections' USING errcode = '22023';
  END IF;

  v_duration := greatest(5, least(
    CASE WHEN coalesce(v_json->>'duration_minutes', '') ~ '^[0-9]+$'
         THEN (v_json->>'duration_minutes')::int ELSE 60 END,
    240
  ));

  -- Reuse an active attempt that has not expired.
  SELECT * INTO v_attempt
  FROM public.study_mock_attempts
  WHERE user_id = v_user AND paper_id = p_paper AND status = 'active'
  LIMIT 1
  FOR UPDATE;

  IF FOUND AND v_attempt.expires_at <= now() THEN
    UPDATE public.study_mock_attempts SET status = 'expired' WHERE id = v_attempt.id;
    v_attempt := NULL;
  END IF;

  IF v_attempt.id IS NULL THEN
    INSERT INTO public.study_mock_attempts (
      user_id, paper_id, class_number, subject, expires_at
    ) VALUES (
      v_user, p_paper,
      coalesce(nullif(substring(coalesce(v_class, '') FROM '[0-9]{1,2}'), ''), public.study_current_class(), '6'),
      v_subject,
      now() + (v_duration || ' minutes')::interval
    )
    RETURNING * INTO v_attempt;
  END IF;

  -- Strip correct answers before sending the paper to the browser.
  SELECT jsonb_agg(
    jsonb_build_object(
      'name', coalesce(s.value->>'name', 'Section'),
      'marks_per_question', CASE
        WHEN coalesce(s.value->>'marks_per_question', '') ~ '^[0-9]+$'
        THEN (s.value->>'marks_per_question')::int ELSE 1 END,
      'questions', CASE
        WHEN jsonb_typeof(s.value->'questions') = 'array' THEN coalesce((
          SELECT jsonb_agg(jsonb_build_object(
            'prompt', q.value->>'prompt',
            'options', q.value->'options'
          ))
          FROM jsonb_array_elements(s.value->'questions') q
        ), '[]'::jsonb)
        ELSE '[]'::jsonb END
    )
  ) INTO v_sections
  FROM jsonb_array_elements(v_json->'sections') s;

  RETURN jsonb_build_object(
    'attempt_id', v_attempt.id,
    'started_at', v_attempt.started_at,
    'expires_at', v_attempt.expires_at,
    'paper', jsonb_build_object(
      'id', p_paper,
      'title', v_title,
      'subject', v_subject,
      'duration_minutes', v_duration,
      'sections', v_sections
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_mock_start(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_mock_start(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_mock_submit(p_attempt UUID, p_answers JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_attempt public.study_mock_attempts%ROWTYPE;
  v_json JSONB;
  v_s JSONB;
  v_q JSONB;
  v_s_idx INTEGER;
  v_q_idx INTEGER;
  v_marks INTEGER;
  v_correct INTEGER;
  v_selected_text TEXT;
  v_selected INTEGER;
  v_score INTEGER := 0;
  v_max_score INTEGER := 0;
  v_section_score INTEGER;
  v_section_max INTEGER;
  v_sections JSONB := '[]'::jsonb;
  v_percent INTEGER;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT * INTO v_attempt
  FROM public.study_mock_attempts
  WHERE id = p_attempt AND user_id = v_user
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Attempt not found' USING errcode = '22023';
  END IF;
  IF v_attempt.status <> 'active' THEN
    RAISE EXCEPTION 'This attempt is already submitted' USING errcode = '22023';
  END IF;

  SELECT markdown_content INTO v_json
  FROM public.study_materials
  WHERE id = v_attempt.paper_id AND review_status = 'approved';

  BEGIN
    v_json := coalesce(v_json, '{}')::jsonb;
  EXCEPTION WHEN others THEN
    RAISE EXCEPTION 'Mock paper is not valid JSON' USING errcode = '22023';
  END;

  IF p_answers IS NULL OR jsonb_typeof(p_answers) <> 'object' THEN
    p_answers := '{}'::jsonb;
  END IF;

  FOR v_s, v_s_idx IN
    SELECT value, ordinality FROM jsonb_array_elements(v_json->'sections') WITH ORDINALITY
  LOOP
    CONTINUE WHEN jsonb_typeof(v_s->'questions') <> 'array';
    v_marks := CASE
      WHEN coalesce(v_s->>'marks_per_question', '') ~ '^[0-9]+$'
      THEN (v_s->>'marks_per_question')::int ELSE 1 END;
    v_section_score := 0;
    v_section_max := 0;

    FOR v_q, v_q_idx IN
      SELECT value, ordinality FROM jsonb_array_elements(v_s->'questions') WITH ORDINALITY
    LOOP
      -- Only objective questions are auto-graded.
      CONTINUE WHEN jsonb_typeof(v_q->'options') <> 'array';
      CONTINUE WHEN coalesce(v_q->>'correct_index', '') !~ '^[0-9]+$';
      v_correct := (v_q->>'correct_index')::int;

      v_section_max := v_section_max + v_marks;
      v_max_score := v_max_score + v_marks;

      v_selected_text := p_answers->>((v_s_idx - 1)::text || '-' || (v_q_idx - 1)::text);
      v_selected := CASE
        WHEN v_selected_text ~ '^[0-9]+$' THEN v_selected_text::int
        ELSE -1
      END;

      IF v_selected = v_correct THEN
        v_section_score := v_section_score + v_marks;
        v_score := v_score + v_marks;
      END IF;
    END LOOP;

    v_sections := v_sections || jsonb_build_array(jsonb_build_object(
      'name', coalesce(v_s->>'name', 'Section'),
      'score', v_section_score,
      'max', v_section_max
    ));
  END LOOP;

  v_percent := CASE WHEN v_max_score > 0 THEN round(100.0 * v_score / v_max_score)::int ELSE 0 END;

  UPDATE public.study_mock_attempts
  SET answers = p_answers,
      score = v_score,
      max_score = v_max_score,
      section_scores = v_sections,
      submitted_at = now(),
      status = 'submitted'
  WHERE id = p_attempt;

  RETURN jsonb_build_object(
    'attempt_id', p_attempt,
    'score', v_score,
    'max_score', v_max_score,
    'percent', v_percent,
    'section_scores', v_sections
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_mock_submit(UUID, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_mock_submit(UUID, JSONB) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_mock_result(p_attempt UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_attempt public.study_mock_attempts%ROWTYPE;
  v_json JSONB;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT * INTO v_attempt
  FROM public.study_mock_attempts
  WHERE id = p_attempt AND user_id = v_user;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Attempt not found' USING errcode = '22023';
  END IF;
  IF v_attempt.status <> 'submitted' THEN
    RAISE EXCEPTION 'Attempt has not been submitted' USING errcode = '22023';
  END IF;

  SELECT markdown_content INTO v_json FROM public.study_materials WHERE id = v_attempt.paper_id;

  RETURN jsonb_build_object(
    'attempt', to_jsonb(v_attempt),
    'paper', coalesce(v_json, '{}')::jsonb
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_mock_result(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_mock_result(UUID) TO authenticated;

-- ============================================================
-- 6. Exams, weekly goals, My Day, learning report
-- ============================================================

CREATE OR REPLACE FUNCTION public.student_exam_countdown()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_class TEXT := public.study_current_class();
  v_exam public.exam_schedule%ROWTYPE;
  v_total INTEGER;
  v_done INTEGER;
  v_next TEXT;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT * INTO v_exam
  FROM public.exam_schedule
  WHERE class_number = v_class AND exam_date >= current_date
  ORDER BY exam_date ASC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('exam', NULL);
  END IF;

  v_total := coalesce(jsonb_array_length(v_exam.syllabus), 0);

  SELECT count(*) INTO v_done
  FROM public.study_chapter_progress
  WHERE user_id = v_user
    AND class_number = v_class
    AND subject = v_exam.subject
    AND status = 'completed'
    AND chapter_title IN (SELECT jsonb_array_elements_text(v_exam.syllabus));

  SELECT value INTO v_next
  FROM jsonb_array_elements_text(v_exam.syllabus) AS value
  WHERE value NOT IN (
    SELECT chapter_title FROM public.study_chapter_progress
    WHERE user_id = v_user AND class_number = v_class
      AND subject = v_exam.subject AND status = 'completed'
  )
  LIMIT 1;

  RETURN jsonb_build_object(
    'exam', jsonb_build_object(
      'id', v_exam.id,
      'exam_name', v_exam.exam_name,
      'subject', v_exam.subject,
      'exam_date', v_exam.exam_date,
      'days_left', v_exam.exam_date - current_date,
      'chapters_total', v_total,
      'chapters_done', v_done,
      'next_chapter', v_next,
      'instructions', v_exam.instructions
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.student_exam_countdown() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.student_exam_countdown() TO authenticated;

CREATE OR REPLACE FUNCTION public.study_set_weekly_goal(
  p_subject TEXT DEFAULT '',
  p_chapters INTEGER DEFAULT 0,
  p_practice INTEGER DEFAULT 0,
  p_minutes INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_subject TEXT := left(trim(coalesce(p_subject, '')), 100);
  v_week DATE := date_trunc('week', now())::date;
  v_row public.study_weekly_goals%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  IF p_chapters NOT BETWEEN 0 AND 50
     OR p_practice NOT BETWEEN 0 AND 500
     OR p_minutes NOT BETWEEN 0 AND 3000 THEN
    RAISE EXCEPTION 'Goal values are out of range' USING errcode = '22023';
  END IF;

  INSERT INTO public.study_weekly_goals (
    user_id, week_start, subject, target_chapters, target_practice, target_minutes
  ) VALUES (
    v_user, v_week, v_subject, p_chapters, p_practice, p_minutes
  )
  ON CONFLICT (user_id, week_start, subject) DO UPDATE
  SET target_chapters = excluded.target_chapters,
      target_practice = excluded.target_practice,
      target_minutes = excluded.target_minutes,
      updated_at = now()
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
END;
$$;

REVOKE ALL ON FUNCTION public.study_set_weekly_goal(TEXT, INTEGER, INTEGER, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_set_weekly_goal(TEXT, INTEGER, INTEGER, INTEGER) TO authenticated;

CREATE OR REPLACE FUNCTION public.study_week_progress()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_week DATE := date_trunc('week', now())::date;
  v_goals JSONB;
  v_chapters INTEGER;
  v_practice INTEGER;
  v_minutes INTEGER;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT coalesce(jsonb_agg(to_jsonb(g) ORDER BY g.subject), '[]'::jsonb) INTO v_goals
  FROM public.study_weekly_goals g
  WHERE g.user_id = v_user AND g.week_start = v_week;

  SELECT count(*) INTO v_chapters
  FROM public.study_chapter_progress
  WHERE user_id = v_user AND status = 'completed' AND completed_at >= v_week;

  SELECT count(*) INTO v_practice
  FROM public.study_practice_attempts
  WHERE user_id = v_user AND created_at >= v_week;

  SELECT coalesce(sum(duration_seconds), 0) / 60 INTO v_minutes
  FROM public.study_sessions
  WHERE user_id = v_user AND coalesce(ended_at, started_at) >= v_week;

  RETURN jsonb_build_object(
    'week_start', v_week,
    'goals', v_goals,
    'actuals', jsonb_build_object(
      'chapters', v_chapters,
      'practice', v_practice,
      'minutes', v_minutes
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_week_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_week_progress() TO authenticated;

CREATE OR REPLACE FUNCTION public.student_today()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_class TEXT := public.study_current_class();
  v_items JSONB := '[]'::jsonb;
  v_due INTEGER;
  v_exam public.exam_schedule%ROWTYPE;
  v_exam_total INTEGER;
  v_exam_done INTEGER;
  v_prog public.study_chapter_progress%ROWTYPE;
  v_weak_subject TEXT;
  v_weak_chapter TEXT;
  v_weak_accuracy INTEGER;
  v_ra_title TEXT;
  v_ra_due DATE;
  v_book_title TEXT;
  v_book_due DATE;
  v_book_days INTEGER;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  -- Flashcards due
  SELECT count(*) INTO v_due
  FROM public.study_flashcards
  WHERE user_id = v_user AND NOT suspended AND due_at <= now();
  IF v_due > 0 THEN
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind', 'flashcards',
      'priority', 1,
      'title', v_due || ' flashcard' || CASE WHEN v_due = 1 THEN '' ELSE 's' END || ' due',
      'detail', 'Review now to keep them in long-term memory',
      'cta_tab', 'study-resources',
      'cta_params', jsonb_build_object('studyTab', 'revise'),
      'due_at', now()
    ));
  END IF;

  -- Next exam
  SELECT * INTO v_exam
  FROM public.exam_schedule
  WHERE class_number = v_class AND exam_date >= current_date
  ORDER BY exam_date ASC LIMIT 1;

  IF FOUND THEN
    v_exam_total := coalesce(jsonb_array_length(v_exam.syllabus), 0);
    SELECT count(*) INTO v_exam_done
    FROM public.study_chapter_progress
    WHERE user_id = v_user AND class_number = v_class
      AND subject = v_exam.subject AND status = 'completed'
      AND chapter_title IN (SELECT jsonb_array_elements_text(v_exam.syllabus));
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind', 'exam',
      'priority', CASE WHEN v_exam.exam_date - current_date <= 7 THEN 0 ELSE 2 END,
      'title', v_exam.exam_name || ' in ' || (v_exam.exam_date - current_date) || ' days',
      'detail', v_exam.subject || ' · ' || v_exam_done || ' of ' || v_exam_total || ' syllabus chapters done',
      'cta_tab', 'study-resources',
      'cta_params', jsonb_build_object('classNumber', v_class, 'subject', v_exam.subject),
      'due_at', v_exam.exam_date
    ));
  END IF;

  -- Continue the chapter already in progress
  SELECT * INTO v_prog
  FROM public.study_chapter_progress
  WHERE user_id = v_user AND status IN ('in_progress', 'needs_revision')
  ORDER BY updated_at DESC LIMIT 1;

  IF FOUND THEN
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind', 'chapter',
      'priority', 3,
      'title', 'Continue ' || v_prog.chapter_title,
      'detail', v_prog.subject || ' · ' || CASE WHEN v_prog.status = 'needs_revision' THEN 'marked for revision' ELSE 'in progress' END,
      'cta_tab', 'study-resources',
      'cta_params', jsonb_build_object(
        'classNumber', v_prog.class_number,
        'subject', v_prog.subject,
        'chapterTitle', v_prog.chapter_title
      ),
      'due_at', v_prog.updated_at
    ));
  END IF;

  -- Weakest practised chapter
  SELECT subject, chapter_title, accuracy
    INTO v_weak_subject, v_weak_chapter, v_weak_accuracy
  FROM (
    SELECT subject, chapter_title,
           round(100.0 * sum(CASE WHEN is_correct THEN 1 ELSE 0 END) / count(*))::int AS accuracy,
           count(*) AS attempts
    FROM public.study_practice_attempts
    WHERE user_id = v_user
    GROUP BY subject, chapter_title
  ) t
  WHERE attempts >= 5 AND accuracy < 60
  ORDER BY accuracy ASC
  LIMIT 1;

  IF v_weak_chapter IS NOT NULL THEN
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind', 'weak_topic',
      'priority', 4,
      'title', 'Practise ' || v_weak_chapter,
      'detail', v_weak_subject || ' · ' || v_weak_accuracy || '% accuracy so far',
      'cta_tab', 'study-resources',
      'cta_params', jsonb_build_object('subject', v_weak_subject, 'chapterTitle', v_weak_chapter),
      'due_at', now()
    ));
  END IF;

  -- Reading assignment due soon
  SELECT ra.title, ra.due_date INTO v_ra_title, v_ra_due
  FROM public.reading_assignments ra
  WHERE ra.status = 'published'
    AND ra.class_level = v_class
    AND ra.due_date IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM public.reading_assignment_progress p
      WHERE p.assignment_id = ra.id AND p.user_id = v_user AND p.completed_at IS NOT NULL
    )
  ORDER BY ra.due_date ASC
  LIMIT 1;

  IF v_ra_title IS NOT NULL THEN
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind', 'reading_assignment',
      'priority', CASE WHEN v_ra_due - current_date <= 2 THEN 1 ELSE 3 END,
      'title', v_ra_title,
      'detail', CASE
        WHEN v_ra_due < current_date THEN 'Reading assignment overdue'
        WHEN v_ra_due = current_date THEN 'Reading assignment due today'
        ELSE 'Reading assignment due in ' || (v_ra_due - current_date) || ' days'
      END,
      'cta_tab', 'issued',
      'cta_params', jsonb_build_object(),
      'due_at', v_ra_due
    ));
  END IF;

  -- Library book due soon
  SELECT b.title, bi.due_date INTO v_book_title, v_book_due
  FROM public.book_issues bi
  JOIN public.books b ON b.id = bi.book_id
  WHERE bi.user_id = v_user AND bi.status = 'issued' AND bi.due_date IS NOT NULL
  ORDER BY bi.due_date ASC
  LIMIT 1;

  IF v_book_title IS NOT NULL THEN
    v_book_days := v_book_due - current_date;
    IF v_book_days <= 7 THEN
      v_items := v_items || jsonb_build_array(jsonb_build_object(
        'kind', 'book_due',
        'priority', CASE WHEN v_book_days < 0 THEN 0 ELSE 2 END,
        'title', 'Return ' || v_book_title,
        'detail', CASE
          WHEN v_book_days < 0 THEN 'Overdue by ' || abs(v_book_days) || ' days'
          WHEN v_book_days = 0 THEN 'Due today'
          ELSE 'Due in ' || v_book_days || ' days'
        END,
        'cta_tab', 'issued',
        'cta_params', jsonb_build_object(),
        'due_at', v_book_due
      ));
    END IF;
  END IF;

  SELECT coalesce(jsonb_agg(item), '[]'::jsonb) INTO v_items
  FROM (
    SELECT item
    FROM jsonb_array_elements(v_items) AS item
    ORDER BY (item->>'priority')::int, item->>'due_at' NULLS LAST
    LIMIT 8
  ) t;

  RETURN jsonb_build_object('items', v_items, 'generated_at', now());
END;
$$;

REVOKE ALL ON FUNCTION public.student_today() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.student_today() TO authenticated;

CREATE OR REPLACE FUNCTION public.student_learning_report(
  p_from DATE DEFAULT NULL,
  p_to DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_from DATE := coalesce(p_from, date_trunc('month', current_date)::date);
  v_to DATE := coalesce(p_to, current_date);
  v_minutes INTEGER;
  v_sessions INTEGER;
  v_chapters INTEGER;
  v_attempts INTEGER;
  v_correct INTEGER;
  v_reviews INTEGER;
  v_cards INTEGER;
  v_mocks INTEGER;
  v_best_mock INTEGER;
  v_books INTEGER;
  v_points INTEGER;
  v_daily JSONB;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;
  IF v_from > v_to THEN
    RAISE EXCEPTION 'Start date must be before end date' USING errcode = '22023';
  END IF;
  IF v_to - v_from > 366 THEN
    RAISE EXCEPTION 'Report range cannot exceed one year' USING errcode = '22023';
  END IF;

  SELECT coalesce(sum(duration_seconds), 0) / 60, count(*)
    INTO v_minutes, v_sessions
  FROM public.study_sessions
  WHERE user_id = v_user
    AND coalesce(ended_at, started_at)::date BETWEEN v_from AND v_to;

  SELECT count(*) INTO v_chapters
  FROM public.study_chapter_progress
  WHERE user_id = v_user AND status = 'completed'
    AND completed_at::date BETWEEN v_from AND v_to;

  SELECT count(*), coalesce(sum(CASE WHEN is_correct THEN 1 ELSE 0 END), 0)
    INTO v_attempts, v_correct
  FROM public.study_practice_attempts
  WHERE user_id = v_user AND created_at::date BETWEEN v_from AND v_to;

  SELECT count(*), count(DISTINCT card_id)
    INTO v_reviews, v_cards
  FROM public.study_flashcard_reviews
  WHERE user_id = v_user AND reviewed_at::date BETWEEN v_from AND v_to;

  SELECT count(*), coalesce(max(CASE WHEN max_score > 0 THEN round(100.0 * score / max_score)::int ELSE 0 END), 0)
    INTO v_mocks, v_best_mock
  FROM public.study_mock_attempts
  WHERE user_id = v_user AND status = 'submitted'
    AND submitted_at::date BETWEEN v_from AND v_to;

  SELECT count(*) INTO v_books
  FROM public.reading_history
  WHERE user_id = v_user AND status = 'approved'
    AND completed_date BETWEEN v_from AND v_to;

  SELECT coalesce(sum(delta), 0) INTO v_points
  FROM public.point_transactions
  WHERE user_id = v_user AND delta > 0
    AND created_at::date BETWEEN v_from AND v_to;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
    'date', d.day::date,
    'minutes', coalesce((
      SELECT sum(s.duration_seconds) / 60 FROM public.study_sessions s
      WHERE s.user_id = v_user AND coalesce(s.ended_at, s.started_at)::date = d.day::date
    ), 0),
    'practice', coalesce((
      SELECT count(*) FROM public.study_practice_attempts a
      WHERE a.user_id = v_user AND a.created_at::date = d.day::date
    ), 0),
    'reviews', coalesce((
      SELECT count(*) FROM public.study_flashcard_reviews r
      WHERE r.user_id = v_user AND r.reviewed_at::date = d.day::date
    ), 0)
  ) ORDER BY d.day), '[]'::jsonb)
  INTO v_daily
  FROM generate_series(v_from, v_to, interval '1 day') AS d(day);

  RETURN jsonb_build_object(
    'from', v_from,
    'to', v_to,
    'study_minutes', v_minutes,
    'study_sessions', v_sessions,
    'chapters_completed', v_chapters,
    'practice_attempts', v_attempts,
    'practice_correct', v_correct,
    'practice_accuracy', CASE WHEN v_attempts > 0 THEN round(100.0 * v_correct / v_attempts)::int ELSE 0 END,
    'flashcard_reviews', v_reviews,
    'flashcards_practised', v_cards,
    'mock_attempts', v_mocks,
    'best_mock_percent', v_best_mock,
    'books_read', v_books,
    'points_earned', v_points,
    'daily', v_daily
  );
END;
$$;

REVOKE ALL ON FUNCTION public.student_learning_report(DATE, DATE) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.student_learning_report(DATE, DATE) TO authenticated;

-- ============================================================
-- 7. Lightweight learning analytics
-- ============================================================

CREATE OR REPLACE FUNCTION public.study_log_event(
  p_event TEXT,
  p_entity_type TEXT DEFAULT NULL,
  p_entity_id TEXT DEFAULT NULL,
  p_metadata JSONB DEFAULT '{}'::jsonb
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
BEGIN
  IF v_user IS NULL THEN
    RETURN;
  END IF;
  IF p_event IS NULL OR char_length(trim(p_event)) = 0 THEN
    RETURN;
  END IF;

  INSERT INTO public.learning_events (user_id, event, entity_type, entity_id, metadata)
  VALUES (
    v_user,
    left(trim(p_event), 60),
    left(nullif(trim(coalesce(p_entity_type, '')), ''), 40),
    left(nullif(trim(coalesce(p_entity_id, '')), ''), 80),
    CASE WHEN p_metadata IS NULL OR jsonb_typeof(p_metadata) <> 'object' THEN '{}'::jsonb ELSE p_metadata END
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_log_event(TEXT, TEXT, TEXT, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.study_log_event(TEXT, TEXT, TEXT, JSONB) TO authenticated;


-- >>> FILE: 20261125110000_study_skills_career.sql
-- Skills Lab and Career Hub.
-- Content is tenant-local and readable by every signed-in member of the school.
-- Student progress and challenge submissions are private and written through RPCs.

CREATE TABLE IF NOT EXISTS public.skill_tracks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9-]{2,60}$'),
  title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 120),
  summary TEXT NOT NULL DEFAULT '' CHECK (char_length(summary) <= 400),
  description TEXT,
  icon TEXT NOT NULL DEFAULT 'Code2' CHECK (char_length(icon) <= 40),
  accent TEXT NOT NULL DEFAULT '#6366f1' CHECK (accent ~ '^#[0-9a-fA-F]{6}$'),
  min_class TEXT NOT NULL DEFAULT '6' CHECK (min_class IN ('6','7','8','9','10','11','12')),
  max_class TEXT NOT NULL DEFAULT '12' CHECK (max_class IN ('6','7','8','9','10','11','12')),
  sort_order INTEGER NOT NULL DEFAULT 0,
  published BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (min_class::integer <= max_class::integer)
);

CREATE TABLE IF NOT EXISTS public.skill_lessons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  track_id UUID NOT NULL REFERENCES public.skill_tracks(id) ON DELETE CASCADE,
  slug TEXT NOT NULL CHECK (slug ~ '^[a-z0-9-]{2,80}$'),
  title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 160),
  summary TEXT NOT NULL DEFAULT '' CHECK (char_length(summary) <= 400),
  content_md TEXT NOT NULL CHECK (char_length(content_md) BETWEEN 20 AND 30000),
  est_minutes INTEGER NOT NULL DEFAULT 10 CHECK (est_minutes BETWEEN 3 AND 120),
  sort_order INTEGER NOT NULL DEFAULT 0,
  published BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (track_id, slug)
);

CREATE INDEX IF NOT EXISTS skill_lessons_track_idx
  ON public.skill_lessons (track_id, sort_order) WHERE published;

CREATE TABLE IF NOT EXISTS public.skill_challenges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lesson_id UUID NOT NULL REFERENCES public.skill_lessons(id) ON DELETE CASCADE,
  title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 160),
  prompt_md TEXT NOT NULL CHECK (char_length(prompt_md) BETWEEN 10 AND 6000),
  starter_code TEXT NOT NULL DEFAULT '',
  language TEXT NOT NULL DEFAULT 'javascript' CHECK (language IN ('javascript', 'html')),
  tests JSONB NOT NULL DEFAULT '[]'::jsonb CHECK (jsonb_typeof(tests) = 'array'),
  sort_order INTEGER NOT NULL DEFAULT 0,
  published BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (lesson_id, title)
);

CREATE INDEX IF NOT EXISTS skill_challenges_lesson_idx
  ON public.skill_challenges (lesson_id, sort_order) WHERE published;

CREATE TABLE IF NOT EXISTS public.skill_progress (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id UUID NOT NULL REFERENCES public.skill_lessons(id) ON DELETE CASCADE,
  completed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, lesson_id)
);

CREATE INDEX IF NOT EXISTS skill_progress_user_idx
  ON public.skill_progress (user_id, completed_at DESC);

CREATE TABLE IF NOT EXISTS public.skill_submissions (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  challenge_id UUID NOT NULL REFERENCES public.skill_challenges(id) ON DELETE CASCADE,
  code TEXT NOT NULL CHECK (char_length(code) <= 20000),
  passed BOOLEAN NOT NULL DEFAULT false,
  output TEXT CHECK (output IS NULL OR char_length(output) <= 4000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS skill_submissions_user_idx
  ON public.skill_submissions (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.career_resources (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9-]{2,80}$'),
  title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 180),
  category TEXT NOT NULL CHECK (category IN ('stream', 'exam', 'career', 'scholarship', 'skill')),
  stream TEXT,
  summary TEXT NOT NULL DEFAULT '' CHECK (char_length(summary) <= 400),
  content_md TEXT NOT NULL CHECK (char_length(content_md) BETWEEN 20 AND 30000),
  link_url TEXT CHECK (link_url IS NULL OR link_url ~ '^https://'),
  min_class TEXT NOT NULL DEFAULT '6' CHECK (min_class IN ('6','7','8','9','10','11','12')),
  max_class TEXT NOT NULL DEFAULT '12' CHECK (max_class IN ('6','7','8','9','10','11','12')),
  sort_order INTEGER NOT NULL DEFAULT 0,
  published BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS career_resources_category_idx
  ON public.career_resources (category, sort_order) WHERE published;

CREATE TABLE IF NOT EXISTS public.career_bookmarks (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  resource_id UUID NOT NULL REFERENCES public.career_resources(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, resource_id)
);

ALTER TABLE public.skill_tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skill_lessons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skill_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skill_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.skill_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.career_resources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.career_bookmarks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Read published skill tracks" ON public.skill_tracks;
CREATE POLICY "Read published skill tracks" ON public.skill_tracks FOR SELECT TO authenticated
USING (published OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Staff manage skill tracks" ON public.skill_tracks;
CREATE POLICY "Staff manage skill tracks" ON public.skill_tracks FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Read published skill lessons" ON public.skill_lessons;
CREATE POLICY "Read published skill lessons" ON public.skill_lessons FOR SELECT TO authenticated
USING (published OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Staff manage skill lessons" ON public.skill_lessons;
CREATE POLICY "Staff manage skill lessons" ON public.skill_lessons FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Read published skill challenges" ON public.skill_challenges;
CREATE POLICY "Read published skill challenges" ON public.skill_challenges FOR SELECT TO authenticated
USING (published OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Staff manage skill challenges" ON public.skill_challenges;
CREATE POLICY "Staff manage skill challenges" ON public.skill_challenges FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Students read own skill progress" ON public.skill_progress;
CREATE POLICY "Students read own skill progress" ON public.skill_progress FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Students read own skill submissions" ON public.skill_submissions;
CREATE POLICY "Students read own skill submissions" ON public.skill_submissions FOR SELECT TO authenticated
USING (user_id = auth.uid() OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Read published career resources" ON public.career_resources;
CREATE POLICY "Read published career resources" ON public.career_resources FOR SELECT TO authenticated
USING (published OR public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Staff manage career resources" ON public.career_resources;
CREATE POLICY "Staff manage career resources" ON public.career_resources FOR ALL TO authenticated
USING (public.is_staff_or_admin(auth.uid()))
WITH CHECK (public.is_staff_or_admin(auth.uid()));

DROP POLICY IF EXISTS "Students manage own career bookmarks" ON public.career_bookmarks;
CREATE POLICY "Students manage own career bookmarks" ON public.career_bookmarks FOR ALL TO authenticated
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

GRANT SELECT ON public.skill_tracks, public.skill_lessons, public.skill_challenges TO authenticated;
GRANT SELECT ON public.skill_progress, public.skill_submissions TO authenticated;
GRANT SELECT ON public.career_resources TO authenticated;
GRANT SELECT, INSERT, DELETE ON public.career_bookmarks TO authenticated;
GRANT ALL ON public.skill_tracks, public.skill_lessons, public.skill_challenges,
  public.skill_progress, public.skill_submissions, public.career_resources,
  public.career_bookmarks TO service_role;

DROP TRIGGER IF EXISTS skill_tracks_set_updated_at ON public.skill_tracks;
CREATE TRIGGER skill_tracks_set_updated_at BEFORE UPDATE ON public.skill_tracks
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS skill_lessons_set_updated_at ON public.skill_lessons;
CREATE TRIGGER skill_lessons_set_updated_at BEFORE UPDATE ON public.skill_lessons
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS career_resources_set_updated_at ON public.career_resources;
CREATE TRIGGER career_resources_set_updated_at BEFORE UPDATE ON public.career_resources
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================
-- Progress and submission RPCs
-- ============================================================

CREATE OR REPLACE FUNCTION public.skill_complete_lesson(p_lesson UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_inserted BOOLEAN := false;
  v_today INTEGER;
  v_points INTEGER := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.skill_lessons l
    JOIN public.skill_tracks t ON t.id = l.track_id
    WHERE l.id = p_lesson AND l.published AND t.published
  ) THEN
    RAISE EXCEPTION 'Lesson not found' USING errcode = '22023';
  END IF;

  INSERT INTO public.skill_progress (user_id, lesson_id)
  VALUES (v_user, p_lesson)
  ON CONFLICT (user_id, lesson_id) DO NOTHING;

  v_inserted := FOUND;

  IF NOT v_inserted THEN
    RETURN jsonb_build_object('completed', true, 'already_completed', true, 'awarded', 0);
  END IF;

  -- 5 points per new lesson, capped at 6 lessons (30 points) per UTC day.
  SELECT count(*) INTO v_today
  FROM public.skill_progress
  WHERE user_id = v_user AND completed_at >= date_trunc('day', now() AT TIME ZONE 'utc');

  IF v_today <= 6 THEN
    v_points := 5;
    UPDATE public.profiles SET points = coalesce(points, 0) + v_points WHERE id = v_user;
  END IF;

  RETURN jsonb_build_object(
    'completed', true,
    'already_completed', false,
    'awarded', v_points,
    'lessons_today', v_today
  );
END;
$$;

REVOKE ALL ON FUNCTION public.skill_complete_lesson(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.skill_complete_lesson(UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.skill_submit_challenge(
  p_challenge UUID,
  p_code TEXT,
  p_passed BOOLEAN DEFAULT false,
  p_output TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_role TEXT;
  v_code TEXT := left(coalesce(p_code, ''), 20000);
  v_first BOOLEAN;
  v_today INTEGER;
  v_points INTEGER := 0;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING errcode = '28000';
  END IF;

  SELECT role INTO v_role FROM public.profiles WHERE id = v_user;
  IF v_role IS DISTINCT FROM 'student' THEN
    RAISE EXCEPTION 'Student access required' USING errcode = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.skill_challenges c
    JOIN public.skill_lessons l ON l.id = c.lesson_id
    JOIN public.skill_tracks t ON t.id = l.track_id
    WHERE c.id = p_challenge AND c.published AND l.published AND t.published
  ) THEN
    RAISE EXCEPTION 'Challenge not found' USING errcode = '22023';
  END IF;

  IF char_length(trim(v_code)) = 0 THEN
    RAISE EXCEPTION 'Write some code before submitting' USING errcode = '22023';
  END IF;

  SELECT count(*) INTO v_today
  FROM public.skill_submissions
  WHERE user_id = v_user AND created_at >= date_trunc('day', now() AT TIME ZONE 'utc');

  IF v_today >= 30 THEN
    RAISE EXCEPTION 'Daily submission limit reached. Try again tomorrow.' USING errcode = '22023';
  END IF;

  v_first := NOT EXISTS (
    SELECT 1 FROM public.skill_submissions
    WHERE user_id = v_user AND challenge_id = p_challenge
  );

  INSERT INTO public.skill_submissions (user_id, challenge_id, code, passed, output)
  VALUES (v_user, p_challenge, v_code, coalesce(p_passed, false), left(p_output, 4000));

  -- Effort reward: first submission of a challenge, capped at 4 per day (20 points).
  IF v_first AND v_today < 4 THEN
    v_points := 5;
    UPDATE public.profiles SET points = coalesce(points, 0) + v_points WHERE id = v_user;
  END IF;

  RETURN jsonb_build_object(
    'saved', true,
    'first_submission', v_first,
    'awarded', v_points
  );
END;
$$;

REVOKE ALL ON FUNCTION public.skill_submit_challenge(UUID, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.skill_submit_challenge(UUID, TEXT, BOOLEAN, TEXT) TO authenticated;


-- >>> FILE: 20261125120000_study_skills_career_seed.sql
-- Evergreen Skills Lab and Career Hub content.
-- Safe to re-run: rows are matched by slug and updated in place.

ALTER TABLE public.skill_tracks DROP CONSTRAINT IF EXISTS skill_tracks_check;
ALTER TABLE public.skill_tracks ADD CONSTRAINT skill_tracks_check CHECK (min_class::integer <= max_class::integer);

INSERT INTO public.skill_tracks (slug, title, summary, description, icon, accent, min_class, max_class, sort_order, published)
VALUES
  ('digital-literacy', 'Digital Literacy & AI', 'Use the internet, AI tools, and your accounts safely and smartly.', 'A practical track for every class: how the web works, how to check what you read, how AI models behave, and how to protect your privacy.', 'ShieldCheck', '#0ea5e9', '6', '12', 1, true),
  ('coding-foundations', 'Coding Foundations', 'Learn to think in steps, then turn those steps into JavaScript.', 'Start from zero. Build the mental model behind every programming language with short lessons and runnable challenges.', 'Code2', '#6366f1', '6', '12', 2, true),
  ('web-studio', 'Web Studio', 'Build real pages with HTML, CSS, and JavaScript.', 'A project-based track for classes 8 to 12. Create an accessible personal page and publish it for the world.', 'Globe2', '#f59e0b', '8', '12', 3, true),
  ('data-and-ai', 'Data & AI Explorers', 'Turn numbers into decisions and understand what AI can and cannot do.', 'For classes 9 to 12: charts, spreadsheets, machine-learning intuition, and the ethics of automated decisions.', 'BarChart3', '#10b981', '9', '12', 4, true),
  ('career-readiness', 'Career Readiness', 'Resumes, interviews, teamwork, and money basics.', 'The professional habits schools rarely teach. Short lessons you can use for internships, college applications, and first jobs.', 'Briefcase', '#ec4899', '9', '12', 5, true)
ON CONFLICT (slug) DO UPDATE SET
  title = excluded.title,
  summary = excluded.summary,
  description = excluded.description,
  icon = excluded.icon,
  accent = excluded.accent,
  min_class = excluded.min_class,
  max_class = excluded.max_class,
  sort_order = excluded.sort_order,
  published = true;

INSERT INTO public.skill_lessons (track_id, slug, title, summary, content_md, est_minutes, sort_order, published)
SELECT t.id, v.slug, v.title, v.summary, v.content_md, v.est_minutes, v.sort_order, true
FROM public.skill_tracks t
JOIN (VALUES
  ('digital-literacy', 'how-the-internet-works', 'How the internet actually works', 'Packets, servers, and why a page loads in seconds.', $md$When you open a website, your device does not receive the whole page in one piece. It sends a request across a network of routers, and the page comes back as many small **packets** that are reassembled in order.

Three ideas make the web understandable:

1. **Addresses.** Every server has an IP address. Domain names such as `ncert.nic.in` are human-friendly labels that the Domain Name System (DNS) translates into an address.
2. **Requests and responses.** Your browser asks a server for a resource using HTTP. The server answers with a status code: `200` means OK, `404` means not found, `500` means the server failed.
3. **Caching.** Browsers and content networks keep copies of files so the next visit is faster. That is why clearing your cache can fix a stale page.

**Why it matters:** A slow page is often a network problem, not a broken device. If one site fails but others work, the problem is probably that site or its DNS. If every site fails, check your own connection first.

**Try this:** Open your browser developer tools, go to the Network tab, and reload a page. Count how many requests it makes and find the largest file. That file is usually an image or a script.
$md$, 8, 1),
  ('digital-literacy', 'judge-information-online', 'Judge information before you share it', 'A four-step habit for separating evidence from noise.', $md$False information spreads because it is surprising and emotional. Use the **SIFT** habit before you believe or forward a claim:

- **Stop.** Notice your reaction. Strong anger or excitement is a signal to slow down.
- **Investigate the source.** Who published it? Is it a school, a newsroom, a company, or an anonymous account? Open a new tab and search for the organisation.
- **Find better coverage.** Look for at least two independent outlets. If only one site reports a major event, be suspicious.
- **Trace the original.** Screenshots and quotes are often detached from context. Find the full video, report, or data set.

Ask three questions about any statistic: *Compared to what? Over what period? Who benefits if I believe it?* A number without a source is not evidence.

**Red flags:** ALL CAPS, urgent "share before it is deleted" language, missing dates, edited images, and claims that only one website reports.

**Try this:** Pick one forward you received this week. Trace it to its original source. If you cannot find one, that is your answer.
$md$, 9, 2),
  ('digital-literacy', 'how-ai-learns', 'How AI learns — and where it fails', 'Patterns, training data, and hallucinations in plain language.', $md$A large language model is a pattern machine. During training it reads a very large amount of text and adjusts billions of numbers so that it can predict what comes next. It does not look up a stored answer, and it does not "know" a fact the way you know your school's address.

Two consequences follow:

1. **It can sound confident and still be wrong.** This is often called a *hallucination*. The model produces fluent text because fluency is what it was trained to produce, not because the sentence is true.
2. **Its answers reflect its training data.** If the data under-represents a language, region, or group, the output can be skewed.

AI is genuinely useful for brainstorming, explaining a concept in simpler words, generating practice questions, and checking your grammar. It is risky as a final authority for medical advice, legal rules, current events, or mathematical proofs.

**A good habit:** treat an AI answer as a first draft from a helpful but overconfident classmate. Verify names, numbers, dates, and formulas against a textbook or a trusted website.

**Try this:** Ask an AI tool for three facts about your district. Check each one against an official government or school source. Note which ones survive.
$md$, 9, 3),
  ('digital-literacy', 'prompting-that-works', 'Prompts that get useful answers', 'Give context, a task, a format, and a check.', $md$A vague prompt produces a vague answer. A strong prompt usually contains four parts:

1. **Context** — who you are and what you already know. *"I am a Class 9 student studying linear equations."*
2. **Task** — the exact job. *"Explain why we do the same operation on both sides."*
3. **Format** — how the answer should look. *"Give one analogy, one worked example, and three practice questions."*
4. **Constraint** — what to avoid. *"Do not use calculus. Keep it under 250 words."*

Then add a **verification step**: *"End with two questions I should ask my teacher to check this."*

Follow-ups matter more than the first prompt. If an explanation is too hard, say *"Explain that again for a Class 6 student, using a daily-life example."* If it is too shallow, ask for a counterexample.

**Do not** paste private information such as your full address, phone number, passwords, or another person's data into a public AI tool.

**Try this:** Rewrite this weak prompt — *"Explain photosynthesis"* — using all four parts. Compare the two answers.
$md$, 8, 4),
  ('digital-literacy', 'privacy-and-digital-footprint', 'Your digital footprint', 'What stays online, and how to reduce your exposure.', $md$Every post, comment, like, and sign-up leaves a trace. Some of it is public, some is visible to companies, and some is copied by strangers. Assume that anything you post publicly can be screenshotted and remain online indefinitely.

Practical rules:

- **Post about experiences, not locations in real time.** Share the photo after you leave.
- **Check app permissions.** A torch app does not need your contacts. Turn off location access unless the app truly needs it.
- **Use separate usernames** for school work and personal social media when possible.
- **Think before tagging others.** You may be revealing their location or plans.
- **Know how to report and block.** Every major platform has tools; using them is not overreacting.

Your footprint also includes accounts you forgot about. Once a year, search your email for "welcome" and "verify" to find old sign-ups you can delete.

**Try this:** Open the privacy settings of one app you use daily. List every permission it has and turn off one that is not needed.
$md$, 7, 5),
  ('digital-literacy', 'passwords-and-account-safety', 'Passwords and account safety', 'Passphrases, two-step verification, and recovery plans.', $md$Most account takeovers do not involve clever hacking. They involve a reused password leaked from another site, or a convincing fake login page.

Build three habits:

1. **Use a unique passphrase for every important account.** Four unrelated words are easier to remember and harder to guess than `P@ssw0rd1`. Example structure: `blue-lantern-tiger-bridge`.
2. **Turn on two-step verification (2SV).** Even if someone learns your password, they still need the second factor. Prefer an authenticator app over SMS where available.
3. **Never enter a password after clicking a link in a message.** Open the site yourself by typing its address. Check the domain carefully: `accounts.google.com` is not `accounts-google.com`.

Also set up a recovery email and phone number, and write down recovery codes somewhere offline.

If you suspect a compromise: change the password from a trusted device, sign out all sessions, check connected apps, and tell a trusted adult or your school's administrator.

**Try this:** Choose your most important account. Make its password unique and enable two-step verification today.
$md$, 8, 6),

  ('coding-foundations', 'think-like-a-programmer', 'Think like a programmer', 'Decomposition, patterns, and algorithms.', $md$Programming is mostly thinking, not typing. When a problem feels impossible, it is usually too large. Break it down.

**Decomposition:** Split a task into smaller tasks. "Make a quiz app" becomes: store questions, show one question, record an answer, score it, show the result.

**Pattern recognition:** Look for repetition. If five lines do almost the same thing, a loop or a function probably replaces them.

**Algorithm:** Write the steps in plain language before code. A good algorithm has a clear start, clear decisions, and a clear stop.

Example — find the largest number in a list:

1. Remember the first number as the current maximum.
2. Look at each remaining number.
3. If it is larger than the maximum, replace the maximum.
4. When there are no numbers left, the maximum is the answer.

**Pseudocode** lets you test the logic without fighting syntax. Only translate to code when the steps are clear.

**Try this:** Write pseudocode for "count how many students scored above 80" using a list of marks. Do not write JavaScript yet.
$md$, 8, 1),
  ('coding-foundations', 'variables-and-data', 'Variables and data', 'Names for values, and the types that matter.', $md$A variable is a named box that holds a value. In JavaScript you create one with `let` (it can change) or `const` (it cannot be reassigned).

```js
const studentName = "Aisha";
let score = 42;
score = score + 8; // now 50
```

The common types are:

- **String** — text in quotes: `"hello"`.
- **Number** — `42`, `3.14`, `-7`.
- **Boolean** — `true` or `false`.
- **Array** — an ordered list: `[10, 20, 30]`.
- **Object** — labelled values: `{ name: "Aisha", score: 50 }`.

Choose names that explain the value: `totalMarks` is better than `x`. JavaScript is case-sensitive, so `score` and `Score` are different.

Watch out for **string vs number**: `"5" + 1` gives `"51"`, while `5 + 1` gives `6`. Use `Number("5")` when you need to convert.

**Try this:** Create variables for your name, class, and three subject marks. Print a sentence that uses all of them.
$md$, 8, 2),
  ('coding-foundations', 'conditionals', 'Conditionals', 'Teach your program to choose.', $md$A conditional runs code only when a condition is true.

```js
if (marks >= 90) {
  grade = "A";
} else if (marks >= 75) {
  grade = "B";
} else if (marks >= 60) {
  grade = "C";
} else {
  grade = "D";
}
```

Conditions use comparison operators: `>` `<` `>=` `<=` `===` (equal value and type) and `!==` (not equal). Combine them with `&&` (and), `||` (or), and `!` (not).

Order matters. In the example, checking `marks >= 60` before `marks >= 90` would give every strong student a C. Put the strictest condition first, or use ranges.

A **ternary** is a short if/else for simple choices:

```js
const result = marks >= 40 ? "Pass" : "Try again";
```

**Try this:** Write a program that labels a temperature as "cold" below 15, "pleasant" from 15 to 30, and "hot" above 30. Test all three branches.
$md$, 8, 3),
  ('coding-foundations', 'loops', 'Loops', 'Repeat work without repeating code.', $md$A loop repeats a block. The two you will use most are `for` and `while`.

```js
let total = 0;
for (let i = 1; i <= 5; i++) {
  total = total + i;
}
// total is 15
```

Read the `for` header in three parts: start (`let i = 1`), continue while (`i <= 5`), and step (`i++`). A `while` loop repeats as long as a condition stays true — make sure something inside changes that condition, or it will run forever.

Use `for...of` to visit every item in an array:

```js
for (const mark of [72, 88, 95]) {
  console.log(mark);
}
```

**Accumulator pattern:** create a result variable before the loop, update it inside, use it after. Sums, counts, maximums, and filtered lists all follow this pattern.

**Try this:** Write a loop that prints the multiplication table of 7 from 1 to 10. Then modify it to stop at 70.
$md$, 9, 4),
  ('coding-foundations', 'functions', 'Functions', 'Package logic so you can reuse and test it.', $md$A function takes inputs, does one job, and returns an output.

```js
function average(numbers) {
  let total = 0;
  for (const n of numbers) {
    total += n;
  }
  return total / numbers.length;
}

const result = average([10, 20, 30]); // 20
```

`return` ends the function and sends a value back. A function without `return` gives `undefined`. Parameters are the names in the definition; arguments are the values you pass in.

Good functions are **small**, **named for their job**, and **do not secretly change outside variables**. If a function is called `calculateTotal`, it should not also send an email.

Arrow functions are a shorter syntax:

```js
const double = (n) => n * 2;
```

**Try this:** Write `largest(numbers)` that returns the biggest value without using `Math.max`. Then write `countAbove(numbers, limit)`.
$md$, 9, 5),
  ('coding-foundations', 'debug-like-a-pro', 'Debug like a pro', 'Read the error, isolate the cause, verify the fix.', $md$Bugs are normal. Professionals do not stare at the whole program; they narrow the search.

A reliable routine:

1. **Read the error message.** It usually names the line and the type of problem. `undefined is not a function` means you called something that is not a function.
2. **Reproduce it reliably.** Find the smallest input that triggers the bug.
3. **Locate the boundary.** Print or inspect values just before and just after the suspected line.
4. **Change one thing at a time.** Multiple changes make it impossible to know which one worked.
5. **Verify and prevent.** Add a test or a guard so the same bug cannot return silently.

Common causes: off-by-one errors in loops, using `=` instead of `===`, forgetting to return, modifying an array while looping over it, and treating text as a number.

`console.log({ value })` prints the name and the value together, which is easier to read than a bare value.

**Try this:** The function below should return the largest number but returns the first one. Find and fix the bug.

```js
function largest(numbers) {
  let best = 0;
  for (const n of numbers) {
    if (n > best) best = n;
  }
  return best;
}
```
$md$, 8, 6),

  ('web-studio', 'html-structure', 'HTML structure', 'Elements, nesting, and semantic tags.', $md$HTML describes the structure of a page. An element usually has an opening tag, content, and a closing tag:

```html
<h1>My Portfolio</h1>
<p>I am learning web development.</p>
```

Elements nest. The element you open last must close first. A page has one `html` root, a `head` for metadata, and a `body` for visible content.

**Semantic tags** describe meaning, not appearance: `header`, `nav`, `main`, `section`, `article`, and `footer`. They help screen readers and search engines understand the page. Use `button` for actions and `a` for links — not a clickable `div`.

Images need an `alt` attribute that describes the image's purpose. Forms need a `label` connected to each input.

```html
<label for="email">Email</label>
<input id="email" type="email" required />
```

**Try this:** Build a page with a header containing your name, a main section with two paragraphs, and a footer with the year. Use no `div` unless you truly need a container.
$md$, 9, 1),
  ('web-studio', 'css-layout', 'CSS layout', 'The box model, flexbox, and grid.', $md$CSS controls presentation. Every element is a box made of content, padding, border, and margin. `box-sizing: border-box` makes width include padding and border, which is usually what you want.

```css
* { box-sizing: border-box; }
.card { padding: 16px; border: 1px solid #ddd; border-radius: 12px; }
```

**Flexbox** arranges items in one direction:

```css
.row { display: flex; gap: 12px; align-items: center; justify-content: space-between; }
```

**Grid** arranges items in rows and columns:

```css
.grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 16px; }
```

That single grid rule creates a responsive card layout without media queries.

Use **relative units** (`rem`, `%`) for text and layout so the page respects user settings. Keep contrast high: dark text on a light background, or the reverse. Do not rely on colour alone to communicate meaning.

**Try this:** Create three cards in a grid. Resize the window and confirm they stack on narrow screens without horizontal scrolling.
$md$, 10, 2),
  ('web-studio', 'responsive-design', 'Responsive design', 'Mobile-first layout and readable text.', $md$Most students will open your page on a phone. Design for the small screen first, then add space for larger screens.

Three tools do most of the work:

1. **The viewport meta tag** — without it, phones pretend to be desktop screens:
   `<meta name="viewport" content="width=device-width, initial-scale=1" />`
2. **Fluid widths** — prefer `max-width` and percentages over fixed pixel widths.
3. **Media queries** — adjust layout at a breakpoint:
   `@media (min-width: 768px) { .layout { display: grid; grid-template-columns: 1fr 2fr; } }`

Keep body text at least `16px`, line length around 60–75 characters, and tap targets at least `44px` tall. Test with your thumb, not just a mouse.

Avoid horizontal scrolling. If content overflows, inspect the widest element rather than hiding the overflow.

**Try this:** Open your page on a phone or use the browser's device toolbar. Fix every element that is hard to tap or read.
$md$, 9, 3),
  ('web-studio', 'javascript-interactivity', 'JavaScript interactivity', 'Select elements, listen for events, update the page.', $md$JavaScript makes a page respond. The basic pattern is: select an element, listen for an event, change something.

```html
<button id="count">Clicked 0 times</button>
<script>
  const button = document.querySelector("#count");
  let count = 0;
  button.addEventListener("click", () => {
    count += 1;
    button.textContent = `Clicked ${count} times`;
  });
</script>
```

`querySelector` returns the first matching element. Use `textContent` for text (safer than `innerHTML`). Add classes with `classList.add` and remove them with `classList.remove`.

Keep data and display separate: store the count in a variable, then render it. If you only change the text, you lose the value.

For forms, listen for `submit`, call `event.preventDefault()`, validate the input, then update the page.

**Try this:** Build a button that changes the page background between light and dark each time it is clicked. Store the current mode in a variable.
$md$, 10, 4),
  ('web-studio', 'accessibility-basics', 'Accessibility basics', 'Make your page usable with a keyboard and a screen reader.', $md$Accessibility is not an extra feature. It is part of a page working correctly.

Checklist:

- **Keyboard:** every link, button, and form field must be reachable with Tab and usable with Enter or Space. Never remove the focus outline without providing a visible replacement.
- **Labels:** every input needs a `label`. Every image needs meaningful `alt` text, or `alt=""` if it is purely decorative.
- **Headings:** use `h1`, `h2`, `h3` in order. Do not skip levels for visual size; use CSS for that.
- **Contrast:** normal text should have a contrast ratio of at least 4.5:1 against its background.
- **Motion:** avoid flashing content and respect `prefers-reduced-motion`.
- **Language:** set `<html lang="en">` (or the correct language) so screen readers pronounce words properly.

Test by tabbing through the page with your eyes closed, then with the screen reader built into your browser or operating system.

**Try this:** Tab through your page. If you cannot tell where you are, add a clear `:focus-visible` style.
$md$, 8, 5),
  ('web-studio', 'publish-your-site', 'Publish your site', 'From local files to a live link.', $md$A website is a folder of files served by a web server. `index.html` is the default entry point.

Before publishing:

- Put CSS in `styles.css` and JavaScript in `script.js`; link them from the HTML.
- Use relative paths (`./styles.css`) so the site works when moved.
- Compress large images and give them descriptive file names.
- Test every link and check the browser console for errors.

Free static hosting options include GitHub Pages, Netlify, and Cloudflare Pages. The general flow is: create a repository or project folder, upload the files, enable static hosting, and open the generated URL.

Never publish passwords, API keys, or personal addresses. Anything in a static site is public.

**Try this:** Publish your portfolio page and send the link to a classmate. Ask them to open it on a phone and report one thing that could be clearer.
$md$, 8, 6),

  ('data-and-ai', 'data-to-decisions', 'From data to decisions', 'Ask a question before you collect numbers.', $md$Data work starts with a question, not a spreadsheet. "How are we doing?" is not a question you can answer. "Which class improved its reading score the most between two tests?" is.

A useful structure:

1. **Question** — specific and answerable.
2. **Measure** — what exactly will you count or score?
3. **Collect** — where will the numbers come from, and who is missing?
4. **Analyse** — compare, average, or group.
5. **Decide** — what action follows?

Averages hide variation. Two classes can have the same average score while one is consistently steady and the other has very high and very low scores. Always ask about the spread.

Correlation is not causation. Ice-cream sales and drowning incidents both rise in summer; ice cream does not cause drowning. Look for a third factor and for a mechanism.

**Try this:** Turn a vague question about your school into a specific, measurable one. Name the data you would need and one group that might be missing.
$md$, 9, 1),
  ('data-and-ai', 'charts-that-tell-the-truth', 'Charts that tell the truth', 'Choose the right chart and avoid misleading axes.', $md$The chart type should match the question:

- **Bar chart** — compare categories.
- **Line chart** — change over time.
- **Scatter plot** — relationship between two numbers.
- **Pie chart** — parts of one whole, with few slices. Avoid it for comparisons.
- **Histogram** — distribution of one variable.

Common distortions:

- **Truncated axis.** Starting a bar chart at 90 instead of 0 makes small differences look huge.
- **Unequal intervals.** Labels spaced evenly while the values are not.
- **Cherry-picked range.** Showing only the months that support a claim.
- **Dual axes.** Two scales can make unrelated lines appear to move together.

A good chart has a clear title, labelled axes with units, a readable scale, and a source. If removing the title makes the chart meaningless, the title is doing too much work.

**Try this:** Find a chart in a news article. Identify the chart type, the axis range, and one thing the chart makes easy to conclude.
$md$, 9, 2),
  ('data-and-ai', 'spreadsheets-power-tools', 'Spreadsheet power tools', 'Sort, filter, and summarise without hand-counting.', $md$A spreadsheet is a small database with a grid interface. Keep it tidy:

- One table per sheet.
- One variable per column.
- One observation per row.
- A header row with clear names.
- No merged cells inside the data.

Core tools:

- **Sort** to order rows by a column.
- **Filter** to show only matching rows.
- **COUNTIF** to count matches: `=COUNTIF(B2:B100, "10")`.
- **SUMIF** and **AVERAGEIF** to aggregate by category.
- **Pivot tables** to group and summarise large tables quickly.

Use formulas instead of typing totals. A typed total silently becomes wrong when a row changes.

**Try this:** Build a table of 20 fictional students with class, subject, and marks. Use `AVERAGEIF` to find the average for each class, then create a bar chart from the result.
$md$, 10, 3),
  ('data-and-ai', 'machine-learning-intuition', 'Machine-learning intuition', 'Features, labels, training, and testing.', $md$Machine learning finds patterns in examples instead of following hand-written rules.

Imagine predicting whether a student will pass. You collect **features** (attendance, study minutes, previous score) and a **label** (passed or not). The model learns a relationship from labelled examples, then predicts the label for new students.

Key vocabulary:

- **Training set** — examples used to learn.
- **Test set** — examples held back to check whether the model generalises.
- **Overfitting** — memorising the training examples instead of learning the pattern. It scores well on training data and poorly on new data.
- **Accuracy** — the share of predictions that are correct, which can be misleading when one class is rare.

A model is not an explanation. A high accuracy score does not tell you *why* a decision was made, and it does not prove the features are fair or causal.

**Try this:** Choose a prediction question about your school. List three features, the label, and one reason the model might be unfair.
$md$, 10, 4),
  ('data-and-ai', 'bias-and-fairness', 'Bias and fairness', 'Where automated decisions go wrong.', $md$A model learns from historical data, including historical unfairness. If past hiring favoured one group, a model trained on those decisions can reproduce and scale that bias.

Sources of bias:

- **Sampling bias** — some groups are missing from the data.
- **Label bias** — the historical decision itself was unfair.
- **Measurement bias** — the feature measures something different for different groups.
- **Deployment bias** — the model is used in a context it was not designed for.

Fairness is not one number. A model can be equally accurate across groups but still produce unequal outcomes, or equal outcomes but different error rates. The right definition depends on the decision and who bears the cost of a mistake.

Questions to ask: Who is affected? What happens when the model is wrong? Can a person appeal? Is the data still representative?

**Try this:** Pick an automated decision you encounter (recommendations, exam eligibility, content moderation). Write one group that could be disadvantaged and one safeguard you would require.
$md$, 9, 5),

  ('career-readiness', 'know-your-strengths', 'Know your strengths', 'Evidence beats adjectives.', $md$Employers and colleges do not need a list of adjectives. They need evidence.

Build a **strength inventory** with three columns:

1. **What I did** — a specific activity, project, competition, or responsibility.
2. **What it required** — the skill: explaining, organising, coding, designing, leading, persisting.
3. **What changed** — the result: a working page, a cleaner process, a team that met a deadline, a score that improved.

"Good at teamwork" is a claim. "Coordinated a four-person science exhibition team; we finished the model two days early" is evidence.

Look for repeated themes across school, home, hobbies, and online learning. A student who maintains a fan wiki is practising writing, moderation, and community management.

**Try this:** Write five evidence rows. Then circle the two themes that appear most often. Those are your current strengths, and they belong on a resume.
$md$, 8, 1),
  ('career-readiness', 'first-resume', 'Your first resume', 'One page, clear structure, no decoration.', $md$A first resume is a one-page evidence sheet, not an autobiography.

Order for a student:

1. **Name and contact** — email and city. A professional email address, not a joke handle.
2. **Education** — school, class or expected graduation year, relevant subjects.
3. **Projects and activities** — two or three entries with what you built or organised and the result.
4. **Skills** — tools and abilities you can demonstrate. Be honest about the level.
5. **Achievements** — competitions, scholarships, responsibilities.

Use a clean font, consistent spacing, and reverse chronological order. Save as PDF so the layout does not shift.

Avoid photos, date of birth, full address, and phrases such as "hard-working individual". Use strong verbs: built, organised, analysed, wrote, fixed, led.

**Try this:** Draft your resume in a document, then cut it to one page. Ask a teacher to find one claim that lacks evidence.
$md$, 10, 2),
  ('career-readiness', 'email-and-message-etiquette', 'Email and message etiquette', 'Clear subject lines and respectful requests.', $md$A professional message respects the reader's time.

Structure:

- **Subject:** specific and short. "Request for a recommendation letter — Class 12" beats "Hello".
- **Greeting:** use the person's name and title.
- **Context:** who you are and why you are writing, in one or two sentences.
- **Request:** one clear ask, with a deadline if relevant.
- **Logistics:** attach files, include links, mention your class and section.
- **Close:** thank them and sign your full name.

Keep it short. Use paragraphs, not one giant block. Proofread names and attachments — the most common email mistake is forgetting the file.

Follow up once after a reasonable wait. Do not send repeated messages on multiple platforms.

**Try this:** Write an email to a teacher asking for feedback on a project. Include a subject line, a one-sentence context, a specific question, and a proposed deadline.
$md$, 7, 3),
  ('career-readiness', 'interview-basics', 'Interview basics', 'Prepare stories, not scripts.', $md$An interview is a conversation to check whether your claims are true and whether you can think on your feet.

Prepare three or four **stories** using the STAR shape:

- **Situation** — the context.
- **Task** — what you needed to do.
- **Action** — what you actually did.
- **Result** — what changed, with a number if possible.

Common questions: "Tell me about yourself", "Describe a challenge", "Why this course?", "What are you learning now?" Keep "tell me about yourself" to 60–90 seconds and connect it to the opportunity.

Before the interview: research the organisation, prepare two questions, test your connection if it is online, and keep a glass of water nearby. During: slow down, ask for clarification if needed, and it is fine to say "I do not know, but here is how I would find out."

After: send a short thank-you message within a day.

**Try this:** Write one STAR story about a project that did not go to plan. Practise it aloud in under two minutes.
$md$, 9, 4),
  ('career-readiness', 'teamwork-and-feedback', 'Teamwork and feedback', 'Make the team better, not just busier.', $md$Good teamwork is mostly coordination, not loudness.

Practical behaviours:

- **Clarify the goal** before dividing work. A team can be busy and still build the wrong thing.
- **Make work visible.** Use a shared list with owners and deadlines.
- **Default to written updates** so people who were absent can catch up.
- **Disagree with the idea, not the person.** Say "I am worried this will not work because…" and propose an alternative.
- **Do your part by the agreed time.** Reliability is a skill.

When giving feedback, be specific, timely, and about behaviour: "The slides had three different fonts; can we standardise on one?" is usable. "Your slides are bad" is not.

When receiving feedback, ask a clarifying question before defending yourself. Write it down, decide what to act on, and thank the person.

**Try this:** With a study group, assign one owner and one deadline for each task. At the end, each person gives one specific piece of feedback.
$md$, 8, 5),
  ('career-readiness', 'money-basics', 'Money basics', 'Budget, save, and avoid expensive traps.', $md$Money skills are life skills. Start with three numbers: what comes in, what goes out, and what is left.

A simple budget:

- **Needs** — transport, supplies, essential data.
- **Wants** — entertainment, upgrades, treats.
- **Savings** — a fixed amount moved aside before spending.

Pay yourself first: save a small amount as soon as money arrives, not whatever is left at the end.

Understand **interest**. When you save, interest works for you. When you borrow, it works against you. A "small" monthly payment can hide a large total cost; always ask for the total repayment amount.

Be sceptical of schemes that promise guaranteed high returns, urgent deadlines, or payments to unlock a prize. If it sounds too good to be true, it usually is.

**Try this:** Track every rupee you spend for one week. Group the entries into needs, wants, and savings. Choose one want to reduce next week.
$md$, 9, 6)
) AS v(track_slug, slug, title, summary, content_md, est_minutes, sort_order)
  ON t.slug = v.track_slug
ON CONFLICT (track_id, slug) DO UPDATE SET
  title = excluded.title,
  summary = excluded.summary,
  content_md = excluded.content_md,
  est_minutes = excluded.est_minutes,
  sort_order = excluded.sort_order,
  published = true;

INSERT INTO public.skill_challenges (lesson_id, title, prompt_md, starter_code, language, tests, sort_order, published)
SELECT l.id, v.title, v.prompt_md, v.starter_code, v.language, v.tests::jsonb, v.sort_order, true
FROM public.skill_lessons l
JOIN public.skill_tracks t ON t.id = l.track_id
JOIN (VALUES
  ('coding-foundations', 'variables-and-data', 'Build a profile line',
   $md$Write a function `solve(name, age)` that returns a sentence in the form `Aisha is 14 years old`.

Use a template literal. The tests call your function with different names and ages.$md$,
   $code$function solve(name, age) {
  // Return the sentence here
  return "";
}
$code$,
   'javascript',
   $json$[{"input":["Aisha",14],"expected":"Aisha is 14 years old"},{"input":["Rohan",12],"expected":"Rohan is 12 years old"} ]$json$,
   1),
  ('coding-foundations', 'conditionals', 'Grade calculator',
   $md$Write `solve(marks)` that returns a grade using this scale:

- 90 or above: `"A"`
- 75 to 89: `"B"`
- 60 to 74: `"C"`
- below 60: `"D"`

Return only the letter. Check the strictest condition first.$md$,
   $code$function solve(marks) {
  // Write your conditionals
}
$code$,
   'javascript',
   $json$[{"input":[95],"expected":"A"},{"input":[75],"expected":"B"},{"input":[60],"expected":"C"},{"input":[59],"expected":"D"} ]$json$,
   1),
  ('coding-foundations', 'loops', 'Sum from 1 to n',
   $md$Write `solve(n)` that returns the sum of all whole numbers from 1 to `n`.

For example, `solve(5)` is `1 + 2 + 3 + 4 + 5 = 15`. Use a loop, not a formula.$md$,
   $code$function solve(n) {
  let total = 0;
  // Add each number to total
  return total;
}
$code$,
   'javascript',
   $json$[{"input":[5],"expected":15},{"input":[1],"expected":1},{"input":[10],"expected":55} ]$json$,
   1),
  ('coding-foundations', 'functions', 'Average of a list',
   $md$Write `solve(numbers)` that returns the average of an array of numbers.

`solve([10, 20, 30])` should return `20`. Assume the array is never empty. Return a number, not a string.$md$,
   $code$function solve(numbers) {
  // Add the numbers, then divide by how many there are
}
$code$,
   'javascript',
   $json$[{"input":[[10,20,30]],"expected":20},{"input":[[5,5]],"expected":5},{"input":[[2,4,6,8]],"expected":5} ]$json$,
   1),
  ('coding-foundations', 'debug-like-a-pro', 'Fix the largest-number bug',
   $md$The function below should return the largest number in an array, but it starts `best` at `0`. That fails for arrays where every number is negative.

Fix it so it works for any non-empty array. Keep the loop.$md$,
   $code$function solve(numbers) {
  let best = 0;
  for (const n of numbers) {
    if (n > best) best = n;
  }
  return best;
}
$code$,
   'javascript',
   $json$[{"input":[[3,9,2]],"expected":9},{"input":[[-5,-2,-9]],"expected":-2},{"input":[[7]],"expected":7} ]$json$,
   1),
  ('web-studio', 'html-structure', 'Build a semantic profile',
   $md$Build a small page with:

- a `header` containing an `h1` with the text `My Portfolio`
- a `main` containing a `p` with the text `I am learning web development.`
- a `footer` containing the text `Built by me`

Use semantic tags, not `div`s. The checker looks for the tags and their text.$md$,
   $code$<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <title>My Portfolio</title>
  </head>
  <body>
    <!-- Build the header, main, and footer here -->
  </body>
</html>
$code$,
   'html',
   $json$[{"selector":"header h1","text":"My Portfolio"},{"selector":"main p","text":"I am learning web development."},{"selector":"footer","text":"Built by me"} ]$json$,
   1),
  ('web-studio', 'javascript-interactivity', 'Counter function',
   $md$Write `solve(current)` that returns the next count.

`solve(0)` returns `1`, `solve(4)` returns `5`. This is the logic behind a click counter.$md$,
   $code$function solve(current) {
  // Return the next number
}
$code$,
   'javascript',
   $json$[{"input":[0],"expected":1},{"input":[4],"expected":5},{"input":[99],"expected":100} ]$json$,
   1)
) AS v(track_slug, lesson_slug, title, prompt_md, starter_code, language, tests, sort_order)
  ON l.track_id = t.id AND l.slug = v.lesson_slug
ON CONFLICT (lesson_id, title) DO UPDATE SET
  prompt_md = excluded.prompt_md,
  starter_code = excluded.starter_code,
  language = excluded.language,
  tests = excluded.tests,
  sort_order = excluded.sort_order,
  published = true;

INSERT INTO public.career_resources (slug, title, category, stream, summary, content_md, link_url, min_class, max_class, sort_order, published)
VALUES
  ('after-class-10-science', 'Science after Class 10', 'stream', 'Science', 'PCM, PCB, and how to choose between them.', $md$Science in Classes 11–12 usually splits into **PCM** (Physics, Chemistry, Mathematics) and **PCB** (Physics, Chemistry, Biology), with some schools offering both Mathematics and Biology.

**PCM** keeps engineering, architecture, defence technical branches, and most physical-science degrees open. **PCB** is the usual route to medicine, dentistry, nursing, pharmacy, and life sciences. Choosing both keeps more options open but increases workload.

Ask three questions before deciding:

1. Which subjects do I enjoy doing practice problems in, not just reading?
2. Does my target course require a specific subject combination?
3. Can I handle the weekly workload alongside entrance-exam preparation?

Do not choose a stream only because of family pressure or a single exam. Look at the daily work, not the destination alone.

**Next step:** List two courses you are curious about and check their official subject requirements.$md$, NULL, '9', '12', 1, true),
  ('after-class-10-commerce', 'Commerce after Class 10', 'stream', 'Commerce', 'Accounts, business studies, economics, and the maths question.', $md$Commerce combines **Accountancy**, **Business Studies**, and **Economics**, often with Mathematics or Informatics Practices.

It leads to careers in chartered accountancy, company secretaryship, cost accounting, finance, banking, marketing, entrepreneurship, and business degrees such as BBA and B.Com.

Mathematics is not always mandatory, but several quantitative courses and entrance exams reward it. If you enjoy numbers and logic, keeping Maths can preserve options.

Core skills: accuracy, comfort with tables, clear writing, and ethical judgement. Accountancy rewards practice more than memorisation.

**Next step:** Open a Class 11 Accountancy textbook chapter and try one journal-entry exercise. If the structure feels interesting rather than exhausting, Commerce may fit.$md$, NULL, '9', '12', 2, true),
  ('after-class-10-arts', 'Humanities after Class 10', 'stream', 'Arts / Humanities', 'History, political science, psychology, and unexpected paths.', $md$Humanities covers subjects such as History, Political Science, Geography, Economics, Psychology, Sociology, and Languages. It is not a "last option"; it is the core training for law, journalism, public policy, design research, education, and social science research.

The work is reading, arguing, writing, and connecting evidence. If you enjoy debating why events happened and how institutions work, this stream rewards you.

Useful combinations depend on the target: Political Science and History for law and civil services; Psychology and Biology for psychology or health-related paths; Economics and Mathematics for economics and public policy.

**Next step:** Read one editorial and write a one-paragraph response with a claim, evidence, and a counterargument.$md$, NULL, '9', '12', 3, true),
  ('after-class-10-vocational', 'Vocational and skill pathways', 'stream', 'Vocational', 'Early work skills, diplomas, and applied learning.', $md$Vocational education teaches a trade or applied skill alongside general subjects. Options include IT and software, electronics, automotive, healthcare support, beauty and wellness, agriculture, tourism, and graphic design.

Paths include school vocational subjects, ITI trades, polytechnic diplomas, and apprenticeships. A diploma can lead directly to work or to lateral entry into a degree programme.

Choose based on the work you want to do, not on prestige. Visit a training centre, talk to someone doing the job, and ask about placement support, equipment, and safety.

**Next step:** Find one government-recognised vocational course in your state and note its duration, fees, and entry requirements.$md$, NULL, '8', '12', 4, true),
  ('jee-main-and-advanced', 'JEE Main and Advanced', 'exam', 'Science', 'The engineering entrance route through NTA and the IITs.', $md$**JEE Main** is conducted by the National Testing Agency and is used for admission to NITs, IIITs, and other participating institutions, and as the qualifying step for JEE Advanced. **JEE Advanced** is conducted by the IITs for admission to Indian Institutes of Technology.

The syllabus is based on Class 11–12 Physics, Chemistry, and Mathematics. Preparation is a long game: build concepts, solve progressively harder problems, and take timed mock tests. Review every mistake by category, not just by score.

Check the official NTA and JEE Advanced portals for current dates, eligibility, paper patterns, and counselling rules. JoSAA handles seat allocation for the IITs, NITs, IIITs, and GFTIs.

**Next step:** Download the latest official syllabus and mark the Class 11 topics you have already studied.$md$, 'https://jeemain.nta.nic.in', '10', '12', 5, true),
  ('neet-ug', 'NEET UG', 'exam', 'Science', 'The national entrance exam for medical and allied health courses.', $md$**NEET UG** is the national undergraduate entrance examination used for admission to MBBS, BDS, AYUSH, and several allied health programmes. It is conducted by the National Testing Agency.

The paper covers Physics, Chemistry, and Biology (Botany and Zoology) from the Class 11–12 syllabus. Accuracy matters as much as speed; negative marking makes guessing expensive.

Build a revision system: short daily recall, weekly full-syllabus tests, and an error log with the reason for each mistake (concept, calculation, misread question, or guess).

Rules, eligibility, and counselling change. Verify details on the official NTA and MCC websites before applying.

**Next step:** Create a one-page error log and use it for your next practice test.$md$, 'https://neet.nta.nic.in', '10', '12', 6, true),
  ('cuet-ug', 'CUET UG', 'exam', 'All streams', 'The common entrance route to central universities.', $md$The **Common University Entrance Test (CUET UG)** is conducted by the National Testing Agency for admission to participating central and other universities.

Depending on the university and course, you may take language papers, domain-subject papers, and a general test. The subjects you choose must match the course requirements, so read the university's admission page before selecting.

Preparation is syllabus-based and closer to board work than to olympiad-style problem solving. Strong NCERT foundations and timed practice on the exam interface help.

**Next step:** Choose three universities you are interested in and note their required CUET papers.$md$, 'https://cuet.nta.nic.in', '11', '12', 7, true),
  ('clat', 'CLAT and law entrance', 'exam', 'Arts / Humanities', 'A reasoning-heavy route to national law universities.', $md$The **Common Law Admission Test (CLAT)** is conducted by the Consortium of National Law Universities for admission to participating NLUs. It tests English, current affairs and general knowledge, legal reasoning, logical reasoning, and quantitative techniques.

The exam rewards reading speed and careful argument analysis more than memorisation. Build a daily habit: one long article, one set of reasoning questions, and a review of why each wrong option was tempting.

Several other universities use their own law entrance tests, so check each institution.

**Next step:** Read a news editorial and identify the claim, the evidence, and one assumption the writer makes.$md$, 'https://consortiumofnlus.ac.in', '10', '12', 8, true),
  ('nda', 'NDA and defence entry', 'exam', 'Science', 'UPSC''s twice-yearly route to the armed forces.', $md$The **National Defence Academy (NDA)** examination is conducted by the Union Public Service Commission for entry to the Army, Navy, and Air Force wings of the NDA.

The written exam covers Mathematics and General Ability. Candidates who clear it proceed to the Services Selection Board, which assesses leadership, teamwork, and psychological suitability through tasks and interviews.

Physical fitness matters. Build a consistent routine early: running, strength work, and adequate sleep. Do not treat the medical standards as a last-minute formality.

Check the official UPSC notification for age, educational eligibility, and current schedule.

**Next step:** Read the latest UPSC NDA notification and list the eligibility conditions you must meet.$md$, 'https://upsc.gov.in', '10', '12', 9, true),
  ('nift-nid', 'Design entrance: NIFT and NID', 'exam', 'Design', 'Portfolio, creativity, and design aptitude.', $md$Design education includes fashion, product, communication, textile, and interaction design. Two well-known routes are the **National Institute of Fashion Technology (NIFT)** entrance and the **National Institute of Design (NID)** entrance.

Tests typically assess drawing, observation, visualisation, and design thinking, followed by a situation test or interview for shortlisted candidates. Practice drawing from life, not only from imagination. Keep a sketchbook and date your work.

A portfolio is evidence of process: rough sketches, rejected ideas, iterations, and final work. Admissions teams want to see how you think, not only the polished result.

Check each institute's official site for current programmes and selection stages.

**Next step:** Start a 10-day sketchbook habit: one object, one observation note, and one alternative design each day.$md$, 'https://www.nift.ac.in', '9', '12', 10, true),
  ('engineering-and-technology', 'Engineering and technology careers', 'career', 'Science', 'What engineers actually do, and how to explore early.', $md$Engineering applies science and design to real constraints: cost, safety, materials, and time.

Major branches include computer science, electronics, mechanical, civil, chemical, electrical, and aerospace, plus newer areas such as robotics and data engineering.

What the work looks like: understanding a problem, modelling it, building a prototype, testing, and improving. Most of the job is communication and trade-offs, not solitary genius.

Explore early by building small things: a webpage, an Arduino sensor project, a bridge model, or a data analysis of your own study habits. Document what failed.

**Next step:** Pick one branch and find a 20-minute video of an engineer describing a normal week.$md$, NULL, '8', '12', 11, true),
  ('medicine-and-healthcare', 'Medicine and healthcare careers', 'career', 'Science', 'Beyond MBBS: nursing, pharmacy, allied health, and research.', $md$Healthcare is much broader than becoming a doctor. Routes include MBBS, BDS, nursing, pharmacy, physiotherapy, occupational therapy, medical laboratory science, radiology, nutrition, and public health.

Common features: science foundations, careful observation, communication with anxious people, and strict safety habits. Clinical work involves shift schedules and emotional load, so speak to practitioners before committing.

Volunteering at a health camp, learning first aid, or shadowing a local clinic can clarify whether the daily reality fits you.

**Next step:** List three healthcare roles and the qualification each requires. Then identify one you can observe safely with a trusted adult.$md$, NULL, '9', '12', 12, true),
  ('commerce-and-finance', 'Commerce and finance careers', 'career', 'Commerce', 'Accounting, banking, analysis, and entrepreneurship.', $md$Commerce careers include chartered accountancy, company secretaryship, cost and management accounting, banking, insurance, financial analysis, marketing, and entrepreneurship.

The core skills are numerical accuracy, reading rules carefully, explaining decisions, and maintaining integrity under pressure. Many roles require professional exams after graduation, so plan for several years of study alongside work.

Explore by managing a small real budget, reading a company's annual report, or learning spreadsheet modelling.

**Next step:** Open the annual report of a company you know and find its revenue, profit, and cash flow. Write three sentences on what changed.$md$, NULL, '9', '12', 13, true),
  ('design-and-creative', 'Design and creative careers', 'career', 'Design', 'UX, graphic, fashion, film, and content.', $md$Creative careers include graphic design, UX and product design, fashion, textile, interior, animation, film, photography, and content creation.

The work is iterative: brief, research, sketch, critique, revise. Feedback is constant, and the ability to explain a decision matters as much as taste.

Build a portfolio of process, not just final images. Learn one tool deeply (Figma, Illustrator, Blender, or a camera) and one fundamental skill (composition, typography, or storytelling).

**Next step:** Redesign one screen of an app you use daily. Show the before, three sketches, and the final version with reasons.$md$, NULL, '8', '12', 14, true),
  ('law-and-public-policy', 'Law and public policy', 'career', 'Arts / Humanities', 'Argument, evidence, and institutions.', $md$Law and policy careers include litigation, corporate law, legal aid, civil services, think tanks, governance, and journalism.

The core work is reading closely, constructing arguments, spotting contradictions, and writing precisely. You do not need to memorise every law; you need to reason from principles and evidence.

Explore by following a local civic issue, reading a court judgment summary, or debating a policy in a structured format.

**Next step:** Pick one local issue and write a one-page brief: the problem, who is affected, two options, and your recommendation.$md$, NULL, '9', '12', 15, true),
  ('civil-services', 'Civil services and public administration', 'career', 'All streams', 'UPSC and state services: scope, stages, and preparation.', $md$Civil services include the Indian Administrative Service, Indian Police Service, Indian Foreign Service, and state services. Selection usually involves a preliminary objective exam, a written main exam, and an interview.

The syllabus rewards broad reading, clear writing, ethical reasoning, and current affairs. Preparation is a multi-year project; start with understanding the exam and building a reading habit, not with buying every book.

Talk to serving officers if possible. The job involves public accountability, transfers, and difficult trade-offs.

**Next step:** Read the official UPSC syllabus and choose two optional subjects you would enjoy studying for years.$md$, 'https://upsc.gov.in', '10', '12', 16, true),
  ('digital-and-data-careers', 'Digital and data careers', 'career', 'All streams', 'Software, data, cybersecurity, and product roles.', $md$Digital careers include software development, data analysis, data science, cybersecurity, product management, and technical support.

A common myth is that you need a computer-science degree for all of them. Some roles do require formal qualifications; many entry paths value demonstrated skill. Build evidence: small projects, a public portfolio, and clear explanations of what you built.

Start with one language (Python or JavaScript), one data tool (spreadsheets, then SQL), and one habit: version control with Git.

**Next step:** Complete one beginner project and publish it with a short README explaining the problem and your approach.$md$, NULL, '8', '12', 17, true),
  ('national-scholarship-portal', 'National Scholarship Portal', 'scholarship', NULL, 'One portal for many government scholarships.', $md$The **National Scholarship Portal (NSP)** is the Government of India's platform for several central and state scholarship schemes.

Typical requirements include identity details, bank account information, income or category certificates, and previous marksheets. Deadlines differ by scheme, and incomplete applications are a common reason for rejection.

Practical advice:

- Read the scheme guidelines before starting.
- Use the exact name and details on your bank account and identity documents.
- Keep scanned copies ready in the required size and format.
- Submit early; portals slow down near deadlines.
- Track the application status and respond to verification requests.

Never pay an agent to "guarantee" a scholarship. Apply through the official portal.

**Next step:** Create a folder with your identity document, bank details, last marksheet, and income certificate. Check which schemes you may be eligible for.$md$, 'https://scholarships.gov.in', '9', '12', 18, true),
  ('school-and-state-scholarships', 'School and state scholarships', 'scholarship', NULL, 'Where to look beyond the national portal.', $md$Besides the NSP, scholarships are offered by state governments, schools, trusts, and companies.

Where to look:

- Your school office and notice board.
- The state education department website.
- Public sector companies and foundations.
- Universities you plan to apply to.

Check eligibility carefully: family income limits, category, attendance, and whether the award is renewed yearly. Keep a calendar of deadlines and required documents.

Be cautious with private "scholarship" offers that ask for a fee or bank details before selection.

**Next step:** Ask your school office for a list of scholarships current students have received. Add their deadlines to a calendar.$md$, NULL, '8', '12', 19, true),
  ('build-a-portfolio', 'Build a portfolio that proves your work', 'skill', NULL, 'A simple structure anyone can start this week.', $md$A portfolio is a small, honest collection of work that shows what you can do.

Structure:

1. **One-line introduction** — who you are and what you are learning.
2. **Three projects** — each with the problem, what you built, and what you learned.
3. **Evidence** — screenshots, a live link, code, or a short video.
4. **Contact** — a professional email.

Quality beats quantity. A single finished project with a clear explanation is stronger than ten half-started ones.

Publish it somewhere free: a simple website, a document, or a repository with a README. Update it every term.

**Next step:** Write the problem and result for one project you have already completed. That is your first portfolio entry.$md$, NULL, '8', '12', 20, true),
  ('learn-to-code-roadmap', 'A realistic learn-to-code roadmap', 'skill', NULL, 'What to learn first, and what to ignore for now.', $md$A workable order for self-study:

1. **One language** — Python or JavaScript. Learn variables, conditionals, loops, functions, and lists.
2. **Small programs** — calculator, quiz, to-do list, number guessing game.
3. **Version control** — Git and a GitHub account.
4. **One domain** — web, data, or automation. Go deep in one before adding another.
5. **One real project** — something you actually want to use.

Ignore framework churn, competitive "100 days" challenges, and tool shopping until you can build a small program without following a tutorial line by line.

Study in 25-minute blocks. Type every example yourself. When stuck, read the error, isolate the smallest failing case, and ask a specific question.

**Next step:** Choose one language and build a number-guessing game this week. Publish the code with a README.$md$, NULL, '6', '12', 21, true),
  ('communication-that-works', 'Communication that works', 'skill', NULL, 'Speak and write so people can act.', $md$Clear communication is a career skill in every field.

For writing: start with the point, then give context, then the ask. Use short sentences. Cut adjectives that do not add information.

For speaking: pause instead of filling silence with "um". Make eye contact for a few seconds at a time. If you do not know, say so and describe how you will find out.

For presentations: one idea per slide, large text, and a spoken explanation. Do not read the slide aloud.

For disagreement: describe the behaviour, its impact, and a proposed alternative. "When the file was submitted late, we could not review it; can we agree on a 6 p.m. deadline?" is easier to act on than "You are irresponsible."

**Next step:** Record a 60-second explanation of something you learned this week. Listen once and remove one unnecessary sentence.$md$, NULL, '6', '12', 22, true)
ON CONFLICT (slug) DO UPDATE SET
  title = excluded.title,
  category = excluded.category,
  stream = excluded.stream,
  summary = excluded.summary,
  content_md = excluded.content_md,
  link_url = excluded.link_url,
  min_class = excluded.min_class,
  max_class = excluded.max_class,
  sort_order = excluded.sort_order,
  published = true;


-- >>> FILE: 20261125130000_study_answer_coach.sql
-- Answer-writing coach request log and hourly quota.
-- The table is not readable by clients; the edge function uses the service role
-- for the model call and the authenticated user only touches it through the RPC.

CREATE TABLE IF NOT EXISTS public.study_answer_coach_requests (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS study_answer_coach_requests_user_idx
  ON public.study_answer_coach_requests (user_id, created_at DESC);

ALTER TABLE public.study_answer_coach_requests ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.study_answer_coach_requests FROM anon, authenticated;
GRANT ALL ON public.study_answer_coach_requests TO service_role;

CREATE OR REPLACE FUNCTION public.study_answer_coach_begin_request(p_limit INTEGER DEFAULT 5)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user UUID := auth.uid();
  v_limit INTEGER := GREATEST(1, LEAST(20, COALESCE(p_limit, 5)));
  v_count INTEGER;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles WHERE id = v_user AND role = 'student'
  ) THEN
    RAISE EXCEPTION 'Student access required';
  END IF;

  SELECT count(*) INTO v_count
  FROM public.study_answer_coach_requests
  WHERE user_id = v_user
    AND created_at > now() - interval '1 hour';

  IF v_count >= v_limit THEN
    RETURN false;
  END IF;

  INSERT INTO public.study_answer_coach_requests (user_id) VALUES (v_user);
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.study_answer_coach_begin_request(INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.study_answer_coach_begin_request(INTEGER) TO authenticated;


-- >>> FILE: 20261204120000_class_11_subject_stream.sql
-- Class 11 subject combinations are optional and tenant-local.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS subject_stream TEXT;


-- >>> FILE: 20261214000000_add_missing_class11_cs_ncert_chapters.sql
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


-- >>> FILE: 20261216100000_notification_system_hardening.sql
-- ============================================================================
-- Notification system hardening
--
-- Problems fixed here:
--   1. `notifications.is_read` is a single flag per row, so a broadcast
--      (target_user_id IS NULL) was marked read for EVERY user as soon as one
--      person opened it. Read state is now tracked per recipient.
--   2. Only admins could INSERT notifications, so every notification created
--      by students/staff clients (community tags, avatar XP, moderation,
--      vacation teams, lost book reports...) silently failed under RLS.
--   3. There was no server-side guard against notification spam.
--   4. Unread counts and the inbox feed had no per-user server-side source of
--      truth, so the bell badge drifted from reality.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Per-user read receipts
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notification_reads (
  notification_id uuid NOT NULL REFERENCES public.notifications(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  read_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT notification_reads_pkey PRIMARY KEY (notification_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_notification_reads_user
  ON public.notification_reads (user_id);

ALTER TABLE public.notification_reads ENABLE ROW LEVEL SECURITY;

-- Clients only read their own receipts (the feed/count RPCs do the joining).
-- Writes go through the SECURITY DEFINER RPCs below.
REVOKE ALL ON public.notification_reads FROM anon, authenticated;
GRANT SELECT ON public.notification_reads TO authenticated;
GRANT ALL ON public.notification_reads TO service_role;

DROP POLICY IF EXISTS "Users can view own read receipts" ON public.notification_reads;
CREATE POLICY "Users can view own read receipts"
ON public.notification_reads FOR SELECT
TO authenticated
USING (user_id = auth.uid());

DROP POLICY IF EXISTS "Admins can view read receipts" ON public.notification_reads;
CREATE POLICY "Admins can view read receipts"
ON public.notification_reads FOR SELECT
TO authenticated
USING (public.get_profile_role(auth.uid()) = 'admin');

-- ----------------------------------------------------------------------------
-- 2. Insert permissions
-- ----------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON public.notifications TO authenticated;
GRANT ALL ON public.notifications TO service_role;

DROP POLICY IF EXISTS "Admins can insert notifications" ON public.notifications;

-- Staff may broadcast (target_user_id IS NULL) and target anyone.
DROP POLICY IF EXISTS "Staff can insert notifications" ON public.notifications;
CREATE POLICY "Staff can insert notifications"
ON public.notifications FOR INSERT
TO authenticated
WITH CHECK (public.is_staff_or_admin(auth.uid()));

-- Any authenticated member may send a targeted notification (including to
-- themselves), always recorded as sent by themselves. This restores community
-- tagging, moderation notices, vacation team invites and similar alerts that
-- were silently failing under the old admin-only INSERT policy.
DROP POLICY IF EXISTS "Members can send targeted notifications" ON public.notifications;
CREATE POLICY "Members can send targeted notifications"
ON public.notifications FOR INSERT
TO authenticated
WITH CHECK (sent_by = auth.uid() AND target_user_id IS NOT NULL);

-- Read state is now owned per user by notification_reads; the old blanket
-- UPDATE policy let anybody flip `is_read` on shared broadcast rows.
DROP POLICY IF EXISTS "Users can mark notifications as read" ON public.notifications;

-- ----------------------------------------------------------------------------
-- 3. Anti-spam guard for non-staff inserts
--    - normalises length and type
--    - drops exact duplicates sent within 30 seconds
--    - caps a member at 60 notifications per rolling hour
--    Skipped for service_role / database triggers (auth.uid() IS NULL).
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notifications_guard_member_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_recent integer;
BEGIN
  -- Audit every client-created row even when the caller omits sent_by
  -- (several admin screens insert notification batches without it).
  IF v_uid IS NOT NULL AND NEW.sent_by IS NULL THEN
    NEW.sent_by := v_uid;
  END IF;

  IF v_uid IS NULL OR public.is_staff_or_admin(v_uid) THEN
    RETURN NEW;
  END IF;

  -- Never let a member forge authorship or broadcast.
  NEW.sent_by := v_uid;
  IF NEW.target_user_id IS NULL THEN
    RETURN NULL;
  END IF;

  NEW.title := left(coalesce(NEW.title, ''), 160);
  NEW.message := left(coalesce(NEW.message, ''), 1000);
  NEW.is_read := false;
  IF NEW.type IS NULL OR NEW.type NOT IN ('info', 'success', 'warning', 'award', 'points') THEN
    NEW.type := 'info';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.notifications n
    WHERE n.target_user_id = NEW.target_user_id
      AND n.sent_by = v_uid
      AND n.title = NEW.title
      AND n.message = NEW.message
      AND n.created_at > now() - interval '30 seconds'
  ) THEN
    RETURN NULL;
  END IF;

  SELECT count(*) INTO v_recent
  FROM public.notifications n
  WHERE n.sent_by = v_uid
    AND n.target_user_id IS DISTINCT FROM v_uid
    AND n.created_at > now() - interval '1 hour';

  -- Silently skip instead of raising: this trigger also runs for rows created
  -- by SECURITY DEFINER flows, and aborting the transaction would break the
  -- action that produced the notification.
  IF v_recent >= 60 THEN
    RAISE WARNING 'Notification rate limit reached for user %, dropping extra notification', v_uid;
    RETURN NULL;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.notifications_guard_member_insert() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_notifications_guard_member_insert ON public.notifications;
CREATE TRIGGER trg_notifications_guard_member_insert
BEFORE INSERT ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.notifications_guard_member_insert();

-- ----------------------------------------------------------------------------
-- 4. Read-state RPCs (single source of truth for the client)
-- ----------------------------------------------------------------------------

-- Inbox feed: targeted rows plus broadcasts, with per-user read state.
-- Pagination uses a composite (created_at, id) cursor because bulk sends give
-- every row the same timestamp; a created_at-only cursor would skip rows.
DROP FUNCTION IF EXISTS public.notification_feed(integer, timestamptz, boolean);

CREATE OR REPLACE FUNCTION public.notification_feed(
  p_limit integer DEFAULT 30,
  p_before timestamptz DEFAULT NULL,
  p_before_id uuid DEFAULT NULL,
  p_only_unread boolean DEFAULT false
)
RETURNS TABLE (
  id uuid,
  title text,
  message text,
  type text,
  is_read boolean,
  created_at timestamptz,
  image_url text,
  action_link text,
  target_user_id uuid
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    n.id,
    n.title,
    n.message,
    n.type,
    (
      r.user_id IS NOT NULL
      OR (n.target_user_id IS NOT NULL AND n.is_read)
    ) AS is_read,
    n.created_at,
    n.image_url,
    n.action_link,
    n.target_user_id
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = auth.uid()
  WHERE auth.uid() IS NOT NULL
    AND (n.target_user_id = auth.uid() OR n.target_user_id IS NULL)
    AND (
      p_before IS NULL
      OR (n.created_at, n.id) < (p_before, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid))
    )
    AND (
      NOT coalesce(p_only_unread, false)
      OR (r.user_id IS NULL AND NOT (n.target_user_id IS NOT NULL AND n.is_read))
    )
  ORDER BY n.created_at DESC, n.id DESC
  LIMIT greatest(1, least(coalesce(p_limit, 30), 100))
$$;

REVOKE ALL ON FUNCTION public.notification_feed(integer, timestamptz, uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_feed(integer, timestamptz, uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_unread_count()
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT count(*)::bigint
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = auth.uid()
  WHERE auth.uid() IS NOT NULL
    AND (n.target_user_id = auth.uid() OR n.target_user_id IS NULL)
    AND r.user_id IS NULL
    AND NOT (n.target_user_id IS NOT NULL AND n.is_read)
$$;

REVOKE ALL ON FUNCTION public.notification_unread_count() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_unread_count() TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_mark_read(p_ids uuid[])
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF p_ids IS NULL OR cardinality(p_ids) = 0 THEN
    RETURN 0;
  END IF;

  INSERT INTO public.notification_reads (notification_id, user_id)
  SELECT n.id, v_uid
  FROM public.notifications n
  WHERE n.id = ANY (p_ids)
    AND (n.target_user_id = v_uid OR n.target_user_id IS NULL)
  ON CONFLICT (notification_id, user_id) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;

  -- Keep the legacy row flag meaningful for targeted notifications so older
  -- screens and the admin history keep working.
  UPDATE public.notifications n
  SET is_read = true
  WHERE n.id = ANY (p_ids)
    AND n.target_user_id = v_uid
    AND n.is_read = false;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_mark_read(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_mark_read(uuid[]) TO authenticated;

CREATE OR REPLACE FUNCTION public.notification_mark_all_read()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  INSERT INTO public.notification_reads (notification_id, user_id)
  SELECT n.id, v_uid
  FROM public.notifications n
  LEFT JOIN public.notification_reads r
    ON r.notification_id = n.id AND r.user_id = v_uid
  WHERE (n.target_user_id = v_uid OR n.target_user_id IS NULL)
    AND r.user_id IS NULL
    AND NOT (n.target_user_id IS NOT NULL AND n.is_read)
  ON CONFLICT (notification_id, user_id) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE public.notifications n
  SET is_read = true
  WHERE n.target_user_id = v_uid
    AND n.is_read = false;

  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_mark_all_read() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_mark_all_read() TO authenticated;

-- ----------------------------------------------------------------------------
-- 5. Support indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_notifications_feed
  ON public.notifications (created_at DESC, id DESC);

-- ----------------------------------------------------------------------------
-- 6. Helpers used by user facing flows
-- ----------------------------------------------------------------------------

-- Notify every librarian/admin/teacher without leaking a broadcast to students.
CREATE OR REPLACE FUNCTION public.notify_admins(
  p_title text,
  p_message text,
  p_type text DEFAULT 'warning'
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_count integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF coalesce(trim(p_title), '') = '' OR coalesce(trim(p_message), '') = '' THEN
    RAISE EXCEPTION 'Title and message are required';
  END IF;

  INSERT INTO public.notifications (title, message, type, target_user_id, sent_by)
  SELECT left(trim(p_title), 160),
         left(trim(p_message), 1000),
         CASE WHEN p_type IN ('info', 'success', 'warning', 'award', 'points') THEN p_type ELSE 'info' END,
         p.id,
         v_uid
  FROM public.profiles p
  WHERE lower(coalesce(p.role, '')) IN ('admin', 'teacher', 'staff', 'librarian', 'moderator');

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_admins(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notify_admins(text, text, text) TO authenticated;

-- Push delivery health probe for the admin notification panel. Push is sent by
-- a database trigger through pg_net, authenticated with Vault secrets; this
-- makes a silent misconfiguration visible instead of failing invisibly.
CREATE OR REPLACE FUNCTION public.notification_push_status()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, vault
AS $$
DECLARE
  v_url boolean := false;
  v_secret boolean := false;
  v_pg_net boolean := false;
  v_total bigint := 0;
  v_web bigint := 0;
BEGIN
  IF public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only admins can inspect push delivery';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets WHERE name = 'supabase_url'
  ) INTO v_url;

  SELECT EXISTS (
    SELECT 1 FROM vault.decrypted_secrets WHERE name = 'push_webhook_secret'
  ) INTO v_secret;

  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE p.proname = 'http_post'
  ) INTO v_pg_net;

  SELECT count(*) INTO v_total FROM public.push_subscriptions;
  SELECT count(*) INTO v_web
  FROM public.push_subscriptions
  WHERE subscription_object->>'type' IS DISTINCT FROM 'capacitor';

  RETURN jsonb_build_object(
    'vault_url', v_url,
    'vault_secret', v_secret,
    'pg_net', v_pg_net,
    'total_subscriptions', v_total,
    'web_subscriptions', v_web
  );
EXCEPTION
  WHEN undefined_table OR invalid_schema_name OR undefined_object THEN
    RETURN jsonb_build_object(
      'vault_url', v_url,
      'vault_secret', v_secret,
      'pg_net', v_pg_net,
      'total_subscriptions', v_total,
      'web_subscriptions', v_web
    );
END;
$$;

REVOKE ALL ON FUNCTION public.notification_push_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_push_status() TO authenticated;

-- ----------------------------------------------------------------------------
-- 8. Housekeeping: keep the table from growing without bound.
--    Called by admins from the notification panel.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.notification_purge_old(p_days integer DEFAULT 180)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_days integer := greatest(7, least(coalesce(p_days, 180), 3650));
  v_count integer := 0;
BEGIN
  IF public.get_profile_role(auth.uid()) IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only admins can purge notifications';
  END IF;

  DELETE FROM public.notifications
  WHERE created_at < now() - make_interval(days => v_days);

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.notification_purge_old(integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.notification_purge_old(integer) TO authenticated;


-- >>> FILE: 20261216110000_notifications_realtime_publication.sql
-- Realtime delivery for the notification bell.
--
-- The bell subscribes to postgres_changes on public.notifications. In some
-- tenant projects the table is missing from the supabase_realtime publication
-- (the original ADD TABLE ran before this project existed), which silently
-- disables live updates even though everything else works. This is idempotent
-- so it can be re-applied safely.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime'
  ) AND NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
END $$;


