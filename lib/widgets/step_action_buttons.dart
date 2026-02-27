import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/enums.dart';
import '../utils/app_theme.dart';

class StepActionButtons extends StatelessWidget {
  final StepStatus currentStatus;
  final Function(StepStatus) onStatusChange;
  final Function() onChatOpen;
  final bool isChatAvailable;
  final int unreadChatMessages;

  const StepActionButtons({
    super.key,
    required this.currentStatus,
    required this.onStatusChange,
    required this.onChatOpen,
    this.isChatAvailable = true,
    this.unreadChatMessages = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Status action buttons
        Row(
          children: [
            // Pass button
            Expanded(
              child: _ActionButton(
                icon: Icons.check,
                label: 'Pass',
                isSelected: currentStatus == StepStatus.passed,
                color: AppTheme.successGreen,
                onPressed: () => onStatusChange(StepStatus.passed),
              ),
            ),
            const SizedBox(width: 8),

            // Fail button
            Expanded(
              child: _ActionButton(
                icon: Icons.cancel,
                label: 'Fail',
                isSelected: currentStatus == StepStatus.failed,
                color: AppTheme.errorRed,
                onPressed: () => onStatusChange(StepStatus.failed),
              ),
            ),
            const SizedBox(width: 8),

            // Skip button
            Expanded(
              child: _ActionButton(
                icon: Icons.skip_next,
                label: 'Skip',
                isSelected: currentStatus == StepStatus.skipped,
                color: AppTheme.warningOrange,
                onPressed: () => onStatusChange(StepStatus.skipped),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Chat and help buttons
        Row(
          children: [
            // Chat button
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                onPressed: isChatAvailable ? onChatOpen : null,
                icon: Stack(
                  children: [
                    const Icon(Icons.chat),
                    if (unreadChatMessages > 0)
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
                label: Text(
                  unreadChatMessages > 0
                      ? 'AI Assistant (${unreadChatMessages})'
                      : 'AI Assistant',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.techBlue,
                  side: BorderSide(color: AppTheme.techBlue),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Help button
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showHelpDialog(context, l10n),
                icon: const Icon(Icons.help_outline),
                label: Text(l10n.helpButton),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),

        // Status description
        if (currentStatus != StepStatus.pending) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _getStatusColor(currentStatus).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _getStatusColor(currentStatus).withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _getStatusIcon(currentStatus),
                  color: _getStatusColor(currentStatus),
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getStatusDescription(currentStatus),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _getStatusColor(currentStatus),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Color _getStatusColor(StepStatus status) {
    switch (status) {
      case StepStatus.passed:
        return AppTheme.successGreen;
      case StepStatus.failed:
        return AppTheme.errorRed;
      case StepStatus.skipped:
        return AppTheme.warningOrange;
      case StepStatus.pending:
        return AppTheme.techBlue;
    }
  }

  IconData _getStatusIcon(StepStatus status) {
    switch (status) {
      case StepStatus.passed:
        return Icons.check;
      case StepStatus.failed:
        return Icons.error;
      case StepStatus.skipped:
        return Icons.skip_next;
      case StepStatus.pending:
        return Icons.radio_button_unchecked;
    }
  }

  String _getStatusDescription(StepStatus status) {
    switch (status) {
      case StepStatus.passed:
        return 'Step completed successfully. Ready to proceed to next step.';
      case StepStatus.failed:
        return 'Step failed. Consider asking AI for troubleshooting help.';
      case StepStatus.skipped:
        return 'Step skipped. You can return to this step later if needed.';
      case StepStatus.pending:
        return 'Complete this step by selecting Pass, Fail, or Skip above.';
    }
  }

  void _showHelpDialog(BuildContext context, AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.stepActionsHelpTitle),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _HelpItem(
              icon: Icons.check,
              iconColor: AppTheme.successGreen,
              title: 'Pass',
              description: 'Step completed successfully with expected results.',
            ),
            SizedBox(height: 12),
            _HelpItem(
              icon: Icons.cancel,
              iconColor: AppTheme.errorRed,
              title: 'Fail',
              description:
                  'Step did not produce expected results or revealed an issue.',
            ),
            SizedBox(height: 12),
            _HelpItem(
              icon: Icons.skip_next,
              iconColor: AppTheme.warningOrange,
              title: 'Skip',
              description: 'Unable to complete step now but want to continue.',
            ),
            SizedBox(height: 12),
            _HelpItem(
              icon: Icons.chat,
              iconColor: AppTheme.techBlue,
              title: 'AI Assistant',
              description: 'Get help, alternatives, or troubleshooting advice.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.gotItButton),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final Color color;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return isSelected
        ? ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 26),
            label: Text(label),
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              elevation: 2,
            ),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 26),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          );
  }
}

class _HelpItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  const _HelpItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, color: iconColor, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
