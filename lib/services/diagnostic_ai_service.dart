import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/responses/initial_hypotheses_response.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/responses/generate_test_response.dart';
import 'package:mychanic/models/requests/ai_general_question_request.dart';
import 'package:mychanic/models/responses/ai_general_question_response.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';

/// Represents the AI's analysis of a test result
class TestResultAnalysis {
  final bool shouldPivot;
  final String reasoning;
  final int
  confidenceAdjustment; // +/- percentage to adjust hypothesis confidence
  final String? nextStepSuggestion;

  TestResultAnalysis({
    required this.shouldPivot,
    required this.reasoning,
    this.confidenceAdjustment = 0,
    this.nextStepSuggestion,
  });
}

abstract class DiagnosticAIService {
  /// Generate initial hypotheses from request/response pattern
  Future<InitialHypothesesResponse> generateInitialHypothesesFromRequest(
    InitialHypothesesRequest request,
  );

  /// Generate diagnostic test from request/response pattern
  Future<GenerateTestResponse> generateTestFromRequest(
    GenerateTestRequest request, {
    required String sessionId,
    required String parentId,
  });

  /// Get Technical Service Bulletins from request
  Future<TSBResponse> getTechnicalServiceBulletinsFromRequest(
    TSBRequest request,
  );

  /// Generate complete example tree for demonstration
  Future<RootNode> generateCompleteExampleTree({
    required String sessionId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  });

  /// Generate answer to a general diagnostic question from request/response pattern
  Future<AIGeneralQuestionResponse> generateAIGeneralQuestionAnswerFromRequest(
    AIGeneralQuestionRequest request,
  );

  /// Analyze a test result from request/response pattern
  Future<TestAnalysisResponse> generateTestAnalysisFromRequest(
    TestAnalysisRequest request,
  );

  // TODO: Migrate these old methods to Request/Response pattern
  Future<DiagnosisNode> generateDiagnosis({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required List<String> testsPerformed,
    required List<String> testResults,
  });

  Future<List<String>> generateOptionsFromPrompt({
    required String userPrompt,
    required Vehicle vehicle,
    required String? currentHypothesis,
    required List<String> context,
  });

  Future<List<Hypothesis>> generatePivotHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required String failedHypothesis,
    required List<String> testsPerformed,
    required List<String> testResults,
  });

  Future<UserPromptNode> generateUserPrompt({
    required String sessionId,
    required String parentId,
    required String currentContext,
    required int testsCompletedCount,
  });

  Future<AIGeneratedOptionsNode> generateAIOptions({
    required String sessionId,
    required String parentId,
    required String userResponse,
    required String originalPrompt,
  });

  Future<List<Hypothesis>> generateAdditionalHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required List<String> existingHypotheses,
    required String additionalContext,
  });

  Future<TestNode> generateCustomTest({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required String userRequest,
    required List<String> priorTests,
  });

  // TODO: Migrate to generateAIGeneralQuestionAnswer()
  @Deprecated('Use generateAIGeneralQuestionAnswer() instead')
  Future<String> getGeneralResponse({
    required String sessionId,
    required String userQuestion,
    required String context,
  });
}
