# Revised Supabase Database Schema
## For Chat-Based Diagnostic System with Analytics & Feedback

---

## 🎯 What to Do Next (Quick Action Items)

### For Supabase SQL Editor:

1. **Copy & Run:** Migration script from **Section 2** (diagnostic_sessions updates)
2. **Copy & Run:** CREATE TABLE script from **Section 3** (chat_messages)
3. **Copy & Run:** CREATE TABLE script from **Section 4** (step_ratings)  
4. **Copy & Run:** CREATE TABLE script from **Section 5** (session_reviews)

**Total time:** ~1 minute ⏱️

### For Flutter App:

After database migration, update your app to use the new **5-point rating scale**:
- `'extremely_helpful'`
- `'very_helpful'`
- `'somewhat_helpful'`
- `'not_very_helpful'`
- `'not_helpful_at_all'`

---

## Executive Summary

This document outlines a revised Supabase database schema designed to support:
1. **Analytics & Tracking**: Monitor mechanic productivity, completion rates, and session metrics
2. **Chat History**: Enable users to reference and search previous diagnostic conversations
3. **Session Completion Reviews**: Store feedback on entire diagnostic sessions and individual steps

### What Changed from Previous Structure
- **NEW**: Simplified chat-first approach (removed complex stepper flow)
- **NEW**: Step-level thumbs up/down ratings
- **NEW**: Session completion reviews with 5-point feedback scale
- **NEW**: Flat chat messages table for efficient querying
- **ENHANCED**: Better tracking of which mechanics completed which diagnostics

---

## 🚀 Quick Start Migration Guide

### Order of Operations

Run these scripts **in this exact order** in your Supabase SQL Editor:

#### ✅ Step 1: Update `users` table (DONE)
You've already added the `role` column and related constraints.

#### ✅ Step 2: Update `diagnostic_sessions` table
Run the migration script from **Section 2** below. This adds:
- Session timing fields (`session_started_at`, `completed_at`, `session_duration_minutes`)
- Feedback fields (`overall_rating`, `overall_feedback`) with 5-point scale
- Vehicle details (`vehicle_engine`, `vehicle_mileage`)
- Resolution tracking (`identified_issue`, `parts_replaced`, `resolution_status`)
- Full-text search indexes

#### 🆕 Step 3: Create new tables (in order)
1. **`chat_messages`** - Section 3
2. **`step_ratings`** - Section 4  
3. **`session_reviews`** - Section 5

#### 🔒 Step 4: Enable RLS (Later)
See **Section: Row Level Security (RLS) Policies** below.

---

### ⚠️ Important Notes

- **Existing `chat_messages` JSONB column**: Your `diagnostic_sessions` table already has a `chat_messages` JSONB column. We're creating a new flat `chat_messages` **table** for better querying. Both will coexist - update your app to write to both during transition.

- **Existing `session_feedback` table**: You have an old `session_feedback` table. The new `session_reviews` table uses a different structure. You can:
  - Keep both (recommended during transition)
  - Migrate data later if needed
  - Eventually drop `session_feedback` when fully migrated

- **5-Point Rating Scale**: Make sure your Flutter app uses these exact strings:
  - `'extremely_helpful'`
  - `'very_helpful'`
  - `'somewhat_helpful'`
  - `'not_very_helpful'`
  - `'not_helpful_at_all'`

---

## 🗂️ Complete Data Inventory

### Data We're Currently Capturing (New Chat Screen)

From `/lib/screens/home_screen.dart`:
```dart
// Per Session
- List<ChatMessage> _messages         // Full conversation history
- String? _capturedVIN                 // Vehicle identification
- Vehicle? _decodedVehicle            // Year, make, model, engine
- List<String> _activeSteps           // Steps mechanic is working on
- Map<String, bool?> _stepRatings     // Step feedback: true=👍, false=👎, null=unrated

// Session Completion Data (when checkmark clicked)
- String rating                        // 'not_helpful', 'okay', 'helpful'
- String feedback                      // Optional text feedback
- Map<String, bool?> _stepRatings     // All step ratings
- List<ChatMessage> _messages         // Full conversation
- Vehicle? info                        // If available
- DateTime completedAt                 // Timestamp
```

### Existing Data Models (From `/lib/models/`)

