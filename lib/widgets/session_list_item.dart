import 'package:flutter/material.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';

class SessionListItem extends StatelessWidget {
  final DiagnosticSession session;
  final VoidCallback? onTap;

  const SessionListItem({
    super.key,
    required this.session,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Session title (if available) - Industry standard: Show generated title prominently
              if (session.title != null && session.title!.isNotEmpty) ...[
                Text(
                  session.title!,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
              ],
              
              // Header row with vehicle info and status
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getVehicleDisplayName(),
                          style: theme.textTheme.titleSmall?.copyWith( // Smaller if title exists
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (session.vehicle.vin?.isNotEmpty == true && (session.title == null || !session.title!.contains(session.vehicle.vin!))) ...[
                          const SizedBox(height: 2),
                          Text(
                            'VIN: ${_formatVIN(session.vehicle.vin!)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildStatusBadge(theme),
                ],
              ),

              const SizedBox(height: 12),

              // DTC codes
              if (session.dtcCodes.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 26,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        session.dtcCodesString,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              // Symptoms preview
              if (session.symptoms.isNotEmpty) ...[
                Text(
                  session.symptoms,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
              ],

              // Progress and metadata row
              Row(
                children: [
                  // Progress indicator (only show if there are steps)
                  if (session.steps.isNotEmpty)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.assignment_turned_in,
                                size: 26,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${session.completedStepsCount}/${session.steps.length} steps',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: session.progressPercentage,
                            backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.2),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              session.isCompleted 
                                  ? Colors.green 
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  // Spacer to push date to the right
                  const Spacer(),
                  
                  // Date in bottom right corner
                  Text(
                    _formatDate(session.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),

              // Action buttons removed per industry best practice:
              // Users should not be able to delete diagnostic history for audit/compliance purposes
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(ThemeData theme) {
    final (color, text, icon) = _getStatusInfo();
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncIndicator(ThemeData theme) {
    final (color, icon, tooltip) = _getSyncInfo();
    
    return Tooltip(
      message: tooltip,
      child: Icon(
        icon,
        size: 26,
        color: color,
      ),
    );
  }

  (Color, String, IconData) _getStatusInfo() {
    switch (session.status) {
      case SessionStatus.inProgress:
        return (Colors.blue, 'In Progress', Icons.play_circle_outline);
      case SessionStatus.completed:
        return (Colors.green, 'Completed', Icons.check_circle_outline);
      case SessionStatus.cancelled:
        return (Colors.grey, 'Cancelled', Icons.cancel_outlined);
    }
  }

  (Color, IconData, String) _getSyncInfo() {
    switch (session.syncStatus) {
      case SyncStatus.localOnly:
        return (Colors.grey, Icons.cloud_off, 'Local only');
      case SyncStatus.pendingSync:
        return (Colors.orange, Icons.cloud_upload, 'Pending sync');
      case SyncStatus.synced:
        return (Colors.green, Icons.cloud_done, 'Synced');
      case SyncStatus.syncFailed:
        return (Colors.red, Icons.cloud_off, 'Sync error');
    }
  }

  String _getVehicleDisplayName() {
    final vehicle = session.vehicle;
    
    // Helper to check if a value is valid (not null, not empty, not "Unknown")
    bool isValid(String? value) {
      return value != null && 
             value.isNotEmpty && 
             value.toLowerCase() != 'unknown';
    }
    
    // Check for full vehicle info
    if (vehicle.year != null && isValid(vehicle.make) && isValid(vehicle.model)) {
      return '${vehicle.year} ${vehicle.make} ${vehicle.model}';
    } else if (isValid(vehicle.make) && isValid(vehicle.model)) {
      return '${vehicle.make} ${vehicle.model}';
    } else if (isValid(vehicle.make)) {
      return vehicle.make!;
    } else if (isValid(vehicle.vin)) {
      return 'Vehicle (${_formatVIN(vehicle.vin!)})';
    } else {
      return 'No vehicle info';
    }
  }

  String _formatVIN(String vin) {
    if (vin.length <= 8) return vin;
    return '${vin.substring(0, 8)}...';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks week${weeks == 1 ? '' : 's'} ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

}
