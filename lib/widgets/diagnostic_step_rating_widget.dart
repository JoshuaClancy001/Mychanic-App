import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/diagnostic_step.dart';
import '../models/step_rating.dart';
import '../models/step_selection_state.dart';
import '../providers/active_steps_provider.dart';

class DiagnosticStepRatingWidget extends ConsumerStatefulWidget {
  final DiagnosticStep step;
  final StepRating? initialRating;
  final Function(StepRating rating) onRatingChanged;

  const DiagnosticStepRatingWidget({
    super.key,
    required this.step,
    this.initialRating,
    required this.onRatingChanged,
  });

  @override
  ConsumerState<DiagnosticStepRatingWidget> createState() =>
      _DiagnosticStepRatingWidgetState();
}

class _DiagnosticStepRatingWidgetState
    extends ConsumerState<DiagnosticStepRatingWidget> {
  late TextEditingController _notesController;
  bool? _isGoodSuggestion;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(
      text: widget.initialRating?.notes ?? '',
    );
    _isGoodSuggestion = widget.initialRating?.isGoodSuggestion;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _updateRating() {
    final rating = StepRating(
      stepId: widget.step.id,
      isGoodSuggestion: _isGoodSuggestion,
      notes: _notesController.text.trim(),
      ratedAt: DateTime.now(),
    );
    widget.onRatingChanged(rating);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stepState = ref.watch(stepSelectionStateProvider(widget.step.id));

    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Step header with status
            _buildStepHeader(theme, stepState),
            const SizedBox(height: 16),

            // Step description
            Text(
              widget.step.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.4,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 16),

            // Rating section
            _buildRatingSection(theme),
            const SizedBox(height: 16),

            // Notes section
            _buildNotesSection(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader(ThemeData theme, StepSelectionState? stepState) {
    IconData? statusIcon;
    Color? statusColor;
    String statusText = '';

    switch (stepState?.status) {
      case StepSelectionStatus.completed:
        statusIcon = Icons.check;
        statusColor = Colors.green[600];
        statusText = 'COMPLETED';
        break;
      case StepSelectionStatus.failed:
        statusIcon = Icons.cancel;
        statusColor = Colors.red[600];
        statusText = 'NOT HELPFUL';
        break;
      case StepSelectionStatus.skipped:
        statusIcon = Icons.fast_forward;
        statusColor = theme.colorScheme.onSurface.withValues(alpha: 0.6);
        statusText = 'SKIPPED';
        break;
      default:
        statusIcon = Icons.help_outline;
        statusColor = theme.colorScheme.onSurface.withValues(alpha: 0.6);
        statusText = 'NOT TESTED';
        break;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(statusIcon, color: statusColor, size: 26),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'STEP ${widget.step.index + 1}: ${widget.step.title}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color:
                statusColor?.withValues(alpha: 0.1) ??
                theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            statusText,
            style: theme.textTheme.labelSmall?.copyWith(
              color:
                  statusColor ??
                  theme.colorScheme.onSurface.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRatingSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rate this diagnostic suggestion:',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildRatingButton(
                theme: theme,
                isSelected: _isGoodSuggestion == true,
                icon: Icons.thumb_up,
                label: 'Good',
                color: Colors.green[600]!,
                onTap: () {
                  setState(() {
                    _isGoodSuggestion = true;
                  });
                  _updateRating();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildRatingButton(
                theme: theme,
                isSelected: _isGoodSuggestion == false,
                icon: Icons.thumb_down,
                label: 'Bad',
                color: Colors.red[600]!,
                onTap: () {
                  setState(() {
                    _isGoodSuggestion = false;
                  });
                  _updateRating();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRatingButton({
    required ThemeData theme,
    required bool isSelected,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.1)
              : theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? color
                : theme.colorScheme.outline.withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? color
                  : theme.colorScheme.onSurface.withValues(alpha: 0.7),
              size: 26,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: isSelected
                    ? color
                    : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Notes (observations, parts needed, etc.):',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _notesController,
          onChanged: (_) => _updateRating(),
          maxLines: 3,
          decoration: InputDecoration(
            hintText: l10n.stepFindingsHint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: theme.colorScheme.outline.withValues(alpha: 0.3),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: theme.colorScheme.outline.withValues(alpha: 0.3),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: theme.colorScheme.primary,
                width: 2,
              ),
            ),
            filled: true,
            fillColor: theme.colorScheme.surfaceContainer,
            contentPadding: const EdgeInsets.all(16),
          ),
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}
