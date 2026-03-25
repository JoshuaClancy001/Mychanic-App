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
  }) : super(rawContent: rawContent, generatedAt: generatedAt, error: error);

  /// Create from JSON array (for API response parsing)
  factory TSBResponse.fromJson(Map<String, dynamic> json) {
    final tsbList =
        (json['tsbs'] as List<dynamic>?)
            ?.map(
              (item) => TechnicalServiceBulletin.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList() ??
        [];

    return TSBResponse(
      rawContent: json['rawContent'] as String? ?? '',
      tsbs: tsbList,
      generatedAt: DateTime.parse(
        json['generatedAt'] as String? ??
            DateTime.now().toUtc().toIso8601String(),
      ),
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
