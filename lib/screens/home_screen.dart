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
import '../providers/language_provider.dart';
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

    // Reload sessions from Supabase when screen loads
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
    // Load sessions from Supabase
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

  void _showSettingsMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      useRootNavigator: true,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: SafeArea(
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
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.settings,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minSize: 32,
                      onPressed: () => Navigator.pop(context),
                      child: const Icon(
                        Icons.close,
                        color: AppTheme.charcoal,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24, thickness: 0.5),

              // Menu items
              _IOSMenuTile(
                icon: Icons.language,
                title: l10n.language,
                onTap: () {
                  Navigator.pop(context);
                  _showLanguageDialog(context);
                },
              ),
              const Divider(height: 1, thickness: 0.5),
              _IOSMenuTile(
                icon: Icons.info_outline,
                title: l10n.about,
                onTap: () {
                  Navigator.pop(context);
                  _showAboutDialog(context);
                },
              ),
              const Divider(height: 1, thickness: 0.5),
              _IOSMenuTile(
                icon: Icons.logout,
                title: l10n.logout,
                isDestructive: true,
                onTap: () {
                  Navigator.pop(context);
                  _handleLogout();
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentLocale = ref.read(languageProvider);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.selectLanguage),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: Text(l10n.english),
              value: 'en',
              groupValue: currentLocale.languageCode,
              onChanged: (value) {
                if (value != null) {
                  ref
                      .read(languageProvider.notifier)
                      .setLanguage(Locale(value));
                  Navigator.pop(context);
                }
              },
            ),
            RadioListTile<String>(
              title: Text(l10n.spanish),
              value: 'es',
              groupValue: currentLocale.languageCode,
              onChanged: (value) {
                if (value != null) {
                  ref
                      .read(languageProvider.notifier)
                      .setLanguage(Locale(value));
                  Navigator.pop(context);
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.aboutMychanic),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.version),
            const SizedBox(height: 8),
            Text(l10n.aiPoweredDiagnostic),
            const SizedBox(height: 16),
            Text(
              l10n.copyright,
              style: const TextStyle(fontSize: 12, color: AppTheme.mediumGray),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  void _showFeedbackDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    const String googleFormUrl = 'https://forms.gle/xmehKgtPiQBWwKCU8';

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
        barrierDismissible: false,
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
        barrierDismissible: false,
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

  void _handleLogout() async {
    await ref.read(authProvider.notifier).signOut();
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
    final currentShop = ref.watch(currentShopProvider);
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
        leading: Padding(
          padding: const EdgeInsets.only(
            left: 8.0,
          ), // Align with button padding
          child: IconButton(
            icon: const Icon(Icons.settings, color: Colors.white, size: 28),
            onPressed: () => _showSettingsMenu(context),
            tooltip: l10n.settingsTooltip,
          ),
        ),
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
                    onPressed: () => context.push(AppRouter.diagnosisSetup),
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

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.lightGray),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppTheme.mediumGray),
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

class _IOSMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  const _IOSMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: isDestructive ? AppTheme.errorRed : AppTheme.charcoal,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isDestructive ? AppTheme.errorRed : AppTheme.charcoal,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}