**Core Entities:**
- ✅ `User` - Mechanic/tech info (id, email, name, role, shop_id, department)
- ✅ `Shop` - Shop info (id, name, address, status, settings)
- ✅ `Vehicle` - VIN, year, make, model, engine, mileage
- ✅ `DiagnosticSession` - Full session with steps, chat, vehicle
- ✅ `DiagnosticStep` - Individual diagnostic steps
- ✅ `ChatMessage` - Messages with type, content, timestamps, performance data
- ✅ `StepSelectionState` - Which steps are active/completed
- ✅ `SessionFeedback` - Overall session feedback
- ✅ `StepRating` - Individual step ratings
- ✅ `ConversationData` - AI interactions with metadata

**Performance Tracking:**
- Response times (ms)
- Token usage
- AI model used
- Message types (clarification, troubleshooting, etc.)

---

## 🎯 Database Schema Design

### Table Structure Overview

```
Shops (existing)
├── Users (existing, enhanced with role)
│   └── diagnostic_sessions (existing, enhanced)
│       ├── chat_messages (NEW - flat table for better querying)
│       ├── step_ratings (NEW - thumbs up/down on steps)
│       └── session_reviews (NEW - overall session feedback)
└── invite_codes, invite_code_usage, conversation_data (existing legacy tables)
```

---

## 📋 Detailed Table Schemas

### 1. `users` Table (Enhanced)
**Purpose**: Track mechanics and their productivity

```sql
-- Migration Script for Existing Users Table
-- This safely adds missing columns without recreating the table

-- Add role column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'role') THEN
    ALTER TABLE public.users ADD COLUMN role TEXT NOT NULL DEFAULT 'technician';
  END IF;
END $$;

-- Add role constraint if missing
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'users_role_check' AND table_name = 'users'
  ) THEN
    ALTER TABLE public.users ADD CONSTRAINT users_role_check 
      CHECK (role = ANY(ARRAY['admin'::text, 'manager'::text, 'technician'::text]));
  END IF;
END $$;

-- Add department column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'department') THEN
    ALTER TABLE public.users ADD COLUMN department TEXT NULL;
  END IF;
END $$;

-- Add permissions column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'permissions') THEN
    ALTER TABLE public.users ADD COLUMN permissions JSONB NULL DEFAULT '[]'::jsonb;
  END IF;
END $$;

-- Add settings column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'settings') THEN
    ALTER TABLE public.users ADD COLUMN settings JSONB NULL DEFAULT '{}'::jsonb;
  END IF;
END $$;

-- Add profile_image_url column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'profile_image_url') THEN
    ALTER TABLE public.users ADD COLUMN profile_image_url TEXT NULL;
  END IF;
END $$;

-- Add is_active column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'is_active') THEN
    ALTER TABLE public.users ADD COLUMN is_active BOOLEAN NULL DEFAULT true;
  END IF;
END $$;

-- Add last_login_at column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'last_login_at') THEN
    ALTER TABLE public.users ADD COLUMN last_login_at TIMESTAMPTZ NULL;
  END IF;
END $$;

-- Add updated_at column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'updated_at') THEN
    ALTER TABLE public.users ADD COLUMN updated_at TIMESTAMPTZ NULL DEFAULT NOW();
  END IF;
END $$;

-- Ensure foreign key to shops exists (run this only if shops table exists)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'users_shop_id_fkey' AND table_name = 'users'
  ) THEN
    -- Only add if shops table exists
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'shops') THEN
      ALTER TABLE public.users ADD CONSTRAINT users_shop_id_fkey 
        FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE CASCADE;
    END IF;
  END IF;
END $$;

-- Ensure foreign key to auth.users exists
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'users_id_fkey' AND table_name = 'users'
  ) THEN
    ALTER TABLE public.users ADD CONSTRAINT users_id_fkey 
      FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
  END IF;
END $$;

-- Add indexes
CREATE INDEX IF NOT EXISTS idx_users_shop_id ON public.users USING btree (shop_id);
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users USING btree (email);
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users USING btree (role);

-- Add trigger if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger WHERE tgname = 'update_users_updated_at' AND tgrelid = 'public.users'::regclass
  ) THEN
    CREATE TRIGGER update_users_updated_at 
    BEFORE UPDATE ON public.users 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();
  END IF;
END $$;
```

