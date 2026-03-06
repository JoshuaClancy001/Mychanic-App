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
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Ask a General Question',
            onPressed: () => _showGeneralQuestionSheet(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.library_books),
            tooltip: 'View TSBs',
            onPressed: () => _showTSBLinksSheet(context),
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

  void _showGeneralQuestionSheet(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    bool isLoading = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Color(0xFFDB2777)),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Ask a General Question',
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
                    'Ask anything about the diagnostic — this won\'t change where you are in the session.',
                    style: TextStyle(fontSize: 13, color: AppTheme.mediumGray),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    enabled: !isLoading,
                    decoration: const InputDecoration(
                      hintText: 'e.g. What does this symptom usually mean?',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.chat_bubble_outline),
                    ),
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isLoading
                          ? null
                          : () async {
                              final text = controller.text.trim();
                              if (text.isEmpty) return;
                              setSheetState(() => isLoading = true);
                              try {
                                final response = await ref
                                    .read(diagnosticSessionProvider.notifier)
                                    .getAIResponse(text);
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                  _showAIResponseModal(context, response);
                                }
                              } catch (e) {
                                if (sheetContext.mounted) {
                                  setSheetState(() => isLoading = false);
                                  ScaffoldMessenger.of(
                                    sheetContext,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text('Error: $e'),
                                      backgroundColor: AppTheme.errorRed,
                                    ),
                                  );
                                }
                              }
                            },
                      icon: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Icon(Icons.send),
                      label: Text(
                        isLoading ? 'Getting Response...' : 'Submit Question',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDB2777),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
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

  void _showTSBLinksSheet(BuildContext context) {
    // Hardcoded TSB links for now
    final tsbLinks = [
      {
        'title': 'Honda Civic Engine Rough Idle TSB',
        'number': 'TSB-2015-001',
        'url': 'https://example.com/tsb/2015-001',
      },
      {
        'title': 'MAF Sensor Circuit Performance Issues',
        'number': 'TSB-P0101-002',
        'url': 'https://example.com/tsb/p0101-002',
      },
      {
        'title': 'Fuel System Lean Condition Diagnosis',
        'number': 'TSB-P0171-003',
        'url': 'https://example.com/tsb/p0171-003',
      },
      {
        'title': 'Intake Manifold Gasket Leak Inspection',
        'number': 'TSB-2015-004',
        'url': 'https://example.com/tsb/2015-004',
      },
      {
        'title': 'Vacuum System Leak Detection Procedure',
        'number': 'TSB-2015-005',
        'url': 'https://example.com/tsb/2015-005',
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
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
                            content: Text('Opening: ${tsb['number']}'),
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
                              tsb['number']!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFDB2777),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tsb['title']!,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.link,
                                  size: 16,
                                  color: Color(0xFFDB2777),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    tsb['url']!,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFDB2777),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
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
  }

  void _showAIResponseModal(BuildContext context, String response) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFFDB2777)),
            SizedBox(width: 10),
            Text('AI Response'),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            response,
            style: const TextStyle(fontSize: 15, height: 1.5),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDB2777),
              foregroundColor: Colors.white,
            ),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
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
