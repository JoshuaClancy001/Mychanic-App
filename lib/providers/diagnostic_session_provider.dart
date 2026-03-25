import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_selected_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/providers/auth_provider.dart';
import 'package:mychanic/services/diagnostic_ai_provider.dart';
import 'package:mychanic/services/vehicle_repository.dart';
import 'package:mychanic/services/interactive_diagnostic_repository.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
import 'package:mychanic/utils/diagnostic_session_context_builder.dart';
import 'package:uuid/uuid.dart';

/// State for the current diagnostic session
class DiagnosticSessionState {
  final String? sessionId;
  final RootNode? rootNode;
  final DecisionNode? currentNode;
  final Vehicle? vehicle;
  final List<String> dtcCodes;
  final String symptoms;
  final bool isLoading;
  final String? error;
  final Map<String, String> followUpAnswers;

  /// Navigation history stack - tracks nodes user has visited
  final List<DecisionNode> navigationHistory;

  /// Cached TSB response for this session
  final TSBResponse? tsbResponse;

  /// Whether a TSB fetch is currently in flight
  final bool isFetchingTSBs;

  /// Pending test result analysis — presented on TestAnalysisResultScreen
  final TestResultNode? pendingTestResultNode;
  final TestAnalysisResponse? pendingAnalysis;

  /// Whether the user has moved from analysis screen to the confirm diagnosis sub-screen
  final bool pendingDiagnosisConfirmation;

  /// Whether the session has unsaved changes (marked dirty after any decision)
  final bool hasUnsavedChanges;

  /// Whether this session is view-only (for completed sessions)
  final bool isViewOnly;

  /// Callback to retry the last failed action
  final void Function()? pendingRetry;

  DiagnosticSessionState({
    this.sessionId,
    this.rootNode,
    this.currentNode,
    this.vehicle,
    this.dtcCodes = const [],
    this.symptoms = '',
    this.isLoading = false,
    this.error,
    this.followUpAnswers = const {},
    this.navigationHistory = const [],
    this.tsbResponse,
    this.isFetchingTSBs = false,
    this.pendingTestResultNode,
    this.pendingAnalysis,
    this.pendingDiagnosisConfirmation = false,
    this.hasUnsavedChanges = false,
    this.isViewOnly = false,
    this.pendingRetry,
  });

  DiagnosticSessionState copyWith({
    String? sessionId,
    RootNode? rootNode,
    DecisionNode? currentNode,
    Vehicle? vehicle,
    List<String>? dtcCodes,
    String? symptoms,
    bool? isLoading,
    String? error,
    Map<String, String>? followUpAnswers,
    List<DecisionNode>? navigationHistory,
    TSBResponse? tsbResponse,
    bool? isFetchingTSBs,
    TestResultNode? pendingTestResultNode,
    TestAnalysisResponse? pendingAnalysis,
    bool? pendingDiagnosisConfirmation,
    bool? hasUnsavedChanges,
    bool? isViewOnly,
    bool clearPendingAnalysis = false,
    bool clearTsbResponse = false,
    void Function()? pendingRetry,
    bool clearPendingRetry = false,
  }) {
    return DiagnosticSessionState(
      sessionId: sessionId ?? this.sessionId,
      rootNode: rootNode ?? this.rootNode,
      currentNode: currentNode ?? this.currentNode,
      vehicle: vehicle ?? this.vehicle,
      dtcCodes: dtcCodes ?? this.dtcCodes,
      symptoms: symptoms ?? this.symptoms,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      followUpAnswers: followUpAnswers ?? this.followUpAnswers,
      navigationHistory: navigationHistory ?? this.navigationHistory,
      tsbResponse: clearTsbResponse ? null : (tsbResponse ?? this.tsbResponse),
      isFetchingTSBs: clearTsbResponse ? false : (isFetchingTSBs ?? this.isFetchingTSBs),
      pendingTestResultNode: clearPendingAnalysis
          ? null
          : (pendingTestResultNode ?? this.pendingTestResultNode),
      pendingAnalysis: clearPendingAnalysis
          ? null
          : (pendingAnalysis ?? this.pendingAnalysis),
      pendingDiagnosisConfirmation: clearPendingAnalysis
          ? false
          : (pendingDiagnosisConfirmation ?? this.pendingDiagnosisConfirmation),
      hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
      isViewOnly: isViewOnly ?? this.isViewOnly,
      pendingRetry: clearPendingRetry ? null : (pendingRetry ?? this.pendingRetry),
    );
  }

  /// Check if can go back in navigation history
  bool get canGoBack =>
      navigationHistory.isNotEmpty || pendingTestResultNode != null;
}

/// Notifier for managing diagnostic session
class DiagnosticSessionNotifier extends StateNotifier<DiagnosticSessionState> {
  final Ref _ref;

  DiagnosticSessionNotifier(this._ref) : super(DiagnosticSessionState());

  final _uuid = const Uuid();
  final _vehicleRepository = VehicleRepository();
  final _diagnosticRepository = InteractiveDiagnosticRepository();

  /// Guards against persisting the session to DB more than once
  bool _sessionPersistedToDB = false;

