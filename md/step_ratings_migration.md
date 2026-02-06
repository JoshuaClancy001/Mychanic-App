# Step Ratings Table Migration

## SQL Migration for Supabase

Run this SQL in your Supabase SQL editor to create the `step_ratings` table:

```sql
-- Create step_ratings table
CREATE TABLE IF NOT EXISTS step_ratings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  session_id UUID NOT NULL REFERENCES diagnostic_sessions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  step_text TEXT NOT NULL,
  step_index INTEGER NOT NULL,
  rating TEXT CHECK (rating IN ('solved', 'not_applicable', 'not_helpful')) NULL,
  is_working BOOLEAN DEFAULT FALSE,
  rated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_step_ratings_session_id ON step_ratings(session_id);
CREATE INDEX IF NOT EXISTS idx_step_ratings_user_id ON step_ratings(user_id);
CREATE INDEX IF NOT EXISTS idx_step_ratings_step_index ON step_ratings(step_index);

-- Create composite index for efficient queries
CREATE INDEX IF NOT EXISTS idx_step_ratings_session_user ON step_ratings(session_id, user_id);

-- Enable Row Level Security
ALTER TABLE step_ratings ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
CREATE POLICY "Users can view their own step ratings" ON step_ratings
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own step ratings" ON step_ratings
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own step ratings" ON step_ratings
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own step ratings" ON step_ratings
  FOR DELETE USING (auth.uid() = user_id);

-- Create updated_at trigger
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_step_ratings_updated_at 
  BEFORE UPDATE ON step_ratings 
  FOR EACH ROW 
  EXECUTE FUNCTION update_updated_at_column();
```

## Verification

After running the migration, verify the table exists:

```sql
-- Check if table exists
SELECT table_name, column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'step_ratings' 
ORDER BY ordinal_position;

-- Check RLS policies
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual 
FROM pg_policies 
WHERE tablename = 'step_ratings';
```

## Notes

- The table uses `upsert` operations, so duplicate ratings for the same step will be updated
- RLS ensures users can only access their own step ratings
- The `rating` field is constrained to valid values
- Cascade delete ensures ratings are removed when sessions are deleted

