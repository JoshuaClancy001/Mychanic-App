import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Confirm diagnosis sub-screen — shown after user taps 'Confirm Diagnosis' on TestAnalysisResultScreen.
/// User chooses: Mark as Completed, Keep Testing, or New Hypotheses.
class DiagnosisRecommendationScreen extends ConsumerWidget {
  final TestResultNode testResultNode;
  final TestAnalysisResponse analysis;

  const DiagnosisRecommendationScreen({
    super.key,
    required this.testResultNode,
    required this.analysis,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.warningOrange.withOpacity(0.1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lightbulb,
                    color: AppTheme.warningOrange,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Confirm Diagnosis',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          analysis.reasoning,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Analysis info card
                Card(
                  color: AppTheme.backgroundGray,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.info_outline, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Analysis',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          analysis.nextStepSuggestion ??
                              'Ready to proceed with your chosen action.',
                          style: const TextStyle(fontSize: 14, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Decision options
                const Text(
                  'What would you like to do?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                // Option 1: Keep Testing
                _buildOptionButton(
                  context,
                  ref,
                  icon: Icons.science,
                  title: 'Keep Testing',
                  description:
                      'Generate another diagnostic test to confirm the hypothesis',
                  color: AppTheme.mychanicBlue,
                  onTap: () => ref
                      .read(diagnosticSessionProvider.notifier)
                      .generateTestFromAnalysis(),
                ),
                const SizedBox(height: 12),

                // Option 2: New Hypotheses
                _buildOptionButton(
                  context,
                  ref,
                  icon: Icons.swap_horiz,
                  title: 'New Hypotheses',
                  description:
                      'Explore different possible causes for the issue',
                  color: AppTheme.warningOrange,
                  onTap: () => ref
                      .read(diagnosticSessionProvider.notifier)
                      .generateHypothesesFromAnalysis(),
                ),
                const SizedBox(height: 12),

                // Option 3: Mark as Completed
                _buildOptionButton(
                  context,
                  ref,
                  icon: Icons.check_circle,
                  title: 'Mark as Completed',
                  description:
                      'Generate the final diagnosis and mark as confirmed',
                  color: AppTheme.successGreen,
                  onTap: () => ref
                      .read(diagnosticSessionProvider.notifier)
                      .generateAndConfirmDiagnosis(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton(
    BuildContext context,
    WidgetRef ref, {
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      color: color.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withOpacity(0.3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Center(child: Icon(icon, color: Colors.white, size: 28)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.mediumGray,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward, color: color, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
