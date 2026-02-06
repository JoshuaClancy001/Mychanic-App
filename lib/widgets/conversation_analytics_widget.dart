import 'package:flutter/material.dart';

class ConversationAnalyticsWidget extends StatelessWidget {
  final int messageCount;
  final Duration sessionDuration;
  final int followUpQuestions;
  final int stepsTestedCount;

  const ConversationAnalyticsWidget({
    super.key,
    required this.messageCount,
    required this.sessionDuration,
    required this.followUpQuestions,
    required this.stepsTestedCount,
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
            Text(
              'CONVERSATION SUMMARY',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildAnalyticItem(
                    theme: theme,
                    icon: Icons.chat_bubble_outline,
                    label: 'Messages',
                    value: '$messageCount exchanged',
                    color: theme.colorScheme.primary,
                  ),
                ),
                Expanded(
                  child: _buildAnalyticItem(
                    theme: theme,
                    icon: Icons.schedule,
                    label: 'Time',
                    value: _formatDuration(sessionDuration),
                    color: Colors.orange[600]!,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildAnalyticItem(
                    theme: theme,
                    icon: Icons.help_outline,
                    label: 'Questions',
                    value: '$followUpQuestions asked',
                    color: Colors.blue[600]!,
                  ),
                ),
                Expanded(
                  child: _buildAnalyticItem(
                    theme: theme,
                    icon: Icons.build,
                    label: 'Steps',
                    value: '$stepsTestedCount tested',
                    color: Colors.green[600]!,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyticItem({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: 26,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '$minutes minutes';
    } else {
      return '${duration.inSeconds} seconds';
    }
  }
}