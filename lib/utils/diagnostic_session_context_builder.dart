import 'package:mychanic/models/requests/ai_general_question_request.dart';
import 'package:mychanic/models/requests/follow_up_questions_request.dart';
import 'package:mychanic/models/requests/generate_diagnosis_request.dart';
import 'package:mychanic/models/requests/generate_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_hypothesis_request.dart';
import 'package:mychanic/models/requests/generate_pivot_test_request.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_selected_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';

/// Builds context-specific AI requests from the diagnostic session state
///
/// This centralized builder encapsulates all tree traversal and context extraction logic,
/// implementing the token-budget strategy from Context_Plan.txt. Each request type
/// is built with only the context it needs, optimizing costs and response quality.
class DiagnosticSessionContextBuilder {
  final DiagnosticSessionState state;

  DiagnosticSessionContextBuilder(this.state);

  /// Logs the OpenAI request context to console
  void _logRequest(String requestType, Map<String, dynamic> context) {
    print('\n' + ('=' * 80));
    print('📋 OpenAI Request: $requestType');
    print('=' * 80);
    context.forEach((key, value) {
      if (value is String && value.length > 200) {
        print('$key: ${value.substring(0, 200)}...');
      } else if (value is List && value.length > 5) {
        print('$key: [${value.take(3).join(", ")}... (${value.length} total)]');
      } else {
        print('$key: $value');
      }
    });
    print('=' * 80 + '\n');
  }

