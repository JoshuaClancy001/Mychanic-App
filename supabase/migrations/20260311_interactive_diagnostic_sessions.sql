-- ============================================================================
-- INTERACTIVE DIAGNOSTIC SESSIONS - DECISION TREE STORAGE
-- Date: 2026-03-11
-- Purpose: Store diagnostic decision tree sessions with separate node storage
-- ============================================================================

-- ============================================================================
-- TABLE: interactive_diagnostic_sessions
-- Root session metadata for interactive diagnostic flows
-- ============================================================================

CREATE TABLE IF NOT EXISTS vehicles (
    vin TEXT PRIMARY KEY,
    year INTEGER,
    make TEXT,
    model TEXT,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS interactive_diagnostic_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  vehicle_vin TEXT REFERENCES vehicles(vin) ON DELETE SET NULL,
  
  -- Diagnostic inputs
  dtc_codes TEXT[] NOT NULL DEFAULT '{}',
  symptoms TEXT NOT NULL,
  follow_up_answers JSONB,
  
  -- Session state
  status TEXT NOT NULL DEFAULT 'inProgress' CHECK (status IN ('inProgress', 'completed')),

  -- Tree navigation pointers
  root_node_id UUID,
  final_diagnosis_id UUID,
  
  -- Timestamps
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  started_at TIMESTAMP WITH TIME ZONE,
  completed_at TIMESTAMP WITH TIME ZONE,
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  
  -- Soft delete
  deleted_at TIMESTAMP WITH TIME ZONE
);

-- Indexes for common queries
CREATE INDEX idx_interactive_sessions_user_id ON interactive_diagnostic_sessions(user_id);
CREATE INDEX idx_interactive_sessions_created_at ON interactive_diagnostic_sessions(created_at);
CREATE INDEX idx_interactive_sessions_status ON interactive_diagnostic_sessions(status);
CREATE INDEX idx_interactive_sessions_dtc_codes ON interactive_diagnostic_sessions USING GIN(dtc_codes);
CREATE INDEX idx_interactive_sessions_vehicle_id ON interactive_diagnostic_sessions(vehicle_id);

-- ============================================================================
-- TABLE: decision_tree_nodes
-- Individual diagnostic decision tree nodes - CORE TABLE
-- Key design: One row per node, queryable, analyzable, versioned
-- ============================================================================
CREATE TABLE IF NOT EXISTS decision_tree_nodes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES interactive_diagnostic_sessions(id) ON DELETE CASCADE,
  parent_id UUID REFERENCES decision_tree_nodes(id) ON DELETE SET NULL,
  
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
  
  -- Node data (type-specific, serialized from Dart models)
  node_data JSONB NOT NULL,
  
  -- Sequence in tree (for reconstruction)
  sequence_number INTEGER,
  
  -- Execution metadata
  execution_duration_ms INTEGER,
  skipped BOOLEAN DEFAULT FALSE,
  skip_reason TEXT,
  
  -- Timestamps
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  completed_at TIMESTAMP WITH TIME ZONE,
  
  -- Node-level sync
  synced_at TIMESTAMP WITH TIME ZONE,
  
  -- Soft delete
  deleted_at TIMESTAMP WITH TIME ZONE
);

-- Indexes for tree reconstruction and analysis
CREATE INDEX idx_decision_nodes_session_id ON decision_tree_nodes(session_id);
CREATE INDEX idx_decision_nodes_parent_id ON decision_tree_nodes(parent_id);
CREATE INDEX idx_decision_nodes_node_type ON decision_tree_nodes(node_type);
CREATE INDEX idx_decision_nodes_created_at ON decision_tree_nodes(created_at);
CREATE INDEX idx_decision_nodes_session_type ON decision_tree_nodes(session_id, node_type);
CREATE INDEX idx_decision_nodes_tree_path ON decision_tree_nodes(session_id, parent_id, sequence_number);

-- ============================================================================
-- TABLE: interactive_session_tsbcache
-- Cached TSB (Technical Service Bulletin) responses
-- Key design: Separate table because cache is static after initial fetch
-- ============================================================================
CREATE TABLE IF NOT EXISTS interactive_session_tsbcache (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL UNIQUE REFERENCES interactive_diagnostic_sessions(id) ON DELETE CASCADE,
  
  -- TSB data (JSON blob is FINE here - read-only, fast, static)
  tsb_data JSONB NOT NULL,
  
  -- Cache metadata
  cached_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
  valid_until TIMESTAMP WITH TIME ZONE,
  synced_at TIMESTAMP WITH TIME ZONE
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
