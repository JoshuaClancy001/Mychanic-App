# Add step_ratings JSONB Column to diagnostic_sessions

## SQL Migration for Supabase

Run this SQL in your Supabase SQL editor to add the `step_ratings` JSONB column:

```sql
-- Add step_ratings JSONB column to diagnostic_sessions table
ALTER TABLE diagnostic_sessions 
ADD COLUMN IF NOT EXISTS step_ratings JSONB DEFAULT '{}';

-- Create index for efficient JSONB queries
CREATE INDEX IF NOT EXISTS idx_diagnostic_sessions_step_ratings 
ON diagnostic_sessions USING GIN (step_ratings);

-- Add comment for documentation
COMMENT ON COLUMN diagnostic_sessions.step_ratings IS 'JSONB object storing step ratings and working status. Format: {"0_Step Text": {"step_text": "...", "step_index": 0, "rating": "solved", "is_working": true, "rated_at": "..."}}';
```

## Verification

After running the migration, verify the column exists:

```sql
-- Check if column exists
SELECT column_name, data_type, is_nullable, column_default 
FROM information_schema.columns 
WHERE table_name = 'diagnostic_sessions' 
AND column_name = 'step_ratings';

-- Check index exists
SELECT indexname, indexdef 
FROM pg_indexes 
WHERE tablename = 'diagnostic_sessions' 
AND indexname = 'idx_diagnostic_sessions_step_ratings';
```

## Data Structure

The `step_ratings` JSONB column will store data in this format:

```json
{
  "0_Visual Inspection of Brake Components": {
    "step_text": "Visual Inspection of Brake Components",
    "step_index": 0,
    "rating": "solved",
    "is_working": true,
    "rated_at": "2025-01-27T10:30:00Z"
  },
  "1_Rotor Surface Inspection": {
    "step_text": "Rotor Surface Inspection", 
    "step_index": 1,
    "rating": "not_applicable",
    "is_working": false,
    "rated_at": "2025-01-27T10:35:00Z"
  }
}
```

## Benefits

- ✅ **Single table**: All session data in one place
- ✅ **Atomic updates**: Step ratings updated with session
- ✅ **Efficient queries**: JSONB with GIN index
- ✅ **Flexible schema**: Easy to add new rating fields
- ✅ **No joins needed**: Faster data loading

