import 'dart:async';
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
import 'package:mychanic/services/diagnostic_ai_provider.dart';
import 'package:mychanic/services/vehicle_repository.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_test_request.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
import 'package:mychanic/models/requests/generate_diagnosis_request.dart';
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
    );
  }

  /// Check if can go back in navigation history
  bool get canGoBack =>
      navigationHistory.isNotEmpty || pendingTestResultNode != null;
}

/// Notifier for managing diagnostic session
class DiagnosticSessionNotifier extends StateNotifier<DiagnosticSessionState> {
  DiagnosticSessionNotifier() : super(DiagnosticSessionState());

  final _uuid = const Uuid();
  final _vehicleRepository = VehicleRepository();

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
      final testResponse = await aiService.generateTestFromRequest(
        GenerateTestRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          selectedHypothesis: selectedHypothesis,
          model: 'gpt-4',
          priorTests: [],
        ),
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
      final analysis = await aiService.generateTestAnalysisFromRequest(
        TestAnalysisRequest(
          hypothesisName: _getCurrentHypothesisName(),
          testInstruction: testNode.instruction,
          resultText: selectedText,
          resultInterpretation: interpretation,
          currentConfidence: _getCurrentConfidence(),
          model: 'gpt-4',
        ),
      );

      switch (analysis.decision) {
        case TestAnalysisDecision.readyForDiagnosis:
          // Show DiagnosisRecommendationScreen — user confirms before finalising
          state = state.copyWith(
            pendingTestResultNode: testResultNode,
            pendingAnalysis: analysis,
            isLoading: false,
          );

        case TestAnalysisDecision.continueTesting:
          // Auto-generate a follow-up test — child of testResultNode.
          final testResponse = await aiService.generatePivotTestFromRequest(
            GeneratePivotTestRequest(
              vehicle: state.vehicle!,
              dtcCodes: state.dtcCodes,
              symptoms: state.symptoms,
              hypothesisName: _getCurrentHypothesisName(),
              priorTests: _getTestHistory(),
              priorResults: _getResultHistory(),
              model: 'gpt-4',
            ),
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
          );

        case TestAnalysisDecision.pivot:
          // Auto-generate new hypotheses — child of testResultNode.
          final pivotResponse = await aiService
              .generatePivotHypothesisFromRequest(
                GeneratePivotHypothesisRequest(
                  vehicle: state.vehicle!,
                  symptoms: state.symptoms,
                  dtcCodes: state.dtcCodes,
                  failedHypothesis: _getCurrentHypothesisName(),
                  testsPerformed: _getTestHistory(),
                  testResults: _getResultHistory(),
                  model: 'gpt-4',
                ),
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
        final pivotResponse = await aiService
            .generatePivotHypothesisFromRequest(
              GeneratePivotHypothesisRequest(
                vehicle: state.vehicle!,
                symptoms: state.symptoms,
                dtcCodes: state.dtcCodes,
                failedHypothesis: _getCurrentHypothesisName(),
                testsPerformed: _getTestHistory(),
                testResults: _getResultHistory(),
                additionalContext: userResponse,
                model: 'gpt-4',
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
      final testResponse = await aiService.generateTestFromRequest(
        GenerateTestRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          selectedHypothesis: tempHypothesis,
          model: 'gpt-4',
          priorTests: _getTestHistory(),
        ),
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
      final hypothesisResponse = await aiService.generateHypothesisFromRequest(
        GenerateHypothesisRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          model: 'gpt-4',
        ),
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
        GeneratePivotTestRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          hypothesisName: _getCurrentHypothesisName(),
          priorTests: _getTestHistory(),
          priorResults: _getResultHistory(),
          userContext: userRequest,
          model: 'gpt-4',
        ),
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
      final response = await aiService.getGeneralResponse(
        sessionId: state.sessionId!,
        userQuestion: userQuestion,
        context:
            'Current hypothesis: ${_getCurrentHypothesisName()}, Tests completed: ${_getTestHistory().length}',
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
      final userPromptNode = UserPromptNode(
        id: _uuid.v4(),
        sessionId: state.sessionId!,
        parentId: state.currentNode!.id,
        promptText: 'User observation: $userInput',
        context: PromptContext(
          currentHypothesis: _getCurrentHypothesisName(),
          testsCompleted: _getTestHistory().length,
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

  /// Save the diagnosis to the record and mark the repair as attempted in one step.
  void closeSession(DiagnosisNode diagnosis) {
    diagnosis.confirm();
    diagnosis.markRepairCompleted();
    state = state.copyWith(rootNode: state.rootNode);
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

      // Generate initial hypotheses with follow-up context
      final hypothesesResponse = await aiService
          .generateInitialHypothesesFromRequest(
            InitialHypothesesRequest(
              vehicle: updatedState.vehicle!,
              dtcCodes: updatedState.dtcCodes,
              symptoms: updatedState.symptoms,
              model: 'gpt-4',
              additionalContext: answers,
            ),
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
      final tsbRequest = TSBRequest(
        vehicle: updatedState.vehicle!,
        dtcCodes: updatedState.dtcCodes,
        symptoms: updatedState.symptoms,
        model: 'gpt-4', // TODO: Make configurable
        followUpAnswers: answers,
      );

      final tsbResponse = await aiService
          .getTechnicalServiceBulletinsFromRequest(tsbRequest);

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
      final testResponse = await aiService.generatePivotTestFromRequest(
        GeneratePivotTestRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          hypothesisName: _getCurrentHypothesisName(),
          priorTests: _getTestHistory(),
          priorResults: _getResultHistory(),
          model: 'gpt-4',
        ),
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
      final pivotResponse = await aiService.generatePivotHypothesisFromRequest(
        GeneratePivotHypothesisRequest(
          vehicle: state.vehicle!,
          symptoms: state.symptoms,
          dtcCodes: state.dtcCodes,
          failedHypothesis: _getCurrentHypothesisName(),
          testsPerformed: _getTestHistory(),
          testResults: _getResultHistory(),
          model: 'gpt-4',
        ),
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
      final response = await aiService.generateDiagnosisFromRequest(
        GenerateDiagnosisRequest(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          hypothesisName: _getCurrentHypothesisName(),
          currentConfidence: _getCurrentConfidence(),
          testsPerformed: _getTestHistory(),
          testResults: _getResultHistory(),
          model: 'gpt-4',
        ),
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

  // Helper methods
  String _getCurrentHypothesisName() {
    // Walk up the tree to find the selected hypothesis
    DecisionNode? node = state.currentNode;
    while (node != null) {
      if (node is HypothesisSelectedNode) {
        return node.selectedName;
      }
      node = _findParent(node);
    }
    return 'Unknown';
  }

  int _getCurrentConfidence() {
    DecisionNode? node = state.currentNode;
    while (node != null) {
      if (node is HypothesisSelectedNode) {
        return node.confidence;
      }
      node = _findParent(node);
    }
    return 50;
  }

  List<String> _getTestHistory() {
    final tests = <String>[];
    _collectTests(state.rootNode, tests);
    return tests;
  }

  void _collectTests(DecisionNode? node, List<String> tests) {
    if (node == null) return;
    if (node is TestNode) {
      tests.add(node.instruction);
    }
    for (final child in node.children) {
      _collectTests(child, tests);
    }
  }

  List<String> _getResultHistory() {
    final results = <String>[];
    _collectResults(state.rootNode, results);
    return results;
  }

  void _collectResults(DecisionNode? node, List<String> results) {
    if (node == null) return;
    if (node is TestResultNode) {
      results.add(node.selectedText);
    }
    for (final child in node.children) {
      _collectResults(child, results);
    }
  }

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
}

/// Provider for diagnostic session
final diagnosticSessionProvider =
    StateNotifierProvider<DiagnosticSessionNotifier, DiagnosticSessionState>(
      (ref) => DiagnosticSessionNotifier(),
    );
