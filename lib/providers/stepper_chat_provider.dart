import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/diagnostic_step.dart';
import '../models/chat_message.dart';
import '../models/enums.dart';
import '../models/vehicle.dart';
import '../services/openai_service.dart';
import '../services/conversation_tracker.dart';
import '../services/chat_service.dart';
import '../providers/database_provider.dart';
import '../services/supabase_service.dart';

/// State for the diagnostic stepper with integrated chat
class StepperChatState {
  final List<DiagnosticStep> steps;
  final int currentStepIndex;
  final ChatThread? currentChatThread;
  final Map<String, ChatThread> stepChatThreads; // Chat history per step
  final Map<String, String> stepNotes; // Notes per step
  final bool isChatExpanded;
  final bool isChatLoading;
  final String? errorMessage;
  final Vehicle? vehicle;
  final List<String> dtcCodes;
  final String symptoms;
  final String sessionId;

  const StepperChatState({
    required this.steps,
    this.currentStepIndex = 0,
    this.currentChatThread,
    this.stepChatThreads = const {},
    this.stepNotes = const {},
    this.isChatExpanded = false,
    this.isChatLoading = false,
    this.errorMessage,
    this.vehicle,
    this.dtcCodes = const [],
    this.symptoms = '',
    required this.sessionId,
  });

  StepperChatState copyWith({
    List<DiagnosticStep>? steps,
    int? currentStepIndex,
    ChatThread? currentChatThread,
    Map<String, ChatThread>? stepChatThreads,
    Map<String, String>? stepNotes,
    bool? isChatExpanded,
    bool? isChatLoading,
    String? errorMessage,
    Vehicle? vehicle,
    List<String>? dtcCodes,
    String? symptoms,
    String? sessionId,
  }) {
    return StepperChatState(
      steps: steps ?? this.steps,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      currentChatThread: currentChatThread ?? this.currentChatThread,
      stepChatThreads: stepChatThreads ?? this.stepChatThreads,
      stepNotes: stepNotes ?? this.stepNotes,
      isChatExpanded: isChatExpanded ?? this.isChatExpanded,
      isChatLoading: isChatLoading ?? this.isChatLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      vehicle: vehicle ?? this.vehicle,
      dtcCodes: dtcCodes ?? this.dtcCodes,
      symptoms: symptoms ?? this.symptoms,
      sessionId: sessionId ?? this.sessionId,
    );
  }

  DiagnosticStep? get currentStep => 
      currentStepIndex < steps.length ? steps[currentStepIndex] : null;

  bool get canGoNext => currentStepIndex < steps.length - 1;
  bool get canGoPrevious => currentStepIndex > 0;
  bool get isLastStep => currentStepIndex >= steps.length - 1;
  bool get hasUnreadMessages => currentChatThread?.messages
      .where((msg) => !msg.isUser && (msg.metadata?['read'] != true))
      .isNotEmpty ?? false;

  int get completedStepsCount => 
      steps.where((step) => step.isCompleted).length;
  
  double get progressPercentage => 
      steps.isEmpty ? 0.0 : completedStepsCount / steps.length;

  List<ChatMessage> get currentStepMessages => 
      currentStep != null && stepChatThreads.containsKey(currentStep!.id)
          ? stepChatThreads[currentStep!.id]!.messages
          : [];

  String? get currentStepNotes => 
      currentStep != null ? stepNotes[currentStep!.id] : null;
}

/// Notifier for managing stepper chat state
class StepperChatNotifier extends StateNotifier<StepperChatState> {
  final ChatService? _chatService;
  final _SimpleStepperChatService? _simpleChatService;
  final Ref? _ref;

  // Constructor for real OpenAI integration
  StepperChatNotifier._withChatService(this._chatService, String sessionId, {Ref? ref})
      : _simpleChatService = null,
        _ref = ref,
        super(StepperChatState(steps: [], sessionId: sessionId));

