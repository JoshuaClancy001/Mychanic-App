/// Base abstract class for AI API requests
/// 
/// All AI request classes should extend this to maintain consistency
/// across different types of AI operations (generating hypotheses, tests, etc.)
abstract class AIRequest {
  /// The AI model to use for this request
  /// Examples: 'gpt-4', 'gpt-3.5-turbo', 'claude-3-opus', etc.
  final String model;

  /// Temperature for the model's response generation
  /// Controls randomness/creativity: 0 = deterministic, 1 = random
  final double temperature;

  /// Maximum number of tokens in the response
  final int? maxTokens;

  /// Session ID for telemetry/observability
  final String sessionId;

  AIRequest({
    required this.model,
    this.temperature = 0.7,
    this.maxTokens,
    this.sessionId = '',
  });

  /// Build the system prompt for this request
  /// Override in subclasses to provide context-specific instructions
  String get systemPrompt;

  /// Build the user prompt for this request
  /// Override in subclasses to provide the actual question/instructions
  String get userPrompt;
}
