import 'diagnostic_step.dart';
import 'conversation_data.dart';

class OpenAIResponse {
  final List<DiagnosticStep> steps;
  final List<DtcExplanation> dtcExplanations;
  final ConversationData conversationData;
  final int tokensUsed;
  final int responseTimeMs;
  final bool success;
  final String? error;

  const OpenAIResponse({
    required this.steps,
    required this.dtcExplanations,
    required this.conversationData,
    required this.tokensUsed,
    required this.responseTimeMs,
    required this.success,
    this.error,
  });

  factory OpenAIResponse.success({
    required List<DiagnosticStep> steps,
    required List<DtcExplanation> dtcExplanations,
    required ConversationData conversationData,
    required int tokensUsed,
    required int responseTimeMs,
  }) {
    return OpenAIResponse(
      steps: steps,
      dtcExplanations: dtcExplanations,
      conversationData: conversationData,
      tokensUsed: tokensUsed,
      responseTimeMs: responseTimeMs,
      success: true,
    );
  }

  factory OpenAIResponse.error({
    required String error,
    required ConversationData conversationData,
    int tokensUsed = 0,
    int responseTimeMs = 0,
  }) {
    return OpenAIResponse(
      steps: [],
      dtcExplanations: [],
      conversationData: conversationData,
      tokensUsed: tokensUsed,
      responseTimeMs: responseTimeMs,
      success: false,
      error: error,
    );
  }

  bool get hasSteps => steps.isNotEmpty;
  bool get hasExplanations => dtcExplanations.isNotEmpty;
  int get totalSteps => steps.length;
  int get totalExplanations => dtcExplanations.length;

  Map<String, dynamic> toJson() {
    return {
      'steps': steps.map((step) => step.toJson()).toList(),
      'dtc_explanations': dtcExplanations.map((exp) => exp.toJson()).toList(),
      'conversation_data': conversationData.toMap(),
      'tokens_used': tokensUsed,
      'response_time_ms': responseTimeMs,
      'success': success,
      'error': error,
    };
  }

  factory OpenAIResponse.fromJson(Map<String, dynamic> json) {
    return OpenAIResponse(
      steps: (json['steps'] as List<dynamic>?)
          ?.map((step) => DiagnosticStep.fromJson(step as Map<String, dynamic>))
          .toList() ?? [],
      dtcExplanations: (json['dtc_explanations'] as List<dynamic>?)
          ?.map((exp) => DtcExplanation.fromJson(exp as Map<String, dynamic>))
          .toList() ?? [],
      conversationData: ConversationData.fromMap(
        json['conversation_data'] as Map<String, dynamic>
      ),
      tokensUsed: json['tokens_used'] as int? ?? 0,
      responseTimeMs: json['response_time_ms'] as int? ?? 0,
      success: json['success'] as bool? ?? false,
      error: json['error'] as String?,
    );
  }
}

class DtcExplanation {
  final String code;
  final String meaning;
  final List<String> commonCauses;
  final String? severity;
  final String? category;

  const DtcExplanation({
    required this.code,
    required this.meaning,
    required this.commonCauses,
    this.severity,
    this.category,
  });

  factory DtcExplanation.fromJson(Map<String, dynamic> json) {
    return DtcExplanation(
      code: json['code'] as String,
      meaning: json['meaning'] as String,
      commonCauses: (json['common_causes'] as List<dynamic>?)
          ?.map((cause) => cause as String)
          .toList() ?? [],
      severity: json['severity'] as String?,
      category: json['category'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'meaning': meaning,
      'common_causes': commonCauses,
      'severity': severity,
      'category': category,
    };
  }

  String get displayText {
    return '$code - $meaning';
  }

  String get causesText {
    if (commonCauses.isEmpty) return 'No common causes listed';
    return commonCauses.join(', ');
  }

  bool get hasSeverity => severity != null && severity!.isNotEmpty;
  bool get hasCategory => category != null && category!.isNotEmpty;
}

class OpenAIRequest {
  final String sessionId;
  final String? vin;
  final int? vehicleYear;
  final String? vehicleMake;
  final String? vehicleModel;
  final List<String> dtcCodes;
  final String symptoms;
  final DateTime timestamp;

  const OpenAIRequest({
    required this.sessionId,
    this.vin,
    this.vehicleYear,
    this.vehicleMake,
    this.vehicleModel,
    required this.dtcCodes,
    required this.symptoms,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'session_id': sessionId,
      'vin': vin,
      'vehicle_year': vehicleYear,
      'vehicle_make': vehicleMake,
      'vehicle_model': vehicleModel,
      'dtc_codes': dtcCodes,
      'symptoms': symptoms,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory OpenAIRequest.fromJson(Map<String, dynamic> json) {
    return OpenAIRequest(
      sessionId: json['session_id'] as String,
      vin: json['vin'] as String?,
      vehicleYear: json['vehicle_year'] as int?,
      vehicleMake: json['vehicle_make'] as String?,
      vehicleModel: json['vehicle_model'] as String?,
      dtcCodes: (json['dtc_codes'] as List<dynamic>?)
          ?.map((code) => code as String)
          .toList() ?? [],
      symptoms: json['symptoms'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  String get vehicleInfo {
    if (vehicleYear != null && vehicleMake != null && vehicleModel != null) {
      return '$vehicleYear $vehicleMake $vehicleModel';
    }
    return 'No vehicle info';
  }

  String get dtcCodesText => dtcCodes.join(', ');

  bool get hasVehicleInfo =>
      vehicleYear != null && vehicleMake != null && vehicleModel != null;

  bool get hasVin => vin != null && vin!.isNotEmpty;
}
