import 'dart:async';
import '../models/chat_message.dart';
import '../models/diagnostic_step.dart';
import '../models/vehicle.dart';
import '../models/api_response.dart';
import 'openai_service.dart';
import 'conversation_tracker.dart';

class ChatService {
  final OpenAIService _openAIService;
  final ConversationTracker _conversationTracker;
  
  // Active conversation state
  String? _currentSessionId;
  Vehicle? _currentVehicle;
  List<String>? _currentDtcCodes;
  String? _currentSymptoms;
  List<DiagnosticStep>? _currentSteps;
  ChatThread? _currentThread;

  ChatService({
    required OpenAIService openAIService,
    required ConversationTracker conversationTracker,
  }) : _openAIService = openAIService,
       _conversationTracker = conversationTracker;

  /// Initialize a new chat session with diagnostic context
  ChatThread initializeChatSession({
    required String sessionId,
    required Vehicle? vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    List<DiagnosticStep>? initialSteps,
  }) {
    _currentSessionId = sessionId;
    _currentVehicle = vehicle;
    _currentDtcCodes = dtcCodes;
    _currentSymptoms = symptoms;
    _currentSteps = initialSteps ?? [];
    
    _currentThread = ChatThread.empty(sessionId);
    
    // Add system welcome message
    final welcomeMessage = ChatMessage.system(
      content: _generateWelcomeMessage(vehicle, dtcCodes, symptoms),
      metadata: {
        'session_initialized': true,
        'vehicle_info': vehicle?.toJson(),
        'dtc_codes': dtcCodes,
        'symptoms': symptoms,
      },
    );
    
    _currentThread = _currentThread!.addMessage(welcomeMessage);
    return _currentThread!;
  }

  /// Send a message and get AI response
  Future<ChatMessage> sendMessage({
    required String content,
    ChatMessageType type = ChatMessageType.text,
    String? referencedStepId,
    Map<String, dynamic>? metadata,
  }) async {
    if (_currentThread == null || _currentSessionId == null) {
      throw Exception('Chat session not initialized');
    }

    // Create user message
    final userMessage = ChatMessage.user(
      content: content,
      type: type,
      referencedStepId: referencedStepId,
      metadata: metadata,
    );

    // Add user message to thread
    _currentThread = _currentThread!.addMessage(userMessage);

    // Generate AI response
    try {
      final aiResponse = await _generateAIResponse(content, type, referencedStepId);
      _currentThread = _currentThread!.addMessage(aiResponse);
      return aiResponse;
    } catch (e) {
      // Create error message
      final errorMessage = ChatMessage.ai(
        content: 'I apologize, but I encountered an error processing your message. Please try again.',
        type: ChatMessageType.troubleshooting,
        metadata: {'error': e.toString()},
      );
      _currentThread = _currentThread!.addMessage(errorMessage);
      return errorMessage;
    }
  }

  /// Generate initial diagnostic steps and add them to context
  Future<ChatMessage> generateInitialDiagnostic() async {
    if (_currentSessionId == null || _currentDtcCodes == null || _currentSymptoms == null) {
      throw Exception('Session context not properly initialized');
    }

    try {
      final response = await _openAIService.generateDiagnosticSteps(
        sessionId: _currentSessionId!,
        vehicle: _currentVehicle,
        dtcCodes: _currentDtcCodes!,
        symptoms: _currentSymptoms!,
      );

      if (response.success) {
        _currentSteps = response.steps;
        
        final aiMessage = ChatMessage.ai(
          content: _formatInitialDiagnosticResponse(response),
          type: ChatMessageType.stepReference,
          sessionId: _currentSessionId,
          tokensUsed: response.tokensUsed,
          responseTimeMs: response.responseTimeMs,
          metadata: {
            'diagnostic_generated': true,
            'steps_count': response.steps.length,
            'explanations_count': response.dtcExplanations.length,
            'steps': response.steps.map((s) => s.toJson()).toList(),
            'explanations': response.dtcExplanations.map((e) => e.toJson()).toList(),
          },
        );

        _currentThread = _currentThread!.addMessage(aiMessage);
        return aiMessage;
      } else {
        throw Exception(response.error ?? 'Failed to generate diagnostic steps');
      }
    } catch (e) {
      final errorMessage = ChatMessage.ai(
        content: 'I encountered an issue generating the diagnostic steps. Please try again.',
        type: ChatMessageType.troubleshooting,
        metadata: {'generation_error': e.toString()},
      );
      _currentThread = _currentThread!.addMessage(errorMessage);
      return errorMessage;
    }
  }

  /// Get current chat thread
  ChatThread? get currentThread => _currentThread;

