import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/tsb_response.dart';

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

/// Abstract interface for diagnostic AI services
abstract class DiagnosticAIService {
  /// Generate initial hypothesis options based on vehicle info, symptoms, and DTC codes
  Future<List<Hypothesis>> generateInitialHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    Map<String, String>? additionalContext,
  });

  /// Generate a test to verify or rule out a hypothesis
  Future<TestNode> generateTest({
    required String sessionId,
    required String parentId,
    required String hypothesisId,
    required String hypothesisName,
    required Vehicle vehicle,
    required List<String> priorTests,
  });

  /// Analyze a test result and determine next steps
  Future<TestResultAnalysis> analyzeTestResult({
    required String hypothesisName,
    required String testInstruction,
    required String resultText,
    required String? resultInterpretation,
    required String? userNotes,
    required int currentConfidence,
  });

  /// Generate a diagnosis with repair steps based on confirmed hypothesis
  Future<DiagnosisNode> generateDiagnosis({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required List<String> testsPerformed,
    required List<String> testResults,
  });

  /// Generate options based on a user's open-ended question or prompt
  Future<List<String>> generateOptionsFromPrompt({
    required String userPrompt,
    required Vehicle vehicle,
    required String? currentHypothesis,
    required List<String> context,
  });

  /// Generate new hypotheses when pivoting from a failed hypothesis
  Future<List<Hypothesis>> generatePivotHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required String failedHypothesis,
    required List<String> testsPerformed,
    required List<String> testResults,
  });

  /// Generate a complete example diagnostic tree (for mock/testing)
  /// Returns a RootNode with complete tree structure demonstrating all node types
  Future<RootNode> generateCompleteExampleTree({
    required String sessionId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  });

  /// Generate a user prompt node asking for additional information
  Future<UserPromptNode> generateUserPrompt({
    required String sessionId,
    required String parentId,
    required String currentContext,
    required int testsCompletedCount,
  });

  /// Generate AI options from user's response to a prompt
  Future<AIGeneratedOptionsNode> generateAIOptions({
    required String sessionId,
    required String parentId,
    required String userResponse,
    required String originalPrompt,
  });

  /// Generate additional hypotheses based on user's additional context
  Future<List<Hypothesis>> generateAdditionalHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required List<String> existingHypotheses,
    required String additionalContext,
  });

  /// Generate a custom test based on user's specific request
  Future<TestNode> generateCustomTest({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required String userRequest,
    required List<String> priorTests,
  });

  /// Get a general AI response to a user question without generating options
  Future<String> getGeneralResponse({
    required String sessionId,
    required String userQuestion,
    required String context,
  });

  /// Get Technical Service Bulletins (TSBs) relevant to the diagnostic context
  /// 
  /// Takes a [TSBRequest] containing the vehicle info, DTC codes, symptoms, and context,
  /// and returns a [TSBResponse] with a list of relevant Technical Service Bulletins
  /// that can be displayed to the user.
  Future<TSBResponse> getTechnicalServiceBulletins(TSBRequest request);
}