**Key Points:**
- `id` directly references `auth.users(id)` (no separate auth_user_id column needed)
- Includes `permissions` JSONB for flexible permission management
- Includes `settings` JSONB for user preferences
- Has automatic `updated_at` trigger
- Email is indexed for fast lookups

---

### 2. `diagnostic_sessions` Table (Existing - Needs Updates)
**Purpose**: Store complete diagnostic sessions with chat history

**Current Structure:** ✅ Already exists with: `id`, `vin`, `vehicle_year`, `vehicle_make`, `vehicle_model`, `dtc_codes` (JSONB), `symptoms`, `steps_data` (JSONB), `final_notes`, `status`, `created_at`, `updated_at`, `shop_id`, `user_id`, `chat_messages` (JSONB), `active_step_id`

**Migration Script - Add Missing Columns:**
```sql
-- Add vehicle_engine column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'vehicle_engine') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN vehicle_engine TEXT NULL;
  END IF;
END $$;

-- Add vehicle_mileage column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'vehicle_mileage') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN vehicle_mileage INTEGER NULL;
  END IF;
END $$;

-- Add session_started_at column if missing (for accurate duration tracking)
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'session_started_at') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN session_started_at TIMESTAMPTZ NULL DEFAULT NOW();
  END IF;
END $$;

-- Add completed_at column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'completed_at') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN completed_at TIMESTAMPTZ NULL;
  END IF;
END $$;

-- Add session_duration_minutes column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'session_duration_minutes') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN session_duration_minutes DECIMAL(10,2) NULL;
  END IF;
END $$;

-- Add overall_rating column if missing (now using 5-point scale)
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'overall_rating') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN overall_rating TEXT NULL;
  END IF;
END $$;

-- Add rating constraint for 5-point scale
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'diagnostic_sessions_overall_rating_check' AND table_name = 'diagnostic_sessions'
  ) THEN
    ALTER TABLE public.diagnostic_sessions ADD CONSTRAINT diagnostic_sessions_overall_rating_check 
      CHECK (overall_rating IN ('not_helpful_at_all', 'not_very_helpful', 'somewhat_helpful', 'very_helpful', 'extremely_helpful'));
  END IF;
END $$;

-- Add overall_feedback column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'overall_feedback') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN overall_feedback TEXT NULL;
  END IF;
END $$;

-- Add identified_issue column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'identified_issue') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN identified_issue TEXT NULL;
  END IF;
END $$;

-- Add parts_replaced column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'parts_replaced') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN parts_replaced TEXT[] NULL;
  END IF;
END $$;

-- Add resolution_status column if missing
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                 WHERE table_schema = 'public' AND table_name = 'diagnostic_sessions' AND column_name = 'resolution_status') THEN
    ALTER TABLE public.diagnostic_sessions ADD COLUMN resolution_status TEXT NULL;
  END IF;
END $$;

-- Add resolution_status constraint
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints 
    WHERE constraint_name = 'diagnostic_sessions_resolution_status_check' AND table_name = 'diagnostic_sessions'
  ) THEN
    ALTER TABLE public.diagnostic_sessions ADD CONSTRAINT diagnostic_sessions_resolution_status_check 
      CHECK (resolution_status IN ('resolved', 'needs_more_work', 'referred_out'));
  END IF;
END $$;

-- Convert dtc_codes from JSONB to TEXT[] if needed (optional - only if you want consistency)
-- Note: This will require data migration if dtc_codes already has data
-- SKIP THIS IF YOU WANT TO KEEP JSONB FORMAT

-- Add new indexes
CREATE INDEX IF NOT EXISTS idx_sessions_vin ON public.diagnostic_sessions(vin);
CREATE INDEX IF NOT EXISTS idx_sessions_vehicle_make_model ON public.diagnostic_sessions(vehicle_make, vehicle_model);
CREATE INDEX IF NOT EXISTS idx_sessions_completed_at ON public.diagnostic_sessions(completed_at DESC);

-- Full-text search indexes
CREATE INDEX IF NOT EXISTS idx_sessions_symptoms_search ON public.diagnostic_sessions 
  USING GIN(to_tsvector('english', COALESCE(symptoms, '')));
  
CREATE INDEX IF NOT EXISTS idx_sessions_issue_search ON public.diagnostic_sessions 
  USING GIN(to_tsvector('english', COALESCE(identified_issue, '')));
```

