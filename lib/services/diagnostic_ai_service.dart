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
  Future<List<Hypothesis>> generateInitialHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    Map<String, String>? additionalContext,
  });

  Future<InitialHypothesesResponse> generateInitialHypothesesFromRequest(
    InitialHypothesesRequest request,
  );

  Future<TestNode> generateTest({
    required String sessionId,
    required String parentId,
    required String hypothesisId,
    required String hypothesisName,
    required Vehicle vehicle,
    required List<String> priorTests,
  });

  Future<GenerateTestResponse> generateTestFromRequest(
    GenerateTestRequest request, {
    required String sessionId,
    required String parentId,
  });

  Future<TestResultAnalysis> analyzeTestResult({
    required String hypothesisName,
    required String testInstruction,
    required String resultText,
    required String? resultInterpretation,
    required String? userNotes,
    required int currentConfidence,
  });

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

  Future<RootNode> generateCompleteExampleTree({
    required String sessionId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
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

  Future<String> getGeneralResponse({
    required String sessionId,
    required String userQuestion,
    required String context,
  });

  Future<TSBResponse> getTechnicalServiceBulletins(TSBRequest request);
}
