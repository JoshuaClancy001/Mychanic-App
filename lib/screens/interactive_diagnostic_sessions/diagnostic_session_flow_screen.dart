import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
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
              : null,
          actions: [
            IconButton(
              icon: const Icon(Icons.directions_car),
              tooltip: 'Vehicle Info',
              onPressed: () => _showVehicleInfoDialog(context, sessionState),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'question':
                    _showGeneralQuestionSheet(context, ref);
                    break;
                  case 'tsb':
                    _showTSBLinksSheet(context, ref);
                    break;
                  case 'tree':
                    context.push('/diagnostic-tree-view');
                    break;
                  case 'save':
                    _handleSaveSession(context, ref);
                    break;
                  case 'exit':
                    _handleExitSession(context, ref);
                    break;
                }
              },
              itemBuilder: (context) {
                final items = <PopupMenuEntry<String>>[
                  const PopupMenuItem(
                    value: 'question',
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 28,
                          color: Color(0xFFE91E63),
                        ),
                        SizedBox(width: 16),
                        Text('Ask a Question'),
                      ],
                    ),
                  ),
                ];

                // Only add TSB option if available
                if (sessionState.currentNode != null &&
                    sessionState.currentNode is! InitialQuestionsNode) {
                  items.add(
                    const PopupMenuItem(
                      value: 'tsb',
                      child: Row(
                        children: [
                          Icon(
                            Icons.library_books,
                            size: 28,
                            color: Color(0xFF4CAF50),
                          ),
                          SizedBox(width: 16),
                          Text('View TSBs'),
                        ],
                      ),
                    ),
                  );
                }

                items.addAll([
                  const PopupMenuItem(
                    value: 'tree',
                    child: Row(
                      children: [
                        Icon(
                          Icons.account_tree,
                          size: 28,
                          color: Color(0xFF2196F3),
                        ),
                        SizedBox(width: 16),
                        Text('View Tree'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'save',
                    child: Row(
                      children: [
                        Icon(Icons.save, size: 28, color: Color(0xFFFFC107)),
                        SizedBox(width: 16),
                        Text('Save & Exit'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'exit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.exit_to_app,
                          size: 28,
                          color: Color(0xFFF44336),
                        ),
                        SizedBox(width: 16),
                        Text('Exit Without Saving'),
                      ],
                    ),
                  ),
                ]);

                return items;
              },
            ),
          ],
        ),
        body: sessionState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : _buildCurrentNodeContent(context, ref, sessionState),
        bottomNavigationBar: _buildBottomInfo(context, sessionState),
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
    if (currentNode is HypothesisOptionsNode) {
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

  void _showVehicleInfoDialog(
    BuildContext context,
    DiagnosticSessionState sessionState,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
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
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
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

  void _showTSBLinksSheet(BuildContext context, WidgetRef ref) {
    final sessionState = ref.read(diagnosticSessionProvider);
    final tsbResponse = sessionState.tsbResponse;
    final tsbLinks = tsbResponse?.tsbs ?? [];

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
                                    tsb.url,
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