**Key Changes:**
- Added denormalized vehicle fields (`vehicle_engine`, `vehicle_mileage`) for faster queries
- Added session timing fields (`session_started_at`, `completed_at`, `session_duration_minutes`)
- Changed to 5-point rating scale: `extremely_helpful` → `not_helpful_at_all`
- Added `identified_issue` and `parts_replaced` for RAG learning
- Added full-text search indexes for symptoms and issues

**Note:** Your existing `chat_messages` JSONB column stores the full chat. We'll create a separate flat `chat_messages` table for better querying and RAG, but keep the JSONB for backward compatibility.

---

### 3. `chat_messages` Table (NEW - Flat Structure)
**Purpose**: Store all chat messages for history and RAG

```sql
CREATE TABLE IF NOT EXISTS chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Session Association
  session_id UUID NOT NULL REFERENCES diagnostic_sessions(id) ON DELETE CASCADE,
  
  -- Message Content
  content TEXT NOT NULL,
  is_user BOOLEAN NOT NULL, -- true = mechanic, false = AI
  
  -- Message Type & Context
  message_type TEXT NOT NULL DEFAULT 'text' CHECK (
    message_type IN ('text', 'step_reference', 'clarification', 
                     'alternative', 'troubleshooting', 'system_message')
  ),
  referenced_step_id TEXT, -- If message references a specific step
  
  -- Performance Tracking (for AI responses)
  tokens_used INTEGER,
  response_time_ms INTEGER,
  model_used TEXT, -- e.g., 'gpt-4o'
  
  -- Additional Context (JSONB for flexibility)
  metadata JSONB, -- Can store: active_steps, vehicle_context, etc.
  
  -- Timestamp
  timestamp TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_session_id ON chat_messages(session_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_timestamp ON chat_messages(timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_chat_messages_is_user ON chat_messages(is_user);

-- Full-text search on message content for RAG retrieval
CREATE INDEX IF NOT EXISTS idx_chat_messages_content_search ON chat_messages 
  USING GIN(to_tsvector('english', content));

-- Index for finding similar conversations (will be used by RAG)
CREATE INDEX IF NOT EXISTS idx_chat_messages_session_and_type ON chat_messages(session_id, message_type);
```

**Why This Structure:**
- Flat table for simple queries and pagination
- Full-text search enables finding similar past conversations
- Metadata field allows storing context without schema changes
- Performance metrics help identify slow responses

---

### 4. `step_ratings` Table (NEW - Simple Thumbs System)
**Purpose**: Store mechanic feedback on individual diagnostic steps

```sql
CREATE TABLE IF NOT EXISTS step_ratings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Association
  session_id UUID NOT NULL REFERENCES diagnostic_sessions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  
  -- Step Identification
  step_text TEXT NOT NULL, -- Full step text as shown to user
  step_index INTEGER, -- Position in diagnostic sequence
  
  -- Rating (Simple Thumbs)
  rating BOOLEAN, -- true = thumbs up, false = thumbs down, NULL = not rated
  
  -- Timestamp
  rated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Prevent duplicate ratings
  UNIQUE(session_id, step_text)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_step_ratings_session_id ON step_ratings(session_id);
CREATE INDEX IF NOT EXISTS idx_step_ratings_user_id ON step_ratings(user_id);
CREATE INDEX IF NOT EXISTS idx_step_ratings_rating ON step_ratings(rating) WHERE rating IS NOT NULL;

-- Index for finding highly-rated steps (for RAG)
CREATE INDEX IF NOT EXISTS idx_step_ratings_step_text ON step_ratings(step_text) WHERE rating = true;
```

**Why This Structure:**
- Simple boolean rating (no complex 5-star system)
- Step text stored directly for easier querying
- Can aggregate to find most helpful steps across all sessions
- Used by RAG to recommend steps that worked well in past

---

### 5. `session_reviews` Table (NEW - Overall Session Feedback)
**Purpose**: Store completion reviews when mechanic clicks checkmark

