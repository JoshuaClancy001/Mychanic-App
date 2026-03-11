import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../l10n/app_localizations.dart';
import '../providers/session_history_provider.dart';
import '../widgets/session_list_item.dart';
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
    final action = session.status == SessionStatus.completed
        ? 'Finished'
        : 'Created';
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
    final filteredSessions = ref.watch(filteredSessionsProvider);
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
    List<DiagnosticSession> sessions,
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

    // Separate in-progress and completed sessions
    final inProgressSessions = sessions
        .where((session) => session.status == SessionStatus.inProgress)
        .toList();
    final completedSessions = sessions
        .where((session) => session.status != SessionStatus.inProgress)
        .toList();

    // Sessions list with in-progress sessions at top
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        // In-progress sessions section
        if (inProgressSessions.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _buildInProgressSection(theme, inProgressSessions),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],

        // Completed sessions section
        if (completedSessions.isNotEmpty) ...[
          SliverToBoxAdapter(child: _buildCompletedSectionHeader(theme)),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final session = completedSessions[index];
              if (_isEditMode) {
                // Industry standard: Checkbox selection in edit mode
                return CheckboxListTile(
                  value: _selectedSessions.contains(session.id),
                  onChanged: (bool? value) {
                    _toggleSessionSelection(session.id);
                  },
                  title: Text(
                    _generateSessionTitle(session),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _formatTimeAgo(session.createdAt),
                    style: const TextStyle(fontSize: 13),
                  ),
                  activeColor: AppTheme.primaryColor,
                );
              } else {
                return SessionListItem(
                  session: session,
                  onTap: () => _navigateToSessionDetail(session),
                );
              }
            }, childCount: completedSessions.length),
          ),
        ],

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

  Widget _buildInProgressSection(
    ThemeData theme,
    List<DiagnosticSession> inProgressSessions,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Row(
            children: [
              Icon(Icons.refresh, color: theme.colorScheme.primary, size: 26),
              const SizedBox(width: 8),
              Text(
                'IN-PROGRESS SESSIONS',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // In-progress session cards
          ...inProgressSessions.map((session) {
            // Industry standard: Allow deleting in-progress sessions in edit mode
            if (_isEditMode) {
              return CheckboxListTile(
                value: _selectedSessions.contains(session.id),
                onChanged: (bool? value) {
                  _toggleSessionSelection(session.id);
                },
                title: Text(
                  _generateSessionTitle(session),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  _formatTimeAgo(session.createdAt),
                  style: const TextStyle(fontSize: 13),
                ),
                activeColor: AppTheme.primaryColor,
              );
            } else {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildInProgressSessionCard(theme, session),
              );
            }
          }),
        ],
      ),
    );
  }

  Widget _buildInProgressSessionCard(
    ThemeData theme,
    DiagnosticSession session,
  ) {
    return Card(
      elevation: 2,
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: () => _resumeSession(session),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.refresh,
                      color: theme.colorScheme.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Show session title prominently (like home screen)
                        Text(
                          _generateSessionTitle(session),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        // Show vehicle info as secondary text
                        Text(
                          _getVehicleDisplay(session),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 26,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ],
              ),
              if (session.steps.isNotEmpty) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: session.progressPercentage,
                  backgroundColor: theme.colorScheme.outline.withValues(
                    alpha: 0.2,
                  ),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  session.status == SessionStatus.completed
                      ? 'Completed'
                      : 'In-progress',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompletedSectionHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Icon(
            Icons.history,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            size: 26,
          ),
          const SizedBox(width: 8),
          Text(
            'COMPLETED SESSIONS',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  void _resumeSession(DiagnosticSession session) {
    // Navigate to chat screen with session ID to load previous session
    context.go('/?sessionId=${session.id}');
  }
}
