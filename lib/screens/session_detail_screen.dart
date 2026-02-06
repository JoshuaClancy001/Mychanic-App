import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/app_localizations.dart';
import '../providers/session_history_provider.dart';
import '../models/diagnostic_session.dart';
import '../models/diagnostic_step.dart';
import '../models/chat_message.dart';
import '../models/enums.dart';
import '../services/supabase_service.dart';
import '../widgets/chat_message_bubble.dart';
import '../utils/app_theme.dart';

class SessionDetailScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const SessionDetailScreen({
    super.key,
    required this.sessionId,
  });

  @override
  ConsumerState<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  final _supabaseService = SupabaseService();
  List<ChatMessage>? _chatMessages;
  Map<String, dynamic>? _sessionReview;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSessionData();
  }

  Future<void> _loadSessionData() async {
    final session = ref.read(sessionByIdProvider(widget.sessionId));
    if (session?.supabaseId == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      // Fetch chat messages
      final messagesData = await _supabaseService.getChatMessages(session!.supabaseId!);
      final messages = messagesData.map((data) => ChatMessage.fromJson(data)).toList();

      // Fetch session review
      final review = await _supabaseService.getSessionReview(session.supabaseId!);

      if (mounted) {
        setState(() {
          _chatMessages = messages;
          _sessionReview = review;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionByIdProvider(widget.sessionId));

    if (session == null) {
      final l10n = AppLocalizations.of(context)!;
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.sessionNotFound),
        ),
        body: Center(
          child: Text(l10n.sessionNotFound),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_getVehicleDisplayName(session.vehicle)),
        backgroundColor: AppTheme.primaryColor, // Industry standard: Consistent blue branding
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Main scrollable content
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Session overview card
                  _buildSessionOverview(theme, session),
                  const SizedBox(height: 16),

                  // Vehicle information
                  _buildVehicleInfo(theme, session),
                  const SizedBox(height: 16),

                  // DTC codes
                  _buildDtcCodes(theme, session),
                  const SizedBox(height: 16),

                  // Symptoms
                  _buildSymptoms(theme, session),
                  const SizedBox(height: 16),

                  // Chat history (if available)
                  if (!_isLoading && _chatMessages != null && _chatMessages!.isNotEmpty)
                    _buildChatHistory(theme),
                  
                  if (!_isLoading && _chatMessages != null && _chatMessages!.isNotEmpty)
                    const SizedBox(height: 16),

                  // Session review (if available)
                  if (!_isLoading && _sessionReview != null)
                    _buildSessionReview(theme),

                  if (!_isLoading && _sessionReview != null)
                    const SizedBox(height: 16),

                  // Diagnostic steps
                  _buildDiagnosticSteps(theme, session),
                  const SizedBox(height: 16),

                  // Final notes (if any)
                  if (session.finalNotes != null && session.finalNotes!.isNotEmpty)
                    _buildFinalNotes(theme, session),
                ],
              ),
            ),
          ),
          
          // Bottom action button - Industry standard: Fixed bottom CTA for primary action
          SafeArea(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // Navigate to chat screen with this session ID
                    context.pushNamed('chat', queryParameters: {'sessionId': session.id});
                  },
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(AppLocalizations.of(context)!.viewFullChat),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionOverview(ThemeData theme, DiagnosticSession session) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.assignment,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Session Overview',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: _buildOverviewItem(
                    theme,
                    'Status',
                    _getStatusDisplay(session.status),
                    _getStatusColor(session.status),
                  ),
                ),
                Expanded(
                  child: _buildOverviewItem(
                    theme,
                    'Progress',
                    '${session.completedStepsCount}/${session.steps.length} steps',
                    theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            Row(
              children: [
                Expanded(
                  child: _buildOverviewItem(
                    theme,
                    'Created',
                    _formatDate(session.createdAt),
                    theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                Expanded(
                  child: _buildOverviewItem(
                    theme,
                    'Sync Status',
                    _getSyncStatusDisplay(session.syncStatus),
                    _getSyncStatusColor(session.syncStatus),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewItem(ThemeData theme, String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleInfo(ThemeData theme, DiagnosticSession session) {
    final vehicle = session.vehicle;
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.directions_car,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Vehicle Information',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            if (vehicle.vin?.isNotEmpty == true) ...[
              _buildInfoRow(theme, 'VIN', vehicle.vin!, isMonospace: true),
              const SizedBox(height: 8),
            ],
            
            if (vehicle.year != null)
              _buildInfoRow(theme, 'Year', '${vehicle.year}'),
            if (vehicle.year != null) const SizedBox(height: 8),
            
            if (vehicle.make?.isNotEmpty == true)
              _buildInfoRow(theme, 'Make', vehicle.make!),
            if (vehicle.make?.isNotEmpty == true) const SizedBox(height: 8),
            
            if (vehicle.model?.isNotEmpty == true)
              _buildInfoRow(theme, 'Model', vehicle.model!),
          ],
        ),
      ),
    );
  }

  Widget _buildDtcCodes(ThemeData theme, DiagnosticSession session) {
    if (session.dtcCodes.isEmpty) return const SizedBox.shrink();
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Text(
                  'Diagnostic Trouble Codes',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: session.dtcCodes.map((code) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: theme.colorScheme.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    code,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSymptoms(ThemeData theme, DiagnosticSession session) {
    if (session.symptoms.isEmpty) return const SizedBox.shrink();
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.description,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Symptoms Reported',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            Text(
              session.symptoms,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticSteps(ThemeData theme, DiagnosticSession session) {
    if (session.steps.isEmpty) return const SizedBox.shrink();
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.list_alt,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Diagnostic Steps',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            ...session.steps.asMap().entries.map((entry) {
              final index = entry.key;
              final step = entry.value;
              final isLast = index == session.steps.length - 1;
              
              return Column(
                children: [
                  _buildStepCard(theme, step, index + 1),
                  if (!isLast) const SizedBox(height: 12),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildStepCard(ThemeData theme, DiagnosticStep step, int stepNumber) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: _getStepStatusColor(step.status),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$stepNumber',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  step.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _buildStepStatusBadge(theme, step.status),
            ],
          ),
          
          const SizedBox(height: 8),
          
          Text(
            step.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          
          if (step.expectedResult != null) ...[
            const SizedBox(height: 8),
            Text(
              'Expected result: ${step.expectedResult}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          
          if (step.tools.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: step.tools.map((tool) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    tool,
                    style: theme.textTheme.bodySmall,
                  ),
                );
              }).toList(),
            ),
          ],
          
          if (step.notes != null && step.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Notes: ${step.notes}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepStatusBadge(ThemeData theme, StepStatus status) {
    final (color, text, icon) = _getStepStatusInfo(status);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: color),
          const SizedBox(width: 2),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinalNotes(ThemeData theme, DiagnosticSession session) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.note,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Final Notes',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            Text(
              session.finalNotes!,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatHistory(ThemeData theme) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Chat History',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_chatMessages?.length ?? 0} messages',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            
            // Display chat messages
            ..._chatMessages!.map((message) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ChatMessageBubble(
                  message: message,
                  showTimestamp: true,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionReview(ThemeData theme) {
    final rating = _sessionReview!['rating'] as int?;
    final feedback = _sessionReview!['feedback'] as String?;
    
    // Map rating to text
    String getRatingText(int rating) {
      switch (rating) {
        case 5: return 'Extremely Helpful';
        case 4: return 'Very Helpful';
        case 3: return 'Somewhat Helpful';
        case 2: return 'Not Very Helpful';
        case 1: return 'Not Helpful At All';
        default: return 'No rating';
      }
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.star,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Session Review',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            if (rating != null) ...[
              Text(
                'Overall Rating: ${getRatingText(rating)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
            ],
            
            if (feedback != null && feedback.isNotEmpty) ...[
              Text(
                'Feedback:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                feedback,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(ThemeData theme, String label, String value, {bool isMonospace = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            '$label:',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: isMonospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }

  // Helper methods
  String _getVehicleDisplayName(vehicle) {
    if (vehicle.year != null && vehicle.make?.isNotEmpty == true && vehicle.model?.isNotEmpty == true) {
      return '${vehicle.year} ${vehicle.make} ${vehicle.model}';
    } else if (vehicle.make?.isNotEmpty == true && vehicle.model?.isNotEmpty == true) {
      return '${vehicle.make} ${vehicle.model}';
    } else if (vehicle.make?.isNotEmpty == true) {
      return vehicle.make!;
    } else if (vehicle.vin?.isNotEmpty == true) {
      return 'Vehicle (${vehicle.vin})';
    } else {
      return 'No vehicle info';
    }
  }

  String _formatDate(DateTime date) {
    final monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final monthName = monthNames[date.month - 1];
    
    // Convert to 12-hour format with AM/PM
    final hour = date.hour == 0 ? 12 : (date.hour > 12 ? date.hour - 12 : date.hour);
    final period = date.hour >= 12 ? 'PM' : 'AM';
    final minute = date.minute.toString().padLeft(2, '0');
    
    return '$monthName ${date.day}, ${date.year} at $hour:$minute $period';
  }

  String _getStatusDisplay(SessionStatus status) {
    switch (status) {
      case SessionStatus.inProgress:
        return 'In Progress';
      case SessionStatus.completed:
        return 'Completed';
      case SessionStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _getStatusColor(SessionStatus status) {
    switch (status) {
      case SessionStatus.inProgress:
        return Colors.blue;
      case SessionStatus.completed:
        return Colors.green;
      case SessionStatus.cancelled:
        return Colors.grey;
    }
  }

  String _getSyncStatusDisplay(SyncStatus status) {
    switch (status) {
      case SyncStatus.localOnly:
        return 'Local Only';
      case SyncStatus.pendingSync:
        return 'Pending Sync';
      case SyncStatus.synced:
        return 'Synced';
      case SyncStatus.syncFailed:
        return 'Sync Error';
    }
  }

  Color _getSyncStatusColor(SyncStatus status) {
    switch (status) {
      case SyncStatus.localOnly:
        return Colors.grey;
      case SyncStatus.pendingSync:
        return Colors.orange;
      case SyncStatus.synced:
        return Colors.green;
      case SyncStatus.syncFailed:
        return Colors.red;
    }
  }

  Color _getStepStatusColor(StepStatus status) {
    switch (status) {
      case StepStatus.pending:
        return Colors.grey;
      case StepStatus.passed:
        return Colors.green;
      case StepStatus.failed:
        return Colors.red;
      case StepStatus.skipped:
        return Colors.orange;
    }
  }

  (Color, String, IconData) _getStepStatusInfo(StepStatus status) {
    switch (status) {
      case StepStatus.pending:
        return (Colors.grey, 'Pending', Icons.schedule);
      case StepStatus.passed:
        return (Colors.green, 'Passed', Icons.check_circle);
      case StepStatus.failed:
        return (Colors.red, 'Failed', Icons.cancel);
      case StepStatus.skipped:
        return (Colors.orange, 'Skipped', Icons.skip_next);
    }
  }

}