  /// Get current session context
  Map<String, dynamic> get sessionContext => {
    'sessionId': _currentSessionId,
    'vehicle': _currentVehicle?.toJson(),
    'dtcCodes': _currentDtcCodes,
    'symptoms': _currentSymptoms,
    'stepsCount': _currentSteps?.length ?? 0,
    'messageCount': _currentThread?.messageCount ?? 0,
  };

  /// Clear current session
  void clearSession() {
    _currentSessionId = null;
    _currentVehicle = null;
    _currentDtcCodes = null;
    _currentSymptoms = null;
    _currentSteps = null;
    _currentThread = null;
  }

  /// Update diagnostic steps (for use when steps change)
  void updateDiagnosticSteps(List<DiagnosticStep> steps) {
    _currentSteps = steps;
  }

  /// Generate AI response based on context and message type
  Future<ChatMessage> _generateAIResponse(
    String userMessage,
    ChatMessageType type,
    String? referencedStepId,
  ) async {
    final prompt = _buildContextualPrompt(userMessage, type, referencedStepId);
    
    // Use OpenAI service for response
    final response = await _openAIService.generateDiagnosticSteps(
      sessionId: _currentSessionId!,
      vehicle: _currentVehicle,
      dtcCodes: _currentDtcCodes!,
      symptoms: _currentSymptoms!,
    );

    // For now, we'll use a simplified approach
    // In a full implementation, you'd have a separate chat endpoint
    return ChatMessage.ai(
      content: _generateContextualResponse(userMessage, type, referencedStepId),
      type: _determineResponseType(type),
      referencedStepId: referencedStepId,
      sessionId: _currentSessionId,
      tokensUsed: response.tokensUsed,
      responseTimeMs: response.responseTimeMs,
      metadata: {
        'user_message_type': type.name,
        'contextual_response': true,
        'referenced_step': referencedStepId,
      },
    );
  }

  /// Build contextual prompt for AI
  String _buildContextualPrompt(
    String userMessage,
    ChatMessageType type,
    String? referencedStepId,
  ) {
    final buffer = StringBuffer();
    
    // Session context
    buffer.writeln('DIAGNOSTIC SESSION CONTEXT:');
    buffer.writeln('Vehicle: ${_currentVehicle?.year} ${_currentVehicle?.make} ${_currentVehicle?.model}');
    buffer.writeln('DTC Codes: ${_currentDtcCodes?.join(', ')}');
    buffer.writeln('Symptoms: $_currentSymptoms');
    
    // Current steps context
    if (_currentSteps != null && _currentSteps!.isNotEmpty) {
      buffer.writeln('\nCURRENT DIAGNOSTIC STEPS:');
      for (int i = 0; i < _currentSteps!.length; i++) {
        final step = _currentSteps![i];
        buffer.writeln('${i + 1}. ${step.title}: ${step.description}');
      }
    }

    // Referenced step context
    if (referencedStepId != null) {
      final referencedStep = _currentSteps?.firstWhere(
        (step) => step.id == referencedStepId,
        orElse: () => _currentSteps!.first,
      );
      if (referencedStep != null) {
        buffer.writeln('\nREFERENCED STEP:');
        buffer.writeln('${referencedStep.title}: ${referencedStep.description}');
        buffer.writeln('Expected Result: ${referencedStep.expectedResult}');
        buffer.writeln('Tools: ${referencedStep.tools.join(', ')}');
      }
    }

    // Conversation history
    if (_currentThread != null && _currentThread!.messages.isNotEmpty) {
      buffer.writeln('\nRECENT CONVERSATION:');
      final recentMessages = _currentThread!.messages.take(6).toList();
      for (final message in recentMessages) {
        if (!message.isSystemGenerated && !message.isLoading) {
          buffer.writeln('${message.isUser ? 'TECH' : 'AI'}: ${message.content}');
        }
      }
    }

    // Current user message
    buffer.writeln('\nCURRENT QUESTION (${type.displayName}):');
    buffer.writeln(userMessage);

    buffer.writeln('\nProvide a helpful, context-aware response as an automotive expert.');

    return buffer.toString();
  }

  /// Generate contextual response (simplified for MVP)
  String _generateContextualResponse(
    String userMessage,
    ChatMessageType type,
    String? referencedStepId,
  ) {
    // This is a simplified implementation
    // In production, this would use the OpenAI API with the contextual prompt
    
    switch (type) {
      case ChatMessageType.clarification:
        return _generateClarificationResponse(userMessage, referencedStepId);
      case ChatMessageType.alternative:
        return _generateAlternativeResponse(userMessage, referencedStepId);
      case ChatMessageType.troubleshooting:
        return _generateTroubleshootingResponse(userMessage, referencedStepId);
      case ChatMessageType.stepReference:
        return _generateStepReferenceResponse(userMessage, referencedStepId);
      default:
        return _generateGeneralResponse(userMessage);
    }
  }

