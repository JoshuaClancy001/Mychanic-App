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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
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

                const SizedBox(height: 40),

                // Quick Actions - Enhanced section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      Text(
                        l10n.quickActions,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.charcoal,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildQuickActionTile(
                        icon: Icons.assessment,
                        title: l10n.sessionHistory,
                        subtitle: l10n.viewAllPastDiagnostics,
                        onTap: () => context.push(AppRouter.sessionHistory),
                        color: AppTheme.mychanicBlue,
                      ),
                      const SizedBox(height: 12),
                      _buildQuickActionTile(
                        icon: Icons.feedback_outlined,
                        title: l10n.sendFeedback,
                        subtitle: l10n.helpUsImprove,
                        onTap: () => _showFeedbackDialog(context),
                        color: AppTheme.primaryColor,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
              ],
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
    Color? color,
  }) {
    final accentColor = color ?? AppTheme.primaryColor;
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGray),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: accentColor.withValues(alpha: 0.1),
          child: Icon(icon, color: accentColor),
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

