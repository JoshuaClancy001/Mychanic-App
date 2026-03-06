import 'package:mychanic/models/responses/ai_response.dart';

/// Technical Service Bulletin entry
class TechnicalServiceBulletin {
  /// The TSB title
  final String title;

  /// The TSB identifier/number (e.g., "TSB-2024-001")
  final String number;

  /// URL to the TSB document or reference
  final String url;

  TechnicalServiceBulletin({
    required this.title,
    required this.number,
    required this.url,
  });

  /// Create from JSON map (for API response parsing)
  factory TechnicalServiceBulletin.fromJson(Map<String, dynamic> json) {
    return TechnicalServiceBulletin(
      title: json['title'] as String? ?? 'Unknown TSB',
      number: json['number'] as String? ?? 'N/A',
      url: json['url'] as String? ?? '',
    );
  }

  /// Convert to JSON map
  Map<String, dynamic> toJson() => {
    'title': title,
    'number': number,
    'url': url,
  };
}

/// Response containing relevant Technical Service Bulletins
class TSBResponse extends AIResponse {
  /// List of relevant TSBs for the diagnostic session
  final List<TechnicalServiceBulletin> tsbs;

  TSBResponse({
    required String rawContent,
    required this.tsbs,
    required DateTime generatedAt,
    String? error,
  }) : super(
    rawContent: rawContent,
    generatedAt: generatedAt,
    error: error,
  );

  /// Create from API response with hardcoded data (for now)
  factory TSBResponse.withHardcodedData({
    required String rawContent,
    required DateTime generatedAt,
  }) {
    final hardcodedTSBs = [
      TechnicalServiceBulletin(
        title: 'Honda Civic Engine Rough Idle TSB',
        number: 'TSB-2015-001',
        url: 'https://example.com/tsb/2015-001',
      ),
      TechnicalServiceBulletin(
        title: 'MAF Sensor Circuit Performance Issues',
        number: 'TSB-P0101-002',
        url: 'https://example.com/tsb/p0101-002',
      ),
      TechnicalServiceBulletin(
        title: 'Fuel System Lean Condition Diagnosis',
        number: 'TSB-P0171-003',
        url: 'https://example.com/tsb/p0171-003',
      ),
      TechnicalServiceBulletin(
        title: 'Intake Manifold Gasket Leak Inspection',
        number: 'TSB-2015-004',
        url: 'https://example.com/tsb/2015-004',
      ),
      TechnicalServiceBulletin(
        title: 'Vacuum System Leak Detection Procedure',
        number: 'TSB-2015-005',
        url: 'https://example.com/tsb/2015-005',
      ),
    ];

    return TSBResponse(
      rawContent: rawContent,
      tsbs: hardcodedTSBs,
      generatedAt: generatedAt,
    );
  }

  /// Create from JSON array (for API response parsing)
  factory TSBResponse.fromJson(Map<String, dynamic> json) {
    final tsbList = (json['tsbs'] as List<dynamic>?)
        ?.map((item) => TechnicalServiceBulletin.fromJson(item as Map<String, dynamic>))
        .toList() ?? [];

    return TSBResponse(
      rawContent: json['rawContent'] as String? ?? '',
      tsbs: tsbList,
      generatedAt: DateTime.parse(json['generatedAt'] as String? ?? DateTime.now().toIso8601String()),
      error: json['error'] as String?,
    );
  }

  /// Convert to JSON map
  Map<String, dynamic> toJson() => {
    'rawContent': rawContent,
    'tsbs': tsbs.map((t) => t.toJson()).toList(),
    'generatedAt': generatedAt.toIso8601String(),
    if (error != null) 'error': error,
  };
}
