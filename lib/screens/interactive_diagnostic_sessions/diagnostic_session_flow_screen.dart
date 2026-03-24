import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/follow_up_questions_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/user_prompt_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/hypothesis_selection_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/test_execution_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/ai_options_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/diagnosis_result_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/diagnosis_recommendation_screen.dart';
import 'package:mychanic/utils/app_theme.dart';
import 'package:mychanic/utils/app_router.dart';

/// Main orchestrator screen that shows the appropriate content based on current node type
class DiagnosticSessionFlowScreen extends ConsumerWidget {
  const DiagnosticSessionFlowScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionState = ref.watch(diagnosticSessionProvider);

    if (sessionState.sessionId == null) {
      // No session - redirect to start
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.go('/start-diagnostic-session');
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return PopScope(
      // Block the pop when there are unsaved changes so we can intercept it.
      // When canPop is false, onPopInvokedWithResult fires with didPop=false
      // before navigation happens, giving us a chance to show the save dialog.
      canPop: !sessionState.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        // didPop=true means canPop was true (no unsaved changes) — already popped, nothing to do
        if (didPop) return;

        // didPop=false means canPop was false (has unsaved changes) — show dialog
        final shouldSave = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Unsaved Changes'),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context, null),
                ),
              ],
            ),
            content: const Text(
              'This session has unsaved changes. Would you like to save before leaving?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Don\'t Save'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDB2777),
                ),
                child: const Text('Save & Exit'),
              ),
            ],
          ),
        );

        if (shouldSave == null) return; // Dismissed — stay on screen

        if (shouldSave) {
          try {
            await ref
                .read(diagnosticSessionProvider.notifier)
                .saveSessionToDB();
            // Use context.go instead of Navigator.pop since canPop is false
            if (context.mounted) context.go(AppRouter.home);
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save: $e'),
                  backgroundColor: AppTheme.errorRed,
                ),
              );
            }
          }
        } else {
          ref.read(diagnosticSessionProvider.notifier).revertUnsavedChanges();
          if (context.mounted) context.go(AppRouter.home);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Dynamic Diagnosis'),
              if (sessionState.vehicle != null)
                Text(
                  '${sessionState.vehicle!.year} ${sessionState.vehicle!.make} ${sessionState.vehicle!.model}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.normal,
                  ),
                ),
            ],
          ),
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          leading: sessionState.canGoBack
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back',
                  onPressed: () {
                    ref.read(diagnosticSessionProvider.notifier).goBack();
                  },
                )
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back',
                  onPressed: () => _handleRootBackPress(context, ref, sessionState),
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.directions_car),
              tooltip: 'Vehicle Info',
              onPressed: () => _showVehicleInfoDialog(context, sessionState),
            ),
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () => _showActionsMenu(context, ref, sessionState),
            ),
          ],
        ),
        body: sessionState.isLoading
            ? _buildLoadingView(sessionState)
            : sessionState.error != null
                ? _buildErrorView(context, ref, sessionState.error!)
                : _buildCurrentNodeContent(context, ref, sessionState),
        bottomNavigationBar: _buildBottomInfo(context, sessionState),
      ),
    );
  }

  Widget _buildLoadingView(DiagnosticSessionState sessionState) {
    final isGeneratingHypotheses =
        sessionState.currentNode is InitialQuestionsNode;

    final String title;
    final String subtitle;
    final IconData icon;

    if (isGeneratingHypotheses) {
      title = 'Generating Hypotheses';
      subtitle =
          'Analyzing your vehicle data and diagnostic answers to identify the most likely causes...';
      icon = Icons.search;
    } else {
      title = 'Processing';
      subtitle = 'Preparing the next step in your diagnostic session...';
      icon = Icons.auto_awesome;
    }

    final vehicle = sessionState.vehicle;
    final vehicleLabel = vehicle != null
        ? '${vehicle.year} ${vehicle.make} ${vehicle.model}'
        : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.mychanicBlue.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppTheme.mychanicBlue),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.charcoal,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.mediumGray,
                height: 1.5,
              ),
            ),
            if (vehicleLabel != null) ...[
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundGray,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.lightGray),
                ),
                child: Text(
                  vehicleLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.mediumGray,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 32),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView(BuildContext context, WidgetRef ref, String error) {
    final sessionState = ref.read(diagnosticSessionProvider);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 56, color: AppTheme.errorRed),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.mediumGray, fontSize: 14),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: sessionState.pendingRetry != null
                  ? () => ref
                      .read(diagnosticSessionProvider.notifier)
                      .retryLastAction()
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.mychanicBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size(200, 48),
              ),
              child: const Text('Try Again'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go(AppRouter.home),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(200, 48),
              ),
              child: const Text('Exit Session'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentNodeContent(
    BuildContext context,
    WidgetRef ref,
    DiagnosticSessionState sessionState,
  ) {
    // Pending analysis overrides normal node routing — go straight to confirm screen
    if (sessionState.pendingTestResultNode != null) {
      return DiagnosisRecommendationScreen(
        testResultNode: sessionState.pendingTestResultNode!,
        analysis: sessionState.pendingAnalysis!,
      );
    }

    final currentNode = sessionState.currentNode;
    if (currentNode == null) {
      return const Center(child: Text('No current node'));
    }

    // Route to appropriate screen based on node type
    if (currentNode is RootNode) {
      return _buildRootNodeView(context, currentNode, sessionState);
    } else if (currentNode is HypothesisOptionsNode) {
      return HypothesisSelectionScreen(node: currentNode);
    } else if (currentNode is TestNode) {
      return TestExecutionScreen(node: currentNode);
    } else if (currentNode is InitialQuestionsNode) {
      return FollowUpQuestionsScreen(node: currentNode);
    } else if (currentNode is UserPromptNode) {
      return UserPromptScreen(node: currentNode);
    } else if (currentNode is AIGeneratedOptionsNode) {
      return AIOptionsScreen(node: currentNode);
    } else if (currentNode is DiagnosisNode) {
      return DiagnosisResultScreen(node: currentNode);
    } else {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: AppTheme.successGreen),
            const SizedBox(height: 16),
            Text(
              'Node type: ${currentNode.type.name}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              currentNode.getLabel(),
              style: const TextStyle(fontSize: 16, color: AppTheme.mediumGray),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildBottomInfo(BuildContext context, DiagnosticSessionState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.backgroundGray,
        border: Border(top: BorderSide(color: AppTheme.lightGray)),
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Current node type indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _getNodeColor(state.currentNode),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getNodeIcon(state.currentNode),
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _getNodeTypeLabel(state.currentNode),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // DTC codes
            Expanded(
              child: Text(
                'DTC: ${state.dtcCodes.join(", ")}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.mediumGray,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getNodeColor(DecisionNode? node) {
    if (node is HypothesisOptionsNode) return AppTheme.primaryColor;
    if (node is TestNode) return AppTheme.warningOrange;
    if (node is UserPromptNode) return AppTheme.primaryColor;
    if (node is AIGeneratedOptionsNode) return AppTheme.primaryColor;
    if (node is DiagnosisNode) return AppTheme.successGreen;
    return AppTheme.mediumGray;
  }

  IconData _getNodeIcon(DecisionNode? node) {
    if (node is HypothesisOptionsNode) return Icons.lightbulb;
    if (node is TestNode) return Icons.build;
    if (node is UserPromptNode) return Icons.question_answer;
    if (node is AIGeneratedOptionsNode) return Icons.auto_awesome;
    if (node is DiagnosisNode) return Icons.check_circle;
    return Icons.circle;
  }

  String _getNodeTypeLabel(DecisionNode? node) {
    if (node is HypothesisOptionsNode) return 'Hypotheses';
    if (node is TestNode) return 'Test';
    if (node is UserPromptNode) return 'Question';
    if (node is AIGeneratedOptionsNode) return 'Options';
    if (node is DiagnosisNode) return 'Diagnosis';
    return node?.type.name ?? 'Unknown';
  }

  Widget _buildRootNodeView(
    BuildContext context,
    RootNode node,
    DiagnosticSessionState sessionState,
  ) {
    final vehicle = node.vehicleInfo;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withAlpha(20),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.primaryColor.withAlpha(60)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.directions_car, color: AppTheme.primaryColor),
                    const SizedBox(width: 10),
                    Text(
                      'Vehicle',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${vehicle.year ?? ''} ${vehicle.make ?? ''} ${vehicle.model ?? ''}'.trim(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                if (vehicle.engine != null) ...[
                  const SizedBox(height: 4),
                  Text(vehicle.engine!, style: const TextStyle(fontSize: 15, color: AppTheme.mediumGray)),
                ],
                if (vehicle.vin != null) ...[
                  const SizedBox(height: 4),
                  Text('VIN: ${vehicle.vin}', style: const TextStyle(fontSize: 13, color: AppTheme.mediumGray)),
                ],
              ],
            ),
          ),
          if (node.dtcCodes.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('DTC Codes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: node.dtcCodes.map((code) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.errorRed.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.errorRed.withAlpha(80)),
                ),
                child: Text(code, style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.errorRed)),
              )).toList(),
            ),
          ],
          if (node.symptoms.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Symptoms', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(node.symptoms, style: const TextStyle(fontSize: 15, height: 1.5)),
          ],
        ],
      ),
    );
  }

  Future<void> _handleRootBackPress(
    BuildContext context,
    WidgetRef ref,
    DiagnosticSessionState sessionState,
  ) async {
    if (!sessionState.hasUnsavedChanges) {
      context.go(AppRouter.home);
      return;
    }

    final shouldSave = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Unsaved Changes'),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context, null),
            ),
          ],
        ),
        content: const Text(
          'This session has unsaved changes. Would you like to save before leaving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Don\'t Save'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDB2777),
            ),
            child: const Text('Save & Exit'),
          ),
        ],
      ),
    );

    if (shouldSave == null) return;

    if (shouldSave) {
      try {
        await ref.read(diagnosticSessionProvider.notifier).saveSessionToDB();
        if (context.mounted) context.go(AppRouter.home);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save: $e'),
              backgroundColor: AppTheme.errorRed,
            ),
          );
        }
      }
    } else {
      ref.read(diagnosticSessionProvider.notifier).revertUnsavedChanges();
      if (context.mounted) context.go(AppRouter.home);
    }
  }

  void _showVehicleInfoDialog(
    BuildContext context,
    DiagnosticSessionState sessionState,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return _ReadyBarrierDialog(
          child: AlertDialog(
          title: const Text('Vehicle & Diagnostic Info'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Vehicle Information',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                if (sessionState.vehicle != null) ...[
                  _buildInfoRow(
                    'Year:',
                    sessionState.vehicle!.year?.toString() ?? 'N/A',
                  ),
                  _buildInfoRow('Make:', sessionState.vehicle!.make ?? 'N/A'),
                  _buildInfoRow('Model:', sessionState.vehicle!.model ?? 'N/A'),
                  _buildInfoRow('VIN:', sessionState.vehicle!.vin ?? 'N/A'),
                  if (sessionState.vehicle!.engine != null)
                    _buildInfoRow('Engine:', sessionState.vehicle!.engine!),
                  if (sessionState.vehicle!.mileage != null)
                    _buildInfoRow(
                      'Mileage:',
                      '${sessionState.vehicle!.mileage!} miles',
                    ),
                ] else
                  const Text('No vehicle information'),
                const SizedBox(height: 16),
                const Text(
                  'Diagnostic Information',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 8),
                if (sessionState.dtcCodes.isNotEmpty)
                  _buildInfoRow('DTC Codes:', sessionState.dtcCodes.join(', '))
                else
                  const Text('No DTC codes'),
                if (sessionState.symptoms.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildInfoRow('Symptoms:', sessionState.symptoms),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showActionsMenu(
    BuildContext context,
    WidgetRef ref,
    DiagnosticSessionState sessionState,
  ) {
    final showTSB = sessionState.currentNode != null &&
        sessionState.currentNode is! InitialQuestionsNode;

    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      barrierDismissible: false,
      builder: (dialogContext) => _CornerMenu(
        showTSB: showTSB,
        onAskQuestion: () {
          Navigator.pop(dialogContext);
          _showGeneralQuestionSheet(context, ref);
        },
        onViewTSBs: () {
          Navigator.pop(dialogContext);
          _showTSBLinksSheet(context, ref);
        },
        onViewTree: () {
          Navigator.pop(dialogContext);
          context.push('/diagnostic-tree-view');
        },
        onSave: () {
          Navigator.pop(dialogContext);
          _handleSaveSession(context, ref);
        },
        onExit: () {
          Navigator.pop(dialogContext);
          _handleExitSession(context, ref);
        },
        onDismiss: () => Navigator.pop(dialogContext),
      ),
    );
  }

  void _showGeneralQuestionSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (sheetContext) => _ChatSheet(ref: ref),
    );
  }

  void _showTSBLinksSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final sessionState = ref.watch(diagnosticSessionProvider);
            final tsbLinks = sessionState.tsbResponse?.tsbs ?? [];
            final isLoading = sessionState.isFetchingTSBs;
            final hasFetched = sessionState.tsbResponse != null;

        return Padding(
          padding: const EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.library_books, color: Color(0xFFDB2777)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Technical Service Bulletins (TSBs)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(sheetContext),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Manufacturer bulletins related to common issues and solutions for this vehicle.',
                style: TextStyle(fontSize: 13, color: AppTheme.mediumGray),
              ),
              const SizedBox(height: 16),
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!hasFetched)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: ElevatedButton.icon(
                      onPressed: () => ref.read(diagnosticSessionProvider.notifier).fetchTSBsIfNeeded(),
                      icon: const Icon(Icons.search),
                      label: const Text('Search for TSBs'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDB2777),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      ),
                    ),
                  ),
                )
              else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: tsbLinks.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final tsb = tsbLinks[index];
                    return GestureDetector(
                      onTap: () {
                        // TODO: Open URL in browser or display full TSB content
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(
                            content: Text('Opening: ${tsb.number}'),
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppTheme.mediumGray.withOpacity(0.3),
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tsb.number,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFDB2777),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tsb.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: () async {
                                final uri = Uri.tryParse(tsb.url);
                                if (uri != null && await canLaunchUrl(uri)) {
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                }
                              },
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.link,
                                    size: 16,
                                    color: Color(0xFFDB2777),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      tsb.url,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFDB2777),
                                        decoration: TextDecoration.underline,
                                        decorationColor: Color(0xFFDB2777),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
          },
        );
      },
    );
  }

  /// Save session and exit
  Future<void> _handleSaveSession(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(diagnosticSessionProvider.notifier).saveSessionToDB();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Session saved successfully')),
        );
        // Navigate to home after saving
        context.go(AppRouter.home);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    }
  }

  /// Exit session with unsaved changes warning if needed
  Future<void> _handleExitSession(BuildContext context, WidgetRef ref) async {
    final sessionState = ref.read(diagnosticSessionProvider);

    if (!sessionState.hasUnsavedChanges) {
      // No unsaved changes, just exit
      context.go(AppRouter.home);
      return;
    }

    // Show dialog asking whether to save
    if (context.mounted) {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text(
            'This session has unsaved changes. Would you like to save before exiting?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Don\'t Save'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDB2777),
              ),
              child: const Text('Save & Exit'),
            ),
          ],
        ),
      );

      if (shouldSave == true) {
        // User chose to save
        try {
          await ref.read(diagnosticSessionProvider.notifier).saveSessionToDB();
          if (context.mounted) {
            context.go(AppRouter.home);
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
          }
        }
      } else if (shouldSave == false) {
        // User chose not to save - revert to last saved state
        ref.read(diagnosticSessionProvider.notifier).revertUnsavedChanges();
        if (context.mounted) {
          context.go(AppRouter.home);
        }
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Wraps any dialog child and defers barrier dismissal to the next frame,
// preventing the opening touch from immediately closing the dialog on iOS.
// ---------------------------------------------------------------------------

class _ReadyBarrierDialog extends StatefulWidget {
  const _ReadyBarrierDialog({required this.child});
  final Widget child;

  @override
  State<_ReadyBarrierDialog> createState() => _ReadyBarrierDialogState();
}

class _ReadyBarrierDialogState extends State<_ReadyBarrierDialog> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _ready,
      child: widget.child,
    );
  }
}