```sql
CREATE TABLE IF NOT EXISTS session_reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Association
  session_id UUID NOT NULL REFERENCES diagnostic_sessions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  
  -- Overall Rating (5-point scale matching UI)
  rating TEXT NOT NULL CHECK (rating IN (
    'not_helpful_at_all', 
    'not_very_helpful', 
    'somewhat_helpful', 
    'very_helpful', 
    'extremely_helpful'
  )),
  
  -- Feedback Text
  feedback TEXT,
  
  -- Summary Stats (captured at review time)
  total_messages INTEGER NOT NULL,
  total_steps_rated INTEGER NOT NULL,
  thumbs_up_count INTEGER DEFAULT 0,
  thumbs_down_count INTEGER DEFAULT 0,
  
  -- Timestamp
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Ensure one review per session
  UNIQUE(session_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_session_reviews_session_id ON session_reviews(session_id);
CREATE INDEX IF NOT EXISTS idx_session_reviews_user_id ON session_reviews(user_id);
CREATE INDEX IF NOT EXISTS idx_session_reviews_rating ON session_reviews(rating);
CREATE INDEX IF NOT EXISTS idx_session_reviews_created_at ON session_reviews(created_at DESC);
```

**Why This Structure:**
- Captures overall session satisfaction with 5-point scale matching UI
- Stores summary stats for quick dashboard queries
- One review per session (enforced by UNIQUE constraint)
- Feedback text available for qualitative analysis

**Gaps Filled:**
- Added `total_messages` to track conversation length
- Added thumbs up/down counts for quick metrics
- Uses 5-point scale: "Extremely Helpful" → "Not Helpful At All"

---

### 6. `shops` Table (✅ Existing, No Changes Needed)

**Current Structure:** Already exists and is good to go! Includes:
- Shop details (name, address, city, state, zip, country)
- Contact info (phone, email, website)
- Status tracking (active, inactive, suspended, pending)
- Settings JSONB
- Invite code tracking
- All necessary indexes and triggers

**No migration needed** - your existing `shops` table is already properly structured.

---

### 7. Other Existing Tables (No Changes Needed)

**`invite_codes`** ✅ - Invite code management for shop onboarding
**`invite_code_usage`** ✅ - Tracking of invite code usage
**`conversation_data`** ✅ - Legacy AI interaction tracking (keep for now, consider migrating to `chat_messages` later)
**`session_feedback`** ✅ - Legacy feedback system (keep for now, new system uses `session_reviews`)

---

### 📊 Table Summary

| Table | Status | Action Required |
|-------|--------|-----------------|
| `shops` | ✅ Exists | None |
| `users` | ✅ Updated | Already done (added `role`) |
| `diagnostic_sessions` | 🔄 Needs update | Run migration script |
| `invite_codes` | ✅ Exists | None |
| `invite_code_usage` | ✅ Exists | None |
| `conversation_data` | ✅ Exists (legacy) | Keep for now |
| `session_feedback` | ✅ Exists (legacy) | Keep for now |
| `chat_messages` | 🆕 New | Create |
| `step_ratings` | 🆕 New | Create |
| `session_reviews` | 🆕 New | Create |

---

## 🔄 Row Level Security (RLS) Policies

### Users Table
```sql
-- Users can read their own data
CREATE POLICY "Users can view own profile"
  ON users FOR SELECT
  USING (auth.uid() = id);

-- Users can update their own profile
CREATE POLICY "Users can update own profile"
  ON users FOR UPDATE
  USING (auth.uid() = id);

-- Managers and admins can view users in their shop
CREATE POLICY "Managers can view shop users"
  ON users FOR SELECT
  USING (
    shop_id IN (
      SELECT shop_id FROM users 
      WHERE id = auth.uid() 
      AND role IN ('admin', 'manager')
    )
  );
```

### Diagnostic Sessions Table
```sql
-- Users can create their own sessions
CREATE POLICY "Users can create own sessions"
  ON diagnostic_sessions FOR INSERT
  WITH CHECK (
    user_id IN (SELECT id FROM users WHERE id = auth.uid())
  );

-- Users can view and update their own sessions
CREATE POLICY "Users can manage own sessions"
  ON diagnostic_sessions FOR ALL
  USING (
    user_id IN (SELECT id FROM users WHERE id = auth.uid())
  );

-- Users can view sessions from their shop
CREATE POLICY "Users can view shop sessions"
  ON diagnostic_sessions FOR SELECT
  USING (
    shop_id IN (
      SELECT shop_id FROM users WHERE id = auth.uid()
    )
  );
```

