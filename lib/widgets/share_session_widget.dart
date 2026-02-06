import 'package:flutter/material.dart';
import '../models/diagnostic_step.dart';
import '../models/chat_message.dart';

class ShareSessionWidget extends StatelessWidget {
  final String sessionId;
  final List<ChatMessage> conversation;
  final List<DiagnosticStep> diagnosticSteps;

  const ShareSessionWidget({
    super.key,
    required this.sessionId,
    required this.conversation,
    required this.diagnosticSteps,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.share,
                  color: theme.colorScheme.primary,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Text(
                  'SHARE SESSION',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Export your diagnostic session for sharing or record keeping.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildShareOption(
                    theme: theme,
                    icon: Icons.description,
                    label: 'PDF Report',
                    subtitle: 'Complete summary',
                    onTap: () => _shareAsPDF(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildShareOption(
                    theme: theme,
                    icon: Icons.chat,
                    label: 'Chat Transcript',
                    subtitle: 'Full conversation',
                    onTap: () => _shareAsText(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareOption({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: theme.colorScheme.primary,
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _shareAsPDF(BuildContext context) {
    // Placeholder implementation for PDF sharing
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('PDF export functionality coming soon!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _shareAsText(BuildContext context) {
    // Placeholder implementation for text sharing
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Chat transcript export functionality coming soon!'),
        duration: Duration(seconds: 2),
      ),
    );
  }
}