import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/diagnostic_step.dart';
import '../models/enums.dart';
import '../utils/app_theme.dart';
import '../widgets/step_action_buttons.dart';

class DiagnosticStepCard extends StatefulWidget {
  final DiagnosticStep step;
  final int stepNumber;
  final Function(StepStatus) onStatusChange;
  final Function(String) onNotesChange;
  final Function() onChatOpen;
  final bool isChatAvailable;
  final int unreadChatMessages;
  final String currentNotes;

  const DiagnosticStepCard({
    super.key,
    required this.step,
    required this.stepNumber,
    required this.onStatusChange,
    required this.onNotesChange,
    required this.onChatOpen,
    this.isChatAvailable = true,
    this.unreadChatMessages = 0,
    this.currentNotes = '',
  });

  @override
  State<DiagnosticStepCard> createState() => _DiagnosticStepCardState();
}

class _DiagnosticStepCardState extends State<DiagnosticStepCard> {
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _notesController.text = widget.currentNotes;
    _notesController.addListener(() {
      widget.onNotesChange(_notesController.text);
    });
  }

  @override
  void didUpdateWidget(DiagnosticStepCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentNotes != widget.currentNotes) {
      _notesController.text = widget.currentNotes;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Step header
            _buildStepHeader(theme),

            const SizedBox(height: 16),

            // Step content
            _buildStepContent(theme),

            const SizedBox(height: 20),

            // Safety information only (tools removed for simplicity)
            if (widget.step.safetyNote != null || widget.step.riskNote != null)
              _buildAdditionalInfo(theme),

            const SizedBox(height: 20),

            // Notes section
            _buildNotesSection(theme, l10n),

            const SizedBox(height: 20),

            // Action buttons
            StepActionButtons(
              currentStatus: widget.step.status,
              onStatusChange: widget.onStatusChange,
              onChatOpen: widget.onChatOpen,
              isChatAvailable: widget.isChatAvailable,
              unreadChatMessages: widget.unreadChatMessages,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader(ThemeData theme) {
    Color statusColor = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    IconData statusIcon = Icons.radio_button_unchecked;

    switch (widget.step.status) {
      case StepStatus.passed:
        statusColor = AppTheme.successGreen;
        statusIcon = Icons.check;
        break;
      case StepStatus.failed:
        statusColor = AppTheme.errorRed;
        statusIcon = Icons.cancel;
        break;
      case StepStatus.skipped:
        statusColor = AppTheme.warningOrange;
        statusIcon = Icons.skip_next;
        break;
      case StepStatus.pending:
        statusColor = AppTheme.techBlue;
        statusIcon = Icons.radio_button_unchecked;
        break;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step number badge
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor, width: 2),
          ),
          child: Center(
            child: Text(
              '${widget.stepNumber}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        const SizedBox(width: 16),

        // Step title and status
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.step.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 26),
                  const SizedBox(width: 4),
                  Text(
                    _getStatusText(widget.step.status),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (widget.step.estimatedTime != null) ...[
                    const SizedBox(width: 16),
                    Icon(
                      Icons.schedule,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      size: 26,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.step.estimatedTime!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepContent(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Description
        Text(
          widget.step.description,
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
        ),

        // Expected result
        if (widget.step.expectedResult != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.successGreen.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.successGreen.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: AppTheme.successGreen,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expected Result',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.successGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.step.expectedResult!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAdditionalInfo(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tools required
        if (widget.step.tools.isNotEmpty) ...[
          _buildInfoSection(
            theme: theme,
            icon: Icons.build,
            iconColor: AppTheme.techBlue,
            title: 'Tools Required',
            content: widget.step.tools.join(', '),
          ),
          const SizedBox(height: 12),
        ],

        // Safety note
        if (widget.step.safetyNote != null) ...[
          _buildInfoSection(
            theme: theme,
            icon: Icons.warning,
            iconColor: AppTheme.warningOrange,
            title: 'Safety Note',
            content: widget.step.safetyNote!,
            backgroundColor: AppTheme.warningOrange.withValues(alpha: 0.05),
            borderColor: AppTheme.warningOrange.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 12),
        ],

        // Risk note
        if (widget.step.riskNote != null) ...[
          _buildInfoSection(
            theme: theme,
            icon: Icons.error_outline,
            iconColor: AppTheme.errorRed,
            title: 'Risk Warning',
            content: widget.step.riskNote!,
            backgroundColor: AppTheme.errorRed.withValues(alpha: 0.05),
            borderColor: AppTheme.errorRed.withValues(alpha: 0.2),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoSection({
    required ThemeData theme,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String content,
    Color? backgroundColor,
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            backgroundColor ??
            theme.colorScheme.surfaceVariant.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              borderColor ?? theme.colorScheme.outline.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  content,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesSection(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.note_add, color: AppTheme.techBlue, size: 26),
            const SizedBox(width: 8),
            Text(
              'Notes',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppTheme.techBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _notesController,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: l10n.addObservationsHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.all(12),
          ),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Tip: Detailed notes help with follow-up diagnostics and warranty claims',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }

  String _getStatusText(StepStatus status) {
    switch (status) {
      case StepStatus.pending:
        return 'Pending';
      case StepStatus.passed:
        return 'Completed Successfully';
      case StepStatus.failed:
        return 'Failed - Needs Attention';
      case StepStatus.skipped:
        return 'Skipped';
    }
  }
}