### Chat Messages, Step Ratings, Session Reviews
```sql
-- All inherit from diagnostic_sessions via foreign key
-- Users can access if they can access the parent session

CREATE POLICY "Users can manage own session chat"
  ON chat_messages FOR ALL
  USING (
    session_id IN (
      SELECT id FROM diagnostic_sessions 
      WHERE user_id IN (SELECT id FROM users WHERE id = auth.uid())
    )
  );

-- Same pattern for step_ratings and session_reviews
```

---

## 📊 Analytics Queries

### 1. Mechanic Productivity Dashboard

```sql
-- Get mechanic stats for a time period
SELECT 
  u.id,
  u.first_name || ' ' || u.last_name as mechanic_name,
  COUNT(DISTINCT ds.id) as total_sessions,
  COUNT(DISTINCT CASE WHEN ds.status = 'completed' THEN ds.id END) as completed_sessions,
  ROUND(AVG(ds.session_duration_minutes), 2) as avg_session_minutes,
  ROUND(
    COUNT(DISTINCT CASE WHEN ds.status = 'completed' THEN ds.id END)::DECIMAL 
    / NULLIF(COUNT(DISTINCT ds.id), 0) * 100, 
    2
  ) as completion_rate_pct,
  COUNT(DISTINCT CASE 
    WHEN sr.rating = 'helpful' THEN sr.id 
  END) as positive_reviews
FROM users u
LEFT JOIN diagnostic_sessions ds ON ds.user_id = u.id
LEFT JOIN session_reviews sr ON sr.session_id = ds.id
WHERE u.role = 'technician'
  AND ds.created_at >= NOW() - INTERVAL '30 days'
GROUP BY u.id, u.first_name, u.last_name
ORDER BY completed_sessions DESC;
```

### 2. Shop Performance Overview

```sql
-- Get shop-wide statistics
SELECT 
  s.name as shop_name,
  COUNT(DISTINCT ds.id) as total_sessions,
  COUNT(DISTINCT ds.user_id) as active_mechanics,
  ROUND(AVG(ds.session_duration_minutes), 2) as avg_diagnostic_time,
  COUNT(DISTINCT CASE 
    WHEN sr.rating = 'helpful' THEN ds.id 
  END) as positive_feedback_count,
  ROUND(
    COUNT(DISTINCT CASE WHEN sr.rating = 'helpful' THEN ds.id END)::DECIMAL 
    / NULLIF(COUNT(DISTINCT ds.id), 0) * 100,
    2
  ) as satisfaction_rate_pct
FROM shops s
LEFT JOIN diagnostic_sessions ds ON ds.shop_id = s.id
LEFT JOIN session_reviews sr ON sr.session_id = ds.id
WHERE ds.created_at >= NOW() - INTERVAL '30 days'
GROUP BY s.id, s.name;
```

### 3. Most Helpful Diagnostic Steps

```sql
-- Find steps with highest success rate
SELECT 
  step_text,
  COUNT(*) as times_used,
  COUNT(CASE WHEN rating = true THEN 1 END) as thumbs_up,
  COUNT(CASE WHEN rating = false THEN 1 END) as thumbs_down,
  ROUND(
    COUNT(CASE WHEN rating = true THEN 1 END)::DECIMAL 
    / NULLIF(COUNT(*), 0) * 100,
    2
  ) as success_rate_pct
FROM step_ratings
WHERE rating IS NOT NULL
GROUP BY step_text
HAVING COUNT(*) >= 5 -- At least 5 uses
ORDER BY success_rate_pct DESC, times_used DESC
LIMIT 20;
```

### 4. Common Vehicle Issues

```sql
-- Most diagnosed vehicles and their common issues
SELECT 
  vehicle_make,
  vehicle_model,
  vehicle_year,
  COUNT(*) as diagnosis_count,
  array_agg(DISTINCT unnest(dtc_codes)) as common_dtc_codes,
  MODE() WITHIN GROUP (ORDER BY identified_issue) as most_common_issue
FROM diagnostic_sessions
WHERE status = 'completed'
  AND identified_issue IS NOT NULL
  AND created_at >= NOW() - INTERVAL '90 days'
GROUP BY vehicle_make, vehicle_model, vehicle_year
HAVING COUNT(*) >= 3
ORDER BY diagnosis_count DESC
LIMIT 20;
```

