import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Screen for displaying and selecting diagnostic hypotheses
class HypothesisSelectionScreen extends ConsumerStatefulWidget {
  final HypothesisOptionsNode node;

  const HypothesisSelectionScreen({super.key, required this.node});

  @override
  ConsumerState<HypothesisSelectionScreen> createState() =>
      _HypothesisSelectionScreenState();
}

class _HypothesisSelectionScreenState
    extends ConsumerState<HypothesisSelectionScreen> {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(
                color: AppTheme.primaryColor.withOpacity(0.2),
                width: 2,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.lightbulb,
                      color: AppTheme.primaryColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Possible Causes',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          _getSourceLabel(widget.node.source),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Based on the car, symptoms, and diagnostic codes, here are the most likely causes:',
                style: TextStyle(fontSize: 14, color: Colors.black87),
              ),
            ],
          ),
        ),

        // Hypotheses List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: widget.node.options.length,
            itemBuilder: (context, index) {
              final hypothesis = widget.node.options[index];
              return _HypothesisCard(
                hypothesis: hypothesis,
                onSelect: () {
                  ref
                      .read(diagnosticSessionProvider.notifier)
                      .selectHypothesis(hypothesis, widget.node);
                },
              );
            },
          ),
        ),

        // Generate New Options Button
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  ref
                      .read(diagnosticSessionProvider.notifier)
                      .requestMoreHypotheses(widget.node);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_circle_outline),
                    SizedBox(width: 8),
                    Text(
                      'Generate New Options',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _getSourceLabel(HypothesisSource source) {
    switch (source) {
      case HypothesisSource.aiInitial:
        return 'AI-Generated Initial Assessment';
      case HypothesisSource.aiPivot:
        return 'Alternative Hypotheses (Pivoted)';
      case HypothesisSource.userPromptResponse:
        return 'Based on Your Response';
    }
  }
}

class _HypothesisCard extends StatelessWidget {
  final Hypothesis hypothesis;
  final VoidCallback onSelect;

  const _HypothesisCard({required this.hypothesis, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _getConfidenceColor(hypothesis.confidence),
          width: 2,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with confidence
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      hypothesis.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ConfidenceBadge(confidence: hypothesis.confidence),
                ],
              ),
              const SizedBox(height: 12),

              // Reasoning
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundGray,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.psychology,
                      size: 20,
                      color: AppTheme.mediumGray,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hypothesis.reasoning,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Info chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(
                    icon: Icons.access_time,
                    label: '${hypothesis.estimatedTimeMinutes} min',
                    color: AppTheme.primaryColor,
                  ),
                  _InfoChip(
                    icon: _getDifficultyIcon(hypothesis.difficulty),
                    label: _getDifficultyLabel(hypothesis.difficulty),
                    color: _getDifficultyColor(hypothesis.difficulty),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Select button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onSelect,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_forward),
                      SizedBox(width: 8),
                      Text(
                        'Investigate This',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getConfidenceColor(int confidence) {
    if (confidence >= 70) return AppTheme.successGreen;
    if (confidence >= 50) return AppTheme.warningOrange;
    return AppTheme.mediumGray;
  }

  IconData _getDifficultyIcon(DifficultyLevel difficulty) {
    switch (difficulty) {
      case DifficultyLevel.easy:
        return Icons.sentiment_satisfied;
      case DifficultyLevel.moderate:
        return Icons.sentiment_neutral;
      case DifficultyLevel.complex:
        return Icons.sentiment_dissatisfied;
    }
  }

  String _getDifficultyLabel(DifficultyLevel difficulty) {
    switch (difficulty) {
      case DifficultyLevel.easy:
        return 'Easy';
      case DifficultyLevel.moderate:
        return 'Moderate';
      case DifficultyLevel.complex:
        return 'Complex';
    }
  }

  Color _getDifficultyColor(DifficultyLevel difficulty) {
    switch (difficulty) {
      case DifficultyLevel.easy:
        return AppTheme.successGreen;
      case DifficultyLevel.moderate:
        return AppTheme.warningOrange;
      case DifficultyLevel.complex:
        return AppTheme.errorRed;
    }
  }
}

class _ConfidenceBadge extends StatelessWidget {
  final int confidence;

  const _ConfidenceBadge({required this.confidence});

  @override
  Widget build(BuildContext context) {
    final color = _getColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.speed, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            '$confidence%',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Color _getColor() {
    if (confidence >= 70) return AppTheme.successGreen;
    if (confidence >= 50) return AppTheme.warningOrange;
    return AppTheme.mediumGray;
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
