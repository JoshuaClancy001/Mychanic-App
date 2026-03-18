import '../models/step_selection_state.dart';
import '../models/diagnostic_step.dart';

/// Service for managing step context and integrating with AI chat
class StepContextService {
  /// Build comprehensive context for AI about current step activity
  static Map<String, dynamic> buildStepContext({
    required List<StepSelectionState> activeSteps,
    required List<StepSelectionState> completedSteps,
    required List<DiagnosticStep> allDiagnosticSteps,
    String? userMessage,
    Map<String, dynamic>? additionalContext,
  }) {
    final context = <String, dynamic>{
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'user_message': userMessage,
    };

    // Active steps context
    if (activeSteps.isNotEmpty) {
      context['active_steps'] = {
        'count': activeSteps.length,
        'steps': activeSteps
            .map((step) => _buildStepContextData(step, allDiagnosticSteps))
            .toList(),
        'summary': activeSteps.length == 1
            ? 'User is currently testing: ${activeSteps.first.stepTitle}'
            : 'User is testing ${activeSteps.length} diagnostic steps simultaneously',
      };
    }

    // Completed steps context
    if (completedSteps.isNotEmpty) {
      final successful = completedSteps
          .where((s) => s.status == StepSelectionStatus.completed)
          .toList();
      final failed = completedSteps
          .where((s) => s.status == StepSelectionStatus.failed)
          .toList();
      final skipped = completedSteps
          .where((s) => s.status == StepSelectionStatus.skipped)
          .toList();

      context['completed_steps'] = {
        'total_count': completedSteps.length,
        'successful_count': successful.length,
        'failed_count': failed.length,
        'skipped_count': skipped.length,
        'successful_steps': successful
            .map((s) => _buildStepContextData(s, allDiagnosticSteps))
            .toList(),
        'failed_steps': failed
            .map((s) => _buildStepContextData(s, allDiagnosticSteps))
            .toList(),
        'skipped_steps': skipped
            .map((s) => _buildStepContextData(s, allDiagnosticSteps))
            .toList(),
      };
    }

    // Overall progress context
    final totalSteps = allDiagnosticSteps.length;
    final completedCount = completedSteps.length;
    final activeCount = activeSteps.length;
    final remainingCount = totalSteps - completedCount - activeCount;

    context['progress'] = {
      'total_steps': totalSteps,
      'completed_count': completedCount,
      'active_count': activeCount,
      'remaining_count': remainingCount,
      'completion_percentage': totalSteps > 0
          ? (completedCount / totalSteps * 100).round()
          : 0,
      'is_diagnostic_complete': remainingCount == 0 && activeCount == 0,
    };

    // Add any additional context
    if (additionalContext != null) {
      context['additional_context'] = additionalContext;
    }

    return context;
  }

  /// Build detailed context data for a specific step
  static Map<String, dynamic> _buildStepContextData(
    StepSelectionState stepState,
    List<DiagnosticStep> allDiagnosticSteps,
  ) {
    // Find the corresponding diagnostic step for detailed info
    final diagnosticStep = allDiagnosticSteps
        .where((ds) => ds.id == stepState.stepId)
        .firstOrNull;

    final stepData = <String, dynamic>{
      'step_id': stepState.stepId,
      'step_title': stepState.stepTitle,
      'status': stepState.status.displayName,
      'status_icon': stepState.status.icon,
    };

    // Add timing information
    if (stepState.selectedAt != null) {
      stepData['selected_at'] = stepState.selectedAt!.toUtc().toIso8601String();
      stepData['duration'] = stepState.formattedDuration;

      if (stepState.isActive) {
        final duration = stepState.timeSinceSelected;
        if (duration != null) {
          stepData['testing_duration_minutes'] = duration.inMinutes;
          stepData['needs_attention'] =
              duration.inMinutes > 30; // Flag if taking too long
        }
      }
    }

    if (stepState.completedAt != null) {
      stepData['completed_at'] = stepState.completedAt!
          .toUtc()
          .toIso8601String();
    }

    // Add notes if available
    if (stepState.notes != null && stepState.notes!.isNotEmpty) {
      stepData['notes'] = stepState.notes;
    }

    // Add detailed diagnostic step information if available
    if (diagnosticStep != null) {
      stepData['step_details'] = {
        'description': diagnosticStep.description,
        'expected_result': diagnosticStep.expectedResult,
        'tools_required': diagnosticStep.tools,
        'safety_note': diagnosticStep.safetyNote,
        'estimated_time': diagnosticStep.estimatedTime,
      };
    }

    return stepData;
  }