---

## 🔍 Chat History & Search

### 1. Search Past Conversations

```sql
CREATE OR REPLACE FUNCTION search_chat_history(
  search_query TEXT,
  user_id_filter UUID DEFAULT NULL,
  from_date TIMESTAMPTZ DEFAULT NOW() - INTERVAL '6 months'
)
RETURNS TABLE (
  session_id UUID,
  vehicle_info TEXT,
  message_snippet TEXT,
  message_count INT,
  session_date TIMESTAMPTZ,
  rank REAL
) AS $$
BEGIN
  RETURN QUERY
  SELECT DISTINCT ON (ds.id)
    ds.id as session_id,
    CONCAT(ds.vehicle_year, ' ', ds.vehicle_make, ' ', ds.vehicle_model) as vehicle_info,
    LEFT(cm.content, 200) as message_snippet,
    (SELECT COUNT(*) FROM chat_messages WHERE session_id = ds.id) as message_count,
    ds.created_at as session_date,
    ts_rank(
      to_tsvector('english', cm.content),
      plainto_tsquery('english', search_query)
    ) as rank
  FROM diagnostic_sessions ds
  INNER JOIN chat_messages cm ON cm.session_id = ds.id
  WHERE to_tsvector('english', cm.content) @@ plainto_tsquery('english', search_query)
    AND (user_id_filter IS NULL OR ds.user_id = user_id_filter)
    AND ds.created_at >= from_date
  ORDER BY ds.id, rank DESC;
END;
$$ LANGUAGE plpgsql;
```

### 2. Get Full Session History

```sql
-- Get complete session with all messages
SELECT 
  ds.*,
  json_agg(
    json_build_object(
      'id', cm.id,
      'content', cm.content,
      'is_user', cm.is_user,
      'timestamp', cm.timestamp,
      'type', cm.message_type
    ) ORDER BY cm.timestamp
  ) as messages,
  sr.rating as overall_rating,
  sr.feedback as overall_feedback
FROM diagnostic_sessions ds
LEFT JOIN chat_messages cm ON cm.session_id = ds.id
LEFT JOIN session_reviews sr ON sr.session_id = ds.id
WHERE ds.id = $1
GROUP BY ds.id, sr.rating, sr.feedback;
```

---

## 🚀 Detailed Migration Steps

### ✅ Already Done
- `users` table updated with `role` column
- `shops` table exists and is properly structured
- `diagnostic_sessions` table exists (needs column additions)

### 🔄 Next: Update Existing Tables

#### A. Extend `diagnostic_sessions`
Copy and run the entire migration script from **Section 2** above. It safely adds:
- Vehicle tracking fields
- Session timing and duration
- Completion and rating fields
- RAG-ready fields (identified_issue, parts_replaced)
- All necessary indexes

**Estimated time:** ~30 seconds

#### B. Create New Tables (in order)

**1. Create `chat_messages` table**
```sql
-- Copy full script from Section 3
```
**Why:** Flat structure for efficient querying and full-text search on conversations.

**2. Create `step_ratings` table**
```sql
-- Copy full script from Section 4
```
**Why:** Track thumbs up/down on individual steps.

**3. Create `session_reviews` table**
```sql
-- Copy full script from Section 5
```
**Why:** Store overall session completion reviews with 5-point scale.

**Estimated time:** ~1 minute

### 🔒 Later: Enable RLS Policies

When you're ready for production security:

```sql
-- Enable RLS on all tables
ALTER TABLE diagnostic_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE step_ratings ENABLE ROW LEVEL SECURITY;
ALTER TABLE session_reviews ENABLE ROW LEVEL SECURITY;

-- Then create policies from RLS section above
```

---

## 💡 Gaps I Filled

### 1. **Session Duration Tracking**
**Gap**: No way to measure how long diagnostics take
**Solution**: Added `session_duration_minutes` field, calculated when session completed

### 2. **Resolution Tracking**
**Gap**: No tracking if issue was actually fixed
**Solution**: Added `resolution_status` and `identified_issue` fields

### 3. **Parts Tracking**
**Gap**: No record of what parts were replaced
**Solution**: Added `parts_replaced` array for learning patterns

### 4. **Mechanic Productivity Metrics**
**Gap**: No built-in analytics for mechanic performance
**Solution**: Session-level tracking enables mechanic productivity analytics

