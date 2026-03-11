import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/vehicle.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';
import 'package:mychanic/screens/chat_screen.dart';

/// Screen for selecting diagnostic version (old chat vs new interactive)
class SelectDiagnosticVersionScreen extends ConsumerWidget {
  final Vehicle vehicle;
  final List<String> dtcCodes;
  final String symptoms;

  const SelectDiagnosticVersionScreen({
    required this.vehicle,
    required this.dtcCodes,
    required this.symptoms,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Diagnostic Mode'),
        backgroundColor: AppTheme.mychanicBlue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Choose Your Diagnostic Experience',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.charcoal,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Select how you want to diagnose this issue',
              style: TextStyle(fontSize: 16, color: AppTheme.mediumGray),
            ),
            const SizedBox(height: 32),

            // Chat Version Option
            _buildVersionCard(
              context: context,
              ref: ref,
              title: 'Chat Version',
              subtitle: 'Simple question & answer format',
              description:
                  'Conversational interface where you discuss the diagnostic issue with an AI assistant. Great for quick diagnostics and natural conversation.',
              icon: Icons.chat_bubble_outline,
              color: Colors.blue,
              onTap: () => _selectChatVersion(context, ref),
            ),
            const SizedBox(height: 16),

            // Interactive Version Option
            _buildVersionCard(
              context: context,
              ref: ref,
              title: 'Interactive Dynamic Mode',
              subtitle: 'Step-by-step guided diagnostic',
              description:
                  'Advanced decision tree that adapts based on your responses. Provides detailed troubleshooting steps and interactive guidance throughout the diagnosis.',
              icon: Icons.trending_up,
              color: Colors.green,
              onTap: () => _selectInteractiveVersion(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersionCard({
    required BuildContext context,
    required WidgetRef ref,
    required String title,
    required String subtitle,
    required String description,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.2), width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.charcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.mediumGray,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Tap to select',
                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: color, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectChatVersion(BuildContext context, WidgetRef ref) async {
    // Start the session
    await ref
        .read(diagnosticSessionProvider.notifier)
        .startNewSession(
          vehicle: vehicle,
          dtcCodes: dtcCodes,
          symptoms: symptoms,
        );

    if (context.mounted) {
      final sessionId = ref.read(diagnosticSessionProvider).sessionId;
      if (sessionId != null) {
        // Navigate to chat screen with vehicle info
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              sessionId: sessionId,
              initialVehicle: vehicle,
              initialDtcCodes: dtcCodes,
              initialSymptoms: symptoms,
            ),
          ),
        );
      }
    }
  }

  Future<void> _selectInteractiveVersion(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Start the session
    await ref
        .read(diagnosticSessionProvider.notifier)
        .startNewSession(
          vehicle: vehicle,
          dtcCodes: dtcCodes,
          symptoms: symptoms,
        );

    if (context.mounted) {
      final sessionId = ref.read(diagnosticSessionProvider).sessionId;
      if (sessionId != null) {
        // Navigate to interactive diagnostic flow (new version)
        context.push('/interactive-diagnostic-flow');
      }
    }
  }
}
