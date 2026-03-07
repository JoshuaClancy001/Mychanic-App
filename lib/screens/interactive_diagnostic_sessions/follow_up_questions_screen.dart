import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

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
  // Controllers for the two follow-up questions
  late final TextEditingController _question1Controller;
  late final TextEditingController _question2Controller;

  @override
  void initState() {
    super.initState();
    _question1Controller = TextEditingController();
    _question2Controller = TextEditingController();

    // Add listeners to rebuild when text changes
    _question1Controller.addListener(() {
      setState(() {});
    });
    _question2Controller.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _question1Controller.dispose();
    _question2Controller.dispose();
    super.dispose();
  }

  void _submitAnswers() {
    final answer1 = _question1Controller.text.trim();
    final answer2 = _question2Controller.text.trim();

    if (answer1.isEmpty || answer2.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer both questions')),
      );
      return;
    }

    // Submit the follow-up answers
    ref
        .read(diagnosticSessionProvider.notifier)
        .submitFollowUpAnswers(
          answers: {
            'mechanic_observations': answer1,
            'available_tools': answer2,
          },
        );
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
                  .submitFollowUpAnswers(
                    answers: {
                      'mechanic_observations': '',
                      'available_tools': '',
                    },
                  );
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
    final answer1 = _question1Controller.text.trim();
    final answer2 = _question2Controller.text.trim();
    final bothAnswered = answer1.isNotEmpty && answer2.isNotEmpty;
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
                      'Share your observations and available tools',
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
                // Question 1
                const Text(
                  'Question 1: What Have You Already Observed or Checked?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Describe any preliminary checks you\'ve performed, observations you\'ve made, or components you\'ve already ruled out.',
                  style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _question1Controller,
                  minLines: 3,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText:
                        'e.g., Battery voltage is good, no leaks visible, starter works fine...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 24),

                // Question 2
                const Text(
                  'Question 2: What Diagnostic Equipment Do You Have Available?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'List the diagnostic tools and equipment you have available to help investigate this issue.',
                  style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _question2Controller,
                  minLines: 3,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText:
                        'e.g., Digital multimeter, OBD2 scanner, fuel pressure gauge...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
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
                          'Your observations and available tools will help tailor the diagnostic approach.',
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
                onPressed: bothAnswered ? _submitAnswers : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: bothAnswered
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
  }
}