  /// Builds an InitialHypothesesRequest with full context
  ///
  /// Used at session start. Sends vehicle + DTCs + symptoms + follow-up answers (if any).
  InitialHypothesesRequest buildInitialHypothesesRequest() {
    final request = InitialHypothesesRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      additionalContext:
          state.followUpAnswers.isNotEmpty ? state.followUpAnswers : null,
      model: 'gpt-4o-mini',
      maxTokens: 500,
    );
    _logRequest('InitialHypothesesRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'engine': state.vehicle!.engine ?? 'N/A',
      'dtcCodes': state.dtcCodes,
      'symptoms': state.symptoms,
      'followUpAnswers': state.followUpAnswers.isNotEmpty ? state.followUpAnswers.toString() : 'None',
    });
    return request;
  }

  /// Builds a FollowUpQuestionsRequest with full vehicle context
  FollowUpQuestionsRequest buildFollowUpQuestionsRequest() {
    final request = FollowUpQuestionsRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      model: 'gpt-4o-mini',
      maxTokens: 400,
    );
    _logRequest('FollowUpQuestionsRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'dtcCodes': state.dtcCodes,
      'symptoms': state.symptoms,
    });
    return request;
  }

  /// Builds a GenerateHypothesisRequest for generating more hypotheses
  GenerateHypothesisRequest buildGenerateHypothesisRequest() {
    final request = GenerateHypothesisRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      followUpAnswers:
          state.followUpAnswers.isNotEmpty ? state.followUpAnswers : null,
      model: 'gpt-4o-mini',
      maxTokens: 500,
    );

    _logRequest('GenerateHypothesisRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'dtcCodes': state.dtcCodes,
      'symptoms': state.symptoms,
      'followUpAnswers': state.followUpAnswers.isNotEmpty ? state.followUpAnswers.toString() : 'None',
    });
    
    return request;
  }

  /// Builds a GenerateTestRequest for the first test of a hypothesis
  GenerateTestRequest buildGenerateTestRequest(
    dynamic selectedHypothesis,
  ) {
    final priorTestsWithResults = _currentPathTestsWithResults().asMap();
    final priorTestsMap = <String, String>{};
    for (final entry in priorTestsWithResults.entries) {
      priorTestsMap[entry.value.instruction] = entry.value.result;
    }

    final request = GenerateTestRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      selectedHypothesis: selectedHypothesis,
      additionalContext:
          state.followUpAnswers.isNotEmpty ? state.followUpAnswers : null,
      priorTestsWithResults: priorTestsMap,
      model: 'gpt-4o-mini',
      maxTokens: 650,
    );
    _logRequest('GenerateTestRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'dtcCodes': state.dtcCodes,
      'symptoms': state.symptoms,
      'selectedHypothesis': selectedHypothesis.name ?? 'Unknown',
      'priorTestsWithResults': priorTestsMap,
    });
    return request;
  }

  /// Builds a TestAnalysisRequest with compression based on test count
  ///
  /// If > 3 tests have been performed, compresses full history to a summary string
  /// and includes only the current test result. Otherwise includes full history.
  TestAnalysisRequest buildTestAnalysisRequest({
    required String testInstruction,
    required String resultText,
    String? resultInterpretation,
  }) {
    final hypothesisName = _currentHypothesisName();
    final currentConfidence = _currentConfidence();
    final currentPathTests = _currentPathTestsWithResults();
    final shouldCompress = currentPathTests.length > 3;

    String? testHistorySummary;
    if (shouldCompress) {
      testHistorySummary = _compressedTestSummary(currentPathTests);
    }

    final request = TestAnalysisRequest(
      hypothesisName: hypothesisName,
      testInstruction: testInstruction,
      resultText: resultText,
      resultInterpretation: resultInterpretation,
      currentConfidence: currentConfidence,
      vehicle: state.vehicle,
      dtcCodes: state.dtcCodes,
      testHistorySummary: testHistorySummary,
      model: 'gpt-4o-mini',
      temperature: 0.5,
      maxTokens: 300,
    );
    
    _logRequest('TestAnalysisRequest', {
      'hypothesis': hypothesisName,
      'testInstruction': testInstruction,
      'result': resultText,
      'confidence': '$currentConfidence%',
      'testCount': currentPathTests.length,
      'compressed': shouldCompress ? 'YES' : 'NO',
      'testHistorySummary': testHistorySummary ?? 'Full history included',
    });
    
    return request;
  }

  /// Builds a GeneratePivotTestRequest with compression based on test count
  ///
  /// After 3 tests, sends a compressed summary + last test result instead of full history.
  GeneratePivotTestRequest buildGeneratePivotTestRequest({
    String? userContext,
  }) {
    final currentPathTests = _currentPathTestsWithResults();
    final priorTestsMap = <String, String>{};

    if (currentPathTests.length > 3) {
      // Compression strategy: send only the last test, plus a summary
      final lastTest = currentPathTests.last;
      priorTestsMap[lastTest.instruction] = lastTest.result;

      // Prepend summary of all prior tests to make context clear
      final summaryKey = _compressedTestSummary(
        currentPathTests.sublist(0, currentPathTests.length - 1),
      );
      priorTestsMap[summaryKey] = '(See summary above)';
    } else {
      // Full history for first 3 tests
      for (final test in currentPathTests) {
        priorTestsMap[test.instruction] = test.result;
      }
    }

    final request = GeneratePivotTestRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      hypothesisName: _currentHypothesisName(),
      priorTestsWithResults: priorTestsMap,
      userContext: userContext,
      model: 'gpt-4o-mini',
      maxTokens: 650,
    );

    _logRequest('GeneratePivotTestRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'hypothesis': _currentHypothesisName(),
      'testCount': currentPathTests.length,
      'compressed': currentPathTests.length > 3 ? 'YES' : 'NO',
      'priorTestsWithResults': priorTestsMap,
      'userContext': userContext ?? 'None',
    });
    
    return request;
  }

  /// Builds a GeneratePivotHypothesisRequest with compressed key findings
  ///
  /// Always compresses test history to key findings list (which diagnosis ruled out).
  GeneratePivotHypothesisRequest buildGeneratePivotHypothesisRequest({
    String? additionalContext,
  }) {
    final keyFindings = _extractKeyFindings();

    final request = GeneratePivotHypothesisRequest(
      vehicle: state.vehicle!,
      symptoms: state.symptoms,
      dtcCodes: state.dtcCodes,
      failedHypothesis: _currentHypothesisName(),
      testsPerformed: keyFindings
          .map((f) => f.conclusion)
          .toList(), // Reuse for "what was tested"
      testResults: keyFindings
          .map((f) => f.finding)
          .toList(), // Reuse for "what was found"
      additionalContext: additionalContext,
      model: 'gpt-4o-mini',
      maxTokens: 500,
    );

    _logRequest('GeneratePivotHypothesisRequest', {
      'failedHypothesis': _currentHypothesisName(),
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'dtcCodes': state.dtcCodes,
      'testsPerformed': keyFindings.map((f) => f.conclusion).toList(),
      'keyFindings': keyFindings.map((f) => f.finding).toList(),
      'additionalContext': additionalContext ?? 'None',
    });
    
    return request;
  }

  /// Builds a GenerateDiagnosisRequest with full test history (no compression)
  ///
  /// Final diagnosis needs full evidence — accuracy matters most.
  GenerateDiagnosisRequest buildGenerateDiagnosisRequest() {
    final currentPathTests = _currentPathTestsWithResults();
    final testsPerformed = <String>[];
    final testResults = <String>[];

    for (final test in currentPathTests) {
      testsPerformed.add(test.instruction);
      testResults.add(test.result);
    }

    final request = GenerateDiagnosisRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: state.symptoms,
      hypothesisName: _currentHypothesisName(),
      currentConfidence: _currentConfidence(),
      testsPerformed: testsPerformed,
      testResults: testResults,
      model: 'gpt-4o-mini',
      temperature: 0.3,
    );
    
    _logRequest('GenerateDiagnosisRequest', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'hypothesis': _currentHypothesisName(),
      'confidence': '${_currentConfidence()}%',
      'testCount': testsPerformed.length,
      'compressed': 'NO (accuracy matters)',
      'testsPerformed': testsPerformed,
    });
    
    return request;
  }

  /// Builds a TSBRequest with minimal context (vehicle + DTCs only)
  ///
  /// TSB lookup is straightforward; doesn't need symptoms or test history.
  TSBRequest buildTSBRequest() {
    final request = TSBRequest(
      vehicle: state.vehicle!,
      dtcCodes: state.dtcCodes,
      symptoms: '', // Minimal — builder explicitly doesn't send symptoms
      followUpAnswers: const {},
      model: 'gpt-4o',
      maxTokens: 2000,
    );
    
    _logRequest('TSBRequest (MINIMAL CONTEXT)', {
      'vehicle': '${state.vehicle!.year} ${state.vehicle!.make} ${state.vehicle!.model}',
      'dtcCodes': state.dtcCodes,
      'symptoms': 'EXCLUDED (minimal context)',
      'followUpAnswers': 'EXCLUDED (minimal context)',
    });
    
    return request;
  }

  /// Builds an AIGeneralQuestionRequest with minimal context
  ///
  /// Sends question + current step context. Optionally includes test summary
  /// if question appears to reference history.
  AIGeneralQuestionRequest buildAIGeneralQuestionRequest(
    String userQuestion, {
    List<Map<String, String>> conversationHistory = const [],
  }) {
    final hypothesis = _currentHypothesisName();
    final testCount = _getTestInstructionsOnly().length;

    String diagnosticContext =
        'Current hypothesis: $hypothesis, Tests completed: $testCount';

    // If question appears to reference history, include a summary
    if (_questionReferencesHistory(userQuestion)) {
      final currentPathTests = _currentPathTestsWithResults();
      if (currentPathTests.isNotEmpty) {
        final summary = _compressedTestSummary(currentPathTests);
        diagnosticContext = '$diagnosticContext\n\nTest summary: $summary';
      }
    }

    final request = AIGeneralQuestionRequest(
      userQuestion: userQuestion,
      diagnosticContext: diagnosticContext,
      conversationHistory: conversationHistory,
      model: 'gpt-4o-mini',
      maxTokens: 200,

    );
    
    _logRequest('AIGeneralQuestionRequest', {
      'userQuestion': userQuestion,
      'hypothesis': hypothesis,
      'testCount': testCount,
      'referencesHistory': _questionReferencesHistory(userQuestion),
      'diagnosticContext': diagnosticContext,
    });
    
    return request;
  }

  /// Helper: Get current hypothesis name (public for provider context extraction)
  String getCurrentHypothesisNameForContext() {
    return _currentHypothesisName();
  }

  /// Helper: Get test count (public for provider context extraction)
  int getTestCountForContext() {
    return _getTestInstructionsOnly().length;
  }

  /// Get the current hypothesis as a Hypothesis object (for continuation testing)
  Hypothesis? getCurrentHypothesisObject() {
    DecisionNode? node = state.currentNode;
    while (node != null) {
      if (node is HypothesisSelectedNode) {
        // Reconstruct a Hypothesis object from the selected node
        // Note: We only have name, id, and confidence; other fields are defaults
        return Hypothesis(
          id: node.selectedOptionId,
          name: node.selectedName,
          confidence: node.confidence,
          reasoning: 'Previously selected hypothesis',
          estimatedTimeMinutes: 30,
          difficulty: DifficultyLevel.moderate,
        );
      }
      node = _findParent(node);
    }
    return null;
  }

  // ============ Private helpers ============

  /// Extracts the current hypothesis name by walking up the tree
  String _currentHypothesisName() {
    DecisionNode? node = state.currentNode;
    while (node != null) {
      if (node is HypothesisSelectedNode) {
        return node.selectedName;
      }
      node = _findParent(node);
    }
    return 'Unknown';
  }

  /// Extracts the current confidence level by walking up the tree
  int _currentConfidence() {
    DecisionNode? node = state.currentNode;
    while (node != null) {
      if (node is HypothesisSelectedNode) {
        return node.confidence;
      }
      node = _findParent(node);
    }
    return 50;
  }

  /// Collects all test instructions and results from the current path
  ///
  /// Returns a list of records with {instruction, result} for each test
  /// in the active diagnostic path.
  List<({String instruction, String result})> _currentPathTestsWithResults() {
    final tests = <({String instruction, String result})>[];
    _collectTestsFromNode(state.rootNode, tests);
    return tests;
  }

  /// Recursively collects test/result pairs from the decision tree
  void _collectTestsFromNode(
    DecisionNode? node,
    List<({String instruction, String result})> tests,
  ) {
    if (node == null) return;

    if (node is TestNode) {
      // Find the corresponding result node (next child if it exists)
      String resultText = 'Pending';
      if (node.children.isNotEmpty && node.children.first is TestResultNode) {
        final resultNode = node.children.first as TestResultNode;
        resultText = resultNode.selectedText;
      }
      tests.add((instruction: node.instruction, result: resultText));
    }

    // Continue traversing children
    for (final child in node.children) {
      _collectTestsFromNode(child, tests);
    }
  }

  /// Extracts only test instructions (without results) for avoidance lists
  List<String> _getTestInstructionsOnly() {
    final tests = <String>[];
    _collectTestInstructions(state.rootNode, tests);
    return tests;
  }

  void _collectTestInstructions(DecisionNode? node, List<String> tests) {
    if (node == null) return;
    if (node is TestNode) {
      tests.add(node.instruction);
    }
    for (final child in node.children) {
      _collectTestInstructions(child, tests);
    }
  }

  /// Compresses a list of test+result pairs into a single-sentence summary
  ///
  /// Example output: "3 tests performed: O2 sensor slow, downstream mirroring, cat temp normal"
  String _compressedTestSummary(
    List<({String instruction, String result})> tests,
  ) {
    if (tests.isEmpty) return 'No tests yet';
    if (tests.length == 1) {
      return '${tests[0].instruction}: ${tests[0].result}';
    }

    final testSummaries = tests
        .map((t) => '${_abbreviateTest(t.instruction)}: ${t.result}')
        .toList();
    return '${tests.length} tests: ${testSummaries.join(", ")}';
  }

  /// Abbreviates a test instruction to fit compression format
  ///
  /// Example: "Check O2 upstream voltage" → "O2 upstream"
  String _abbreviateTest(String instruction) {
    // Extract key terms from the instruction
    final words = instruction.split(' ');
    // Keep first 2-3 meaningful words
    if (words.length > 3) {
      return words.take(2).join(' ');
    }
    return instruction;
  }

  /// Extracts key findings from tests (what was ruled in/out)
  ///
  /// Returns a list of {finding, conclusion} records for use in pivot hypothesis.
  List<({String finding, String conclusion})> _extractKeyFindings() {
    final findings = <({String finding, String conclusion})>[];
    final tests = _currentPathTestsWithResults();

    for (final test in tests) {
      // Synthesize a finding from the test + result
      final finding = test.result;
      final conclusion = test.instruction;
      findings.add((finding: finding, conclusion: conclusion));
    }

    return findings;
  }

  /// Checks if a question appears to reference session history
  ///
  /// Looks for keywords like "why", "previous", "before", "what did", etc.
  bool _questionReferencesHistory(String question) {
    final lowerQuestion = question.toLowerCase();
    final historyKeywords = [
      'why',
      'previous',
      'before',
      'what did',
      'what have',
      'how did',
      'explain',
      'reasoning',
    ];
    return historyKeywords.any((keyword) => lowerQuestion.contains(keyword));
  }

  /// Finds the parent node of a given node in the tree
  DecisionNode? _findParent(DecisionNode node) {
    return _findParentInTree(state.rootNode, node);
  }

  /// Recursively searches for a parent node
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
