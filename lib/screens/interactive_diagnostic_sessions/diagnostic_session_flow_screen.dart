import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/hypothesis_selection_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/test_execution_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/user_prompt_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/ai_options_screen.dart';
import 'package:mychanic/screens/interactive_diagnostic_sessions/diagnosis_result_screen.dart';
import 'package:mychanic/widgets/node_navigation_dialog.dart';
import 'package:mychanic/utils/app_theme.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Interactive Diagnostic'),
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
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.navigation),
            tooltip: 'Jump to Node',
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const NodeNavigationDialog(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.account_tree),
            tooltip: 'View Tree',
            onPressed: () {
              context.push('/diagnostic-tree-view');
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'reset') {
                _showResetConfirmation(context, ref);
              } else if (value == 'home') {
                ref.read(diagnosticSessionProvider.notifier).resetSession();
                context.go('/');
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.refresh),
                    SizedBox(width: 8),
                    Text('Reset Session'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'home',
                child: Row(
                  children: [
                    Icon(Icons.home),
                    SizedBox(width: 8),
                    Text('Exit to Home'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: sessionState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildCurrentNodeContent(context, sessionState.currentNode),
      bottomNavigationBar: _buildBottomInfo(context, sessionState),
    );
  }

  Widget _buildCurrentNodeContent(BuildContext context, DecisionNode? node) {
    if (node == null) {
      return const Center(child: Text('No current node'));
    }

    // Route to appropriate screen based on node type
    if (node is HypothesisOptionsNode) {
      return HypothesisSelectionScreen(node: node);
    } else if (node is TestNode) {
      return TestExecutionScreen(node: node);
    } else if (node is UserPromptNode) {
      return UserPromptScreen(node: node);
    } else if (node is AIGeneratedOptionsNode) {
      return AIOptionsScreen(node: node);
    } else if (node is DiagnosisNode) {
      return DiagnosisResultScreen(node: node);
    } else {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: AppTheme.successGreen),
            const SizedBox(height: 16),
            Text(
              'Node type: ${node.type.name}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              node.getLabel(),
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

  void _showResetConfirmation(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Session?'),
        content: const Text(
          'This will clear the current diagnostic session and all progress. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(diagnosticSessionProvider.notifier).resetSession();
              Navigator.pop(context);
              context.go('/start-diagnostic-session');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}
