import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/diagnostic_step.dart';
import '../models/step_selection_state.dart';
import '../providers/active_steps_provider.dart';
import 'diagnostic_step_card_widget.dart';

class CompressedStepIndicator extends ConsumerWidget {
  final List<DiagnosticStep> allDiagnosticSteps;

  const CompressedStepIndicator({
    super.key,
    required this.allDiagnosticSteps,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSteps = ref.watch(activeStepsListProvider);
    final theme = Theme.of(context);

    if (activeSteps.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activeSteps.length > 1) _buildMultiStepHeader(theme, activeSteps),
          ...activeSteps.map((stepState) {
            final diagnosticStep = _findDiagnosticStep(stepState.stepId);
            if (diagnosticStep == null) return const SizedBox.shrink();
            
            return DiagnosticStepCardWidget(
              diagnosticStep: diagnosticStep,
              isCompressed: true,
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildMultiStepHeader(ThemeData theme, List<StepSelectionState> activeSteps) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
      ),
      child: Row(
        children: [
          Icon(
            Icons.science,
            color: theme.colorScheme.primary,
            size: 26,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Testing ${activeSteps.length} diagnostic steps',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          _buildCollapseAllButton(theme),
        ],
      ),
    );
  }

  Widget _buildCollapseAllButton(ThemeData theme) {
    return Consumer(
      builder: (context, ref, child) {
        return TextButton(
          onPressed: () {
            // Show dialog to confirm stopping all active tests
            _showStopAllTestsDialog(context, ref);
          },
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.primary,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.stop, size: 26),
              const SizedBox(width: 4),
              Text(
                'Stop All',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        );
      },
    );
  }

  void _showStopAllTestsDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Stop All Active Tests?'),
          content: const Text(
            'This will return all active diagnostic steps to available status. '
            'Any progress will be lost.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                ref.read(activeStepsProvider.notifier).resetAllSteps();
                Navigator.of(context).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.red[600],
              ),
              child: const Text('Stop All'),
            ),
          ],
        );
      },
    );
  }

  DiagnosticStep? _findDiagnosticStep(String stepId) {
    try {
      return allDiagnosticSteps.firstWhere((step) => step.id == stepId);
    } catch (e) {
      return null;
    }
  }
}

/// A floating action button style widget for quick access to active steps
class ActiveStepsFloatingIndicator extends ConsumerWidget {
  final VoidCallback? onTap;

  const ActiveStepsFloatingIndicator({
    super.key,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSteps = ref.watch(activeStepsListProvider);
    final theme = Theme.of(context);

    if (activeSteps.isEmpty) {
      return const SizedBox.shrink();
    }

    return FloatingActionButton.extended(
      onPressed: onTap,
      backgroundColor: theme.colorScheme.primary,
      foregroundColor: theme.colorScheme.onPrimary,
      elevation: 6,
      icon: const Icon(Icons.science, size: 26),
      label: Text(
        activeSteps.length == 1 
            ? 'Testing 1 step'
            : 'Testing ${activeSteps.length} steps',
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Widget showing progress summary for all steps
class StepProgressSummary extends ConsumerWidget {
  const StepProgressSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressSummary = ref.watch(stepProgressSummaryProvider);
    final theme = Theme.of(context);

    final totalSteps = progressSummary['total_steps'] as int;
    final completedSteps = progressSummary['completed_steps'] as int;
    final activeSteps = progressSummary['active_steps'] as int;
    final completionPercentage = progressSummary['completion_percentage'] as int;

    if (totalSteps == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.assessment,
                color: theme.colorScheme.primary,
                size: 26,
              ),
              const SizedBox(width: 6),
              Text(
                'Diagnostic Progress',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              Text(
                '$completionPercentage%',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: completionPercentage / 100,
            backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.2),
            valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildProgressItem(
                theme,
                '✅ Completed',
                completedSteps.toString(),
                Colors.green[600]!,
              ),
              const SizedBox(width: 16),
              _buildProgressItem(
                theme,
                '🔍 Testing',
                activeSteps.toString(),
                theme.colorScheme.primary,
              ),
              const SizedBox(width: 16),
              _buildProgressItem(
                theme,
                '⚪ Remaining',
                (totalSteps - completedSteps - activeSteps).toString(),
                theme.colorScheme.outline,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressItem(ThemeData theme, String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// Quick action buttons for managing active steps
class StepQuickActions extends ConsumerWidget {
  final String? activeStepId;

  const StepQuickActions({
    super.key,
    this.activeStepId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSteps = ref.watch(activeStepsListProvider);
    final theme = Theme.of(context);

    if (activeSteps.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildQuickActionChip(
            theme,
            'Mark All Complete',
            Icons.check,
            Colors.green[600]!,
            () => _markAllComplete(ref, activeSteps),
          ),
          _buildQuickActionChip(
            theme,
            'Stop All Tests',
            Icons.stop,
            Colors.red[600]!,
            () => _stopAllTests(ref),
          ),
          _buildQuickActionChip(
            theme,
            'Add Notes',
            Icons.note_add,
            theme.colorScheme.primary,
            () => _showAddNotesDialog(context, ref, activeSteps),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionChip(
    ThemeData theme,
    String label,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return ActionChip(
      onPressed: onPressed,
      avatar: Icon(icon, size: 26, color: color),
      label: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: color),
      ),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
      backgroundColor: color.withValues(alpha: 0.1),
    );
  }

  void _markAllComplete(WidgetRef ref, List<StepSelectionState> activeSteps) {
    for (final step in activeSteps) {
      ref.read(activeStepsProvider.notifier).completeStep(step.stepId);
    }
  }

  void _stopAllTests(WidgetRef ref) {
    ref.read(activeStepsProvider.notifier).resetAllSteps();
  }

  void _showAddNotesDialog(
    BuildContext context,
    WidgetRef ref,
    List<StepSelectionState> activeSteps,
  ) {
    if (activeSteps.length == 1) {
      _showSingleStepNotesDialog(context, ref, activeSteps.first);
    } else {
      _showMultiStepNotesDialog(context, ref, activeSteps);
    }
  }

  void _showSingleStepNotesDialog(
    BuildContext context,
    WidgetRef ref,
    StepSelectionState step,
  ) {
    final controller = TextEditingController(text: step.notes ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add Notes: ${step.stepTitle}'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Add your observations...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref.read(activeStepsProvider.notifier).addNotes(step.stepId, controller.text);
              Navigator.of(context).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showMultiStepNotesDialog(
    BuildContext context,
    WidgetRef ref,
    List<StepSelectionState> activeSteps,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Notes to Active Steps'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: activeSteps.map((step) {
            return ListTile(
              title: Text(step.stepTitle),
              trailing: IconButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _showSingleStepNotesDialog(context, ref, step);
                },
                icon: const Icon(Icons.edit),
              ),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