  /// Generate AI prompt context based on step activity
  static String buildAIPromptContext({
    required List<StepSelectionState> activeSteps,
    required List<StepSelectionState> completedSteps,
    required List<DiagnosticStep> allDiagnosticSteps,
    String? userMessage,
  }) {
    final buffer = StringBuffer();

    // Current activity context
    if (activeSteps.isNotEmpty) {
      buffer.writeln('CURRENTLY TESTING:');
      for (final step in activeSteps) {
        final diagnosticStep = allDiagnosticSteps
            .where((ds) => ds.id == step.stepId)
            .firstOrNull;

        buffer.writeln('- ${step.stepTitle} (${step.formattedDuration})');
        if (diagnosticStep != null) {
          buffer.writeln('  Description: ${diagnosticStep.description}');
          if (diagnosticStep.tools.isNotEmpty) {
            buffer.writeln('  Tools: ${diagnosticStep.tools.join(", ")}');
          }
        }
        if (step.notes != null && step.notes!.isNotEmpty) {
          buffer.writeln('  Notes: ${step.notes}');
        }
      }
      buffer.writeln();
    }

    // Completed work context
    if (completedSteps.isNotEmpty) {
      buffer.writeln('COMPLETED STEPS:');
      for (final step in completedSteps) {
        final statusIcon = step.status.icon;
        buffer.writeln(
          '$statusIcon ${step.stepTitle} - ${step.status.displayName}',
        );
        if (step.notes != null && step.notes!.isNotEmpty) {
          buffer.writeln('  Notes: ${step.notes}');
        }
      }
      buffer.writeln();
    }

    // Progress context
    final totalSteps = allDiagnosticSteps.length;
    final completedCount = completedSteps.length;
    final activeCount = activeSteps.length;
    final remainingCount = totalSteps - completedCount - activeCount;

    buffer.writeln('DIAGNOSTIC PROGRESS:');
    buffer.writeln('- Total steps: $totalSteps');
    buffer.writeln('- Completed: $completedCount');
    buffer.writeln('- Currently testing: $activeCount');
    buffer.writeln('- Remaining: $remainingCount');

    if (totalSteps > 0) {
      final percentage = (completedCount / totalSteps * 100).round();
      buffer.writeln('- Progress: $percentage%');
    }

    // Add guidance based on context
    buffer.writeln();
    buffer.writeln('RESPONSE GUIDANCE:');
    if (activeSteps.isNotEmpty) {
      buffer.writeln(
        '- User is actively testing steps - provide specific guidance for current tests',
      );
      buffer.writeln(
        '- Reference the specific step(s) being tested in your response',
      );
      buffer.writeln('- Offer troubleshooting help if needed');
    }
    if (completedSteps.any((s) => s.status == StepSelectionStatus.failed)) {
      buffer.writeln(
        '- Some steps have failed - consider alternative approaches',
      );
    }
    if (remainingCount == 0 && activeCount == 0) {
      buffer.writeln(
        '- All steps completed - help user analyze results and next actions',
      );
    }

    return buffer.toString();
  }

  /// Create a concise summary for display in UI
  static String buildActiveStepsSummary(List<StepSelectionState> activeSteps) {
    if (activeSteps.isEmpty) {
      return 'No active diagnostic tests';
    }

    if (activeSteps.length == 1) {
      final step = activeSteps.first;
      return 'Testing: ${step.stepTitle}${step.formattedDuration.isNotEmpty ? " (${step.formattedDuration})" : ""}';
    }

    return 'Testing ${activeSteps.length} steps: ${activeSteps.map((s) => s.stepTitle).join(", ")}';
  }

  /// Check if user message indicates step completion or issues
  static Map<String, dynamic> analyzeUserMessage(String message) {
    final lowerMessage = message.toLowerCase();

    // Completion indicators
    final completionKeywords = [
      'done',
      'finished',
      'completed',
      'checked',
      'tested',
      'found',
      'confirmed',
    ];

    // Problem indicators
    final problemKeywords = [
      'stuck',
      'problem',
      'issue',
      'error',
      'failed',
      'broken',
      'not working',
    ];

    // Success indicators
    final successKeywords = [
      'fixed',
      'solved',
      'working',
      'good',
      'clear',
      'normal',
      'ok',
      'fine',
    ];

    final analysis = <String, dynamic>{
      'suggests_completion': completionKeywords.any(
        (keyword) => lowerMessage.contains(keyword),
      ),
      'suggests_problem': problemKeywords.any(
        (keyword) => lowerMessage.contains(keyword),
      ),
      'suggests_success': successKeywords.any(
        (keyword) => lowerMessage.contains(keyword),
      ),
      'confidence': 'medium', // Could be enhanced with more sophisticated NLP
    };

    // Determine likely intent
    if (analysis['suggests_completion'] == true) {
      if (analysis['suggests_success'] == true) {
        analysis['likely_intent'] = 'step_completed_successfully';
      } else if (analysis['suggests_problem'] == true) {
        analysis['likely_intent'] = 'step_completed_with_issues';
      } else {
        analysis['likely_intent'] = 'step_completed_unclear';
      }
    } else if (analysis['suggests_problem'] == true) {
      analysis['likely_intent'] = 'needs_help_with_current_step';
    } else {
      analysis['likely_intent'] = 'general_question';
    }

    return analysis;
  }

  /// Generate suggestions for next actions based on current state
  static List<String> generateActionSuggestions({
    required List<StepSelectionState> activeSteps,
    required List<StepSelectionState> completedSteps,
    required List<DiagnosticStep> allDiagnosticSteps,
  }) {
    final suggestions = <String>[];

    // Suggestions based on active steps
    for (final activeStep in activeSteps) {
      final duration = activeStep.timeSinceSelected;
      if (duration != null && duration.inMinutes > 30) {
        suggestions.add(
          'Step "${activeStep.stepTitle}" has been active for ${activeStep.formattedDuration}. Consider marking it complete or asking for help.',
        );
      }
    }

    // Suggestions based on completed steps
    final failedSteps = completedSteps
        .where((s) => s.status == StepSelectionStatus.failed)
        .toList();
    if (failedSteps.isNotEmpty) {
      suggestions.add(
        '${failedSteps.length} step(s) failed. Consider discussing alternative approaches.',
      );
    }

    // Suggestions based on overall progress
    final totalSteps = allDiagnosticSteps.length;
    final completedCount = completedSteps.length;
    final activeCount = activeSteps.length;

    if (completedCount + activeCount == totalSteps) {
      suggestions.add(
        'All diagnostic steps have been addressed. Ready to summarize findings?',
      );
    } else if (activeSteps.isEmpty && completedCount > 0) {
      suggestions.add(
        'No steps currently being tested. Select the next step to continue diagnosis.',
      );
    }

    return suggestions;
  }
}
