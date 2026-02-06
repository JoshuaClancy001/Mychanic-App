import 'dart:async';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/diagnostic_session.dart';
import '../models/conversation_data.dart';
import '../models/chat_message.dart';

class DatabaseService {
  static Database? _database;
  static const String _databaseName = 'mychanic.db';
  static const int _databaseVersion = 7; // v7: Force migration check for title field

  // Table names
  static const String _tableSessions = 'diagnostic_sessions';
  static const String _tableFeedback = 'session_feedback';
  static const String _tableConversations = 'conversation_data';
  static const String _tableChatMessages = 'chat_messages';

  // Get database instance (singleton)
  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  // Initialize database
  Future<Database> _initDatabase() async {
    final documentsDirectory = await getDatabasesPath();
    final path = join(documentsDirectory, _databaseName);
    
    try {
      return await openDatabase(
        path,
        version: _databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      print('❌ Database init failed: $e');
      print('🔧 Attempting to rebuild database...');
      
      // Nuclear option: Delete and recreate database
      await deleteDatabase(path);
      
      return await openDatabase(
        path,
        version: _databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    }
  }
  
  /// Force rebuild database (useful for fixing schema issues)
  Future<void> rebuildDatabase() async {
    final documentsDirectory = await getDatabasesPath();
    final path = join(documentsDirectory, _databaseName);
    
    print('🔧 Rebuilding database...');
    await _database?.close();
    _database = null;
    
    await deleteDatabase(path);
    _database = await _initDatabase();
    
    print('✅ Database rebuilt successfully');
  }

  // Create tables
  Future<void> _onCreate(Database db, int version) async {
    // Diagnostic Sessions table
    await db.execute('''
      CREATE TABLE $_tableSessions (
        id TEXT PRIMARY KEY,
        supabase_id TEXT,
        title TEXT,
        vehicle_data TEXT NOT NULL,
        dtc_codes TEXT NOT NULL,
        symptoms TEXT NOT NULL,
        steps_data TEXT NOT NULL,
        chat_messages TEXT,
        step_selections TEXT,
        final_notes TEXT,
        status TEXT NOT NULL DEFAULT 'inProgress',
        sync_status TEXT NOT NULL DEFAULT 'localOnly',
        created_at INTEGER NOT NULL,
        updated_at INTEGER,
        completed_at INTEGER
      )
    ''');

    // Session Feedback table
    await db.execute('''
      CREATE TABLE $_tableFeedback (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        feedback_type TEXT NOT NULL,
        issue_found INTEGER NOT NULL,
        issue_description TEXT,
        ai_accuracy_rating INTEGER,
        additional_notes TEXT,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES $_tableSessions (id) ON DELETE CASCADE
      )
    ''');

    // Conversation Data table
    await db.execute('''
      CREATE TABLE $_tableConversations (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        prompt_data TEXT NOT NULL,
        ai_response TEXT NOT NULL,
        response_time_ms INTEGER NOT NULL,
        tokens_used INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES $_tableSessions (id) ON DELETE CASCADE
      )
    ''');

    // Chat Messages table
    await db.execute('''
      CREATE TABLE $_tableChatMessages (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        content TEXT NOT NULL,
        is_user INTEGER NOT NULL,
        timestamp INTEGER NOT NULL,
        type TEXT NOT NULL DEFAULT 'text',
        referenced_step_id TEXT,
        is_loading INTEGER NOT NULL DEFAULT 0,
        metadata TEXT,
        tokens_used INTEGER,
        response_time_ms INTEGER,
        FOREIGN KEY (session_id) REFERENCES $_tableSessions (id) ON DELETE CASCADE
      )
    ''');

    // Create indexes for better performance
    await db.execute('CREATE INDEX idx_sessions_created_at ON $_tableSessions(created_at)');
    await db.execute('CREATE INDEX idx_sessions_sync_status ON $_tableSessions(sync_status)');
    await db.execute('CREATE INDEX idx_feedback_session_id ON $_tableFeedback(session_id)');
    await db.execute('CREATE INDEX idx_conversations_session_id ON $_tableConversations(session_id)');
    await db.execute('CREATE INDEX idx_chat_messages_session_id ON $_tableChatMessages(session_id)');
    await db.execute('CREATE INDEX idx_chat_messages_timestamp ON $_tableChatMessages(timestamp)');
  }

  // Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle future database migrations here
    if (oldVersion < 2) {
      // Add chat_messages table for v2
      await db.execute('''
        CREATE TABLE $_tableChatMessages (
          id TEXT PRIMARY KEY,
          session_id TEXT NOT NULL,
          content TEXT NOT NULL,
          is_user INTEGER NOT NULL,
          timestamp INTEGER NOT NULL,
          type TEXT NOT NULL DEFAULT 'text',
          referenced_step_id TEXT,
          is_loading INTEGER NOT NULL DEFAULT 0,
          metadata TEXT,
          tokens_used INTEGER,
          response_time_ms INTEGER,
          FOREIGN KEY (session_id) REFERENCES $_tableSessions (id) ON DELETE CASCADE
        )
      ''');
      
      await db.execute('CREATE INDEX idx_chat_messages_session_id ON $_tableChatMessages(session_id)');
      await db.execute('CREATE INDEX idx_chat_messages_timestamp ON $_tableChatMessages(timestamp)');
    }
    
    if (oldVersion < 3) {
      // Add chat_messages column to diagnostic_sessions for v3
      await db.execute('ALTER TABLE $_tableSessions ADD COLUMN chat_messages TEXT');
    }
    
    if (oldVersion < 4) {
      // Add active_step_id column to diagnostic_sessions for v4
      await db.execute('ALTER TABLE $_tableSessions ADD COLUMN active_step_id TEXT');
    }
    
    if (oldVersion < 5) {
      // Replace active_step_id with step_selections column for v5
      // This stores the entire state of all steps (active, completed, etc.)
      await db.execute('ALTER TABLE $_tableSessions ADD COLUMN step_selections TEXT');
    }
    
    if (oldVersion < 6) {
      // Add title column for v6 - stores session title (VIN: Summary or Summary)
      try {
        await db.execute('ALTER TABLE $_tableSessions ADD COLUMN title TEXT');
      } catch (e) {
        // Column might already exist, ignore error
        print('⚠️ Migration v6: title column might already exist: $e');
      }
    }
    
    // v7: Ensure title column exists (safety check)
    if (oldVersion < 7) {
      try {
        // Try to add title column if it doesn't exist
        await db.execute('ALTER TABLE $_tableSessions ADD COLUMN title TEXT');
      } catch (e) {
        // Column already exists, this is fine
        print('✅ Migration v7: title column already exists');
      }
    }
  }

  // DIAGNOSTIC SESSIONS CRUD

  // Insert or update diagnostic session
  Future<int> upsertSession(DiagnosticSession session) async {
    final db = await database;
    final result = await db.insert(
      _tableSessions,
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    
    // Note: Aggressive cleanup disabled - let users manage their own sessions
    // Cleanup only happens when user explicitly deletes sessions
    
    return result;
  }

  /// Smart cleanup: Keep sessions that are either:
  /// 1. Top 2 most recent sessions, OR
  /// 2. Modified within last 24 hours (for quick resume)
  /// This provides better offline experience while keeping storage minimal
  Future<void> _cleanupOldSessions() async {
    final db = await database;
    
    // Get all sessions with id and updated_at
    final List<Map<String, dynamic>> sessions = await db.query(
      _tableSessions,
      columns: ['id', 'updated_at'],
      orderBy: 'updated_at DESC',
    );
    
    if (sessions.isEmpty) return;
    
    // Calculate cutoff time (24 hours ago)
    final cutoffTime = DateTime.now().subtract(const Duration(hours: 24));
    final cutoffMs = cutoffTime.millisecondsSinceEpoch;
    
    // Build set of sessions to keep
    final Set<String> sessionsToKeep = {};
    
    // 1. Keep top 2 most recent sessions
    for (int i = 0; i < sessions.length && i < 2; i++) {
      sessionsToKeep.add(sessions[i]['id'] as String);
    }
    
    // 2. Keep any session modified in last 24 hours
    for (final session in sessions) {
      final updatedAt = session['updated_at'] as int;
      if (updatedAt >= cutoffMs) {
        sessionsToKeep.add(session['id'] as String);
      }
    }
    
    // Delete sessions not in the keep set
    for (final session in sessions) {
      final sessionId = session['id'] as String;
      if (!sessionsToKeep.contains(sessionId)) {
        await db.delete(
          _tableSessions,
          where: 'id = ?',
          whereArgs: [sessionId],
        );
      }
    }
    
    // Cleanup complete
  }

  // Get all diagnostic sessions
  Future<List<DiagnosticSession>> getAllSessions() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSessions,
      orderBy: 'created_at DESC',
    );

    return List.generate(maps.length, (i) {
      return DiagnosticSession.fromMap(maps[i]);
    });
  }