### 5. **Vehicle-Specific Search**
**Gap**: Difficult to find diagnostics for similar vehicles
**Solution**: Denormalized vehicle fields with composite indexes

### 6. **Full-Text Search**
**Gap**: Can't easily search conversations or issues
**Solution**: Added GIN indexes with `to_tsvector` for fast text search

### 7. **Session Completion Feedback**
**Gap**: No overall session feedback mechanism
**Solution**: Created `session_reviews` table with 5-point rating scale and feedback

---

## 🎯 Next Steps

### Immediate (This Week)
1. ✅ Review this schema with team
2. ✅ Run migration scripts to extend current tables
3. ✅ Create new tables (chat_messages, step_ratings, session_reviews)
4. Update Flutter app to store session data in new structure

### Short Term (This Month)
1. Connect session completion review to Supabase storage
2. Store step ratings in database
3. Store chat messages in flat table structure
4. Create analytics dashboard (read-only queries)

### Medium Term (Next Quarter)
1. Set up RLS policies for production security
2. Implement chat history search
3. Build shop-level performance dashboards
4. Add session export functionality

### Long Term (Future)
1. AI learning from past diagnostics (RAG)
2. Shop comparison analytics
3. Parts ordering integration
4. Predictive maintenance features

---

## 📝 Implementation Checklist

### Database Setup
- [x] Run migration to extend `diagnostic_sessions` table
- [x] Create `chat_messages` table
- [x] Create `step_ratings` table
- [x] Create `session_reviews` table
- [ ] Set up RLS policies (later, for production)
- [ ] Test with sample data

### Flutter App Updates
- [ ] Update `DiagnosticSession` model to include new fields
- [ ] Create `ChatMessage` storage logic (write to both JSONB and table)
- [ ] Create `StepRating` storage logic
- [ ] Create `SessionReview` storage logic
- [ ] Implement session duration tracking (capture start time)
- [ ] Store vehicle engine and mileage if available
- [ ] Test Supabase insert/update operations

### Analytics Dashboard
- [ ] Create mechanic productivity view
- [ ] Create shop performance view
- [ ] Create top diagnostic steps view
- [ ] Create vehicle issue trends view
- [ ] Add export functionality

---

## 🔗 Related Files to Update

### Models (`/lib/models/`)
- ✅ `diagnostic_session.dart` - Add new fields
- ✅ `chat_message.dart` - Already good
- ⚠️ `step_rating.dart` - Simplify to match new boolean system
- ✅ `session_feedback.dart` - Rename to match `session_reviews`
- ⚠️ `user.dart` - Add analytics fields
- ✅ `vehicle.dart` - Already good

### Services (`/lib/services/`)
- ⚠️ `database_service.dart` - Add new table operations (chat_messages, step_ratings, session_reviews)
- ⚠️ `supabase_service.dart` - Add session completion storage methods
- ⚠️ Create `analytics_service.dart` - New service for analytics queries

### Screens (`/lib/screens/`)
- ⚠️ `chat_screen.dart` - Session review already implemented (connect to Supabase storage)
- ⚠️ Create `analytics_dashboard_screen.dart` - For viewing shop/mechanic metrics
- ⚠️ Enhance `session_history_screen.dart` - Add full chat history view

---

## 💭 Final Notes

This schema is designed to be **production-ready** and **scalable**. Key design principles:

1. **Denormalization Where Needed**: Vehicle info duplicated for query performance
2. **JSONB for Flexibility**: Diagnostic steps, metadata stored as JSONB for schema evolution
3. **Comprehensive Indexing**: Every common query path is indexed
4. **Analytics-Ready**: Summary fields and aggregation-friendly structure
5. **Privacy-Conscious**: RLS policies ensure data isolation between shops (when enabled)
6. **Future-Proof**: Metadata fields and JSONB allow adding features without migrations
7. **Backward Compatible**: Keeps existing JSONB `chat_messages` column while adding flat table

The structure supports your main goals:
- ✅ **Tracking**: Session metrics + mechanic productivity analytics
- ✅ **History**: Flat `chat_messages` table + full-text search
- ✅ **Feedback**: Granular step ratings + overall session reviews with 5-point scale
- 🔮 **Future**: Foundation ready for AI learning (RAG) when needed

Ready to implement! 🚀

