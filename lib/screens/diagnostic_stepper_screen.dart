import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../l10n/app_localizations.dart';
import '../providers/stepper_chat_provider.dart';
import '../providers/vin_provider.dart';
import '../providers/dtc_provider.dart';
import '../widgets/diagnostic_step_card.dart';
import '../widgets/step_chat_overlay.dart';
import '../models/diagnostic_step.dart';
import '../models/enums.dart';
import '../models/chat_message.dart';
import '../utils/app_theme.dart';

class DiagnosticStepperScreen extends ConsumerStatefulWidget {
  const DiagnosticStepperScreen({super.key});

  @override
  ConsumerState<DiagnosticStepperScreen> createState() => _DiagnosticStepperScreenState();
}

class _DiagnosticStepperScreenState extends ConsumerState<DiagnosticStepperScreen> {
  final String _sessionId = const Uuid().v4();
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeStepperIfNeeded();
    });
  }

  void _initializeStepperIfNeeded() {
    if (_isInitialized) return;

    final vinState = ref.read(vinStateProvider);
    final dtcState = ref.read(dtcStateProvider);

    // For demo purposes, create sample diagnostic steps
    final sampleSteps = _createSampleSteps();

    if (vinState.currentVehicle != null && sampleSteps.isNotEmpty) {
      ref.read(stepperChatProvider(_sessionId).notifier).initializeSteps(
        steps: sampleSteps,
        vehicle: vinState.currentVehicle!,
        dtcCodes: dtcState.validDtcs,
        symptoms: dtcState.symptoms,
      );
      _isInitialized = true;
    }
  }

  List<DiagnosticStep> _createSampleSteps() {
    // Create realistic diagnostic steps based on common DTC codes
    final now = DateTime.now();
    return [
      DiagnosticStep(
        id: '1',
        index: 0,
        title: 'Visual Inspection',
        description: 'Perform a visual inspection of the engine bay, looking for obvious signs of damage, loose connections, or fluid leaks.',
        expectedResult: 'No visible damage or loose connections found',
        tools: ['Flashlight', 'Visual inspection'],
        safetyNote: 'Ensure engine is cool before inspection',
        estimatedTime: '5-10 minutes',
        createdAt: now,
      ),
      DiagnosticStep(
        id: '2',
        index: 1,
        title: 'Check Spark Plugs',
        description: 'Remove and inspect spark plugs for wear, fouling, or damage. Check gap and condition.',
        expectedResult: 'Spark plugs are clean, properly gapped, and in good condition',
        tools: ['Spark plug socket', 'Ratchet', 'Gap gauge'],
        safetyNote: 'Engine must be cool. Remove one plug at a time to avoid mixing up firing order.',
        riskNote: 'Cross-threading risk when reinstalling',
        estimatedTime: '15-20 minutes',
        createdAt: now,
      ),
      DiagnosticStep(
        id: '3',
        index: 2,
        title: 'Test Ignition Coils',
        description: 'Test the resistance of ignition coils and check for proper operation. Look for cracks or burn marks.',
        expectedResult: 'Ignition coils test within manufacturer specifications',
        tools: ['Digital multimeter', 'Coil puller (if needed)'],
        safetyNote: 'Disconnect battery before testing electrical components',
        estimatedTime: '10-15 minutes',
        createdAt: now,
      ),
      DiagnosticStep(
        id: '4',
        index: 3,
        title: 'Check Fuel System',
        description: 'Inspect fuel injectors, fuel pressure, and fuel quality. Check for proper spray pattern.',
        expectedResult: 'Fuel pressure within specification, injectors spraying properly',
        tools: ['Fuel pressure gauge', 'Fuel injector tester'],
        safetyNote: 'Be extremely careful around fuel - no smoking or open flames',
        riskNote: 'Fuel under pressure - wear safety glasses',
        estimatedTime: '20-30 minutes',
        createdAt: now,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final stepperState = ref.watch(stepperChatProvider(_sessionId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.diagnosticSteps),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          // Progress indicator in app bar
          if (stepperState.steps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: Text(
                  '${stepperState.currentStepIndex + 1}/${stepperState.steps.length}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: stepperState.steps.isEmpty
          ? _buildEmptyState(theme)
          : _buildStepperContent(stepperState, theme),
      floatingActionButton: stepperState.steps.isNotEmpty
          ? _buildChatFAB(stepperState, theme)
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.build_circle_outlined,
            size: 66,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No Diagnostic Steps Available',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Please complete vehicle and DTC entry first',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.go('/'),
            child: Text(AppLocalizations.of(context)!.returnToHome),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperContent(StepperChatState stepperState, ThemeData theme) {
    return Stack(
      children: [
        Column(
          children: [
            // Progress indicator
            _buildProgressIndicator(stepperState, theme),
            
            // Main stepper content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 80.0), // Add space for FAB
                child: PageView.builder(
                controller: PageController(initialPage: stepperState.currentStepIndex),
                onPageChanged: (index) {
                  ref.read(stepperChatProvider(_sessionId).notifier).goToStep(index);
                },
                itemCount: stepperState.steps.length,
                itemBuilder: (context, index) {
                  final step = stepperState.steps[index];
                  return SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(16.0),
                    child: DiagnosticStepCard(
                      step: step,
                      stepNumber: index + 1,
                      onStatusChange: (status) {
                        ref.read(stepperChatProvider(_sessionId).notifier)
                            .updateStepStatus(step.id, status);
                      },
                      onNotesChange: (notes) {
                        ref.read(stepperChatProvider(_sessionId).notifier)
                            .updateStepNotes(step.id, notes);
                      },
                      onChatOpen: () {
                        ref.read(stepperChatProvider(_sessionId).notifier)
                            .toggleChatExpansion();
                      },
                      isChatAvailable: true,
                      unreadChatMessages: stepperState.hasUnreadMessages ? 1 : 0,
                      currentNotes: stepperState.stepNotes[step.id] ?? '',
                    ),
                  );
                },
              ),
              ),
            ),

            // Navigation controls
            _buildNavigationControls(stepperState, theme),
          ],
        ),

        // Chat overlay
        if (stepperState.isChatExpanded)
          Container(
            color: Colors.black.withValues(alpha: 0.5), // Semi-transparent background
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'DEBUG: Chat should be visible here',
                    style: TextStyle(color: Colors.white, fontSize: 18),
                  ),
                  const SizedBox(height: 20),
                  StepChatOverlay(
                    sessionId: _sessionId,
                    currentStep: stepperState.currentStep,
                    messages: stepperState.currentStepMessages,
                    isLoading: stepperState.isChatLoading,
                    onClose: () {
                      ref.read(stepperChatProvider(_sessionId).notifier).toggleChatExpansion();
                    },
                    onSendMessage: (message, {type, referencedStepId}) {
                      ref.read(stepperChatProvider(_sessionId).notifier)
                          .sendStepMessage(message, type: type ?? ChatMessageType.text);
                    },
                    quickQuestions: ref.read(stepperChatProvider(_sessionId).notifier)
                        .getQuickQuestionsForCurrentStep(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProgressIndicator(StepperChatState stepperState, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // Step indicators
          Row(
            children: stepperState.steps.asMap().entries.map((entry) {
              final index = entry.key;
              final step = entry.value;
              final isActive = index == stepperState.currentStepIndex;
              final isCompleted = step.isCompleted;
              
              return Expanded(
                child: GestureDetector(
                  onTap: () => ref.read(stepperChatProvider(_sessionId).notifier).goToStep(index),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompleted
                                ? AppTheme.successGreen
                                : isActive
                                    ? AppTheme.techBlue
                                    : theme.colorScheme.surfaceVariant,
                            border: Border.all(
                              color: isActive
                                  ? AppTheme.techBlue
                                  : theme.colorScheme.outline,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(Icons.check, color: Colors.white, size: 26)
                                : Text(
                                    '${index + 1}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: isActive ? Colors.white : null,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          step.title,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isActive
                                ? AppTheme.techBlue
                                : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                            fontWeight: isActive ? FontWeight.w600 : null,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          
          const SizedBox(height: 12),
          
          // Progress bar
          LinearProgressIndicator(
            value: stepperState.progressPercentage,
            backgroundColor: theme.colorScheme.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.successGreen),
            minHeight: 4,
          ),
          
          const SizedBox(height: 8),
          
          Text(
            '${stepperState.completedStepsCount} of ${stepperState.steps.length} steps completed',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationControls(StepperChatState stepperState, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Previous button
          Expanded(
            child: OutlinedButton.icon(
              onPressed: stepperState.canGoPrevious
                  ? () => ref.read(stepperChatProvider(_sessionId).notifier).goToPreviousStep()
                  : null,
              icon: const Icon(Icons.arrow_back, size: 26),
              label: Text(AppLocalizations.of(context)!.previous),
            ),
          ),
          
          const SizedBox(width: 16),
          
          // Next/Finish button
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: stepperState.canGoNext
                  ? () => ref.read(stepperChatProvider(_sessionId).notifier).goToNextStep()
                  : stepperState.isLastStep
                      ? () => context.go('/diagnostic-summary')
                      : null,
              icon: Icon(
                stepperState.isLastStep ? Icons.check : Icons.arrow_forward,
                size: 26,
              ),
              label: Text(stepperState.isLastStep ? 'Complete Diagnosis' : 'Next Step'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatFAB(StepperChatState stepperState, ThemeData theme) {
    return FloatingActionButton.extended(
      onPressed: () {
        // Toggle chat
        ref.read(stepperChatProvider(_sessionId).notifier).toggleChatExpansion();
        // Mark messages as read when chat is opened
        if (!stepperState.isChatExpanded) {
          ref.read(stepperChatProvider(_sessionId).notifier).markMessagesAsRead();
        }
      },
      icon: Stack(
        children: [
          const Icon(Icons.chat),
          if (stepperState.hasUnreadMessages)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppTheme.errorRed,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      label: Text(stepperState.isChatExpanded ? 'Close Chat' : 'AI Assistant'),
      backgroundColor: AppTheme.techBlue,
      foregroundColor: Colors.white,
    );
  }
}
