import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../l10n/app_localizations.dart';
import '../providers/session_history_provider.dart';
import '../providers/diagnostic_session_provider.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';
import '../utils/app_theme.dart';
import 'session_detail_screen.dart';

class SessionHistoryScreen extends ConsumerStatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  ConsumerState<SessionHistoryScreen> createState() =>
      _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends ConsumerState<SessionHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _showSearch = false;
  bool _isResumingInteractiveSession = false;
  bool _isEditMode =
      false; // Industry standard: Edit mode for multi-select delete
  Set<String> _selectedSessions = {}; // Selected session IDs

  @override
  void initState() {
    super.initState();
    // Load sessions when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sessionHistoryProvider.notifier).loadSessions();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleEditMode() {
    setState(() {
      _isEditMode = !_isEditMode;
      if (!_isEditMode) {
        _selectedSessions.clear(); // Clear selection when exiting edit mode
      }
    });
  }

  void _toggleSessionSelection(String sessionId) {
    setState(() {
      if (_selectedSessions.contains(sessionId)) {
        _selectedSessions.remove(sessionId);
      } else {
        _selectedSessions.add(sessionId);
      }
    });
  }

  String _formatTimeAgo(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${date.month}/${date.day}/${date.year}';
    }
  }

  String _getVehicleDisplay(DiagnosticSession session) {
    final vehicle = session.vehicle;

    // Helper to check if a value is valid (not null, not empty, not "Unknown")
    bool isValid(String? value) {
      return value != null &&
          value.isNotEmpty &&
          value.toLowerCase() != 'unknown';
    }

    // Check for full vehicle info
    if (vehicle.year != null &&
        isValid(vehicle.make) &&
        isValid(vehicle.model)) {
      return '${vehicle.year} ${vehicle.make} ${vehicle.model}';
    } else if (isValid(vehicle.make) && isValid(vehicle.model)) {
      return '${vehicle.make} ${vehicle.model}';
    } else if (isValid(vehicle.make)) {
      return vehicle.make!;
    } else if (isValid(vehicle.vin)) {
      return 'Vehicle (${vehicle.vin})';
    } else {
      return 'No vehicle info';
    }
  }

  /// Helper: Generate session title based on status and dates
  String _generateSessionTitle(DiagnosticSession session) {
    final dateTime = session.status == SessionStatus.completed
        ? (session.completedAt ?? session.createdAt)
        : session.createdAt;
    final dateString =
        '${_monthName(dateTime.month)} ${dateTime.day}, ${dateTime.year} • ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    return 'Session: $dateString';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final historyState = ref.watch(sessionHistoryProvider);
    final filteredSessions = historyState.filteredSessions;
    final statistics = ref.watch(sessionStatisticsProvider);

    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: _isEditMode
            ? Text(l10n.sessionsSelected(_selectedSessions.length))
            : (_showSearch
                  ? _buildSearchField(theme, l10n)
                  : Text(l10n.sessionHistory)),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(_isEditMode ? Icons.close : Icons.arrow_back),
          onPressed: () {
            if (_isEditMode) {
              _toggleEditMode();
            } else {
              context.pop();
            }
          },
        ),
        actions: _isEditMode
            ? [
                // Delete button in edit mode
                if (_selectedSessions.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: _showDeleteSelectedDialog,
                  ),
              ]
            : [
                // Edit button (pencil icon)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _toggleEditMode,
                ),
                // Search toggle
                IconButton(
                  icon: Icon(_showSearch ? Icons.close : Icons.search),
                  onPressed: _toggleSearch,
                ),
                // Filter menu - native platform picker
                IconButton(
                  icon: const Icon(Icons.filter_list),
                  onPressed: () =>
                      _showFilterPicker(context, theme, historyState.filter),
                ),
                // Refresh button
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () async {
                    try {
                      await ref
                          .read(sessionHistoryProvider.notifier)
                          .refreshSessions();
                      if (mounted) {
                        Fluttertoast.showToast(msg: 'Sessions refreshed');
                      }
                    } catch (e) {
                      if (mounted) {
                        Fluttertoast.showToast(
                          msg: 'Refresh failed: $e',
                          toastLength: Toast.LENGTH_LONG,
                        );
                      }
                    }
                  },
                ),
              ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          try {
            await ref.read(sessionHistoryProvider.notifier).refreshSessions();
          } catch (e) {
            if (mounted) {
              Fluttertoast.showToast(
                msg: 'Refresh failed: $e',
                toastLength: Toast.LENGTH_LONG,
              );
            }
          }
        },
        child: Column(
          children: [
            // Statistics bar
            if (!historyState.isEmpty && !historyState.isLoading)
              _buildStatisticsBar(theme, statistics),

            // Session type filter chips
            if (!historyState.isEmpty && !historyState.isLoading)
              _buildSessionTypeFilter(theme, historyState.sessionTypeFilter),

            // Content area
            Expanded(
              child: _buildContent(theme, historyState, filteredSessions),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField(ThemeData theme, AppLocalizations l10n) {
    // Industry standard: iOS-style search field with proper styling
    if (Platform.isIOS) {
      return CupertinoSearchTextField(
        controller: _searchController,
        autofocus: true,
        placeholder: l10n.searchChatsPlaceholder,
        style: const TextStyle(color: Colors.black, fontSize: 16),
        placeholderStyle: TextStyle(color: Colors.grey.withValues(alpha: 0.6)),
        backgroundColor: Colors.white,
        onChanged: (query) {
          ref.read(sessionHistoryProvider.notifier).searchSessions(query);
        },
      );
    } else {
      // Material design search for Android
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.searchChatsPlaceholder,
            border: InputBorder.none,
            hintStyle: TextStyle(color: Colors.grey.withValues(alpha: 0.5)),
            prefixIcon: const Icon(Icons.search, color: Colors.grey),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
          ),
          style: const TextStyle(color: Colors.black, fontSize: 16),
          onChanged: (query) {
            ref.read(sessionHistoryProvider.notifier).searchSessions(query);
          },
        ),
      );
    }
  }

  Widget _buildStatisticsBar(ThemeData theme, Map<String, dynamic> stats) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundGray,
        border: Border(
          bottom: BorderSide(color: AppTheme.lightGray.withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatItem(
              icon: Icons.assignment,
              label: AppLocalizations.of(context)!.total,
              value: '${stats['total'] ?? 0}',
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStatItem(
              icon: Icons.check_circle,
              label: AppLocalizations.of(context)!.complete,
              value: '${stats['completed'] ?? 0}',
              color: AppTheme.successGreen,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildStatItem(
              icon: Icons.trending_up,
              label: AppLocalizations.of(context)!.rate,
              value: '${((stats['completion_rate'] ?? 0.0) * 100).round()}%',
              color: AppTheme.mychanicBlue,
            ),
          ),
        ],
      ),
    );
  }

  /// Build session type filter chips
  Widget _buildSessionTypeFilter(
    ThemeData theme,
    SessionTypeFilter currentFilter,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.lightGray.withValues(alpha: 0.3)),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...SessionTypeFilter.values.map((filter) {
              final isSelected = filter == currentFilter;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  selected: isSelected,
                  label: Text(filter.displayName),
                  onSelected: (selected) {
                    if (selected) {
                      ref
                          .read(sessionHistoryProvider.notifier)
                          .setSessionTypeFilter(filter);
                    }
                  },
                  backgroundColor: Colors.white,
                  selectedColor: AppTheme.primaryColor.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    color: isSelected ? AppTheme.primaryColor : Colors.grey,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? AppTheme.primaryColor
                        : AppTheme.lightGray.withValues(alpha: 0.5),
                  ),
                ),
              );
            }).toList(),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGray.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppTheme.mediumGray),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    ThemeData theme,
    SessionHistoryState historyState,
    List<dynamic> filteredSessions,
  ) {
    // Loading state
    if (historyState.isLoading) {
      final l10n = AppLocalizations.of(context)!;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.loadingSessions),
          ],
        ),
      );
    }

    // Error state
    if (historyState.hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 66, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text('Error loading sessions', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              historyState.errorMessage ?? 'Unknown error',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                ref.read(sessionHistoryProvider.notifier).clearError();
                ref.read(sessionHistoryProvider.notifier).loadSessions();
              },
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context)!.retry),
            ),
          ],
        ),
      );
    }

    // Empty state
    if (historyState.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 66,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text('No Sessions Yet', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Complete a diagnostic session to see it here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context.go('/diagnosis-setup'),
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context)!.startDiagnosis),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.mychanicBlue,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    // No search results
    if (historyState.hasNoSearchResults) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 66,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text('No Results Found', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Try a different search term or adjust your filters.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                _searchController.clear();
                ref.read(sessionHistoryProvider.notifier).clearSearch();
              },
              child: Text(AppLocalizations.of(context)!.clearSearch),
            ),
          ],
        ),
      );
    }

    // Sessions list: one long mixed list (chat + interactive), already sorted by provider
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final item = filteredSessions[index];

            if (item is DiagnosticSession) {
              if (_isEditMode) {
                // Keep edit-mode selection for chat sessions
                return CheckboxListTile(
                  value: _selectedSessions.contains(item.id),
                  onChanged: (bool? value) {
                    _toggleSessionSelection(item.id);
                  },
                  title: Text(
                    _generateSessionTitle(item),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _getVehicleDisplay(item),
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  activeColor: AppTheme.primaryColor,
                );
              }

              return _buildChatSessionItem(theme, item);
            }

            return _buildInteractiveSessionItem(
              theme,
              item as Map<String, dynamic>,
            );
          }, childCount: filteredSessions.length),
        ),

        // Bottom padding
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
    });

    if (!_showSearch) {
      _searchController.clear();
      ref.read(sessionHistoryProvider.notifier).clearSearch();
    }
  }

  /// Show platform-native filter picker (Industry standard: iOS = CupertinoActionSheet, Android = Material)
  void _showFilterPicker(
    BuildContext context,
    ThemeData theme,
    SessionFilter currentFilter,
  ) {
    if (Platform.isIOS) {
      // iOS native action sheet
      showCupertinoModalPopup<void>(
        context: context,
        builder: (BuildContext context) => CupertinoActionSheet(
          title: Text(AppLocalizations.of(context)!.filterSessions),
          message: Text(AppLocalizations.of(context)!.chooseSessionsToDisplay),
          actions: SessionFilter.values.map((filter) {
            final isSelected = filter == currentFilter;
            return CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(context);
                ref.read(sessionHistoryProvider.notifier).setFilter(filter);
              },
              isDefaultAction: isSelected,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSelected) ...[
                    const Icon(CupertinoIcons.check_mark, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(filter.displayName),
                ],
              ),
            );
          }).toList(),
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            isDestructiveAction: false,
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
        ),
      );
    } else {
      // Android native bottom sheet
      showModalBottomSheet<void>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (BuildContext context) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Title
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Text(
                    'Filter Sessions',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Divider(height: 1),
                // Filter options
                ...SessionFilter.values.map((filter) {
                  final isSelected = filter == currentFilter;
                  return ListTile(
                    leading: Icon(
                      _getFilterIcon(filter),
                      color: isSelected ? theme.colorScheme.primary : null,
                    ),
                    title: Text(
                      filter.displayName,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: isSelected ? theme.colorScheme.primary : null,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check, color: theme.colorScheme.primary)
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      ref
                          .read(sessionHistoryProvider.notifier)
                          .setFilter(filter);
                    },
                  );
                }),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      );
    }
  }

  /// Get appropriate icon for each filter option
  IconData _getFilterIcon(SessionFilter filter) {
    switch (filter) {
      case SessionFilter.all:
        return Icons.list;
      case SessionFilter.completed:
        return Icons.check_circle_outline;
      case SessionFilter.inProgress:
        return Icons.play_circle_outline;
    }
  }

  void _navigateToSessionDetail(DiagnosticSession session) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => SessionDetailScreen(sessionId: session.id),
      ),
    );
  }

  void _showDeleteSelectedDialog() {
    final l10n = AppLocalizations.of(context)!;

    if (Platform.isIOS) {
      showCupertinoDialog(
        context: context,
        builder: (BuildContext context) => CupertinoAlertDialog(
          title: Text(l10n.deleteSessionsTitle),
          content: Text(l10n.deleteSessionsConfirm(_selectedSessions.length)),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.pop(context);
                await _deleteSelectedSessions();
              },
              child: Text(l10n.delete),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: Text(l10n.deleteSessionsTitle),
          content: Text(l10n.deleteSessionsConfirm(_selectedSessions.length)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteSelectedSessions();
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(l10n.delete),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _deleteSelectedSessions() async {
    final sessionIds = _selectedSessions.toList();
    int successCount = 0;

    for (final sessionId in sessionIds) {
      final success = await ref
          .read(sessionHistoryProvider.notifier)
          .deleteSession(sessionId);
      if (success) successCount++;
    }

    if (mounted) {
      setState(() {
        _selectedSessions.clear();
        _isEditMode = false;
      });

      // Industry standard: Native device notification
      Fluttertoast.showToast(
        msg: "Deleted $successCount of ${sessionIds.length} session(s)",
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        timeInSecForIosWeb: 2,
        backgroundColor: successCount == sessionIds.length
            ? Colors.green
            : Colors.orange,
        textColor: Colors.white,
        fontSize: 16.0,
      );

      // Refresh the session list to update statistics
      await ref.read(sessionHistoryProvider.notifier).loadSessions();
    }
  }

  /// Build individual interactive session item
  Widget _buildInteractiveSessionItem(
    ThemeData theme,
    Map<String, dynamic> session,
  ) {
    // Parse created_at - handle both int (milliseconds) and string formats
    final createdAtRaw = session['created_at'];
    final createdAt =
        (createdAtRaw is int
                ? DateTime.fromMillisecondsSinceEpoch(createdAtRaw)
                : DateTime.parse(createdAtRaw as String))
            .toLocal();

    // Interactive sessions store vehicle info denormalized (vin, vehicle_year, vehicle_make, vehicle_model)
    final vin = session['vin'] as String?;
    final vehicleYear = session['vehicle_year'] as int?;
    final vehicleMake = session['vehicle_make'] as String?;
    final vehicleModel = session['vehicle_model'] as String?;
    final status = session['status'] as String?;

    String vehicleDisplay = 'No vehicle info';
    if (vehicleYear != null && vehicleMake != null && vehicleModel != null) {
      vehicleDisplay = '$vehicleYear $vehicleMake $vehicleModel';
    } else if (vehicleMake != null && vehicleModel != null) {
      vehicleDisplay = '$vehicleMake $vehicleModel';
    } else if (vehicleMake != null) {
      vehicleDisplay = vehicleMake;
    } else if (vin != null && vin.isNotEmpty) {
      vehicleDisplay = 'Vehicle ($vin)';
    }

    final statusDisplay = status ?? 'Unknown';
    final isCompleted = status?.toLowerCase() == 'completed';

    return _buildUnifiedSessionCard(
      theme: theme,
      leadingIcon: Icons.account_tree,
      title: _formatSessionDateTime(createdAt),
      subtitle: vehicleDisplay,
      statusText: statusDisplay,
      isCompleted: isCompleted,
      createdAt: createdAt,
      onTap: () {
        _resumeInteractiveSession(
          sessionId: session['id'] as String,
          isCompleted: isCompleted,
        );
      },
    );
  }

  Widget _buildChatSessionItem(ThemeData theme, DiagnosticSession session) {
    return _buildUnifiedSessionCard(
      theme: theme,
      leadingIcon: Icons.chat_bubble_outline,
      title: _generateSessionTitle(session),
      subtitle: _getVehicleDisplay(session),
      statusText: _chatStatusText(session.status),
      isCompleted: session.status == SessionStatus.completed,
      createdAt: session.createdAt,
      onTap: () {
        if (session.status == SessionStatus.inProgress) {
          _resumeSession(session);
        } else {
          _navigateToSessionDetail(session);
        }
      },
    );
  }

  String _chatStatusText(SessionStatus status) {
    switch (status) {
      case SessionStatus.completed:
        return 'completed';
      case SessionStatus.inProgress:
        return 'in progress';
      case SessionStatus.cancelled:
        return 'cancelled';
    }
  }

  String _formatSessionDateTime(DateTime dateTime) {
    return 'Session: ${_monthName(dateTime.month)} ${dateTime.day}, ${dateTime.year} • ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildUnifiedSessionCard({
    required ThemeData theme,
    required IconData leadingIcon,
    required String title,
    required String subtitle,
    required String statusText,
    required bool isCompleted,
    required DateTime createdAt,
    required VoidCallback onTap,
  }) {
    final badgeText = statusText[0].toUpperCase() + statusText.substring(1);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGray.withValues(alpha: 0.5)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.2),
          child: Icon(leadingIcon, color: AppTheme.primaryColor),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppTheme.successGreen.withValues(alpha: 0.2)
                    : AppTheme.warningOrange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isCompleted
                      ? AppTheme.successGreen
                      : AppTheme.warningOrange,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatTimeAgo(createdAt),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  void _resumeSession(DiagnosticSession session) {
    // Navigate to chat screen with session ID to load previous session
    context.go('/?sessionId=${session.id}');
  }

  /// Resume an interactive diagnostic session
  void _resumeInteractiveSession({
    required String sessionId,
    required bool isCompleted,
  }) async {
    final l10n = AppLocalizations.of(context)!;

    if (_isResumingInteractiveSession || !mounted) return;
    setState(() {
      _isResumingInteractiveSession = true;
    });

    try {
      // Load the session into provider
      if (isCompleted) {
        await ref
            .read(diagnosticSessionProvider.notifier)
            .loadPreviousSessionViewOnly(sessionId);
      } else {
        await ref
            .read(diagnosticSessionProvider.notifier)
            .loadPreviousSession(sessionId);
      }

      if (!mounted) return;

      if (isCompleted) {
        // View-only sessions go straight to the flow screen
        context.go('/interactive-diagnostic-flow');
      } else {
        // Resuming an in-progress session: show tree so user can pick a node
        context.go('/diagnostic-tree-view?resuming=true');
      }
    } catch (e) {
      if (!mounted) return;

      // Show error
      Fluttertoast.showToast(
        msg: l10n.errorLoadingSession(e.toString()),
        toastLength: Toast.LENGTH_SHORT,
      );

      if (kDebugMode) {
        print('[SessionHistoryScreen] Error resuming session: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isResumingInteractiveSession = false;
        });
      }
    }
  }
}
