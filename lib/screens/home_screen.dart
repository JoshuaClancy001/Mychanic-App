import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../utils/app_router.dart';
import '../utils/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/session_history_provider.dart';
import '../models/diagnostic_session.dart';
import '../models/enums.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Industry standard: Always reload from local DB when screen loads (same as Session History)
    // This ensures data is always fresh, especially after creating new sessions
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _reloadData();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      // Reload data when app comes back to foreground
      _reloadData();
    }
  }

  void _reloadData() async {
    // Load sessions from local DB - providers will recalculate automatically
    await ref.read(sessionHistoryProvider.notifier).loadSessions();
  }

  String _formatTimeAgo(DateTime date) {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return l10n.justNow;
    } else if (difference.inHours < 1) {
      return l10n.minutesAgo(difference.inMinutes);
    } else if (difference.inHours < 24) {
      return l10n.hoursAgo(difference.inHours);
    } else if (difference.inDays < 7) {
      return l10n.daysAgo(difference.inDays);
    } else {
      return '${date.month}/${date.day}/${date.year}';
    }
  }

  void _showFeedbackDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    const String googleFormUrl = 'https://forms.gle/CMx4sDRz2v4qxgg48';

    try {
      final Uri url = Uri.parse(googleFormUrl);
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          Fluttertoast.showToast(
            msg: l10n.couldNotOpenFeedbackForm,
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: Colors.red,
            textColor: Colors.white,
            fontSize: 16.0,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        Fluttertoast.showToast(
          msg: l10n.errorOpeningForm(e.toString()),
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          fontSize: 16.0,
        );
      }
    }
  }

  // Industry standard: Native delete confirmation dialog
  void _showDeleteSessionDialog(
    BuildContext context,
    DiagnosticSession session,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final sessionTitle = session.title?.isNotEmpty == true
        ? session.title!
        : session.vehicle.toString();

    if (Platform.isIOS) {
      showCupertinoDialog(
        context: context,
        builder: (BuildContext context) => CupertinoAlertDialog(
          title: Text(l10n.deleteChatSession),
          content: Text(l10n.deleteSessionConfirmation(sessionTitle)),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.pop(context);
                await _deleteSession(session.id);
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
          title: Text(l10n.deleteChatSession),
          content: Text(l10n.deleteSessionConfirmation(sessionTitle)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteSession(session.id);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(l10n.delete),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _deleteSession(String sessionId) async {
    final l10n = AppLocalizations.of(context)!;
    final success = await ref
        .read(sessionHistoryProvider.notifier)
        .deleteSession(sessionId);

    if (mounted) {
      if (success) {
        // Industry standard: Native device notification
        Fluttertoast.showToast(
          msg: l10n.chatSessionDeleted,
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          timeInSecForIosWeb: 2,
          backgroundColor: Colors.green,
          textColor: Colors.white,
          fontSize: 16.0,
        );
        // Refresh the session list to update statistics
        await ref.read(sessionHistoryProvider.notifier).loadSessions();
      } else {
        // Industry standard: Native device notification for error
        Fluttertoast.showToast(
          msg: l10n.failedToDeleteSession,
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          timeInSecForIosWeb: 2,
          backgroundColor: Colors.red,
          textColor: Colors.white,
          fontSize: 16.0,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
    final historyState = ref.watch(sessionHistoryProvider);

    final recentSessions = historyState.sessions
        .where(
          (session) => session.status == SessionStatus.inProgress,
        ) // Only show in-progress sessions
        .take(3) // Show most recent 3 in-progress sessions
        .toList();

    final statistics = ref.watch(sessionStatisticsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appName),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false, // Remove default back button
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics:
                const ClampingScrollPhysics(), // Prevents over-scroll and white space at top
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact Welcome header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  decoration: const BoxDecoration(color: AppTheme.primaryColor),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.welcomeBackUser,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currentUser?.firstName ?? l10n.welcome,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Compact Stats Cards at top
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildCompactStatCard(
                          icon: Icons.assignment,
                          label: l10n.total,
                          value: (statistics['total'] ?? 0).toString(),
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildCompactStatCard(
                          icon: Icons.check_circle,
                          label: l10n.complete,
                          value: (statistics['completed'] ?? 0).toString(),
                          color: AppTheme.successGreen,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildCompactStatCard(
                          icon: Icons.trending_up,
                          label: l10n.rate,
                          value:
                              statistics['total'] != null &&
                                  statistics['total'] > 0
                              ? '${((statistics['completed'] ?? 0) / statistics['total'] * 100).round()}%'
                              : '0%',
                          color: AppTheme.mychanicBlue,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // In-progress Sessions
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.inProgressSessions,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.charcoal,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRouter.sessionHistory),
                        child: Text(l10n.viewAll),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                if (recentSessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.history,
                            size: 66,
                            color: AppTheme.lightGray,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.noSessionsYet,
                            style: const TextStyle(
                              fontSize: 16,
                              color: AppTheme.mediumGray,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.startNewDiagnosticToGetGoing,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.mediumGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...recentSessions.map(
                    (session) => Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.lightGray),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          // Navigate to chat screen with session ID to resume
                          context.go('/?sessionId=${session.id}');
                        },
                        onLongPress: () =>
                            _showDeleteSessionDialog(context, session),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.mychanicBlue.withValues(
                              alpha: 0.1,
                            ),
                            child: const Icon(
                              Icons.build,
                              color: AppTheme.mychanicBlue,
                            ),
                          ),
                          title: Text(
                            session.title?.isNotEmpty == true
                                ? session.title!
                                : session.vehicle.toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              // Show vehicle info if title exists (since title shows symptoms)
                              if (session.title?.isNotEmpty == true)
                                Text(
                                  session.vehicle.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                )
                              // Otherwise show symptoms if available
                              else if (session.symptoms.isNotEmpty)
                                Text(
                                  session.symptoms,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              const SizedBox(height: 4),
                              Text(
                                _formatTimeAgo(session.createdAt),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.mediumGray,
                                ),
                              ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                // Quick Actions
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    l10n.quickActions,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.charcoal,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      _buildQuickActionTile(
                        icon: Icons.history,
                        title: l10n.sessionHistory,
                        subtitle: l10n.viewAllPastDiagnostics,
                        onTap: () => context.push(AppRouter.sessionHistory),
                      ),
                      const SizedBox(height: 12),
                      _buildQuickActionTile(
                        icon: Icons.feedback_outlined,
                        title: l10n.sendFeedback,
                        subtitle: l10n.helpUsImprove,
                        onTap: () => _showFeedbackDialog(context),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 120), // Extra space for bottom button
              ],
            ),
          ),

          // Fixed bottom button - Primary action in thumb reach zone
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: ElevatedButton(
                    onPressed: () =>
                        context.push(AppRouter.startDiagnosticSession),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_circle_outline, size: 26),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            l10n.startNewDiagnostic,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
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

  Widget _buildCompactStatCard({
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

  Widget _buildQuickActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGray),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
          child: Icon(icon, color: AppTheme.primaryColor),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 13)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