// ---------------------------------------------------------------------------
// Corner popup menu — rendered as a Dialog so it uses a proper ModalRoute
// (immune to the PopupMenuButton iOS auto-close bug). barrierDismissible is
// false so Flutter's barrier can't accidentally close it; instead we use our
// own GestureDetector that only activates after the first frame, guaranteeing
// the opening touch is fully consumed before we listen for outside taps.
// ---------------------------------------------------------------------------

class _CornerMenu extends StatefulWidget {
  const _CornerMenu({
    required this.showTSB,
    required this.onAskQuestion,
    required this.onViewTSBs,
    required this.onViewTree,
    required this.onSave,
    required this.onExit,
    required this.onDismiss,
  });

  final bool showTSB;
  final VoidCallback onAskQuestion;
  final VoidCallback onViewTSBs;
  final VoidCallback onViewTree;
  final VoidCallback onSave;
  final VoidCallback onExit;
  final VoidCallback onDismiss;

  @override
  State<_CornerMenu> createState() => _CornerMenuState();
}

class _CornerMenuState extends State<_CornerMenu> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  Widget _item(IconData icon, Color color, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(width: 16),
            Text(label),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _ready ? widget.onDismiss : null,
      child: Align(
        alignment: Alignment.topRight,
        child: GestureDetector(
          onTap: () {}, // absorb taps so they don't reach the outer dismisser
          child: Padding(
            padding: const EdgeInsets.only(top: 56, right: 8),
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(4),
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _item(Icons.auto_awesome, const Color(0xFFE91E63),
                        'Ask Mychanic', widget.onAskQuestion),
                    if (widget.showTSB)
                      _item(Icons.library_books, const Color(0xFF4CAF50),
                          'View TSBs', widget.onViewTSBs),
                    _item(Icons.account_tree, const Color(0xFF2196F3),
                        'View Tree', widget.onViewTree),
                    const Divider(height: 1),
                    _item(Icons.save, const Color(0xFFFFC107), 'Save & Exit',
                        widget.onSave),
                    _item(Icons.exit_to_app, const Color(0xFFF44336),
                        'Exit Without Saving', widget.onExit),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chat sheet widget
// ---------------------------------------------------------------------------

typedef _ChatMessage = ({String role, String text});

class _ChatSheet extends StatefulWidget {
  final WidgetRef ref;
  const _ChatSheet({required this.ref});

  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _history => _messages
      .map((m) => {'role': m.role, 'content': m.text})
      .toList();

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    setState(() {
      _messages.add((role: 'user', text: text));
      _isLoading = true;
    });
    _controller.clear();
    _scrollToBottom();

    try {
      // Pass all prior turns as history (exclude the one we just added)
      final history = _history.sublist(0, _history.length - 1);
      final answer = await widget.ref
          .read(diagnosticSessionProvider.notifier)
          .getAIResponse(text, conversationHistory: history);
      if (mounted) {
        setState(() {
          _messages.add((role: 'assistant', text: answer));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add((role: 'assistant', text: 'Error: $e'));
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 1.0,
      minChildSize: 1.0,
      maxChildSize: 1.0,
      expand: true,
      builder: (_, scrollController) {
        return Column(
          children: [
            // Handle + header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Color(0xFFDB2777)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Ask Mychanic',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Message list
            Expanded(
              child: _messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Ask about the current diagnostic step you are on \n\n This won\'t change where you are in the session \n\n Closing this chat will reset the conversation history.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) => _ChatBubble(message: _messages[i]),
                    ),
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Thinking…',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.mediumGray,
                      ),
                    ),
                  ],
                ),
              ),
            // Input row
            Padding(
              padding: EdgeInsets.only(
                left: 12,
                right: 12,
                top: 8,
                bottom: MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      enabled: !_isLoading,
                      decoration: const InputDecoration(
                        hintText: 'Ask a question…',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 3,
                      minLines: 1,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isLoading ? null : _send,
                    icon: const Icon(Icons.send),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFDB2777),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser
              ? const Color(0xFFDB2777)
              : AppTheme.backgroundGray,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: isUser ? Colors.white : AppTheme.charcoal,
          ),
        ),
      ),
    );
  }
}
