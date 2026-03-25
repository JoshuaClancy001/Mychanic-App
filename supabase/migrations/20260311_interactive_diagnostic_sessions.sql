-- ============================================================================
-- INTERACTIVE DIAGNOSTIC SESSIONS - DECISION TREE STORAGE
-- Date: 2026-03-11
-- Purpose: Store diagnostic decision tree sessions with embedded vehicle data
-- ============================================================================

-- ============================================================================
-- TABLE: interactive_diagnostic_sessions
-- Root session metadata for interactive diagnostic flows
-- Vehicle information is now embedded directly to avoid separate table lookup
-- ============================================================================

CREATE TABLE interactive_diagnostic_sessions (
  id TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  
  -- Denormalized vehicle info (no redundant JSONB)
  vin TEXT,
  vehicle_year INTEGER,
  vehicle_make TEXT,
  vehicle_model TEXT,
  
  -- Diagnostic inputs
  dtc_codes JSONB NOT NULL DEFAULT '[]',
  symptoms TEXT NOT NULL,
  follow_up_answers JSONB,
  
  -- Session state
  status TEXT NOT NULL DEFAULT 'inProgress' 
    CHECK (status IN ('inProgress', 'completed', 'abandoned')),
  
  -- Tree navigation pointers
  root_node_id TEXT REFERENCES decision_tree_nodes(id) ON DELETE SET NULL,
  final_diagnosis_id TEXT REFERENCES decision_tree_nodes(id) ON DELETE SET NULL,
  
  -- Timestamps (BIGINT for Dart compatibility)
  created_at BIGINT NOT NULL,
  completed_at BIGINT,
  updated_at BIGINT NOT NULL
);

-- Indexes
CREATE INDEX idx_sessions_user ON interactive_diagnostic_sessions(user_id);
CREATE INDEX idx_sessions_vin ON interactive_diagnostic_sessions(vin);
CREATE INDEX idx_sessions_vehicle_make_model ON interactive_diagnostic_sessions(vehicle_make, vehicle_model);
CREATE INDEX idx_sessions_status ON interactive_diagnostic_sessions(status);
CREATE INDEX idx_sessions_created ON interactive_diagnostic_sessions(created_at);

-- ============================================================================
-- TABLE: decision_tree_nodes
-- Individual diagnostic decision tree nodes - CORE TABLE
-- Key design: One row per node, queryable, analyzable, versioned
-- ============================================================================
CREATE TABLE decision_tree_nodes (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES interactive_diagnostic_sessions(id) ON DELETE CASCADE,
  parent_id TEXT REFERENCES decision_tree_nodes(id) ON DELETE CASCADE,
  
  -- Node classification
  node_type VARCHAR(50) NOT NULL CHECK (node_type IN (
    'root',
    'initialQuestions',
    'hypothesisOptions',
    'hypothesisSelected',
    'test',
    'testResult',
    'diagnosis',
    'userPrompt',
    'aiGeneratedOptions'
  )),
  
  -- Tree structure
  depth INTEGER NOT NULL,
  
  -- Node data (type-specific)
  node_data JSONB NOT NULL,
  
  -- Timestamps (as milliseconds since epoch for Dart compatibility)
  created_at BIGINT NOT NULL,
  computed_at BIGINT
);

-- Indexes for common queries
CREATE INDEX idx_nodes_session ON decision_tree_nodes(session_id);
CREATE INDEX idx_nodes_parent ON decision_tree_nodes(parent_id);
CREATE INDEX idx_nodes_session_type ON decision_tree_nodes(session_id, node_type);
CREATE INDEX idx_nodes_session_depth ON decision_tree_nodes(session_id, depth);
CREATE INDEX idx_nodes_created ON decision_tree_nodes(created_at);

-- ============================================================================
-- TABLE: interactive_session_tsbcache
-- Cached TSB (Technical Service Bulletin) responses
-- Key design: Separate table because cache is static after initial fetch
-- ============================================================================
CREATE TABLE IF NOT EXISTS interactive_session_tsbcache (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL UNIQUE REFERENCES interactive_diagnostic_sessions(id) ON DELETE CASCADE,
  
  -- TSB data (JSON blob is FINE here - read-only, fast, static)
  tsb_data JSONB NOT NULL,
  
  -- Cache metadata
  cached_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_tsb_cache_session_id ON interactive_session_tsbcache(session_id);


-- ============================================================================
-- RLS POLICIES: Row-level security
-- Users can only see their own sessions
-- ============================================================================

-- Enable RLS
ALTER TABLE interactive_diagnostic_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision_tree_nodes ENABLE ROW LEVEL SECURITY;
ALTER TABLE interactive_session_tsbcache ENABLE ROW LEVEL SECURITY;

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

-- Nodes: Users can access nodes only for their sessions
CREATE POLICY "Users can view nodes in their sessions"
  ON decision_tree_nodes
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );

CREATE POLICY "Users can insert nodes in their sessions"
  ON decision_tree_nodes
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );

CREATE POLICY "Users can update nodes in their sessions"
  ON decision_tree_nodes
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );

-- TSB Cache: Users can access cache for their sessions
CREATE POLICY "Users can view TSB cache for their sessions"
  ON interactive_session_tsbcache
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );

CREATE POLICY "Users can create TSB cache for their sessions"
  ON interactive_session_tsbcache
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );

CREATE POLICY "Users can update TSB cache for their sessions"
  ON interactive_session_tsbcache
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM interactive_diagnostic_sessions
      WHERE id = session_id AND user_id = auth.uid()
    )
  );
