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
  final _customFindingsController = TextEditingController();
  bool _testStarted = false;

  @override
  void initState() {
    super.initState();
    _testStarted = widget.node.startedAt != null;

    // Add listeners to rebuild when custom findings text changes
    _customFindingsController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _customFindingsController.dispose();
    super.dispose();
  }

  Widget _buildSteps(String details) {
    final lines = details
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) return const SizedBox.shrink();

    // If there's only one line and it has no step numbering, show as paragraph
    if (lines.length == 1 && !RegExp(r'^\d+\.').hasMatch(lines[0])) {
      return Text(lines[0], style: const TextStyle(fontSize: 14, height: 1.5));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.asMap().entries.map((entry) {
        final line = entry.value;
        // Strip leading numbering ("1. ", "1) ", "Step 1: ", etc.) — we re-add it consistently
        final stepMatch = RegExp(r'^(?:step\s*)?\d+[.):\s]\s*(.*)', caseSensitive: false).firstMatch(line);
        final stepText = stepMatch != null ? stepMatch.group(1)! : line;
        final stepNumber = entry.key + 1;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(right: 10, top: 1),
                decoration: const BoxDecoration(
                  color: AppTheme.mychanicBlue,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$stepNumber',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  stepText,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _startTest() {
    setState(() {
      widget.node.startedAt = DateTime.now();
      _testStarted = true;
    });
  }

  void _recordResult(TestResult result) {
    ref
        .read(diagnosticSessionProvider.notifier)
        .recordTestResult(
          testNode: widget.node,
          selectedResultId: result.id,
          selectedText: result.text,
          interpretation: result.interpretation,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
  }

  void _submitCustomFindings() {
    if (_customFindingsController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your findings')),
      );
      return;
    }

    ref
        .read(diagnosticSessionProvider.notifier)
        .recordTestResult(
          testNode: widget.node,
          selectedResultId: 'custom',
          selectedText: _customFindingsController.text.trim(),
          interpretation: 'Custom finding submitted for analysis',
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = widget.node.completedAt != null;
    final hasCustomFindings = _customFindingsController.text.trim().isNotEmpty;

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
                        _buildSteps(widget.node.details),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Completed test — allow user to change their result
                if (isCompleted) ...[
                  const Divider(),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(Icons.redo, color: AppTheme.warningOrange),
                      SizedBox(width: 8),
                      Text(
                        'Choose a Different Result',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'If you selected the wrong result, pick a new one below:',
                    style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                  ),
                  const SizedBox(height: 16),
                  ...widget.node.possibleResults.map((result) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            // Reset completion so the provider re-runs analysis
                            widget.node.completedAt = null;
                            _recordResult(result);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.warningOrange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                result.text,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (result.interpretation != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  result.interpretation!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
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
                            'Record Findings',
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
                ],

                // Record results section (if started)
                if (_testStarted && !isCompleted) ...[
                  const Text(
                    'What Did You Find?',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Select the result that matches what you found:',
                    style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                  ),
                  const SizedBox(height: 16),

                  // Possible results as action buttons
                  ...widget.node.possibleResults.map((result) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => _recordResult(result),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                result.text,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (result.interpretation != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  result.interpretation!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),

                  // Divider
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Divider(),
                  ),

                  // Custom findings section
                  const Text(
                    'None of the Above?',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'If your findings don\'t match the options above, describe them here for analysis:',
                    style: TextStyle(fontSize: 14, color: AppTheme.mediumGray),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _customFindingsController,
                    decoration: const InputDecoration(
                      labelText: 'Your Findings',
                      hintText: 'Describe what you found during the test...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.edit),
                    ),
                    maxLines: 4,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: hasCustomFindings
                          ? _submitCustomFindings
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.warningOrange,
                        disabledBackgroundColor: AppTheme.lightGray,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send),
                          SizedBox(width: 8),
                          Text(
                            'Submit for Analysis',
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
              ],
            ),
          ),
        ),

        // Generate New Test Button
        if (!_testStarted && !isCompleted)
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
                        .requestNewTest(widget.node);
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
                        'Generate New Test',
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
}
