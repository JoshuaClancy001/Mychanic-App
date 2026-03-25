import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/services/diagnostic_ai_provider.dart';
import 'package:mychanic/models/responses/follow_up_questions_response.dart';
import 'package:mychanic/utils/app_theme.dart';
import 'package:mychanic/utils/diagnostic_session_context_builder.dart';

/// Screen for collecting follow-up information before generating hypotheses
class FollowUpQuestionsScreen extends ConsumerStatefulWidget {
  final InitialQuestionsNode node;

  const FollowUpQuestionsScreen({super.key, required this.node});

  @override
  ConsumerState<FollowUpQuestionsScreen> createState() =>
      _FollowUpQuestionsScreenState();
}

class _FollowUpQuestionsScreenState
    extends ConsumerState<FollowUpQuestionsScreen> {
  late Future<FollowUpQuestionsResponse> _questionsFuture;
  final Map<String, String?> _answers = {};

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  void _loadQuestions() {
    final sessionState = ref.read(diagnosticSessionProvider);
    final aiService = DiagnosticAIProvider.getService();

    final request = DiagnosticSessionContextBuilder(sessionState)
        .buildFollowUpQuestionsRequest();
    _questionsFuture =
        aiService.generateFollowUpQuestionsFromRequest(request);
  }

  void _submitAnswers(List<FollowUpQuestion> questions) {
    // Check if all questions are answered
    if (questions.any((q) => _answers[q.answerKey] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer all three questions')),
      );
      return;
    }

    // Build the answers map from the dynamic questions
    final answersMap = <String, String>{};
    for (final question in questions) {
      answersMap[question.answerKey] = _answers[question.answerKey] ?? '';
    }

    // Submit the follow-up answers
    ref
        .read(diagnosticSessionProvider.notifier)
        .submitFollowUpAnswers(answers: answersMap);
  }

  void _skipQuestions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Skip Diagnostic Context?'),
        content: const Text(
          'Skipping these questions will result in less accurate diagnostic hypotheses. '
          'The system will have less information to work with when generating suggestions.\n\n'
          'Are you sure you want to continue without providing this information?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Go Back & Answer'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Continue with empty answers
              ref
                  .read(diagnosticSessionProvider.notifier)
                  .submitFollowUpAnswers(answers: {}); 
            },
            child: const Text(
              'Continue Without Answers',
              style: TextStyle(color: AppTheme.warningOrange),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FollowUpQuestionsResponse>(
      future: _questionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          final sessionState = ref.read(diagnosticSessionProvider);
          final vehicle = sessionState.vehicle;
          final vehicleLabel = vehicle != null
              ? '${vehicle.year} ${vehicle.make} ${vehicle.model}'
              : null;
          return Scaffold(
            body: Center(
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
                      child: const Icon(
                        Icons.quiz,
                        size: 36,
                        color: AppTheme.mychanicBlue,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Preparing Questions',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.charcoal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Generating targeted diagnostic questions based on your vehicle and reported symptoms...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.mediumGray,
                        height: 1.5,
                      ),
                    ),
                    if (vehicleLabel != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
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
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, size: 48, color: AppTheme.warningOrange),
                  const SizedBox(height: 16),
                  const Text('Failed to load diagnostic questions'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _loadQuestions();
                      });
                    },
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }

        final response = snapshot.data!;
        final questions = response.questions;
        final allAnswered = questions.every((q) => _answers[q.answerKey] != null);

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: AppTheme.mychanicBlue),
          child: Row(
            children: [
              const Icon(Icons.quiz, color: Colors.white, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Diagnostic Context',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Text(
                      'Answer 3 quick questions',
                      style: TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Content
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Render all questions dynamically
                ...questions.asMap().entries.map((entry) {
                  final index = entry.key + 1;
                  final question = entry.value;
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index < questions.length ? 24 : 0,
                    ),
                    child: _buildQuestion(
                      questionNum: index,
                      question: question,
                      selectedAnswer: _answers[question.answerKey],
                      onChanged: (value) {
                        setState(() {
                          _answers[question.answerKey] = value;
                        });
                      },
                    ),
                  );
                }).toList(),
                const SizedBox(height: 24),

                // Info box
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundGray,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.lightGray),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppTheme.mychanicBlue,
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Your answers will help tailor the diagnostic approach.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Button section
        Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Primary button - generate hypotheses
              ElevatedButton(
                onPressed: allAnswered ? () => _submitAnswers(questions) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: allAnswered
                      ? AppTheme.mychanicBlue
                      : AppTheme.lightGray,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  disabledForegroundColor: AppTheme.mediumGray,
                ),
                child: const Text(
                  'Generate Hypotheses',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 12),
              // Secondary button - skip
              OutlinedButton(
                onPressed: _skipQuestions,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: AppTheme.mediumGray),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Skip for Now',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.mediumGray,
                  ),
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

  Widget _buildQuestion({
    required int questionNum,
    required FollowUpQuestion question,
    required String? selectedAnswer,
    required Function(String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question $questionNum: ${question.question}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppTheme.charcoal,
          ),
        ),
        const SizedBox(height: 12),
        ...question.options.map((option) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              decoration: BoxDecoration(
                color: selectedAnswer == option
                    ? AppTheme.mychanicBlue.withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selectedAnswer == option
                      ? AppTheme.mychanicBlue
                      : AppTheme.lightGray,
                ),
              ),
              child: RadioListTile<String>(
                value: option,
                groupValue: selectedAnswer,
                onChanged: onChanged,
                title: Text(option),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                activeColor: AppTheme.mychanicBlue,
              ),
            ),
          );
        }).toList(),
      ],
    );
  }
}
