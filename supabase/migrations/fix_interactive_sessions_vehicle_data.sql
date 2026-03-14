-- Alter interactive_diagnostic_sessions to embed vehicle data
-- This migration adds vehicle_data columns to existing interactive_diagnostic_sessions table
-- Run this AFTER removing the vehicles table foreign key reference

-- Disable RLS temporarily to allow schema changes
ALTER TABLE interactive_diagnostic_sessions DISABLE ROW LEVEL SECURITY;
ALTER TABLE decision_tree_nodes DISABLE ROW LEVEL SECURITY;

-- Add vehicle info columns to interactive_diagnostic_sessions (denormalized for direct access)
ALTER TABLE interactive_diagnostic_sessions 
  ADD COLUMN IF NOT EXISTS vin TEXT,
  ADD COLUMN IF NOT EXISTS vehicle_year INTEGER,
  ADD COLUMN IF NOT EXISTS vehicle_make TEXT,
  ADD COLUMN IF NOT EXISTS vehicle_model TEXT;

-- Add indexes for vehicle-based queries
CREATE INDEX IF NOT EXISTS idx_sessions_vin ON interactive_diagnostic_sessions(vin);
CREATE INDEX IF NOT EXISTS idx_sessions_vehicle_make_model ON interactive_diagnostic_sessions(vehicle_make, vehicle_model);

-- Drop the old vehicle_id foreign key if it exists
ALTER TABLE interactive_diagnostic_sessions 
  DROP CONSTRAINT IF EXISTS interactive_diagnostic_sessions_vehicle_id_fkey;

-- Remove the vehicle_id column if it exists
ALTER TABLE interactive_diagnostic_sessions 
  DROP COLUMN IF EXISTS vehicle_id;

-- Drop the vehicles table if it still exists
DROP TABLE IF EXISTS vehicles CASCADE;

-- Re-enable RLS with corrected policies
ALTER TABLE interactive_diagnostic_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision_tree_nodes ENABLE ROW LEVEL SECURITY;

-- Drop old policies if they exist
DROP POLICY IF EXISTS "Users can view their own sessions" ON interactive_diagnostic_sessions;
DROP POLICY IF EXISTS "Users can create sessions" ON interactive_diagnostic_sessions;
DROP POLICY IF EXISTS "Users can update their own sessions" ON interactive_diagnostic_sessions;
DROP POLICY IF EXISTS "Users can view nodes in their sessions" ON decision_tree_nodes;
DROP POLICY IF EXISTS "Users can insert nodes in their sessions" ON decision_tree_nodes;
DROP POLICY IF EXISTS "Users can update nodes in their sessions" ON decision_tree_nodes;

-- Sessions: Users can view, create, and update their own sessions
CREATE POLICY "Users can view their own sessions"
  ON interactive_diagnostic_sessions
  FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can create sessions"
  ON interactive_diagnostic_sessions
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own sessions"
  ON interactive_diagnostic_sessions
  FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Nodes: Users can access nodes only for their sessions (relaxed for testing)
CREATE POLICY "Users can view nodes in their sessions"
  ON decision_tree_nodes
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions ids
      WHERE ids.id = decision_tree_nodes.session_id AND ids.user_id = auth.uid()
    )
  );

CREATE POLICY "Users can insert nodes in their sessions"
  ON decision_tree_nodes
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions ids
      WHERE ids.id = decision_tree_nodes.session_id AND ids.user_id = auth.uid()
    )
  );

CREATE POLICY "Users can update nodes in their sessions"
  ON decision_tree_nodes
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions ids
      WHERE ids.id = decision_tree_nodes.session_id AND ids.user_id = auth.uid()
    )
  );
