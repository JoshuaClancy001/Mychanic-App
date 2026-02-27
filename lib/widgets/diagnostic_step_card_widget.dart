import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/diagnostic_step.dart';
import '../models/step_selection_state.dart';
import '../providers/active_steps_provider.dart';

class DiagnosticStepCardWidget extends ConsumerWidget {
  final DiagnosticStep diagnosticStep;
  final bool isCompressed;
  final VoidCallback? onTap;

  const DiagnosticStepCardWidget({
    super.key,
    required this.diagnosticStep,
    this.isCompressed = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stepState = ref.watch(stepSelectionStateProvider(diagnosticStep.id));

    if (isCompressed) {
      return _buildCompressedCard(context, theme, stepState, ref);
    } else {
      return _buildFullCard(context, theme, stepState, ref);
    }
  }

  Widget _buildFullCard(
    BuildContext context,
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
  ) {
    final isActive = stepState?.isActive ?? false;
    final isCompleted = stepState?.isCompleted ?? false;
    final canBeSelected = stepState?.canBeSelected ?? true;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        elevation: isActive ? 8 : 2,
        borderRadius: BorderRadius.circular(16),
        shadowColor: isActive
            ? theme.colorScheme.primary.withValues(alpha: 0.3)
            : null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _getBorderColor(theme, stepState),
                width: isActive ? 2 : 1,
              ),
              gradient: _getBackgroundGradient(theme, stepState),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCardHeader(theme, stepState, ref),
                  const SizedBox(height: 12),
                  _buildStepDescription(theme),
                  if (diagnosticStep.expectedResult?.isNotEmpty == true) ...[
                    const SizedBox(height: 12),
                    _buildExpectedResultSection(theme),
                  ],
                  const SizedBox(height: 16),
                  _buildActionButtons(
                    theme,
                    stepState,
                    ref,
                    canBeSelected,
                    isActive,
                    isCompleted,
                  ),
                  if (stepState?.notes != null &&
                      stepState!.notes!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildNotesSection(theme, stepState.notes!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompressedCard(
    BuildContext context,
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
  ) {
    return Container(
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: theme.colorScheme.primaryContainer,
        border: Border.all(color: theme.colorScheme.primary, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: _getStatusIcon(stepState)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'ACTIVE: ${diagnosticStep.title}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (stepState?.formattedDuration != null &&
                          stepState!.formattedDuration.isNotEmpty)
                        Text(
                          stepState.formattedDuration,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer
                                .withValues(alpha: 0.7),
                          ),
                        ),
                    ],
                  ),
                ),
                _buildCompressedActions(theme, stepState, ref),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardHeader(
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
  ) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _getStatusColor(theme, stepState),
            shape: BoxShape.circle,
          ),
          child: Center(child: _getStatusIcon(stepState)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                diagnosticStep.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (stepState != null)
                Text(
                  _getStatusText(stepState),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _getStatusColor(theme, stepState),
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        if (diagnosticStep.estimatedTime != null &&
            diagnosticStep.estimatedTime!.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              diagnosticStep.estimatedTime!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStepDescription(ThemeData theme) {
    return Text(
      diagnosticStep.description,
      style: theme.textTheme.bodyMedium?.copyWith(
        height: 1.4,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
      ),
    );
  }

  Widget _buildToolsSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.build, size: 26, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              'Tools needed:',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: diagnosticStep.tools.map((tool) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                tool,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildExpectedResultSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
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
                Icons.visibility,
                size: 26,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Expected result:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            diagnosticStep.expectedResult ?? '',
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.3,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
    bool canBeSelected,
    bool isActive,
    bool isCompleted,
  ) {
    if (isCompleted) {
      return _buildCompletedActions(theme, stepState, ref);
    }

    if (isActive) {
      return _buildActiveActions(theme, ref);
    }

    if (canBeSelected) {
      return _buildSelectionButton(theme, ref);
    }

    return const SizedBox.shrink();
  }

  Widget _buildSelectionButton(ThemeData theme, WidgetRef ref) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () {
          try {
            ref
                .read(activeStepsProvider.notifier)
                .selectStep(diagnosticStep.id);
          } catch (e) {
            // Handle any potential errors gracefully
          }
        },
        icon: const Icon(Icons.play_arrow, size: 26),
        label: Text(l10n.tryThisStep),
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
          elevation: 2,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveActions(ThemeData theme, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              try {
                ref
                    .read(activeStepsProvider.notifier)
                    .completeStep(diagnosticStep.id);
              } catch (e) {
                // Handle error gracefully
              }
            },
            icon: const Icon(Icons.check, size: 26),
            label: Text(l10n.done),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.green[600],
              side: BorderSide(color: Colors.green[600]!),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              try {
                ref
                    .read(activeStepsProvider.notifier)
                    .failStep(diagnosticStep.id);
              } catch (e) {
                // Handle error gracefully
              }
            },
            icon: const Icon(Icons.cancel, size: 26),
            label: Text(l10n.notHelpfulButton),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red[600],
              side: BorderSide(color: Colors.red[600]!),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompletedActions(
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
  ) {
    final isSuccessful = stepState?.status == StepSelectionStatus.completed;
    final statusColor = isSuccessful ? Colors.green[600] : Colors.red[600];
    final statusText = isSuccessful
        ? 'Completed Successfully'
        : 'Marked as Not Helpful';
    final statusIcon = isSuccessful ? Icons.check : Icons.cancel;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: statusColor!.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(statusIcon, color: statusColor, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
              style: theme.textTheme.labelMedium?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              try {
                ref
                    .read(activeStepsProvider.notifier)
                    .deselectStep(diagnosticStep.id);
              } catch (e) {
                // Handle error gracefully
              }
            },
            child: Text('Reset', style: TextStyle(color: statusColor)),
          ),
        ],
      ),
    );
  }

  Widget _buildCompressedActions(
    ThemeData theme,
    StepSelectionState? stepState,
    WidgetRef ref,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () {
            try {
              ref
                  .read(activeStepsProvider.notifier)
                  .completeStep(diagnosticStep.id);
            } catch (e) {
              // Handle error gracefully
            }
          },
          icon: const Icon(Icons.check),
          color: Colors.green[600],
          iconSize: 20,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          tooltip: l10n.markCompletedTooltip,
        ),
        IconButton(
          onPressed: () {
            try {
              ref
                  .read(activeStepsProvider.notifier)
                  .failStep(diagnosticStep.id);
            } catch (e) {
              // Handle error gracefully
            }
          },
          icon: const Icon(Icons.cancel),
          color: Colors.red[600],
          iconSize: 20,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          tooltip: l10n.markNotHelpfulTooltip,
        ),
      ],
    );
  }

  Widget _buildNotesSection(ThemeData theme, String notes) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Notes:',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            notes,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Color _getBorderColor(ThemeData theme, StepSelectionState? stepState) {
    if (stepState == null)
      return theme.colorScheme.outline.withValues(alpha: 0.3);

    switch (stepState.status) {
      case StepSelectionStatus.selected:
        return theme.colorScheme.primary;
      case StepSelectionStatus.completed:
        return Colors.green[600]!;
      case StepSelectionStatus.failed:
        return Colors.red[600]!;
      case StepSelectionStatus.skipped:
        return theme.colorScheme.outline;
      case StepSelectionStatus.available:
        return theme.colorScheme.outline.withValues(alpha: 0.3);
    }
  }

  Gradient? _getBackgroundGradient(
    ThemeData theme,
    StepSelectionState? stepState,
  ) {
    if (stepState?.isActive == true) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
          theme.colorScheme.surface,
        ],
      );
    }
    return null;
  }

  Color _getStatusColor(ThemeData theme, StepSelectionState? stepState) {
    if (stepState == null) return theme.colorScheme.outline;

    switch (stepState.status) {
      case StepSelectionStatus.selected:
        return theme.colorScheme.primary;
      case StepSelectionStatus.completed:
        return Colors.green[600]!;
      case StepSelectionStatus.failed:
        return Colors.red[600]!;
      case StepSelectionStatus.skipped:
        return theme.colorScheme.outline;
      case StepSelectionStatus.available:
        return theme.colorScheme.outline;
    }
  }

  String _getStatusText(StepSelectionState stepState) {
    switch (stepState.status) {
      case StepSelectionStatus.selected:
        return 'Testing${stepState.formattedDuration.isNotEmpty ? " (${stepState.formattedDuration})" : ""}';
      case StepSelectionStatus.completed:
        return 'Completed';
      case StepSelectionStatus.failed:
        return 'Not Helpful';
      case StepSelectionStatus.skipped:
        return 'Skipped';
      case StepSelectionStatus.available:
        return 'Ready to test';
    }
  }

  Widget _getStatusIcon(StepSelectionState? stepState) {
    if (stepState == null) {
      return const Icon(
        Icons.radio_button_unchecked,
        color: Colors.white,
        size: 26,
      );
    }

    switch (stepState.status) {
      case StepSelectionStatus.available:
        return const Icon(
          Icons.radio_button_unchecked,
          color: Colors.white,
          size: 26,
        );
      case StepSelectionStatus.selected:
        return const Icon(Icons.search, color: Colors.white, size: 26);
      case StepSelectionStatus.completed:
        return const Icon(Icons.check, color: Colors.white, size: 26);
      case StepSelectionStatus.failed:
        return const Icon(Icons.cancel, color: Colors.white, size: 26);
      case StepSelectionStatus.skipped:
        return const Icon(Icons.skip_next, color: Colors.white, size: 26);
    }
  }
}
