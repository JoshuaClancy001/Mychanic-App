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
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/requests/ai_general_question_request.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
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
    );
  }

  /// Check if can go back in navigation history
  bool get canGoBack => navigationHistory.isNotEmpty;
}

/// Notifier for managing diagnostic session
class DiagnosticSessionNotifier extends StateNotifier<DiagnosticSessionState> {
  DiagnosticSessionNotifier() : super(DiagnosticSessionState());

  final _uuid = const Uuid();

  /// Start a new diagnostic session
  Future<void> startNewSession({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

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

      // Create initial follow-up questions node (don't generate hypotheses yet)
      final followUpNode = InitialQuestionsNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: rootId,
        createdAt: DateTime.now(),
      );

      root.addChild(followUpNode);

      state = state.copyWith(
        sessionId: sessionId,
        rootNode: root,
        currentNode: followUpNode,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to start session: $e',
      );
    }
  }

  /// Load a complete example diagnostic tree
  /// Used to demonstrate the full flow without step-by-step progression
  Future<void> loadExampleTree({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final sessionId = _uuid.v4();
      final aiService = DiagnosticAIProvider.getService();

      // Generate the complete example tree from the AI service
      final root = await aiService.generateCompleteExampleTree(
        sessionId: sessionId,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
      );

      // Set the root as current node to start navigating
      state = state.copyWith(
        sessionId: sessionId,
        rootNode: root,
        currentNode: root,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load example tree: $e',
      );
    }
  }

  /// Select a hypothesis
  Future<void> selectHypothesis(
    Hypothesis selectedHypothesis,
    HypothesisOptionsNode parentNode,
  ) async {
    // Check if this hypothesis was already selected before
    HypothesisSelectedNode? existingSelectedNode;
    try {
      existingSelectedNode = parentNode.children
          .whereType<HypothesisSelectedNode>()
          .firstWhere((node) => node.selectedOptionId == selectedHypothesis.id);
    } catch (e) {
      // Not found, will create new node
    }

    if (existingSelectedNode != null &&
        existingSelectedNode.children.isNotEmpty) {
      // Navigate to the existing test node instead of creating a new one
      final existingTest = existingSelectedNode.children.first;

      // Push current node to history before navigating
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: existingTest,
        navigationHistory: newHistory,
        isLoading: false,
      );
      return;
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

      parentNode.addChild(selectedNode);

      // Generate first test using request/response pattern
      final aiService = DiagnosticAIProvider.getService();

      // Build the test request with full context
      final testRequest = GenerateTestRequest(
        vehicle: state.vehicle!,
        dtcCodes: state.dtcCodes,
        symptoms: state.symptoms,
        selectedHypothesis: selectedHypothesis,
        model: 'gpt-4',
        additionalContext: state.followUpAnswers,
        priorTests: [],
      );

      // Call new generateTestFromRequest method
      final testResponse = await aiService.generateTestFromRequest(
        testRequest,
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

      final analysisRequest = TestAnalysisRequest(
        hypothesisName: _getCurrentHypothesisName(),
        testInstruction: testNode.instruction,
        resultText: selectedText,
        resultInterpretation: interpretation,
        currentConfidence: _getCurrentConfidence(),
        model: 'gpt-4',
      );

      final analysisResponse = await aiService.generateTestAnalysisFromRequest(
        analysisRequest,
      );

      // Route based on analysis decision
      switch (analysisResponse.decision) {
        case TestAnalysisDecision.pivot:
          // Option 3: PIVOT - Results don't match hypothesis
          // Generate alternative hypotheses for the user to choose from
          final pivotHypotheses = await aiService.generatePivotHypotheses(
            vehicle: state.vehicle!,
            dtcCodes: state.dtcCodes,
            symptoms: state.symptoms,
            failedHypothesis: _getCurrentHypothesisName(),
            testsPerformed: _getTestHistory(),
            testResults: _getResultHistory(),
          );

          final pivotNode = HypothesisOptionsNode(
            id: _uuid.v4(),
            sessionId: state.sessionId!,
            parentId: testResultNode.id,
            options: pivotHypotheses,
            source: HypothesisSource.aiPivot,
            createdAt: DateTime.now(),
          );

          testResultNode.addChild(pivotNode);

          // Push current node to history
          final newHistory = state.currentNode != null
              ? [...state.navigationHistory, state.currentNode!]
              : state.navigationHistory;

          state = state.copyWith(
            currentNode: pivotNode,
            navigationHistory: newHistory,
            isLoading: false,
          );
          break;

        case TestAnalysisDecision.readyForDiagnosis:
          // Option 2: READY FOR DIAGNOSIS - AI recommends but mechanic chooses
          // Show recommendation card with three mechanic action options
          final recommendationNode = AIGeneratedOptionsNode(
            id: _uuid.v4(),
            sessionId: state.sessionId!,
            parentId: testResultNode.id,
            prompt: analysisResponse.reasoning,
            options: [
              'Mark as Diagnosed',
              'Run another test',
              'Generate New Hypothesis',
            ],
            isDiagnosisRecommendation: true,
            createdAt: DateTime.now(),
          );

          testResultNode.addChild(recommendationNode);

          // Push current node to history
          final newHistory = state.currentNode != null
              ? [...state.navigationHistory, state.currentNode!]
              : state.navigationHistory;

          state = state.copyWith(
            currentNode: recommendationNode,
            navigationHistory: newHistory,
            isLoading: false,
          );
          break;

        case TestAnalysisDecision.continueTesting:
          // Option 1: CONTINUE TESTING - Most common path
          // Generate the next test to perform
          final nextTest = await aiService.generateTestFromRequest(
            GenerateTestRequest(
              selectedHypothesis: Hypothesis(
                id: _uuid.v4(),
                name: _getCurrentHypothesisName(),
                confidence: _getCurrentConfidence(),
                reasoning: 'Continuing diagnosis on current hypothesis',
                estimatedTimeMinutes: 30,
                difficulty: DifficultyLevel.moderate,
              ),
              vehicle: state.vehicle!,
              dtcCodes: state.dtcCodes,
              symptoms: state.symptoms,
              model: 'gpt-4',
            ),
            sessionId: state.sessionId!,
            parentId: testResultNode.id,
          );

          testResultNode.addChild(nextTest.test);

          // Push current node to history
          final newHistory = state.currentNode != null
              ? [...state.navigationHistory, state.currentNode!]
              : state.navigationHistory;

          state = state.copyWith(
            currentNode: nextTest.test,
            navigationHistory: newHistory,
            isLoading: false,
          );
          break;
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
        // Generate a new test based on the user's context
        state = state.copyWith(isLoading: false);
        await generateAlternativeTest(
          currentTestNode: parent is TestNode
              ? parent
              : (state.currentNode as TestNode),
          userRequest: userResponse,
        );
        return;
      }

      // Check if this prompt is for generating more hypotheses
      if (parent is HypothesisOptionsNode) {
        // This is a request for more hypotheses - create a NEW hypothesis node
        // TODO: Replace with actual AI generation later
        final newHypothesisNode = HypothesisOptionsNode(
          id: _uuid.v4(),
          sessionId: state.sessionId!,
          parentId: promptNode.id,
          source: HypothesisSource.userPromptResponse,
          options: [
            Hypothesis(
              id: _uuid.v4(),
              name: 'Alternative Hypothesis Based on Context 1',
              confidence: 75,
              reasoning:
                  'Based on your additional context: "$userResponse", this could be a likely cause.',
              estimatedTimeMinutes: 30,
              difficulty: DifficultyLevel.moderate,
            ),
            Hypothesis(
              id: _uuid.v4(),
              name: 'Alternative Hypothesis Based on Context 2',
              confidence: 65,
              reasoning:
                  'Considering the new information provided, this is another potential cause worth investigating.',
              estimatedTimeMinutes: 45,
              difficulty: DifficultyLevel.complex,
            ),
            Hypothesis(
              id: _uuid.v4(),
              name: 'Alternative Hypothesis Based on Context 3',
              confidence: 55,
              reasoning:
                  'This less common issue aligns with the additional details you\'ve shared.',
              estimatedTimeMinutes: 20,
              difficulty: DifficultyLevel.easy,
            ),
          ],
          createdAt: DateTime.now(),
        );

        // Add new hypothesis node as child of the prompt node
        promptNode.addChild(newHypothesisNode);

        // Navigate to the new hypothesis options node
        navigateToNode(newHypothesisNode);
        state = state.copyWith(isLoading: false);
        return;
      }

      // Normal prompt response flow
      final aiService = DiagnosticAIProvider.getService();
      final aiOptions = await aiService.generateAIOptions(
        sessionId: state.sessionId!,
        parentId: promptNode.id,
        userResponse: userResponse,
        originalPrompt: promptNode.promptText,
      );

      promptNode.addChild(aiOptions);

      // Push current node to history
      final newHistory = state.currentNode != null
          ? [...state.navigationHistory, state.currentNode!]
          : state.navigationHistory;

      state = state.copyWith(
        currentNode: aiOptions,
        navigationHistory: newHistory,
        isLoading: false,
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

      // Create a hypothesis object from the selected option
      final hypothesis = Hypothesis(
        id: _uuid.v4(),
        name: selectedOption,
        confidence: 50, // Default confidence for user-selected options
        reasoning: 'Selected from AI-generated options',
        estimatedTimeMinutes: 30,
        difficulty: DifficultyLevel.moderate,
      );

      // Build the test request using the new request/response pattern
      final testRequest = GenerateTestRequest(
        vehicle: state.vehicle!,
        dtcCodes: state.dtcCodes,
        symptoms: state.symptoms,
        selectedHypothesis: hypothesis,
        model: 'gpt-4',
        additionalContext: state.followUpAnswers,
        priorTests: _getTestHistory(),
      );

      // Call generateTestFromRequest with the new pattern
      final testResponse = await aiService.generateTestFromRequest(
        testRequest,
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

  /// Handle mechanic's choice from the diagnosis recommendation card
  /// Options: 'Mark as Diagnosed', 'Run another test', 'Generate New Hypothesis'
  Future<void> selectDiagnosisRecommendation({
    required AIGeneratedOptionsNode recommendationNode,
    required String selectedAction,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();

      if (selectedAction == 'Mark as Diagnosed') {
        // Generate the diagnosis
        final diagnosis = await aiService.generateDiagnosis(
          sessionId: state.sessionId!,
          parentId: recommendationNode.id,
          hypothesisName: _getCurrentHypothesisName(),
          vehicle: state.vehicle!,
          testsPerformed: _getTestHistory(),
          testResults: _getResultHistory(),
        );

        recommendationNode.addChild(diagnosis);

        // Push current node to history
        final newHistory = state.currentNode != null
            ? [...state.navigationHistory, state.currentNode!]
            : state.navigationHistory;

        state = state.copyWith(
          currentNode: diagnosis,
          navigationHistory: newHistory,
          isLoading: false,
        );
      } else if (selectedAction == 'Run another test') {
        // Generate the next test
        final nextTest = await aiService.generateTestFromRequest(
          GenerateTestRequest(
            selectedHypothesis: Hypothesis(
              id: _uuid.v4(),
              name: _getCurrentHypothesisName(),
              confidence: _getCurrentConfidence(),
              reasoning: 'Continuing diagnosis on current hypothesis',
              estimatedTimeMinutes: 30,
              difficulty: DifficultyLevel.moderate,
            ),
            vehicle: state.vehicle!,
            dtcCodes: state.dtcCodes,
            symptoms: state.symptoms,
            model: 'gpt-4',
            additionalContext: state.followUpAnswers,
            priorTests: _getTestHistory(),
          ),
          sessionId: state.sessionId!,
          parentId: recommendationNode.id,
        );

        recommendationNode.addChild(nextTest.test);

        // Push current node to history
        final newHistory = state.currentNode != null
            ? [...state.navigationHistory, state.currentNode!]
            : state.navigationHistory;

        state = state.copyWith(
          currentNode: nextTest.test,
          navigationHistory: newHistory,
          isLoading: false,
        );
      } else if (selectedAction == 'Generate New Hypothesis') {
        // Generate pivot hypotheses
        final pivotHypotheses = await aiService.generatePivotHypotheses(
          vehicle: state.vehicle!,
          dtcCodes: state.dtcCodes,
          symptoms: state.symptoms,
          failedHypothesis: _getCurrentHypothesisName(),
          testsPerformed: _getTestHistory(),
          testResults: _getResultHistory(),
        );

        final pivotNode = HypothesisOptionsNode(
          id: _uuid.v4(),
          sessionId: state.sessionId!,
          parentId: recommendationNode.id,
          options: pivotHypotheses,
          source: HypothesisSource.aiPivot,
          createdAt: DateTime.now(),
        );

        recommendationNode.addChild(pivotNode);

        // Push current node to history
        final newHistory = state.currentNode != null
            ? [...state.navigationHistory, state.currentNode!]
            : state.navigationHistory;

        state = state.copyWith(
          currentNode: pivotNode,
          navigationHistory: newHistory,
          isLoading: false,
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to handle diagnosis recommendation: $e',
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
      final newHypotheses = await aiService.generateAdditionalHypotheses(
        vehicle: state.vehicle!,
        dtcCodes: state.dtcCodes,
        symptoms: state.symptoms,
        existingHypotheses: node.options.map((h) => h.name).toList(),
        additionalContext: additionalContext,
      );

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

  /// Generate an alternative test based on user request
  Future<void> generateAlternativeTest({
    required TestNode currentTestNode,
    required String userRequest,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();
      final parentNode = _findParent(currentTestNode);

      if (parentNode == null) {
        throw Exception('Cannot find parent node');
      }

      final alternativeTest = await aiService.generateCustomTest(
        sessionId: state.sessionId!,
        parentId: parentNode.id,
        hypothesisName: _getCurrentHypothesisName(),
        vehicle: state.vehicle!,
        userRequest: userRequest,
        priorTests: _getTestHistory(),
      );

      // Add the alternative test as a sibling to current test
      parentNode.addChild(alternativeTest);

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

      final context =
          'Current hypothesis: ${_getCurrentHypothesisName()}, Tests completed: ${_getTestHistory().length}';

      final request = AIGeneralQuestionRequest(
        userQuestion: userQuestion,
        diagnosticContext: context,
        model: 'gpt-4',
      );

      final response = await aiService
          .generateAIGeneralQuestionAnswerFromRequest(request);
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

      // Generate AI options based on user input
      final aiService = DiagnosticAIProvider.getService();
      final aiOptions = await aiService.generateAIOptions(
        sessionId: state.sessionId!,
        parentId: userPromptNode.id,
        userResponse: userInput,
        originalPrompt:
            'User initiated: What should we investigate based on this observation?',
      );

      userPromptNode.addChild(aiOptions);

      state = state.copyWith(
        rootNode: state.rootNode,
        currentNode: aiOptions,
        isLoading: false,
      );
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

  /// Handle follow-up question answers and generate hypotheses
  Future<void> submitFollowUpAnswers({
    required Map<String, String> answers,
  }) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final aiService = DiagnosticAIProvider.getService();

      // Store the follow-up answers
      final updatedState = state.copyWith(followUpAnswers: answers);

      // Build and send initial hypotheses request with follow-up context
      final hypothesesRequest = InitialHypothesesRequest(
        vehicle: updatedState.vehicle!,
        dtcCodes: updatedState.dtcCodes,
        symptoms: updatedState.symptoms,
        model: 'gpt-4',
        additionalContext: answers,
      );

      final hypothesesResponse = await aiService
          .generateInitialHypothesesFromRequest(hypothesesRequest);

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
