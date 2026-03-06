/// Base abstract class for AI API responses
/// 
/// All AI response classes should extend this to standardize
/// how API responses are deserialized and presented to the UI
abstract class AIResponse {
  /// The raw content from the AI model
  final String rawContent;

  /// When the response was generated
  final DateTime generatedAt;

  /// Optional error message if the request failed
  final String? error;

  AIResponse({
    required this.rawContent,
    required this.generatedAt,
    this.error,
  });

  /// Whether this response represents an error state
  bool get hasError => error != null;
}