  /// Start a new diagnostic session
  Future<void> startNewSession({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) async {
    _sessionPersistedToDB = false;
    state = state.copyWith(
      isLoading: true,
      error: null,
      clearPendingAnalysis: true,
    );

    try {
      final sessionId = _uuid.v4();

      // Create root node
      final rootId = _uuid.v4();
      final root = RootNode(
        id: rootId,
        sessionId: sessionId,
        vehicleInfo: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        createdAt: DateTime.now(),
        children: [],
      );

      // Create initial questions node - hypotheses are generated after user answers
      final initialQuestionsNode = InitialQuestionsNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: rootId,
        createdAt: DateTime.now(),
      );

      root.addChild(initialQuestionsNode);

      state = state.copyWith(
        sessionId: sessionId,
        rootNode: root,
        currentNode: initialQuestionsNode,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        isLoading: false,
        clearPendingAnalysis: true,
        clearTsbResponse: true,
      );

      // Upsert vehicle info to database (non-blocking)
      unawaited(_vehicleRepository.upsertVehicle(vehicle));
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to start session: $e',
        clearPendingAnalysis: true,
      );
    }
  }

  /// Reconstruct decision tree from flat list of serialized nodes
  /// Returns the root node with all children properly connected
  RootNode _reconstructTreeFromNodes(
    List<Map<String, dynamic>> nodes,
    Map<String, dynamic> sessionData,
  ) {
    if (nodes.isEmpty) {
      throw Exception('No nodes found to reconstruct tree');
    }

    // Find the root node
    final rootNodeData = nodes.firstWhere(
      (node) => node['parent_id'] == null,
      orElse: () => throw Exception('No root node found'),
    );

    // Safely extract root node fields with defaults
    final rootId =
        (rootNodeData['id'] as String?) ??
        'root-${DateTime.now().millisecondsSinceEpoch}';
    final rootSessionId =
        (rootNodeData['session_id'] as String?) ??
        (sessionData['id'] as String?) ??
        'session';
    final rootCreatedAtRaw = rootNodeData['created_at'];
    final rootCreatedAt = rootCreatedAtRaw != null
        ? DateTime.parse(rootCreatedAtRaw.toString())
        : DateTime.now();

    // Reconstruct Vehicle from denormalized session data
    final vehicle = Vehicle(
      vin: sessionData['vin'] as String?,
      year: sessionData['vehicle_year'] as int?,
      make: sessionData['vehicle_make'] as String?,
      model: sessionData['vehicle_model'] as String?,
    );

    // Extract DTC codes (handle both list and null)
    final dtcCodesRaw = sessionData['dtc_codes'];
    final dtcCodes = dtcCodesRaw != null
        ? List<String>.from(dtcCodesRaw as List)
        : <String>[];

    // Extract symptoms (provide empty string if null)
    final symptoms = (sessionData['symptoms'] as String?) ?? '';

    // Build RootNode with session metadata
    final rootNode = RootNode(
      id: rootId,
      sessionId: rootSessionId,
      vehicleInfo: vehicle,
      dtcCodes: dtcCodes,
      symptoms: symptoms,
      createdAt: rootCreatedAt,
      children: [],
    );

    // Build map of nodeId -> deserialized node for quick lookup
    final nodeMap = <String, DecisionNode>{rootNode.id: rootNode};

    // Process remaining nodes in order of creation
    final remainingNodes = nodes.where((n) => n['parent_id'] != null).toList();
    remainingNodes.sort((a, b) {
      final aTime = DateTime.parse(a['created_at'].toString());
      final bTime = DateTime.parse(b['created_at'].toString());
      return aTime.compareTo(bTime);
    });

    for (final nodeData in remainingNodes) {
      try {
        final nodeJson = Map<String, dynamic>.from(nodeData['node_data'] ?? {});
        nodeJson['type'] = nodeData['node_type'];
        nodeJson['id'] = nodeData['id'];
        nodeJson['sessionId'] = nodeData['session_id'];
        nodeJson['parentId'] = nodeData['parent_id'];
        nodeJson['createdAt'] =
            nodeData['created_at'] ?? DateTime.now().toIso8601String();
        nodeJson['children'] = [];

        // Aggressively convert double to int for all fields that look like they should be ints
        void convertDoublesToInts(Map<String, dynamic> map) {
          map.forEach((key, value) {
            if (value is double) {
              // Convert all doubles to ints (common issue with JSON serialization)
              map[key] = value.toInt();
            } else if (value is Map<String, dynamic>) {
              // Recursively convert nested maps
              convertDoublesToInts(value);
            } else if (value is List) {
              // Handle lists that might contain maps
              for (int i = 0; i < value.length; i++) {
                if (value[i] is Map<String, dynamic>) {
                  convertDoublesToInts(value[i]);
                } else if (value[i] is double) {
                  value[i] = (value[i] as double).toInt();
                }
              }
            }
          });
        }

        // Apply aggressive type conversion
        convertDoublesToInts(nodeJson);

        // Convert any null string fields to empty string
        void nullStringsToEmpty(Map<String, dynamic> map) {
          map.forEach((key, value) {
            if (value == null && key != 'interpretation' && key != 'notes') {
              // These are string fields that can be null in some models, but let's be conservative
              // Only convert known string fields
              if (key.contains('prompt') ||
                  key.contains('instruction') ||
                  key.contains('detail') ||
                  key.contains('text') ||
                  key.contains('name') ||
                  key.contains('id') ||
                  key.contains('diagnosis') ||
                  key.contains('description')) {
                map[key] = '';
              }
            } else if (value is Map<String, dynamic>) {
              nullStringsToEmpty(value);
            }
          });
        }

        nullStringsToEmpty(nodeJson);

        // Provide sensible defaults for commonly missing fields
        final nodeType = nodeData['node_type'] as String?;
        if (nodeType == 'test') {
          nodeJson.putIfAbsent('instruction', () => '');
          nodeJson.putIfAbsent('details', () => '');
          nodeJson.putIfAbsent('toolsRequired', () => []);
          nodeJson.putIfAbsent('safetyWarnings', () => []);
          nodeJson.putIfAbsent('possibleResults', () => []);
          nodeJson.putIfAbsent('estimatedTimeMinutes', () => 10);
        } else if (nodeType == 'userPrompt') {
          nodeJson.putIfAbsent('promptText', () => '');
          nodeJson.putIfAbsent(
            'context',
            () => {
              'currentHypothesis': '',
              'testsCompleted': [],
              'source': 'general',
            },
          );
        } else if (nodeType == 'hypothesisOptions') {
          nodeJson.putIfAbsent('options', () => []);
          nodeJson.putIfAbsent('source', () => 'aiInitial');
        } else if (nodeType == 'hypothesisSelected') {
          nodeJson.putIfAbsent('selectedOptionId', () => '');
          nodeJson.putIfAbsent('selectedName', () => '');
          nodeJson.putIfAbsent('confidence', () => 0.5);
        } else if (nodeType == 'testResult') {
          nodeJson.putIfAbsent('testNodeId', () => '');
          nodeJson.putIfAbsent('selectedResultId', () => '');
          nodeJson.putIfAbsent('selectedText', () => '');
        } else if (nodeType == 'aiGeneratedOptions') {
          nodeJson.putIfAbsent('options', () => []);
        } else if (nodeType == 'diagnosis') {
          nodeJson.putIfAbsent('diagnosis', () => '');
          nodeJson.putIfAbsent('confidence', () => 0.0);
          nodeJson.putIfAbsent('description', () => '');
          nodeJson.putIfAbsent('repairSteps', () => []);
          nodeJson.putIfAbsent(
            'costEstimate',
            () => {'minCost': 0, 'maxCost': 0, 'currency': 'USD'},
          );
        }

        final node = DecisionNode.fromJson(nodeJson);
        nodeMap[node.id] = node;

        // Find parent and add this node as child
        final parentId = nodeData['parent_id'];
        if (parentId != null && nodeMap.containsKey(parentId)) {
          nodeMap[parentId]!.addChild(node);
        }
      } catch (e) {
        if (kDebugMode) {
          print(
            '[DiagnosticSessionProvider] Warning: Failed to deserialize node ${nodeData['id']}: $e',
          );
        }
        // Continue processing other nodes
      }
    }

    return rootNode;
  }

  /// Find the deepest/last node in a decision tree (most recent visited)
  DecisionNode _findLastNode(
    DecisionNode root,
    List<Map<String, dynamic>> nodesData,
  ) {
    // Create mapping of node ID to creation time
    final nodeTimeMap = <String, DateTime>{};
    for (final nodeData in nodesData) {
      final id = nodeData['id'] as String;
      final createdAt = DateTime.parse(nodeData['created_at'].toString());
      nodeTimeMap[id] = createdAt;
    }

    // DFS to find the deepest/most recent leaf node
    DecisionNode deepestNode = root;
    DateTime mostRecentTime = nodeTimeMap[root.id] ?? DateTime.now();

    void traverse(DecisionNode node) {
      final nodeTime = nodeTimeMap[node.id] ?? DateTime.now();
      if (nodeTime.isAfter(mostRecentTime)) {
        mostRecentTime = nodeTime;
        deepestNode = node;
      }

      for (final child in node.children) {
        traverse(child);
      }
    }

    traverse(root);
    return deepestNode;
  }

  /// Load a previous session and resume it
  /// Used for in-progress interactive sessions
  Future<void> loadPreviousSession(String sessionId) async {
    state = state.copyWith(
      isLoading: true,
      error: null,
      clearPendingAnalysis: true,
    );

    try {
      final result = await _diagnosticRepository.loadSession(sessionId);
      final sessionData = result.session;
      final nodesData = result.nodes;

      if (sessionData == null || nodesData.isEmpty) {
        throw Exception('Session or nodes not found');
      }

      // Reconstruct the decision tree
      final rootNode = _reconstructTreeFromNodes(nodesData, sessionData);

      // Find the last node (most recent) for resuming
      final lastNode = _findLastNode(rootNode, nodesData);

      // Reconstruct Vehicle from denormalized session data
      final vehicle = Vehicle(
        vin: sessionData['vin'] as String?,
        year: sessionData['vehicle_year'] as int?,
        make: sessionData['vehicle_make'] as String?,
        model: sessionData['vehicle_model'] as String?,
      );

      // Extract DTC codes and symptoms
      final dtcCodesRaw = sessionData['dtc_codes'];
      final dtcCodes = dtcCodesRaw != null
          ? List<String>.from(dtcCodesRaw as List)
          : <String>[];
      final symptoms = (sessionData['symptoms'] as String?) ?? '';

      // Restore TSB cache if available
      TSBResponse? cachedTSBResponse;
      try {
        final cachedData =
            await _diagnosticRepository.getTSBCache(sessionId);
        if (cachedData != null) {
          cachedTSBResponse = TSBResponse.fromJson(cachedData);
        }
      } catch (e) {
        if (kDebugMode) {
          print('[DiagnosticSessionProvider] Error loading TSB cache: $e');
        }
      }

      state = state.copyWith(
        sessionId: sessionId,
        rootNode: rootNode,
        currentNode: lastNode,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        tsbResponse: cachedTSBResponse,
        isLoading: false,
        isViewOnly: false,
        clearPendingAnalysis: true,
      );

      if (kDebugMode) {
        print('[DiagnosticSessionProvider] Loaded session: $sessionId');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[DiagnosticSessionProvider] Error loading session: $e');
      }
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load session: $e',
        clearPendingAnalysis: true,
      );
    }
  }

  /// Load a previous session as view-only
  /// Used for completed interactive sessions
  Future<void> loadPreviousSessionViewOnly(String sessionId) async {
    state = state.copyWith(
      isLoading: true,
      error: null,
      clearPendingAnalysis: true,
    );

    try {
      final result = await _diagnosticRepository.loadSession(sessionId);
      final sessionData = result.session;
      final nodesData = result.nodes;

      if (sessionData == null || nodesData.isEmpty) {
        throw Exception('Session or nodes not found');
      }

      // Reconstruct the decision tree
      final rootNode = _reconstructTreeFromNodes(nodesData, sessionData);

      // Find the last node (most recent) for viewing
      final lastNode = _findLastNode(rootNode, nodesData);

      // Reconstruct Vehicle from denormalized session data
      final vehicle = Vehicle(
        vin: sessionData['vin'] as String?,
        year: sessionData['vehicle_year'] as int?,
        make: sessionData['vehicle_make'] as String?,
        model: sessionData['vehicle_model'] as String?,
      );

      // Extract DTC codes and symptoms
      final dtcCodesRaw = sessionData['dtc_codes'];
      final dtcCodes = dtcCodesRaw != null
          ? List<String>.from(dtcCodesRaw as List)
          : <String>[];
      final symptoms = (sessionData['symptoms'] as String?) ?? '';

      state = state.copyWith(
        sessionId: sessionId,
        rootNode: rootNode,
        currentNode: lastNode,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        isLoading: false,
        isViewOnly: true,
        clearPendingAnalysis: true,
      );

      if (kDebugMode) {
        print(
          '[DiagnosticSessionProvider] Loaded view-only session: $sessionId',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print(
          '[DiagnosticSessionProvider] Error loading view-only session: $e',
        );
      }
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load session: $e',
        clearPendingAnalysis: true,
      );
    }
  }

  /// Select a hypothesis
  Future<void> selectHypothesis(
    Hypothesis selectedHypothesis,
    HypothesisOptionsNode parentNode,
  ) async {
    // If this hypothesis was already selected and a test was generated,
    // navigate to the existing test instead of making a new AI request.
    for (final child in parentNode.children) {
      if (child is HypothesisSelectedNode &&
          child.selectedOptionId == selectedHypothesis.id &&
          child.children.isNotEmpty) {
        final newHistory = state.currentNode != null
            ? [...state.navigationHistory, state.currentNode!]
            : state.navigationHistory;
        state = state.copyWith(
          currentNode: child.children.first,
          navigationHistory: newHistory,
        );
        return;
      }
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final selectedNode = HypothesisSelectedNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: parentNode.id,
        selectedOptionId: selectedHypothesis.id,
        selectedName: selectedHypothesis.name,
        confidence: selectedHypothesis.confidence,
        createdAt: DateTime.now(),
      );

      // Generate first test before committing to tree — avoids duplicate nodes on retry
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final testResponse = await aiService.generateTestFromRequest(
        ctx.buildGenerateTestRequest(selectedHypothesis),
        sessionId: state.sessionId!,
        parentId: selectedNode.id,
      );
      final test = testResponse.test;

      // Only add to tree after AI succeeds
      parentNode.addChild(selectedNode);
      selectedNode.addChild(test);

      // Push current node to history before navigating
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        rootNode: state.rootNode,
        currentNode: test,
        navigationHistory: newHistory,
        isLoading: false,
        hasUnsavedChanges: true,
        clearPendingRetry: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => selectHypothesis(selectedHypothesis, parentNode),
      );
    }
  }

  /// Record test result
  Future<void> recordTestResult({
    required TestNode testNode,
    required String selectedResultId,
    required String selectedText,
    String? interpretation,
    String? notes,
  }) async {
    // Reuse existing result + subsequent nodes if already generated
    for (final child in testNode.children) {
      if (child is TestResultNode &&
          child.selectedResultId == selectedResultId &&
          child.children.isNotEmpty) {
        final newHistory = state.currentNode != null
            ? [...state.navigationHistory, state.currentNode!]
            : state.navigationHistory;
        state = state.copyWith(
          currentNode: child.children.first,
          navigationHistory: newHistory,
        );
        return;
      }
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // Create test result node — don't add to tree until AI analysis succeeds
      final testResultNode = TestResultNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: testNode.id,
        testNodeId: testNode.id,
        selectedResultId: selectedResultId,
        selectedText: selectedText,
        interpretation: interpretation,
        notes: notes,
        createdAt: DateTime.now(),
      );

      // Analyze the result before committing — avoids duplicate nodes on retry
      final aiService = DiagnosticAIProvider.getService();
      final analysis = await aiService.generateTestAnalysisFromRequest(
        DiagnosticSessionContextBuilder(state).buildTestAnalysisRequest(
          testInstruction: testNode.instruction,
          resultText: selectedText,
          resultInterpretation: interpretation,
        ),
      );

      // Commit to tree now that AI succeeded
      testNode.completedAt = DateTime.now();
      testNode.addChild(testResultNode);

      // Build fresh context with testResultNode now in tree
      final ctx = DiagnosticSessionContextBuilder(state);

      switch (analysis.decision) {
        case TestAnalysisDecision.readyForDiagnosis:
          // Show DiagnosisRecommendationScreen — user confirms before finalising
          state = state.copyWith(
            pendingTestResultNode: testResultNode,
            pendingAnalysis: analysis,
            isLoading: false,
            hasUnsavedChanges: true,
          );

        case TestAnalysisDecision.continueTesting:
          // Auto-generate a follow-up test — sibling of existing tests under HypothesisSelectedNode.
          final currentHypothesis = ctx.getCurrentHypothesisObject();
          if (currentHypothesis != null) {
            final hypothesisNode = _findNearestHypothesisSelected(testNode);
            if (hypothesisNode == null) {
              state = state.copyWith(
                isLoading: false,
                error: 'Failed to find hypothesis node for continuation testing',
              );
              break;
            }
            final testResponse = await aiService.generateTestFromRequest(
              ctx.buildGenerateTestRequest(currentHypothesis),
              sessionId: state.sessionId!,
              parentId: hypothesisNode.id,
            );
            hypothesisNode.addChild(testResponse.test);
            final newHistoryContinue = state.currentNode != null
                ? [...state.navigationHistory, state.currentNode!]
                : state.navigationHistory;
            state = state.copyWith(
              currentNode: testResponse.test,
              navigationHistory: newHistoryContinue,
              isLoading: false,
              hasUnsavedChanges: true,
            );
          } else {
            state = state.copyWith(
              isLoading: false,
              error:
                  'Failed to get current hypothesis for continuation testing',
            );
          }

        case TestAnalysisDecision.pivot:
          // Auto-generate new hypotheses — sibling of original hypotheses under InitialQuestionsNode.
          final initialQuestionsNode = _findInitialQuestionsNode();
          if (initialQuestionsNode == null) {
            state = state.copyWith(
              isLoading: false,
              error: 'Failed to find initial questions node for pivot',
            );
            break;
          }
          final pivotResponse = await aiService
              .generatePivotHypothesisFromRequest(
                ctx.buildGeneratePivotHypothesisRequest(),
              );
          final pivotNode = HypothesisOptionsNode(
            id: _uuid.v4(),
            sessionId: state.sessionId!,
            parentId: initialQuestionsNode.id,
            options: pivotResponse.hypotheses,
            source: HypothesisSource.aiPivot,
            createdAt: DateTime.now(),
          );
          initialQuestionsNode.addChild(pivotNode);
          final newHistoryPivot = state.currentNode != null
              ? [...state.navigationHistory, state.currentNode!]
              : state.navigationHistory;
          state = state.copyWith(
            currentNode: pivotNode,
            navigationHistory: newHistoryPivot,
            isLoading: false,
            hasUnsavedChanges: true,
          );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => recordTestResult(
          testNode: testNode,
          selectedResultId: selectedResultId,
          selectedText: selectedText,
          interpretation: interpretation,
          notes: notes,
        ),
      );
    }
  }

  /// Respond to user prompt
  Future<void> respondToPrompt({
    required UserPromptNode promptNode,
    required String userResponse,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // Check if this prompt is for generating a new test.
      // UserPromptNode (pivot) is now a child of HypothesisSelectedNode, not TestNode.
      if (promptNode.context.source == PromptSource.test) {
        // Generate a new test — attach as child of the UserPromptNode so the
        // tree reads: HypothesisSelectedNode → UserPromptNode → NewTestNode.
        state = state.copyWith(isLoading: false);
        await generateAlternativeTest(
          userRequest: userResponse,
          attachToNode: promptNode,
        );
        return;
      }

      final parent = _findParent(promptNode);

      // Check if this prompt is for generating more hypotheses
      if (parent is HypothesisOptionsNode) {
        final aiService = DiagnosticAIProvider.getService();
        final ctx = DiagnosticSessionContextBuilder(state);
        final pivotResponse = await aiService
            .generatePivotHypothesisFromRequest(
              ctx.buildGeneratePivotHypothesisRequest(
                additionalContext: userResponse,
              ),
            );

        final newHypothesisNode = HypothesisOptionsNode(
          id: _uuid.v4(),
          sessionId: state.sessionId!,
          parentId: promptNode.id,
          source: HypothesisSource.userPromptResponse,
          options: pivotResponse.hypotheses,
          createdAt: DateTime.now(),
        );

        // Add new hypothesis node as child of the prompt node
        promptNode.addChild(newHypothesisNode);

        // Navigate to the new hypothesis options node
        navigateToNode(newHypothesisNode);
        state = state.copyWith(isLoading: false);
        return;
      }

      // Normal prompt response flow - generateAIOptions removed, throw unimplemented
      throw UnimplementedError(
        'AI options generation from user prompt is not yet implemented',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => respondToPrompt(
          promptNode: promptNode,
          userResponse: userResponse,
        ),
      );
    }
  }

  /// Select an option from AI-generated options
  Future<void> selectAIOption({
    required AIGeneratedOptionsNode optionsNode,
    required String selectedOption,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();
      final tempHypothesis = Hypothesis(
        id: _uuid.v4(),
        name: selectedOption,
        confidence: 50,
        reasoning: 'Selected from AI-generated options',
        estimatedTimeMinutes: 30,
        difficulty: DifficultyLevel.moderate,
      );
      final ctx = DiagnosticSessionContextBuilder(state);
      final testResponse = await aiService.generateTestFromRequest(
        ctx.buildGenerateTestRequest(tempHypothesis),
        sessionId: state.sessionId!,
        parentId: optionsNode.id,
      );
      final test = testResponse.test;

      optionsNode.addChild(test);

      // Push current node to history
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: test,
        navigationHistory: newHistory,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => selectAIOption(
          optionsNode: optionsNode,
          selectedOption: selectedOption,
        ),
      );
    }
  }

  /// Navigate to a specific node in the tree
  /// When pushToHistory is true, adds current node to history stack
  void navigateToNode(DecisionNode node, {bool pushToHistory = false}) {
    if (pushToHistory && state.currentNode != null) {
      // Add current node to history before navigating
      final newHistory = [...state.navigationHistory, state.currentNode!];
      state = state.copyWith(currentNode: node, navigationHistory: newHistory);
    } else {
      state = state.copyWith(currentNode: node);
    }
  }

  /// Go back to previous node in navigation history
  bool goBack() {
    // If the recommendation screen is showing, dismiss it (clear pending analysis)
    if (state.pendingTestResultNode != null) {
      state = state.copyWith(clearPendingAnalysis: true);
      return true;
    }

    if (state.navigationHistory.isEmpty) {
      return false; // No history to go back to
    }

    // Pop the last node from history
    final history = [...state.navigationHistory];
    final previousNode = history.removeLast();

    state = state.copyWith(
      currentNode: previousNode,
      navigationHistory: history,
    );

    return true;
  }

  /// Find a node by ID in the tree
  DecisionNode? findNodeById(String nodeId) {
    return _findNodeByIdInTree(state.rootNode, nodeId);
  }

  DecisionNode? _findNodeByIdInTree(DecisionNode? current, String targetId) {
    if (current == null) return null;
    if (current.id == targetId) return current;

    for (final child in current.children) {
      final found = _findNodeByIdInTree(child, targetId);
      if (found != null) return found;
    }
    return null;
  }

  /// Get all nodes in the tree (flattened)
  List<DecisionNode> getAllNodes() {
    final nodes = <DecisionNode>[];
    _collectAllNodes(state.rootNode, nodes);
    return nodes;
  }

  void _collectAllNodes(DecisionNode? node, List<DecisionNode> nodes) {
    if (node == null) return;
    nodes.add(node);
    for (final child in node.children) {
      _collectAllNodes(child, nodes);
    }
  }

  /// Navigate to a node by its ID
  bool navigateToNodeById(String nodeId, {bool pushToHistory = false}) {
    final node = findNodeById(nodeId);
    if (node != null) {
      navigateToNode(node, pushToHistory: pushToHistory);
      return true;
    }
    return false;
  }

  /// Search nodes by label text
  List<DecisionNode> searchNodesByLabel(String query) {
    if (query.isEmpty) return [];

    final allNodes = getAllNodes();
    final lowerQuery = query.toLowerCase();

    return allNodes.where((node) {
      return node.getLabel().toLowerCase().contains(lowerQuery);
    }).toList();
  }

  /// Generate more hypotheses for an existing HypothesisOptionsNode
  Future<void> generateMoreHypotheses({
    required HypothesisOptionsNode node,
    required String additionalContext,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final hypothesisResponse = await aiService.generateHypothesisFromRequest(
        ctx.buildGenerateHypothesisRequest(),
      );
      final newHypotheses = hypothesisResponse.hypotheses;

      // Add new hypotheses to the existing node
      node.options.addAll(newHypotheses);

      state = state.copyWith(rootNode: state.rootNode, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => generateMoreHypotheses(
          node: node,
          additionalContext: additionalContext,
        ),
      );
      rethrow;
    }
  }

  /// Navigate to a prompt screen to request additional context for generating more hypotheses
  void requestMoreHypotheses(HypothesisOptionsNode hypothesisNode) {
    final promptNode = UserPromptNode(
      id: _uuid.v4(),
      sessionId: state.sessionId!,
      parentId: hypothesisNode.id,
      promptText:
          'What additional context can you provide to help generate more possible causes?\n\nFor example: additional symptoms, recent work done on the vehicle, specific conditions when the problem occurs, etc.',
      context: PromptContext(
        testsCompleted: 0,
        currentHypothesis: 'Generating additional hypotheses',
        source: PromptSource.hypothesis,
      ),
      createdAt: DateTime.now(),
    );

    // Add prompt as child of hypothesis node
    hypothesisNode.addChild(promptNode);

    // Navigate to the prompt with pushToHistory so user can go back
    navigateToNode(promptNode, pushToHistory: true);
  }

  /// Navigate to a prompt screen to collect context for generating a new test.
  /// The UserPromptNode (pivot) attaches to HypothesisSelectedNode as a sibling of tests.
  void requestNewTest(TestNode testNode) {
    final hypothesisNode = _findNearestHypothesisSelected(testNode);
    if (hypothesisNode == null) {
      state = state.copyWith(error: 'Cannot find hypothesis node to attach pivot');
      return;
    }

    final promptNode = UserPromptNode(
      id: _uuid.v4(),
      sessionId: state.sessionId!,
      parentId: hypothesisNode.id,
      promptText:
          'What additional context can you provide to help generate a new test?\n\nFor example: what you have already tried, specific symptoms you are noticing, tools or equipment available, etc.',
      context: PromptContext(
        testsCompleted: 0,
        currentHypothesis: testNode.instruction,
        source: PromptSource.test,
      ),
      createdAt: DateTime.now(),
    );

    // Add pivot prompt as child of HypothesisSelectedNode (sibling to tests)
    hypothesisNode.addChild(promptNode);

    // Navigate to the prompt with pushToHistory so user can go back
    navigateToNode(promptNode, pushToHistory: true);
  }

  /// Generate an alternative test based on user request.
  /// If [attachToNode] is provided the new test is added as its child;
  /// otherwise it falls back to the parent of [currentTestNode].
  Future<void> generateAlternativeTest({
    TestNode? currentTestNode,
    required String userRequest,
    DecisionNode? attachToNode,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();

      // Prefer the explicit attachment node (e.g. the UserPromptNode that
      // triggered this call); fall back to parent of the current test.
      final DecisionNode parent;
      if (attachToNode != null) {
        parent = attachToNode;
      } else {
        if (currentTestNode == null) throw Exception('No attachment node provided');
        final p = _findParent(currentTestNode);
        if (p == null) throw Exception('Cannot find parent node');
        parent = p;
      }

      final pivotTestResponse = await aiService.generatePivotTestFromRequest(
        DiagnosticSessionContextBuilder(
          state,
        ).buildGeneratePivotTestRequest(userContext: userRequest),
        sessionId: state.sessionId!,
        parentId: parent.id,
      );
      final alternativeTest = pivotTestResponse.test;

      parent.addChild(alternativeTest);

      state = state.copyWith(
        rootNode: state.rootNode,
        currentNode: alternativeTest,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => generateAlternativeTest(
          currentTestNode: currentTestNode,
          userRequest: userRequest,
          attachToNode: attachToNode,
        ),
      );
      rethrow;
    }
  }

  /// Get AI response to a user question without creating tree nodes
  Future<String> getAIResponse(
    String userQuestion, {
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final request = ctx.buildAIGeneralQuestionRequest(
        userQuestion,
        conversationHistory: conversationHistory,
      );
      final response = await aiService.generateAIGeneralQuestionAnswerFromRequest(request);
      return response.answer;
    } catch (e) {
      throw Exception('Failed to get AI response: $e');
    }
  }

  /// Get cached Technical Service Bulletins for this session
  ///
  /// Returns the TSBs that were fetched when follow-up questions were submitted.
  /// Does not make a new API call - uses the cached response from session start.
  TSBResponse? getTechnicalServiceBulletins() {
    return state.tsbResponse;
  }

  /// Handle custom user input at any time (DEPRECATED - use node-specific methods)
  /// Creates a branch from current node with user's observation/question
  Future<void> handleCustomUserInput(String userInput) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      if (state.currentNode == null) {
        throw Exception('No current node to branch from');
      }

      // Create a user prompt node with the custom input
      final ctx = DiagnosticSessionContextBuilder(state);
      final userPromptNode = UserPromptNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: state.currentNode!.id,
        promptText: 'User observation: $userInput',
        context: PromptContext(
          currentHypothesis: ctx.getCurrentHypothesisNameForContext(),
          testsCompleted: ctx.getTestCountForContext(),
          mechanicObservations: [userInput],
        ),
        createdAt: DateTime.now(),
      );

      // Add the prompt node to current node
      state.currentNode!.addChild(userPromptNode);

      // generateAIOptions removed - throw unimplemented
      throw UnimplementedError('AI options generation is not yet implemented');
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to process user input: $e',
      );
    }
  }

  /// Confirm diagnosis
  void confirmDiagnosis(DiagnosisNode diagnosis) {
    diagnosis.confirm();
    state = state.copyWith(rootNode: state.rootNode);
  }

  Future<String?> closeSession(DiagnosisNode diagnosis) async {
    if (state.sessionId == null || state.rootNode == null) return null;

    state = state.copyWith(isLoading: true, error: null);

    try {
      diagnosis.confirm();
      diagnosis.markRepairCompleted();

      // Save the full tree (includes updated diagnosis node flags)
      final nodes = <Map<String, dynamic>>[];
      _collectNodes(state.rootNode!, nodes);
      if (nodes.isNotEmpty) {
        await _diagnosticRepository.saveNodes(
          sessionId: state.sessionId!,
          nodes: nodes,
        );
      }

      // Mark session as completed with a timestamp (ISO8601 UTC string)
      final completedAt = DateTime.now().toUtc().toIso8601String();
      await _diagnosticRepository.updateSessionStatus(
        sessionId: state.sessionId!,
        status: 'completed',
        completedAtString: completedAt,
        finalDiagnosisId: diagnosis.id,
      );

      state = state.copyWith(
        rootNode: state.rootNode,
        isLoading: false,
        hasUnsavedChanges: false,
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to close session: $e',
      );
      return 'Failed to close session: $e';
    }
  }

  /// Handle follow-up question answers and generate hypotheses
  Future<void> submitFollowUpAnswers({
    required Map<String, String> answers,
  }) async {
    // Reuse existing hypotheses node if already generated
    final currentNode = state.currentNode;
    if (currentNode != null) {
      final existingHypotheses =
          currentNode.children.whereType<HypothesisOptionsNode>().firstOrNull;
      if (existingHypotheses != null) {
        state = state.copyWith(
          currentNode: existingHypotheses,
          followUpAnswers: answers,
        );
        return;
      }
    }

    // Persist answers to state immediately so they survive a failed attempt
    state = state.copyWith(isLoading: true, error: null, followUpAnswers: answers);

    try {
      final aiService = DiagnosticAIProvider.getService();

      final updatedState = state;

      // Generate initial hypotheses with follow-up context
      final ctx = DiagnosticSessionContextBuilder(updatedState);
      final hypothesesResponse = await aiService
          .generateInitialHypothesesFromRequest(
            ctx.buildInitialHypothesesRequest(),
          );
      final hypotheses = hypothesesResponse.hypotheses;

      // Create hypothesis options node as child of current follow-up node
      final hypothesesNode = HypothesisOptionsNode(
        id: _uuid.v4(),
        sessionId: updatedState.sessionId!,
        parentId: updatedState.currentNode!.id,
        options: hypotheses,
        source: HypothesisSource.aiInitial,
        createdAt: DateTime.now(),
      );

      // Add to current node's children
      updatedState.currentNode!.addChild(hypothesesNode);

      // Persist session to database now that hypotheses are generated.
      // Includes the initialQuestions node and hypotheses node so a hard quit
      // leaves the session in a resumable state with a clickable node.
      // Only do this once — guard prevents duplicate inserts if user retries.
      if (!_sessionPersistedToDB &&
          updatedState.sessionId != null &&
          updatedState.rootNode != null) {
        _sessionPersistedToDB = true;
        unawaited(
          _persistSessionToDB(
            updatedState.sessionId!,
            updatedState.rootNode!.id,
            updatedState.vehicle!,
            updatedState.dtcCodes,
            updatedState.symptoms,
            answers,
            additionalNodes: [updatedState.currentNode!, hypothesesNode],
          ),
        );
      }

      state = updatedState.copyWith(
        followUpAnswers: answers,
        currentNode: hypothesesNode,
        isLoading: false,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[submitFollowUpAnswers] ERROR: $e\n$st');
      }
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: () => submitFollowUpAnswers(answers: answers),
      );
    }
  }

  /// Mark repair as completed
  void markRepairCompleted(DiagnosisNode diagnosis) {
    diagnosis.markRepairCompleted();
    state = state.copyWith(rootNode: state.rootNode);
  }

  /// [TestAnalysisResultScreen] — generate a new pivot test and navigate to it
  Future<void> generateTestFromAnalysis() async {
    final pending = state.pendingTestResultNode;
    if (pending == null) return;

    // Reuse existing test if already generated from this result
    final existingTest = pending.children.whereType<TestNode>().firstOrNull;
    if (existingTest != null) {
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;
      state = state.copyWith(
        currentNode: existingTest,
        navigationHistory: newHistory,
        clearPendingAnalysis: true,
      );
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);

      // Attach new test to HypothesisSelectedNode as a sibling of existing tests
      final hypothesisNode = _findNearestHypothesisSelected(pending);
      if (hypothesisNode == null) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to find hypothesis node',
        );
        return;
      }

      final testResponse = await aiService.generatePivotTestFromRequest(
        ctx.buildGeneratePivotTestRequest(),
        sessionId: state.sessionId!,
        parentId: hypothesisNode.id,
      );

      hypothesisNode.addChild(testResponse.test);

      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: testResponse.test,
        navigationHistory: newHistory,
        isLoading: false,
        clearPendingAnalysis: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: generateTestFromAnalysis,
      );
    }
  }

  /// [TestAnalysisResultScreen] — generate new hypotheses after a failed path
  Future<void> generateHypothesesFromAnalysis() async {
    final pending = state.pendingTestResultNode;
    if (pending == null) return;

    // Reuse existing hypothesis options if already generated (check InitialQuestionsNode)
    final initialQuestionsNode = _findInitialQuestionsNode();
    final existingOptions = initialQuestionsNode?.children
        .whereType<HypothesisOptionsNode>()
        .where((n) => n.createdAt.isAfter(pending.createdAt))
        .firstOrNull;
    if (existingOptions != null) {
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;
      state = state.copyWith(
        currentNode: existingOptions,
        navigationHistory: newHistory,
        clearPendingAnalysis: true,
      );
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final pivotResponse = await aiService.generatePivotHypothesisFromRequest(
        ctx.buildGeneratePivotHypothesisRequest(),
      );

      // Attach pivot hypotheses to InitialQuestionsNode as a sibling of the original hypotheses
      final initialQNode = _findInitialQuestionsNode();
      if (initialQNode == null) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to find initial questions node for pivot hypotheses',
        );
        return;
      }

      final pivotNode = HypothesisOptionsNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: initialQNode.id,
        options: pivotResponse.hypotheses,
        source: HypothesisSource.aiPivot,
        createdAt: DateTime.now(),
      );

      initialQNode.addChild(pivotNode);

      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: pivotNode,
        navigationHistory: newHistory,
        isLoading: false,
        clearPendingAnalysis: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: generateHypothesesFromAnalysis,
      );
    }
  }

  /// [TestAnalysisResultScreen] — advance to the confirm diagnosis sub-screen
  void proceedToConfirmDiagnosis() {
    state = state.copyWith(pendingDiagnosisConfirmation: true);
  }

  /// [DiagnosisRecommendationScreen] — call AI to build a DiagnosisNode and navigate to it
  Future<void> generateAndConfirmDiagnosis() async {
    final pending = state.pendingTestResultNode;
    if (pending == null) return;

    // Reuse existing diagnosis if already generated from this result
    final existingDiagnosis =
        pending.children.whereType<DiagnosisNode>().firstOrNull;
    if (existingDiagnosis != null) {
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;
      state = state.copyWith(
        currentNode: existingDiagnosis,
        navigationHistory: newHistory,
        clearPendingAnalysis: true,
      );
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final response = await aiService.generateDiagnosisFromRequest(
        ctx.buildGenerateDiagnosisRequest(),
        sessionId: state.sessionId!,
        parentId: pending.id,
      );

      pending.addChild(response.diagnosis);

      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: response.diagnosis,
        navigationHistory: newHistory,
        isLoading: false,
        clearPendingAnalysis: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(e),
        pendingRetry: generateAndConfirmDiagnosis,
      );
    }
  }

  /// Reset session
  void resetSession() {
    _sessionPersistedToDB = false;
    state = DiagnosticSessionState();
  }

  /// Clear the current error so the UI can retry the last action
  void clearError() {
    state = state.copyWith(error: null, clearPendingRetry: true);
  }

  /// Retry the last failed action
  void retryLastAction() {
    final retry = state.pendingRetry;
    if (retry != null) {
      state = state.copyWith(error: null, clearPendingRetry: true);
      retry();
    }
  }

  /// Maps an exception to a user-friendly error message
  String _friendlyError(Object e) {
    if (e is FormatException) {
      return 'The AI response was malformed. Please try again.';
    }
    final msg = e.toString().toLowerCase();
    if (msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection refused') ||
        msg.contains('network')) {
      return 'Connection error. Please check your internet and try again.';
    }
    if (msg.contains('openai api error')) {
      return 'The AI service returned an error. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }

  /// Fetch TSBs for the current session — no-op if already cached or in flight
  Future<void> fetchTSBsIfNeeded() async {
    if (state.tsbResponse != null || state.isFetchingTSBs) return;

    state = state.copyWith(isFetchingTSBs: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final tsbResponse = await aiService
          .getTechnicalServiceBulletinsFromRequest(ctx.buildTSBRequest());
      state = state.copyWith(tsbResponse: tsbResponse, isFetchingTSBs: false);

      // Persist to DB cache
      if (state.sessionId != null) {
        unawaited(
          _diagnosticRepository.cacheTSBResponse(
            sessionId: state.sessionId!,
            tsbData: tsbResponse.toJson(),
          ),
        );
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[fetchTSBsIfNeeded] ERROR: $e');
      state = state.copyWith(isFetchingTSBs: false);
    }
  }

  // Helper methods for tree navigation
  DecisionNode? _findParent(DecisionNode node) {
    return _findParentInTree(state.rootNode, node);
  }

  DecisionNode? _findParentInTree(DecisionNode? current, DecisionNode target) {
    if (current == null) return null;
    for (final child in current.children) {
      if (child.id == target.id) return current;
      final found = _findParentInTree(child, target);
      if (found != null) return found;
    }
    return null;
  }

  /// Walk up the tree from [node] to find the nearest HypothesisSelectedNode ancestor.
  HypothesisSelectedNode? _findNearestHypothesisSelected(DecisionNode node) {
    DecisionNode? current = node;
    while (current != null) {
      if (current is HypothesisSelectedNode) return current;
      current = _findParent(current);
    }
    return null;
  }

  /// Find the InitialQuestionsNode (always a direct child of root).
  InitialQuestionsNode? _findInitialQuestionsNode() {
    return state.rootNode?.children
        .whereType<InitialQuestionsNode>()
        .firstOrNull;
  }

  /// Persist session and root node to database (non-blocking)
  Future<void> _persistSessionToDB(
    String sessionId,
    String rootId,
    Vehicle vehicle,
    List<String> dtcCodes,
    String symptoms,
    Map<String, String>? followUpAnswers, {
    List<DecisionNode>? additionalNodes,
  }) async {
    try {
      // Get current user ID from auth provider
      final currentUser = _ref.read(currentUserProvider);
      if (currentUser?.id == null) {
        // User not logged in - skip persistence
        return;
      }

      // Create session in database
      await _diagnosticRepository.createSession(
        sessionId: sessionId,
        userId: currentUser!.id,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        followUpAnswers: followUpAnswers,
      );

      // Create root node
      final rootNodeData = {
        'vehicleInfo': vehicle.toMap(),
        'dtcCodes': dtcCodes,
        'symptoms': symptoms,
      };

      await _diagnosticRepository.createRootNode(
        nodeId: rootId,
        sessionId: sessionId,
        nodeData: rootNodeData,
      );

      // Save any additional nodes (e.g. initialQuestions + hypotheses)
      if (additionalNodes != null && additionalNodes.isNotEmpty) {
        final nodes = <Map<String, dynamic>>[];
        for (final node in additionalNodes) {
          _collectNodes(node, nodes);
        }
        if (nodes.isNotEmpty) {
          // Deduplicate by ID — _collectNodes recurses into children, so a node
          // that is already a child of another in the list would be collected twice.
          final seen = <String>{};
          final uniqueNodes = nodes
              .where((n) => seen.add(n['id'] as String))
              .toList();
          await _diagnosticRepository.saveNodes(
            sessionId: sessionId,
            nodes: uniqueNodes,
          );
        }
      }
    } catch (e) {
      // Log silently - database persistence is non-critical
      if (kDebugMode) {
        print('[DiagnosticSessionNotifier] Error persisting session: $e');
      }
    }
  }

  /// Save the current session tree to database
  /// Call this when user saves/completes the session
  Future<void> saveSessionToDB() async {
    if (state.sessionId == null || state.rootNode == null) return;

    try {
      // Collect all nodes from the tree
      final nodes = <Map<String, dynamic>>[];
      _collectNodes(state.rootNode!, nodes);

      // Save all nodes
      if (nodes.isNotEmpty) {
        await _diagnosticRepository.saveNodes(
          sessionId: state.sessionId!,
          nodes: nodes,
        );
      }

      // Mark as saved after successful save
      state = state.copyWith(hasUnsavedChanges: false);
    } catch (e) {
      state = state.copyWith(error: 'Failed to save session: $e');
    }
  }

  /// Revert session to last saved state by resetting unsaved flag
  /// Note: Session remains in database but any unsaved changes are discarded
  void revertUnsavedChanges() {
    // Simply reset to mark no unsaved changes - the user chose not to save
    state = state.copyWith(hasUnsavedChanges: false);
  }

  /// Recursively collect all nodes from the tree
  void _collectNodes(DecisionNode node, List<Map<String, dynamic>> nodes) {
    final nodeData = {
      'id': node.id,
      'session_id': node.sessionId,
      'parent_id': node.parentId,
      'node_type': _getNodeType(node),
      'depth': _calculateNodeDepth(node),
      'node_data': _buildNodeData(node),
      'created_at': node.createdAt.toUtc().toIso8601String(),
    };

    nodes.add(nodeData);

    // Recursively add children
    for (final child in node.children) {
      _collectNodes(child, nodes);
    }
  }

  /// Build JSON-safe payload for node_data column.
  /// We intentionally omit structural fields that already exist as top-level DB columns.
  Map<String, dynamic> _buildNodeData(DecisionNode node) {
    final data = Map<String, dynamic>.from(node.toJson());

    data.remove('id');
    data.remove('sessionId');
    data.remove('parentId');
    data.remove('type');
    data.remove('createdAt');
    data.remove('children');

    return _sanitizeJsonMap(data);
  }

  Map<String, dynamic> _sanitizeJsonMap(Map<String, dynamic> input) {
    final out = <String, dynamic>{};

    input.forEach((key, value) {
      out[key] = _sanitizeJsonValue(value);
    });

    return out;
  }

  dynamic _sanitizeJsonValue(dynamic value) {
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }

    if (value is Map) {
      return _sanitizeJsonMap(Map<String, dynamic>.from(value));
    }

    if (value is List) {
      return value.map(_sanitizeJsonValue).toList();
    }

    // Fallback for any unexpected type.
    return value.toString();
  }

  /// Get the node type string for a node
  String _getNodeType(DecisionNode node) {
    if (node is RootNode) return 'root';
    if (node is InitialQuestionsNode) return 'initialQuestions';
    if (node is HypothesisOptionsNode) return 'hypothesisOptions';
    if (node is HypothesisSelectedNode) return 'hypothesisSelected';
    if (node is TestNode) return 'test';
    if (node is TestResultNode) return 'testResult';
    if (node is DiagnosisNode) return 'diagnosis';
    if (node is UserPromptNode) return 'userPrompt';
    if (node is AIGeneratedOptionsNode) return 'aiGeneratedOptions';
    return 'unknown';
  }

  /// Calculate depth of a node (distance from root)
  int _calculateNodeDepth(DecisionNode node) {
    // Estimate based on node type (simple heuristic)
    switch (_getNodeType(node)) {
      case 'root':
        return 0;
      case 'initialQuestions':
        return 1;
      case 'hypothesisOptions':
      case 'userPrompt':
        return 2;
      case 'hypothesisSelected':
        return 3;
      case 'test':
        return 4;
      case 'testResult':
      case 'aiGeneratedOptions':
        return 5;
      case 'diagnosis':
        return 6;
      default:
        return 1;
    }
  }

  /// Load a session from the database
  Future<void> loadSessionFromDB(String sessionId) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final result = await _diagnosticRepository.loadSession(sessionId);
      final sessionData = result.session;
      final nodeRows = result.nodes;

      if (sessionData == null || nodeRows.isEmpty) {
        state = state.copyWith(isLoading: false, error: 'Session not found');
        return;
      }

      // Reconstruct tree from nodes
      // TODO: Implement proper deserialization based on node types
      // For now, this is a placeholder

      state = state.copyWith(
        isLoading: false,
        sessionId: sessionData['id'] as String,
        // rootNode: reconstructedRoot,
        // vehicle: sessionData['vehicle'],
        // dtcCodes: List<String>.from(sessionData['dtc_codes'] ?? []),
        // symptoms: sessionData['symptoms'],
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load session: $e',
      );
    }
  }
}

/// Provider for diagnostic session
final diagnosticSessionProvider =
    StateNotifierProvider<DiagnosticSessionNotifier, DiagnosticSessionState>(
      (ref) => DiagnosticSessionNotifier(ref),
    );
