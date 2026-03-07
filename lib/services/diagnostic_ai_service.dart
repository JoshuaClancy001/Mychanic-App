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
import 'package:mychanic/models/requests/follow_up_questions_request.dart';
import 'package:mychanic/models/responses/follow_up_questions_response.dart';
import 'package:mychanic/models/requests/generate_hypothesis_request.dart';
import 'package:mychanic/models/responses/generate_hypothesis_response.dart';
import 'package:mychanic/models/requests/generate_pivot_hypothesis_request.dart';
import 'package:mychanic/models/responses/generate_pivot_hypothesis_response.dart';
import 'package:mychanic/models/requests/generate_pivot_test_request.dart';
import 'package:mychanic/models/responses/generate_pivot_test_response.dart';
import 'package:mychanic/models/requests/generate_diagnosis_request.dart';
import 'package:mychanic/models/responses/generate_diagnosis_response.dart';

abstract class DiagnosticAIService {
  /// Generate initial hypotheses from request/response pattern
  Future<InitialHypothesesResponse> generateInitialHypothesesFromRequest(
    InitialHypothesesRequest request,
  );

  /// Generate follow-up diagnostic context questions from request/response pattern
  Future<FollowUpQuestionsResponse> generateFollowUpQuestionsFromRequest(
    FollowUpQuestionsRequest request,
  );

  /// Generate diagnostic hypotheses from request/response pattern
  Future<GenerateHypothesisResponse> generateHypothesisFromRequest(
    GenerateHypothesisRequest request,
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

  /// Generate answer to a general diagnostic question from request/response pattern
  Future<AIGeneralQuestionResponse> generateAIGeneralQuestionAnswerFromRequest(
    AIGeneralQuestionRequest request,
  );

  /// Analyze a test result from request/response pattern
  Future<TestAnalysisResponse> generateTestAnalysisFromRequest(
    TestAnalysisRequest request,
  );

  /// Generate alternative hypotheses from request/response pattern when initial diagnosis path failed
  Future<GeneratePivotHypothesisResponse> generatePivotHypothesisFromRequest(
    GeneratePivotHypothesisRequest request,
  );

  /// Generate a new diagnostic test after a pivot or user-requested test change
  Future<GeneratePivotTestResponse> generatePivotTestFromRequest(
    GeneratePivotTestRequest request, {
    required String sessionId,
    required String parentId,
  });

  /// Generate a confirmed diagnosis with repair steps and cost estimate
  Future<GenerateDiagnosisResponse> generateDiagnosisFromRequest(
    GenerateDiagnosisRequest request, {
    required String sessionId,
    required String parentId,
  });

  // TODO: Migrate to generateAIGeneralQuestionAnswer()
  @Deprecated('Use generateAIGeneralQuestionAnswer() instead')
  Future<String> getGeneralResponse({
    required String sessionId,
    required String userQuestion,
    required String context,
  });
}