  /// Generate welcome message for new session
  String _generateWelcomeMessage(Vehicle? vehicle, List<String> dtcCodes, String symptoms) {
    final buffer = StringBuffer();
    buffer.writeln('👋 Hello! I\'m your AI diagnostic assistant.');
    buffer.writeln();
    
    if (vehicle != null) {
      buffer.writeln('I see you\'re working on a ${vehicle.year} ${vehicle.make} ${vehicle.model}.');
    }
    
    buffer.writeln('DTC Codes: ${dtcCodes.join(', ')}');
    buffer.writeln('Reported symptoms: $symptoms');
    buffer.writeln();
    buffer.writeln('I\'ll generate diagnostic steps for you, and then I\'m here to answer any questions you have along the way!');
    
    return buffer.toString();
  }

  /// Format initial diagnostic response
  String _formatInitialDiagnosticResponse(OpenAIResponse response) {
    final buffer = StringBuffer();
    
    buffer.writeln('🔧 I\'ve analyzed your diagnostic request and generated ${response.steps.length} step${response.steps.length == 1 ? '' : 's'} for you.');
    buffer.writeln();
    
    if (response.dtcExplanations.isNotEmpty) {
      buffer.writeln('📋 **DTC Code Explanations:**');
      for (final explanation in response.dtcExplanations) {
        buffer.writeln('• **${explanation.code}**: ${explanation.meaning}');
      }
      buffer.writeln();
    }
    
    buffer.writeln('🔍 **Diagnostic Steps:**');
    for (int i = 0; i < response.steps.length; i++) {
      final step = response.steps[i];
      buffer.writeln('**${i + 1}. ${step.title}**');
      buffer.writeln('${step.description}');
      buffer.writeln();
    }
    
    buffer.writeln('💬 Feel free to ask me questions about any of these steps, request alternatives, or get clarification on anything!');
    
    return buffer.toString();
  }

  /// Response type determination
  ChatMessageType _determineResponseType(ChatMessageType userType) {
    switch (userType) {
      case ChatMessageType.clarification:
        return ChatMessageType.clarification;
      case ChatMessageType.alternative:
        return ChatMessageType.alternative;
      case ChatMessageType.troubleshooting:
        return ChatMessageType.troubleshooting;
      default:
        return ChatMessageType.text;
    }
  }

  // Simplified response generators (would use OpenAI in production)
  String _generateClarificationResponse(String message, String? stepId) {
    if (stepId != null && _currentSteps != null) {
      final step = _currentSteps!.firstWhere(
        (s) => s.id == stepId,
        orElse: () => _currentSteps!.first,
      );
      return 'Let me clarify step "${step.title}" for you:\n\n${step.description}\n\n${step.expectedResult ?? ''}\n\nIs there a specific part you\'d like me to explain further?';
    }
    return 'I\'d be happy to clarify that for you. Could you be more specific about which part you\'d like me to explain?';
  }

  String _generateAlternativeResponse(String message, String? stepId) {
    return 'Here are some alternative approaches you could try:\n\n1. If you don\'t have the recommended tools, you could use [alternative method]\n2. Another diagnostic approach would be [alternative approach]\n3. For a quicker check, you might try [quick alternative]\n\nWhich of these alternatives would work better for your situation?';
  }

  String _generateTroubleshootingResponse(String message, String? stepId) {
    return 'Let me help you troubleshoot this issue:\n\n1. First, double-check [safety consideration]\n2. Verify that [prerequisite check]\n3. If the reading is different than expected, it could mean [interpretation]\n\nWhat specific result are you seeing that\'s different from expected?';
  }

  String _generateStepReferenceResponse(String message, String? stepId) {
    if (stepId != null && _currentSteps != null) {
      final step = _currentSteps!.firstWhere(
        (s) => s.id == stepId,
        orElse: () => _currentSteps!.first,
      );
      return 'Regarding step "${step.title}":\n\n${step.description}\n\nTools needed: ${step.tools.join(', ')}\n\nWhat specifically would you like to know about this step?';
    }
    return 'I can help you with any of the diagnostic steps. Which step would you like to discuss?';
  }

  String _generateGeneralResponse(String message) {
    return 'Based on your diagnostic context with ${_currentDtcCodes?.join(', ')} codes, I can help you with:\n\n• Step-by-step guidance\n• Tool alternatives\n• Safety considerations\n• Result interpretation\n\nWhat would be most helpful for you right now?';
  }
}
