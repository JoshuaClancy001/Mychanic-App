# Session Title Feature - Supabase Schema Update

## Overview
Adding dynamic session titles to the chat interface, formatted as "VIN: Summary (symptoms)" or "Summary (symptoms)" based on availability.

## ⚠️ IMPORTANT: This migration is REQUIRED
Until you run this SQL in Supabase, you will see "Cloud sync failed" errors and new sessions won't sync properly.

## Local SQLite Migration
✅ **COMPLETED** - Local database automatically migrated to version 6 with title column.

## Supabase Migration (ACTION REQUIRED)

### 1. Add title column to diagnostic_sessions table

```sql
-- Add title column to diagnostic_sessions table
ALTER TABLE public.diagnostic_sessions
ADD COLUMN IF NOT EXISTS title TEXT;

-- Add index for better query performance on title searches
CREATE INDEX IF NOT EXISTS idx_diagnostic_sessions_title 
ON public.diagnostic_sessions (title);

-- Add comment explaining the field
COMMENT ON COLUMN public.diagnostic_sessions.title IS 'Session title generated from VIN and symptoms (format: "VIN: Summary" or "Summary")';
```

### 2. Backfill existing sessions with titles (Optional)

```sql
-- Generate titles for existing sessions based on VIN and symptoms
-- Format: "VIN: Summary" if VIN exists, otherwise just "Summary"
UPDATE public.diagnostic_sessions
SET title = CASE
    WHEN vin IS NOT NULL AND vin != '' AND symptoms IS NOT NULL AND symptoms != '' THEN
        vin || ': ' || LEFT(symptoms, 50) || CASE WHEN LENGTH(symptoms) > 50 THEN '...' ELSE '' END
    WHEN symptoms IS NOT NULL AND symptoms != '' THEN
        LEFT(symptoms, 50) || CASE WHEN LENGTH(symptoms) > 50 THEN '...' ELSE '' END
    ELSE
        'Diagnostic Session'
END
WHERE title IS NULL;
```

### 3. Verify migration

```sql
-- Check that all sessions have titles
SELECT 
    id,
    title,
    vin,
    LEFT(symptoms, 30) as symptoms_preview
FROM public.diagnostic_sessions
WHERE title IS NULL
LIMIT 10;

-- Should return 0 rows if backfill was successful
```

## Implementation Details

### Title Generation Logic (Dart)

```dart
String _generateSessionTitle({String? vin, String? symptoms}) {
  if (symptoms == null || symptoms.isEmpty) {
    return 'New Diagnostic Session';
  }
  
  // Create a summary from first few words of symptoms
  final words = symptoms.trim().split(RegExp(r'\s+'));
  final maxWords = 6;
  final summary = words.take(maxWords).join(' ');
  final summaryWithEllipsis = words.length > maxWords ? '$summary...' : summary;
  
  // Format: "VIN: Summary" or just "Summary"
  if (vin != null && vin.isNotEmpty) {
    return '$vin: $summaryWithEllipsis';
  } else {
    return summaryWithEllipsis;
  }
}
```

### UI Animation

- **New sessions**: Title animates character-by-character (ChatGPT style) when first created
- **Existing sessions**: Title displays immediately without animation when loaded
- **Typing speed**: 30ms per character (fast, professional)
- **Widget**: Custom `TypingTextAnimation` with `StaticText` fallback

## Testing Checklist

- [ ] Run migration SQL in Supabase SQL editor
- [ ] Verify title column exists in diagnostic_sessions table
- [ ] Test new chat session creates title with typing animation
- [ ] Test loading existing session displays title without animation
- [ ] Test title with VIN displays as "VIN: Summary"
- [ ] Test title without VIN displays as "Summary"
- [ ] Verify titles are stored in Supabase
- [ ] Check session history screen displays titles correctly
- [ ] Test title updates when VIN is added after initial message

## Rollback Plan

If issues arise, remove the title column:

```sql
-- Remove title column
ALTER TABLE public.diagnostic_sessions
DROP COLUMN IF EXISTS title;

-- Remove index
DROP INDEX IF EXISTS idx_diagnostic_sessions_title;
```

## Notes

- Title field is optional (nullable) for backward compatibility
- Existing sessions will show "Mychanic" if title is not available
- Title generation happens automatically when symptoms are entered
- Maximum recommended title length: ~60 characters (enforced in UI)

