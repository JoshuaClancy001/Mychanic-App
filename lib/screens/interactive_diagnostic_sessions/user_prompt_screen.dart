import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Screen for displaying AI prompts and collecting user responses
class UserPromptScreen extends ConsumerStatefulWidget {
  final UserPromptNode node;

  const UserPromptScreen({super.key, required this.node});

  @override
  ConsumerState<UserPromptScreen> createState() => _UserPromptScreenState();
}

class _UserPromptScreenState extends ConsumerState<UserPromptScreen> {
  final _responseController = TextEditingController();

  @override
  void dispose() {
    _responseController.dispose();
    super.dispose();
  }

  void _submitResponse() {
    final response = _responseController.text.trim();
    if (response.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter a response')));
      return;
    }

    ref
        .read(diagnosticSessionProvider.notifier)
        .respondToPrompt(promptNode: widget.node, userResponse: response);
  }

  @override
  Widget build(BuildContext context) {
    final isFromTest = widget.node.context.source == PromptSource.test;

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isFromTest ? AppTheme.warningOrange : AppTheme.primaryColor,
          ),
          child: Row(
            children: [
              Icon(
                isFromTest ? Icons.build : Icons.question_answer,
                color: Colors.white,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isFromTest
                          ? 'Generate New Test'
                          : 'Additional Information Needed',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      isFromTest
                          ? 'Provide context for a new diagnostic test'
                          : 'Please provide more details',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.white70,
                      ),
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Context Card
                if (widget.node.context.currentHypothesis != null) ...[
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
                                'Current Context',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Investigating: ${widget.node.context.currentHypothesis}',
                            style: const TextStyle(fontSize: 14),
                          ),
                          if (widget.node.context.testsCompleted > 0)
                            Text(
                              'Tests completed: ${widget.node.context.testsCompleted}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.mediumGray,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Question
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(
                      color: AppTheme.primaryColor,
                      width: 2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.help_outline,
                          size: 48,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.node.promptText,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Previous observations
                if (widget.node.context.mechanicObservations != null &&
                    widget.node.context.mechanicObservations!.isNotEmpty) ...[
                  ExpansionTile(
                    title: const Text('Your Previous Observations'),
                    leading: const Icon(Icons.visibility),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: widget.node.context.mechanicObservations!
                              .map(
                                (obs) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: AppTheme.mediumGray,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(obs)),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],

                // Response input
                const Text(
                  'Your Response',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _responseController,
                  decoration: const InputDecoration(
                    hintText: 'Type your answer here...',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.edit),
                    helperText: 'Be as detailed as possible',
                  ),
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 24),

                // Submit button
                ElevatedButton(
                  onPressed: _submitResponse,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isFromTest
                        ? AppTheme.warningOrange
                        : AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(isFromTest ? Icons.build : Icons.send),
                      const SizedBox(width: 8),
                      Text(
                        isFromTest
                            ? 'Submit & Generate Test'
                            : 'Submit Response',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
