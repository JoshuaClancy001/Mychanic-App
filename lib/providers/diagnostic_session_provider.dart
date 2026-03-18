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

  /// Pending test result analysis — presented on TestAnalysisResultScreen
  final TestResultNode? pendingTestResultNode;
  final TestAnalysisResponse? pendingAnalysis;

  /// Whether the user has moved from analysis screen to the confirm diagnosis sub-screen
  final bool pendingDiagnosisConfirmation;

  /// Whether the session has unsaved changes (marked dirty after any decision)
  final bool hasUnsavedChanges;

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
    this.pendingTestResultNode,
    this.pendingAnalysis,
    this.pendingDiagnosisConfirmation = false,
    this.hasUnsavedChanges = false,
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
    TestResultNode? pendingTestResultNode,
    TestAnalysisResponse? pendingAnalysis,
    bool? pendingDiagnosisConfirmation,
    bool? hasUnsavedChanges,
    bool clearPendingAnalysis = false,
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
      tsbResponse: tsbResponse ?? this.tsbResponse,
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

  /// Start a new diagnostic session
  Future<void> startNewSession({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) async {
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

  /// Select a hypothesis
  Future<void> selectHypothesis(
    Hypothesis selectedHypothesis,
    HypothesisOptionsNode parentNode,
  ) async {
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

      parentNode.addChild(selectedNode);

      // Generate first test — attach to selectedNode so the test is a child
      // of the HypothesisSelectedNode, not a sibling of it.
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final testResponse = await aiService.generateTestFromRequest(
        ctx.buildGenerateTestRequest(selectedHypothesis),
        sessionId: state.sessionId!,
        parentId: selectedNode.id,
      );
      final test = testResponse.test;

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
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to select hypothesis: $e',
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
    state = state.copyWith(isLoading: true, error: null);

    try {
      // Mark test as completed
      testNode.completedAt = DateTime.now();

      // Create test result node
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

      testNode.addChild(testResultNode);

      // Analyze the result
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final analysis = await aiService.generateTestAnalysisFromRequest(
        ctx.buildTestAnalysisRequest(
          testInstruction: testNode.instruction,
          resultText: selectedText,
          resultInterpretation: interpretation,
        ),
      );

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
          // Auto-generate a follow-up test (continuation, not pivot) — child of testResultNode.
          final currentHypothesis = ctx.getCurrentHypothesisObject();
          if (currentHypothesis != null) {
            final testResponse = await aiService.generateTestFromRequest(
              ctx.buildGenerateTestRequest(currentHypothesis),
              sessionId: state.sessionId!,
              parentId: testResultNode.id,
            );
            testResultNode.addChild(testResponse.test);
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
          // Auto-generate new hypotheses — child of testResultNode.
          final pivotResponse = await aiService
              .generatePivotHypothesisFromRequest(
                ctx.buildGeneratePivotHypothesisRequest(),
              );
          final pivotNode = HypothesisOptionsNode(
            id: _uuid.v4(),
            sessionId: state.sessionId!,
            parentId: testResultNode.id,
            options: pivotResponse.hypotheses,
            source: HypothesisSource.aiPivot,
            createdAt: DateTime.now(),
          );
          testResultNode.addChild(pivotNode);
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
        error: 'Failed to record test result: $e',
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
      // Check if this prompt is for generating a new test
      final parent = _findParent(promptNode);
      if (promptNode.context.source == PromptSource.test ||
          parent is TestNode) {
        // Generate a new test — attach as child of the UserPromptNode so the
        // tree reads: TestNode → UserPromptNode → NewTestNode.
        state = state.copyWith(isLoading: false);
        await generateAlternativeTest(
          currentTestNode: parent is TestNode
              ? parent
              : (state.currentNode as TestNode),
          userRequest: userResponse,
          attachToNode: promptNode,
        );
        return;
      }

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
        error: 'Failed to process response: $e',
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
        error: 'Failed to generate test: $e',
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
        error: 'Failed to generate more hypotheses: $e',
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

  /// Navigate to a prompt screen to collect context for generating a new test
  void requestNewTest(TestNode testNode) {
    final promptNode = UserPromptNode(
      id: _uuid.v4(),
      sessionId: state.sessionId!,
      parentId: testNode.id,
      promptText:
          'What additional context can you provide to help generate a new test?\n\nFor example: what you have already tried, specific symptoms you are noticing, tools or equipment available, etc.',
      context: PromptContext(
        testsCompleted: 0,
        currentHypothesis: testNode.instruction,
        source: PromptSource.test,
      ),
      createdAt: DateTime.now(),
    );

    // Add prompt as child of test node
    testNode.addChild(promptNode);

    // Navigate to the prompt with pushToHistory so user can go back
    navigateToNode(promptNode, pushToHistory: true);
  }

  /// Generate an alternative test based on user request.
  /// If [attachToNode] is provided the new test is added as its child;
  /// otherwise it falls back to a sibling of [currentTestNode].
  Future<void> generateAlternativeTest({
    required TestNode currentTestNode,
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
        error: 'Failed to generate alternative test: $e',
      );
      rethrow;
    }
  }

  /// Get AI response to a user question without creating tree nodes
  Future<String> getAIResponse(String userQuestion) async {
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final response = await aiService.getGeneralResponse(
        sessionId: state.sessionId!,
        userQuestion: userQuestion,
        context: ctx
            .buildAIGeneralQuestionRequest(userQuestion)
            .diagnosticContext,
      );
      return response;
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

  Future<void> closeSession(DiagnosisNode diagnosis) async {
    if (state.sessionId == null || state.rootNode == null) return;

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
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to close session: $e',
      );
    }
  }

  /// Handle follow-up question answers and generate hypotheses
  Future<void> submitFollowUpAnswers({
    required Map<String, String> answers,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();

      // Store the follow-up answers
      final updatedState = state.copyWith(followUpAnswers: answers);

      // Persist session to database now that follow-up questions are answered
      if (updatedState.sessionId != null && updatedState.rootNode != null) {
        unawaited(
          _persistSessionToDB(
            updatedState.sessionId!,
            updatedState.rootNode!.id,
            updatedState.vehicle!,
            updatedState.dtcCodes,
            updatedState.symptoms,
            answers,
          ),
        );
      }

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

      // Fetch TSBs now that the session is officially starting
      final tsbResponse = await aiService
          .getTechnicalServiceBulletinsFromRequest(ctx.buildTSBRequest());

      state = updatedState.copyWith(
        followUpAnswers: answers,
        currentNode: hypothesesNode,
        tsbResponse: tsbResponse,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to process follow-up answers: $e',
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

    state = state.copyWith(isLoading: true, clearPendingAnalysis: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final testResponse = await aiService.generatePivotTestFromRequest(
        ctx.buildGeneratePivotTestRequest(),
        sessionId: state.sessionId!,
        parentId: pending.id,
      );

      pending.addChild(testResponse.test);

      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: testResponse.test,
        navigationHistory: newHistory,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to generate test: $e',
      );
    }
  }

  /// [TestAnalysisResultScreen] — generate new hypotheses after a failed path
  Future<void> generateHypothesesFromAnalysis() async {
    final pending = state.pendingTestResultNode;
    if (pending == null) return;

    state = state.copyWith(isLoading: true, clearPendingAnalysis: true);
    try {
      final aiService = DiagnosticAIProvider.getService();
      final ctx = DiagnosticSessionContextBuilder(state);
      final pivotResponse = await aiService.generatePivotHypothesisFromRequest(
        ctx.buildGeneratePivotHypothesisRequest(),
      );

      final pivotNode = HypothesisOptionsNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: pending.id,
        options: pivotResponse.hypotheses,
        source: HypothesisSource.aiPivot,
        createdAt: DateTime.now(),
      );

      pending.addChild(pivotNode);

      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: pivotNode,
        navigationHistory: newHistory,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to generate hypotheses: $e',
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

    state = state.copyWith(isLoading: true, clearPendingAnalysis: true);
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
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to generate diagnosis: $e',
      );
    }
  }

  /// Reset session
  void resetSession() {
    state = DiagnosticSessionState();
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

  /// Persist session and root node to database (non-blocking)
  Future<void> _persistSessionToDB(
    String sessionId,
    String rootId,
    Vehicle vehicle,
    List<String> dtcCodes,
    String symptoms,
    Map<String, String>? followUpAnswers,
  ) async {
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
      'node_data': <String, dynamic>{},
      'created_at': node.createdAt.toUtc().toIso8601String(),
    };

    nodes.add(nodeData);

    // Recursively add children
    for (final child in node.children) {
      _collectNodes(child, nodes);
    }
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