  // Get session by ID
  Future<DiagnosticSession?> getSession(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSessions,
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return DiagnosticSession.fromMap(maps.first);
    }
    return null;
  }

  // Get sessions needing sync
  Future<List<DiagnosticSession>> getSessionsNeedingSync() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableSessions,
      where: 'sync_status IN (?, ?) OR (sync_status = ? AND supabase_id IS NULL)',
      whereArgs: ['pendingSync', 'syncFailed', 'localOnly'],
    );

    return List.generate(maps.length, (i) {
      return DiagnosticSession.fromMap(maps[i]);
    });
  }

  // Delete session
  Future<int> deleteSession(String id) async {
    final db = await database;
    return await db.delete(
      _tableSessions,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Update session sync status
  Future<int> updateSessionSyncStatus(String id, String syncStatus, {String? supabaseId}) async {
    final db = await database;
    final Map<String, dynamic> values = {
      'sync_status': syncStatus,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
    
    if (supabaseId != null) {
      values['supabase_id'] = supabaseId;
    }

    return await db.update(
      _tableSessions,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // LEGACY SESSION FEEDBACK CRUD (OLD SYSTEM - Commented out)
  // NOTE: New system uses Supabase session_reviews table instead
  // Keeping table creation for backward compatibility but methods are disabled
  
  /* DISABLED - Old feedback system
  Future<int> insertFeedback(SessionFeedback feedback) async {
    final db = await database;
    return await db.insert(
      _tableFeedback,
      feedback.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<SessionFeedback?> getFeedbackForSession(String sessionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableFeedback,
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );

    if (maps.isNotEmpty) {
      return SessionFeedback.fromMap(maps.first);
    }
    return null;
  }

  Future<List<SessionFeedback>> getAllFeedback() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableFeedback,
      orderBy: 'created_at DESC',
    );

    return List.generate(maps.length, (i) {
      return SessionFeedback.fromMap(maps[i]);
    });
  }
  */

  // CONVERSATION DATA CRUD

  // Insert conversation data
  Future<String> insertConversationData(ConversationData conversation) async {
    final db = await database;
    final id = await db.insert(
      _tableConversations,
      conversation.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id.toString();
  }

  // Get conversation data for session
  Future<List<ConversationData>> getConversationsForSession(String sessionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableConversations,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'created_at ASC',
    );

    return List.generate(maps.length, (i) {
      return ConversationData.fromMap(maps[i]);
    });
  }

  // Alias method for conversation tracker compatibility
  Future<List<ConversationData>> getConversationDataBySession(String sessionId) async {
    return getConversationsForSession(sessionId);
  }

  // Get all conversation data
  Future<List<ConversationData>> getAllConversationData() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableConversations,
      orderBy: 'created_at DESC',
    );

    return List.generate(maps.length, (i) {
      return ConversationData.fromMap(maps[i]);
    });
  }

  // UTILITY METHODS

  // Get database statistics
  Future<Map<String, int>> getDatabaseStats() async {
    final db = await database;
    
    final sessionCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableSessions')
    ) ?? 0;
    
    final feedbackCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableFeedback')
    ) ?? 0;
    
    final conversationCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableConversations')
    ) ?? 0;

    return {
      'sessions': sessionCount,
      'feedback': feedbackCount,
      'conversations': conversationCount,
    };
  }

  // Clear all data (for testing/reset)
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete(_tableConversations);
    await db.delete(_tableFeedback);
    await db.delete(_tableSessions);
  }

  // Get database file size
  Future<int> getDatabaseSize() async {
    final documentsDirectory = await getDatabasesPath();
    final path = join(documentsDirectory, _databaseName);
    final file = File(path);
    
    if (await file.exists()) {
      return await file.length();
    }
    return 0;
  }

  // CHAT MESSAGES CRUD

  // Insert chat message
  Future<int> insertChatMessage(ChatMessage message) async {
    final db = await database;
    return await db.insert(
      _tableChatMessages,
      message.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get all chat messages for a session
  Future<List<ChatMessage>> getChatMessagesBySession(String sessionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableChatMessages,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp ASC',
    );

    return List.generate(maps.length, (i) {
      return ChatMessage.fromMap(maps[i]);
    });
  }

  // Delete chat messages for a session
  Future<int> deleteChatMessagesBySession(String sessionId) async {
    final db = await database;
    return await db.delete(
      _tableChatMessages,
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  // Delete a specific chat message
  Future<int> deleteChatMessage(String messageId) async {
    final db = await database;
    return await db.delete(
      _tableChatMessages,
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  // Get chat message count for a session
  Future<int> getChatMessageCount(String sessionId) async {
    final db = await database;
    return Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM $_tableChatMessages WHERE session_id = ?',
        [sessionId],
      )
    ) ?? 0;
  }

  // Close database
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