  // Constructor for mock service (fallback)
  StepperChatNotifier._withSimpleService(this._simpleChatService, String sessionId, {Ref? ref})
      : _chatService = null,
        _ref = ref,
        super(StepperChatState(steps: [], sessionId: sessionId));

  /// Initialize the stepper with diagnostic steps and context
  void initializeSteps({
    required List<DiagnosticStep> steps,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) {
    state = state.copyWith(
      steps: steps,
      vehicle: vehicle,
      dtcCodes: dtcCodes,
      symptoms: symptoms,
      currentStepIndex: 0,
    );

    // Initialize chat for first step
    if (steps.isNotEmpty) {
      _initializeStepChat(steps.first);
    }
  }

  /// Navigate to a specific step
  void goToStep(int stepIndex) {
    if (stepIndex >= 0 && stepIndex < state.steps.length) {
      state = state.copyWith(currentStepIndex: stepIndex);
      
      // Initialize chat for this step if not already done
      final step = state.steps[stepIndex];
      if (!state.stepChatThreads.containsKey(step.id)) {
        _initializeStepChat(step);
      }
    }
  }

  /// Go to next step
  void goToNextStep() {
    if (state.canGoNext) {
      goToStep(state.currentStepIndex + 1);
    }
  }

  /// Go to previous step
  void goToPreviousStep() {
    if (state.canGoPrevious) {
      goToStep(state.currentStepIndex - 1);
    }
  }

  /// Update step status (Pass/Fail/Skip)
  void updateStepStatus(String stepId, StepStatus status) async {
    final updatedSteps = state.steps.map((step) {
      if (step.id == stepId) {
        return step.copyWith(
          status: status,
          updatedAt: DateTime.now(),
        );
      }
      return step;
    }).toList();

    state = state.copyWith(steps: updatedSteps);
    
    // Update step status in database
    await _updateStepInDatabase(stepId, status, null);

    // Send contextual message about status change
    if (state.currentStep?.id == stepId) {
      _sendStatusChangeMessage(status);
    }

    // Auto-advance to next step if passed or skipped
    if ((status == StepStatus.passed || status == StepStatus.skipped) && 
        state.canGoNext) {
      Future.delayed(const Duration(milliseconds: 500), () {
        goToNextStep();
      });
    }
  }

  /// Update notes for current step
  void updateStepNotes(String stepId, String notes) async {
    final updatedNotes = Map<String, String>.from(state.stepNotes);
    updatedNotes[stepId] = notes;
    
    // Also update the step model
    final updatedSteps = state.steps.map((step) {
      if (step.id == stepId) {
        return step.copyWith(
          notes: notes,
          updatedAt: DateTime.now(),
        );
      }
      return step;
    }).toList();

    state = state.copyWith(
      stepNotes: updatedNotes,
      steps: updatedSteps,
    );
    
    // Update notes in database
    final step = state.steps.firstWhere((s) => s.id == stepId);
    await _updateStepInDatabase(stepId, step.status, notes);
  }

  /// Toggle chat expansion
  void toggleChatExpansion() {
    state = state.copyWith(isChatExpanded: !state.isChatExpanded);
  }

  /// Send message in current step context
  Future<void> sendStepMessage(String message, {
    ChatMessageType type = ChatMessageType.text,
    String? referencedStepId,
  }) async {
    if (state.currentStep == null) return;

    state = state.copyWith(isChatLoading: true, errorMessage: null);

    try {
      final currentStepId = state.currentStep!.id;
      ChatThread thread = state.stepChatThreads[currentStepId] ?? 
          ChatThread.empty(state.sessionId);

      // Add user message
      final userMessage = ChatMessage(
        id: const Uuid().v4(),
        content: message,
        isUser: true,
        timestamp: DateTime.now(),
        type: type,
        referencedStepId: referencedStepId ?? currentStepId,
      );
      thread = thread.addMessage(userMessage);

      // Update state with user message
      final updatedThreads = Map<String, ChatThread>.from(state.stepChatThreads);
      updatedThreads[currentStepId] = thread;
      state = state.copyWith(stepChatThreads: updatedThreads);

      // Send to AI service (real or mock)
      String aiResponseContent;
      
      if (_chatService != null) {
        // Use real ChatService for production AI integration
        try {
          // Initialize chat session if not already done
          if (_chatService!.currentThread == null) {
            _chatService!.initializeChatSession(
              sessionId: state.sessionId,
              vehicle: state.vehicle,
              dtcCodes: state.dtcCodes,
              symptoms: state.symptoms,
              initialSteps: state.steps,
            );
          }
          
          final aiMessage = await _chatService!.sendMessage(
            content: message,
            type: type,
            referencedStepId: currentStepId,
          );
          aiResponseContent = aiMessage.content;
        } catch (e) {
          aiResponseContent = 'Sorry, I encountered an error processing your request: ${e.toString()}';
        }
      } else {
        // Fallback to simple chat service
        aiResponseContent = await _simpleChatService?.sendMessage(message, currentStepId) ?? 
            'AI service not available';
      }
      
      final aiMessage = ChatMessage(
        id: const Uuid().v4(),
        content: aiResponseContent,
        isUser: false,
        timestamp: DateTime.now(),
        type: ChatMessageType.text,
        referencedStepId: currentStepId,
      );
      final updatedThread = thread.addMessage(aiMessage);

      // Update with AI response
      final finalThreads = Map<String, ChatThread>.from(state.stepChatThreads);
      finalThreads[currentStepId] = updatedThread;
      
      state = state.copyWith(
        stepChatThreads: finalThreads,
        currentChatThread: updatedThread,
        isChatLoading: false,
      );

    } catch (e) {
      state = state.copyWith(
        isChatLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Send quick question
  Future<void> sendQuickQuestion(String question, ChatMessageType type) async {
    await sendStepMessage(question, type: type);
  }

  /// Initialize chat for a specific step
  void _initializeStepChat(DiagnosticStep step) {
    if (state.stepChatThreads.containsKey(step.id)) return;

    // Add system message for step context
    final systemMessage = ChatMessage(
      id: const Uuid().v4(),
      content: 'Starting step ${step.index + 1}: ${step.title}. '
               'I\'m here to help you with this diagnostic step. '
               'Ask me anything about the procedure, tools, or troubleshooting.',
      isUser: false,
      timestamp: DateTime.now(),
      type: ChatMessageType.systemMessage,
      referencedStepId: step.id,
    );

    final thread = ChatThread.fromMessages(state.sessionId, [systemMessage]);
    final updatedThreads = Map<String, ChatThread>.from(state.stepChatThreads);
    updatedThreads[step.id] = thread;

    state = state.copyWith(
      stepChatThreads: updatedThreads,
      currentChatThread: thread,
    );
  }

  /// Send contextual message when step status changes
  Future<void> _sendStatusChangeMessage(StepStatus status) async {
    String message;
    switch (status) {
      case StepStatus.passed:
        message = 'Great! I completed this step successfully. What should I focus on for the next step?';
        break;
      case StepStatus.failed:
        message = 'This step didn\'t work as expected. Can you help me troubleshoot what might have gone wrong?';
        break;
      case StepStatus.skipped:
        message = 'I\'m skipping this step for now. Should I be aware of anything for the remaining steps?';
        break;
      default:
        return;
    }

    await sendStepMessage(message, type: ChatMessageType.stepReference);
  }

  /// Get quick questions for current step
  List<QuickQuestion> getQuickQuestionsForCurrentStep() {
    if (state.currentStep == null) return [];

    return [
      QuickQuestion(
        text: 'Need help?',
        type: ChatMessageType.clarification,
        stepId: state.currentStep!.id,
      ),
      QuickQuestion(
        text: 'Alternatives?',
        type: ChatMessageType.alternative,
        stepId: state.currentStep!.id,
      ),
      QuickQuestion(
        text: 'What if stuck?',
        type: ChatMessageType.troubleshooting,
        stepId: state.currentStep!.id,
      ),
      QuickQuestion(
        text: 'Safety concerns?',
        type: ChatMessageType.clarification,
        stepId: state.currentStep!.id,
      ),
    ];
  }

  /// Mark chat messages as read
  void markMessagesAsRead() {
    if (state.currentStep == null || !state.stepChatThreads.containsKey(state.currentStep!.id)) {
      return;
    }

    final currentStepId = state.currentStep!.id;
    final thread = state.stepChatThreads[currentStepId]!;
    
    final updatedMessages = thread.messages.map((msg) {
      if (!msg.isUser && msg.metadata?['read'] != true) {
        return msg.copyWith(
          metadata: {...?msg.metadata, 'read': true},
        );
      }
      return msg;
    }).toList();

    final updatedThread = ChatThread.fromMessages(thread.sessionId, updatedMessages);

    final updatedThreads = Map<String, ChatThread>.from(state.stepChatThreads);
    updatedThreads[currentStepId] = updatedThread;

    state = state.copyWith(stepChatThreads: updatedThreads);
  }

  /// Build contextual prompt for step-specific AI responses
  String _buildStepContextPrompt(String userMessage, String stepId) {
    final currentStep = state.steps.firstWhere((step) => step.id == stepId);
    final vehicle = state.vehicle;
    final dtcCodes = state.dtcCodes;
    final symptoms = state.symptoms;
    
    final context = StringBuffer();
    
    // Vehicle context
    if (vehicle != null) {
      context.writeln('Vehicle: ${vehicle.year} ${vehicle.make} ${vehicle.model} (VIN: ${vehicle.vin})');
    }
    
    // Diagnostic context
    if (dtcCodes.isNotEmpty) {
      context.writeln('DTC Codes: ${dtcCodes.join(', ')}');
    }
    if (symptoms.isNotEmpty) {
      context.writeln('Symptoms: $symptoms');
    }
    
    // Current step context
    context.writeln('\nCurrent Diagnostic Step (${currentStep.index + 1}):');
    context.writeln('Title: ${currentStep.title}');
    context.writeln('Description: ${currentStep.description}');
    if (currentStep.expectedResult != null) {
      context.writeln('Expected Result: ${currentStep.expectedResult}');
    }
    if (currentStep.tools.isNotEmpty) {
      context.writeln('Required Tools: ${currentStep.tools.join(', ')}');
    }
    if (currentStep.safetyNote != null) {
      context.writeln('Safety Note: ${currentStep.safetyNote}');
    }
    
    // Step progress context
    final completedSteps = state.steps.where((s) => s.isCompleted).length;
    final totalSteps = state.steps.length;
    context.writeln('\nProgress: Step ${currentStep.index + 1} of $totalSteps ($completedSteps completed)');
    
    // Previous step context (if any)
    if (currentStep.index > 0) {
      final previousStep = state.steps[currentStep.index - 1];
      context.writeln('Previous Step Status: ${previousStep.status.name}');
      if (previousStep.notes != null && previousStep.notes!.isNotEmpty) {
        context.writeln('Previous Step Notes: ${previousStep.notes}');
      }
    }
    
    // Current step notes (if any)
    final currentNotes = state.stepNotes[stepId];
    if (currentNotes != null && currentNotes.isNotEmpty) {
      context.writeln('Current Step Notes: $currentNotes');
    }
    
    // Conversation history (last 3 messages for context)
    final thread = state.stepChatThreads[stepId];
    if (thread != null && thread.messages.isNotEmpty) {
      context.writeln('\nRecent conversation:');
      final recentMessages = thread.messages.where((m) => !m.isLoading).toList();
      final lastMessages = recentMessages.length > 6 ? recentMessages.sublist(recentMessages.length - 6) : recentMessages;
      for (final msg in lastMessages) {
        context.writeln('${msg.isUser ? 'User' : 'Assistant'}: ${msg.content}');
      }
    }
    
    // User's current question
    context.writeln('\nUser Question: $userMessage');
    
    // Instructions
    context.writeln('\nInstructions:');
    context.writeln('You are an expert automotive diagnostic assistant helping with step-by-step vehicle diagnosis.');
    context.writeln('Provide specific, actionable advice based on the current diagnostic step context.');
    context.writeln('Keep responses concise but informative. Focus on practical guidance.');
    context.writeln('If the user needs help with tools, safety, or alternatives, provide detailed assistance.');
    context.writeln('Reference the specific step and vehicle information when relevant.');
    
    return context.toString();
  }
  
  /// Update a step's status in the database
  Future<void> _updateStepInDatabase(String stepId, StepStatus newStatus, String? notes) async {
    if (_ref == null || state.sessionId.isEmpty) return;
    
    try {
      final databaseService = _ref!.read(databaseServiceProvider);
      
      // Get the current session from database
      final sessions = await databaseService.getAllSessions();
      final session = sessions.firstWhere(
        (s) => s.id == state.sessionId,
        orElse: () => throw Exception('Session not found'),
      );
      
      // Update the specific step in the steps list
      final updatedSteps = session.steps.map((step) {
        if (step.id == stepId) {
          return step.copyWith(
            status: newStatus,
            notes: notes ?? step.notes,
            updatedAt: DateTime.now(),
          );
        }
        return step;
      }).toList();
      
      // Save the updated session back to database
      final updatedSession = session.copyWith(
        steps: updatedSteps,
        updatedAt: DateTime.now(),
      );
      
      await databaseService.upsertSession(updatedSession);
    } catch (e) {
      // Error updating step
    }
  }
}

/// Quick question model for step-specific queries
class QuickQuestion {
  final String id;
  final String text;
  final ChatMessageType type;
  final String? stepId;

  QuickQuestion({
    String? id,
    required this.text,
    required this.type,
    this.stepId,
  }) : id = id ?? const Uuid().v4();
}

/// Simple chat service for stepper functionality - mocks AI interaction for now
class _SimpleStepperChatService {
  Future<String> sendMessage(String message, String stepId) async {
    // Simulate API delay
    await Future.delayed(const Duration(milliseconds: 1500));
    
    // Simple mock responses based on message type
    if (message.toLowerCase().contains('help')) {
      return 'I\'m here to help! For this step, make sure to follow safety precautions and take your time. What specific issue are you encountering?';
    } else if (message.toLowerCase().contains('alternative')) {
      return 'Here are some alternative approaches you can try: 1) Check for different tool options, 2) Consider a different sequence, 3) Verify prerequisites are met.';
    } else if (message.toLowerCase().contains('stuck')) {
      return 'When you\'re stuck, try these troubleshooting steps: 1) Double-check connections, 2) Verify tools are working, 3) Review safety requirements, 4) Take a break and reassess.';
    } else {
      return 'Thanks for your question about "$message". This is a helpful step to ensure proper diagnosis. Let me know if you need more specific guidance!';
    }
  }
}

/// Provider for stepper chat functionality
final stepperChatProvider = StateNotifierProvider.family<StepperChatNotifier, StepperChatState, String>(
  (ref, sessionId) {
    try {
      // Try to use real OpenAI integration
      final databaseService = ref.watch(databaseServiceProvider);
      final supabaseService = SupabaseService();
      
      final conversationTracker = ConversationTracker(
        localDb: databaseService,
        cloudDb: supabaseService,
      );
      
      final openAIService = OpenAIService(
        conversationTracker: conversationTracker,
      );
      
      final chatService = ChatService(
        openAIService: openAIService,
        conversationTracker: conversationTracker,
      );
      
      return StepperChatNotifier._withChatService(chatService, sessionId, ref: ref);
    } catch (e) {
      // Fallback to mock service if real services aren't available
          // Falling back to mock chat service
      final simpleChatService = _SimpleStepperChatService();
      return StepperChatNotifier._withSimpleService(simpleChatService, sessionId, ref: ref);
    }
  },
);
