import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chat_message.dart';
import '../models/diagnostic_step.dart';
import '../models/vehicle.dart';
import '../services/chat_service.dart';
import '../services/openai_service.dart';
import '../services/conversation_tracker.dart';
import '../services/vehicle_repository.dart';
// Note: These providers are referenced but need to be created
// For now, we'll create mock providers for the chat functionality

/// Chat service provider - simplified for Step 5
final chatServiceProvider = Provider<ChatService>((ref) {
  // For Step 5, we'll create a simplified version that doesn't require database integration
  // This will be replaced with proper providers in Step 6
  
  throw UnimplementedError(
    'Chat service provider will be implemented when database providers are available. '
    'For now, the chat functionality is built and tested separately.'
  );
});

/// Chat state notifier
class ChatStateNotifier extends StateNotifier<ChatState> {
  final ChatService _chatService;
  final _vehicleRepository = VehicleRepository();

  ChatStateNotifier(this._chatService) : super(ChatState.initial());

  /// Initialize chat session
  void initializeSession({
    required String sessionId,
    required Vehicle? vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) {
    state = state.copyWith(status: ChatStatus.initializing);
    
    try {
      final thread = _chatService.initializeChatSession(
        sessionId: sessionId,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
      );
      
      state = state.copyWith(
        status: ChatStatus.ready,
        currentThread: thread,
        sessionId: sessionId,
        vehicle: vehicle,
        dtcCodes: dtcCodes,
        symptoms: symptoms,
        errorMessage: null,
      );

      // Upsert vehicle info to database (non-blocking)
      if (vehicle != null) {
        unawaited(_vehicleRepository.upsertVehicle(vehicle));
      }
    } catch (e) {
      state = state.copyWith(
        status: ChatStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  /// Generate initial diagnostic
  Future<void> generateInitialDiagnostic() async {
    if (state.currentThread == null) return;
    
    state = state.copyWith(status: ChatStatus.generating);
    
    try {
      final aiMessage = await _chatService.generateInitialDiagnostic();
      
      // Extract diagnostic steps from message metadata
      final stepsData = aiMessage.metadata?['steps'] as List<dynamic>?;
      List<DiagnosticStep>? steps;
      
      if (stepsData != null) {
        steps = stepsData
            .map((stepData) => DiagnosticStep.fromJson(stepData))
            .toList();
      }
      
      state = state.copyWith(
        status: ChatStatus.ready,
        currentThread: _chatService.currentThread,
        generatedSteps: steps,
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        status: ChatStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  /// Send a chat message
  Future<void> sendMessage({
    required String content,
    ChatMessageType type = ChatMessageType.text,
    String? referencedStepId,
    Map<String, dynamic>? metadata,
  }) async {
    if (state.currentThread == null) return;
    
    // Add loading message
    final loadingMessage = ChatMessage.loading();
    state = state.copyWith(
      currentThread: state.currentThread!.addMessage(loadingMessage),
      status: ChatStatus.responding,
    );

    try {
      // Send message and get AI response
      final aiResponse = await _chatService.sendMessage(
        content: content,
        type: type,
        referencedStepId: referencedStepId,
        metadata: metadata,
      );

      // Remove loading message and update with actual response
      var updatedThread = state.currentThread!.removeMessage(loadingMessage.id);
      updatedThread = _chatService.currentThread ?? updatedThread;

      state = state.copyWith(
        status: ChatStatus.ready,
        currentThread: updatedThread,
        errorMessage: null,
      );
    } catch (e) {
      // Remove loading message and show error
      final updatedThread = state.currentThread!.removeMessage(loadingMessage.id);
      
      state = state.copyWith(
        status: ChatStatus.error,
        currentThread: updatedThread,
        errorMessage: e.toString(),
      );
    }
  }

  /// Send a quick question
  Future<void> sendQuickQuestion(String question, {String? stepId}) async {
    await sendMessage(
      content: question,
      type: ChatMessageType.clarification,
      referencedStepId: stepId,
      metadata: {'quick_question': true},
    );
  }

  /// Request alternatives for a step
  Future<void> requestAlternatives(String stepId, String reason) async {
    await sendMessage(
      content: 'I need alternatives for this step. Reason: $reason',
      type: ChatMessageType.alternative,
      referencedStepId: stepId,
      metadata: {'alternative_request': true, 'reason': reason},
    );
  }

  /// Request troubleshooting help
  Future<void> requestTroubleshooting(String issue, {String? stepId}) async {
    await sendMessage(
      content: 'I\'m having trouble: $issue',
      type: ChatMessageType.troubleshooting,
      referencedStepId: stepId,
      metadata: {'troubleshooting_request': true},
    );
  }

  /// Update diagnostic steps (when they change)
  void updateDiagnosticSteps(List<DiagnosticStep> steps) {
    _chatService.updateDiagnosticSteps(steps);
    state = state.copyWith(generatedSteps: steps);
  }

  /// Clear the current session
  void clearSession() {
    _chatService.clearSession();
    state = ChatState.initial();
  }

  /// Retry last failed operation
  Future<void> retry() async {
    if (state.status == ChatStatus.error) {
      // Determine what to retry based on current state
      if (state.generatedSteps == null) {
        await generateInitialDiagnostic();
      } else {
        // Retry last message if possible
        state = state.copyWith(
          status: ChatStatus.ready,
          errorMessage: null,
        );
      }
    }
  }

  /// Get conversation analytics
  Map<String, dynamic> getConversationAnalytics() {
    final thread = state.currentThread;
    if (thread == null) return {};

    return {
      'message_count': thread.messageCount,
      'user_messages': thread.userMessageCount,
      'ai_messages': thread.aiMessageCount,
      'average_response_time': thread.averageResponseTime?.inMilliseconds,
      'total_tokens': thread.totalTokensUsed,
      'message_types': thread.messageTypeBreakdown,
      'session_duration': thread.lastMessageAt?.difference(thread.createdAt).inMinutes,
    };
  }
}

/// Chat state provider
final chatStateProvider = StateNotifierProvider<ChatStateNotifier, ChatState>((ref) {
  final chatService = ref.watch(chatServiceProvider);
  return ChatStateNotifier(chatService);
});

/// Chat state class
class ChatState {
  final ChatStatus status;
  final ChatThread? currentThread;
  final String? sessionId;
  final Vehicle? vehicle;
  final List<String>? dtcCodes;
  final String? symptoms;
  final List<DiagnosticStep>? generatedSteps;
  final String? errorMessage;

  const ChatState({
    required this.status,
    this.currentThread,
    this.sessionId,
    this.vehicle,
    this.dtcCodes,
    this.symptoms,
    this.generatedSteps,
    this.errorMessage,
  });

  factory ChatState.initial() {
    return const ChatState(
      status: ChatStatus.initial,
    );
  }

  ChatState copyWith({
    ChatStatus? status,
    ChatThread? currentThread,
    String? sessionId,
    Vehicle? vehicle,
    List<String>? dtcCodes,
    String? symptoms,
    List<DiagnosticStep>? generatedSteps,
    String? errorMessage,
  }) {
    return ChatState(
      status: status ?? this.status,
      currentThread: currentThread ?? this.currentThread,
      sessionId: sessionId ?? this.sessionId,
      vehicle: vehicle ?? this.vehicle,
      dtcCodes: dtcCodes ?? this.dtcCodes,
      symptoms: symptoms ?? this.symptoms,
      generatedSteps: generatedSteps ?? this.generatedSteps,
      errorMessage: errorMessage,
    );
  }

  bool get isInitialized => currentThread != null;
  bool get hasSteps => generatedSteps != null && generatedSteps!.isNotEmpty;
  bool get hasError => errorMessage != null;
  bool get isLoading => status == ChatStatus.initializing || 
                       status == ChatStatus.generating || 
                       status == ChatStatus.responding;
  bool get canSendMessage => status == ChatStatus.ready && isInitialized;
  
  List<ChatMessage> get messages => currentThread?.messages ?? [];
  int get messageCount => currentThread?.messageCount ?? 0;
  ChatMessage? get lastMessage => currentThread?.lastMessage;
  bool get hasMessages => messageCount > 0;
}

/// Chat status enum
enum ChatStatus {
  initial,
  initializing,
  ready,
  generating,
  responding,
  error,
}

extension ChatStatusExtension on ChatStatus {
  String get displayName {
    switch (this) {
      case ChatStatus.initial:
        return 'Not Started';
      case ChatStatus.initializing:
        return 'Initializing';
      case ChatStatus.ready:
        return 'Ready';
      case ChatStatus.generating:
        return 'Generating Steps';
      case ChatStatus.responding:
        return 'AI Responding';
      case ChatStatus.error:
        return 'Error';
    }
  }

  bool get isActive => this == ChatStatus.ready || this == ChatStatus.responding;
  bool get isLoading => this == ChatStatus.initializing || 
                       this == ChatStatus.generating || 
                       this == ChatStatus.responding;
  bool get hasError => this == ChatStatus.error;
}

/// Quick questions provider
final quickQuestionsProvider = Provider<List<QuickQuestion>>((ref) {
  return [
    QuickQuestion(
      id: 'explain_step',
      text: 'Can you explain this step in more detail?',
      type: ChatMessageType.clarification,
    ),
    QuickQuestion(
      id: 'alternatives',
      text: 'What if I don\'t have these tools?',
      type: ChatMessageType.alternative,
    ),
    QuickQuestion(
      id: 'safety',
      text: 'What safety precautions should I take?',
      type: ChatMessageType.clarification,
    ),
    QuickQuestion(
      id: 'stuck',
      text: 'I\'m stuck, can you help?',
      type: ChatMessageType.troubleshooting,
    ),
    QuickQuestion(
      id: 'different_reading',
      text: 'My reading is different than expected',
      type: ChatMessageType.troubleshooting,
    ),
    QuickQuestion(
      id: 'next_step',
      text: 'What should I do next?',
      type: ChatMessageType.stepReference,
    ),
  ];
});

/// Quick question model
class QuickQuestion {
  final String id;
  final String text;
  final ChatMessageType type;
  final String? stepId;

  const QuickQuestion({
    required this.id,
    required this.text,
    required this.type,
    this.stepId,
  });

  QuickQuestion copyWith({
    String? id,
    String? text,
    ChatMessageType? type,
    String? stepId,
  }) {
    return QuickQuestion(
      id: id ?? this.id,
      text: text ?? this.text,
      type: type ?? this.type,
      stepId: stepId ?? this.stepId,
    );
  }
}

// Mock services for Step 5 - will be replaced with real providers later
class MockDatabaseService {
  Future<String> insertConversationData(dynamic conversationData) async {
    return 'mock-id-${DateTime.now().millisecondsSinceEpoch}';
  }
  
  Future<List<dynamic>> getConversationDataBySession(String sessionId) async {
    return [];
  }
  
  Future<List<dynamic>> getAllConversationData() async {
    return [];
  }
}

class MockSupabaseService {
  Future<void> insertConversationData(dynamic conversationData) async {
    // Mock implementation - in production this would save to Supabase
    await Future.delayed(const Duration(milliseconds: 100));
  }
}
