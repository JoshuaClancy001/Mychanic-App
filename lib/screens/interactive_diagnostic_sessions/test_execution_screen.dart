import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Screen for displaying test instructions and recording results
class TestExecutionScreen extends ConsumerStatefulWidget {
  final TestNode node;

  const TestExecutionScreen({super.key, required this.node});

  @override
  ConsumerState<TestExecutionScreen> createState() =>
      _TestExecutionScreenState();
}

class _TestExecutionScreenState extends ConsumerState<TestExecutionScreen> {
  final _notesController = TextEditingController();
  final _requestController = TextEditingController();
  TestResult? _selectedResult;
  bool _testStarted = false;
  bool _isRequestingNewTest = false;

  @override
  void initState() {
    super.initState();
    _testStarted = widget.node.startedAt != null;
  }

  @override
  void dispose() {
    _notesController.dispose();
    _requestController.dispose();
    super.dispose();
  }

  void _startTest() {
    setState(() {
      widget.node.startedAt = DateTime.now();
      _testStarted = true;
    });
  }

  void _recordResult() {
    if (_selectedResult == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a test result')),
      );
      return;
    }

    ref
        .read(diagnosticSessionProvider.notifier)
        .recordTestResult(
          testNode: widget.node,
          selectedResultId: _selectedResult!.id,
          selectedText: _selectedResult!.text,
          interpretation: _selectedResult!.interpretation,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
  }

  void _skipTest() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Skip This Test?'),
        content: const Text(
          'Skipping tests may reduce diagnostic accuracy. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.node.skipped = true;
              widget.node.skipReason = 'User skipped';
              Navigator.pop(context);
              // For now, just mark as complete with no result
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Test skipped')));
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.warningOrange,
            ),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
  }

  void _requestDifferentTest() {
    if (_requestController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please explain what test you want')),
      );
      return;
    }

    setState(() => _isRequestingNewTest = true);

    ref
        .read(diagnosticSessionProvider.notifier)
        .generateAlternativeTest(
          currentTestNode: widget.node,
          userRequest: _requestController.text.trim(),
        )
        .then((_) {
          setState(() => _isRequestingNewTest = false);
          _requestController.clear();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Alternative test generated!')),
          );
        })
        .catchError((error) {
          setState(() => _isRequestingNewTest = false);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $error')));
        });
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = widget.node.completedAt != null;

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          color: AppTheme.warningOrange.withOpacity(0.1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.build,
                    color: AppTheme.warningOrange,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Diagnostic Test',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Estimated time: ${widget.node.estimatedTimeMinutes} minutes',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.mediumGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isCompleted)
                    const Icon(
                      Icons.check_circle,
                      color: AppTheme.successGreen,
                      size: 32,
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
                // Test instruction
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.assignment,
                              color: AppTheme.primaryColor,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Instructions',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.node.instruction,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.mychanicBlue,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          widget.node.details,
                          style: const TextStyle(fontSize: 14, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Tools required
                if (widget.node.toolsRequired.isNotEmpty) ...[
                  Card(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.construction,
                                color: AppTheme.primaryColor,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Tools Required',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...widget.node.toolsRequired.map(
                            (tool) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    tool,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Safety warnings
                if (widget.node.safetyWarnings.isNotEmpty) ...[
                  Card(
                    color: AppTheme.errorRed.withOpacity(0.1),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.warning, color: AppTheme.errorRed),
                              SizedBox(width: 8),
                              Text(
                                'Safety Warnings',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.errorRed,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...widget.node.safetyWarnings.map(
                            (warning) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.priority_high,
                                    size: 16,
                                    color: AppTheme.errorRed,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      warning,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppTheme.errorRed,
                                        fontWeight: FontWeight.w600,
                                      ),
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
                  const SizedBox(height: 16),
                ],

                // Start test button (if not started)
                if (!_testStarted && !isCompleted) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _startTest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(16),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.play_arrow),
                          SizedBox(width: 8),
                          Text(
                            'Start Test',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: _skipTest,
                      child: const Text('Skip This Test'),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Record results section (if started)
                if (_testStarted && !isCompleted) ...[
                  const Text(
                    'Record Your Results',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'What did you find?',
                    style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                  ),
                  const SizedBox(height: 16),

                  // Possible results
                  ...widget.node.possibleResults.map((result) {
                    final isSelected = _selectedResult?.id == result.id;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      color: isSelected
                          ? AppTheme.techBlue.withOpacity(0.1)
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: isSelected
                              ? AppTheme.techBlue
                              : AppTheme.lightGray,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          setState(() {
                            _selectedResult = result;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: isSelected
                                    ? AppTheme.primaryColor
                                    : AppTheme.mediumGray,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      result.text,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                    if (result.interpretation != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        result.interpretation!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.mediumGray,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),

                  // Additional notes
                  TextField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Additional Notes (Optional)',
                      hintText: 'Any additional observations...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),

                  // Record button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _selectedResult != null ? _recordResult : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(16),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.save),
                          SizedBox(width: 8),
                          Text(
                            'Record Result',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Request different test input
                if (_testStarted && !isCompleted) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  const Text(
                    '🔄 This test doesn\'t seem right?',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _requestController,
                    decoration: const InputDecoration(
                      hintText: 'Explain what you want to test instead...',
                      hintStyle: TextStyle(fontSize: 14),
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.all(12),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isRequestingNewTest
                          ? null
                          : _requestDifferentTest,
                      icon: _isRequestingNewTest
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.autorenew),
                      label: Text(
                        _isRequestingNewTest
                            ? 'Generating...'
                            : 'Generate Different Test',
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
