import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/diagnostic_step.dart';
import 'package:mychanic/models/chat_message.dart';
import 'package:mychanic/models/step_rating.dart';
import 'package:mychanic/models/session_completion_data.dart';
import 'package:mychanic/screens/session_completion_screen.dart';
import 'package:mychanic/widgets/diagnostic_step_rating_widget.dart';
import 'package:mychanic/widgets/conversation_analytics_widget.dart';
import 'package:mychanic/widgets/issue_resolution_widget.dart';
import 'package:mychanic/widgets/session_notes_widget.dart';
import 'package:mychanic/widgets/share_session_widget.dart';

void main() {
  group('Step 7: Session Completion Tests', () {
    // Test data setup
    final testSessionId = 'test-session-123';
    
    final testSteps = [
      DiagnosticStep(
        id: 'step1',
        index: 0,
        title: 'Check Vacuum Leaks',
        description: 'Inspect all vacuum hoses and connections',
        tools: ['Flashlight', 'Soap solution'],
        expectedResult: 'No hissing sounds or bubbles',
        createdAt: DateTime.now(),
      ),
      DiagnosticStep(
        id: 'step2',
        index: 1,
        title: 'Test MAF Sensor',
        description: 'Clean and test the Mass Air Flow sensor',
        tools: ['MAF cleaner', 'Multimeter'],
        expectedResult: 'Sensor reads within spec',
        createdAt: DateTime.now(),
      ),
    ];

    final testConversation = [
      ChatMessage.user(content: 'What should I check first?'),
      ChatMessage.ai(content: 'Let me analyze your vehicle and codes...'),
      ChatMessage.user(content: 'Why start with vacuum leaks?'),
      ChatMessage.ai(content: 'Vacuum leaks are the most common cause of P0171...'),
    ];

    final testAnalytics = {
      'message_count': 4,
      'user_messages': 2,
      'ai_messages': 2,
      'session_duration': 15,
      'total_tokens': 1250,
      'average_response_time': 800,
    };

    Widget createTestWidget({
      required List<DiagnosticStep> steps,
      required List<ChatMessage> conversation,
      Map<String, dynamic>? analytics,
    }) {
      return ProviderScope(
        child: MaterialApp(
          home: SessionCompletionScreen(
            sessionId: testSessionId,
            conversation: conversation,
            diagnosticSteps: steps,
            conversationAnalytics: analytics,
          ),
        ),
      );
    }

    group('Session Completion Screen Tests', () {
      testWidgets('should display session completion screen with all sections', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        // Wait for the widget to settle
        await tester.pumpAndSettle();

        // Check for main screen elements
        expect(find.text('Session Complete'), findsOneWidget);
        expect(find.text('Great work!'), findsOneWidget);
        expect(find.text('DIAGNOSTIC STEP RATINGS'), findsOneWidget);
        expect(find.text('CONVERSATION SUMMARY'), findsOneWidget);
        expect(find.text('ISSUE RESOLUTION'), findsOneWidget);
        expect(find.text('OVERALL SESSION NOTES'), findsOneWidget);
        expect(find.text('SHARE SESSION'), findsOneWidget);
      });

      testWidgets('should display all diagnostic steps for rating', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Check that all diagnostic steps are shown
        expect(find.text('STEP 0: Check Vacuum Leaks'), findsOneWidget);
        expect(find.text('STEP 1: Test MAF Sensor'), findsOneWidget);
        
        // Check for rating buttons
        expect(find.text('👍 Good'), findsAtLeastNWidgets(2));
        expect(find.text('👎 Bad'), findsAtLeastNWidgets(2));
      });

      testWidgets('should allow rating steps and adding notes', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Find and tap the first "Good" rating button
        final goodButtons = find.text('👍 Good');
        await tester.tap(goodButtons.first);
        await tester.pumpAndSettle();

        // The step should expand to show notes field after rating
        expect(find.text('Notes & Observations'), findsAtLeastNWidgets(1));
        
        // Add notes to the first step
        final notesField = find.widgetWithText(TextField, 'Parts needed, observations, issues found...');
        await tester.enterText(notesField.first, 'Found loose vacuum hose on intake manifold');
        await tester.pumpAndSettle();
      });

      testWidgets('should show conversation analytics correctly', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Check analytics display
        expect(find.text('4'), findsOneWidget); // message count
        expect(find.text('15 minutes'), findsOneWidget); // session duration
        expect(find.text('2 questions asked'), findsOneWidget); // user messages
      });

      testWidgets('should allow issue resolution selection', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Check issue resolution options (emojis and text are combined)
        expect(find.textContaining('Yes, issue resolved'), findsOneWidget);
        expect(find.textContaining('Still investigating'), findsOneWidget);
        expect(find.textContaining('No, issue persists'), findsOneWidget);

        // Scroll to the issue resolution section first
        await tester.scrollUntilVisible(
          find.textContaining('Yes, issue resolved'),
          500.0,
          scrollable: find.byType(Scrollable).first,
        );

        // Select "Yes, issue resolved" by tapping on the containing widget
        await tester.tap(find.textContaining('Yes, issue resolved'), warnIfMissed: false);
        await tester.pumpAndSettle();

        // The option should be selected (visual feedback tested in widget tests)
      });

      testWidgets('should allow adding overall session notes', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Find the overall notes text field
        final notesField = find.widgetWithText(TextField, 'Example: P0171 code cleared after vacuum hose replacement. Customer satisfied. Recommended routine maintenance check in 6 months.');
        expect(notesField, findsOneWidget);

        // Add overall notes
        await tester.enterText(notesField, 'P0171 code resolved. Customer happy. Follow-up in 6 months.');
        await tester.pumpAndSettle();
      });

      testWidgets('should show action buttons and handle navigation', (tester) async {
        await tester.pumpWidget(createTestWidget(
          steps: testSteps,
          conversation: testConversation,
          analytics: testAnalytics,
        ));

        await tester.pumpAndSettle();

        // Scroll to bottom to see action buttons
        await tester.scrollUntilVisible(
          find.text('New Diagnosis'),
          500.0,
          scrollable: find.byType(Scrollable).first,
        );

        // Check for action buttons
        expect(find.text('New Diagnosis'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);

        // Just verify buttons exist - navigation testing would need GoRouter context
        // In integration tests, the full navigation context would be available
      });
    });

    group('Step Rating Widget Tests', () {
      testWidgets('should display step information correctly', (tester) async {
        final testStep = testSteps.first;
        
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DiagnosticStepRatingWidget(
                step: testStep,
                currentRating: null,
                onRatingChanged: (stepId, isGood) {},
                onNotesChanged: (stepId, notes) {},
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check step information display
        expect(find.text('STEP 0: Check Vacuum Leaks'), findsOneWidget);
        expect(find.text('Inspect all vacuum hoses and connections'), findsOneWidget);
        expect(find.text('👍 Good'), findsOneWidget);
        expect(find.text('👎 Bad'), findsOneWidget);
      });

      testWidgets('should handle rating selection', (tester) async {
        String? ratedStepId;
        bool? ratedAsGood;
        
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DiagnosticStepRatingWidget(
                step: testSteps.first,
                currentRating: null,
                onRatingChanged: (stepId, isGood) {
                  ratedStepId = stepId;
                  ratedAsGood = isGood;
                },
                onNotesChanged: (stepId, notes) {},
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Tap the "Good" rating
        await tester.tap(find.text('👍 Good'));
        await tester.pumpAndSettle();

        // Verify callback was called
        expect(ratedStepId, equals('step1'));
        expect(ratedAsGood, isTrue);
      });
    });

    group('Conversation Analytics Widget Tests', () {
      testWidgets('should display analytics correctly', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConversationAnalyticsWidget(analytics: testAnalytics),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check analytics display
        expect(find.text('CONVERSATION SUMMARY'), findsOneWidget);
        expect(find.text('4'), findsOneWidget); // message count
        expect(find.text('15 minutes'), findsOneWidget); // duration
        expect(find.text('2 questions asked'), findsOneWidget); // user messages
      });

      testWidgets('should handle empty analytics gracefully', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConversationAnalyticsWidget(analytics: {}),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Should not crash and show default values
        expect(find.text('0'), findsAtLeastNWidgets(1));
      });
    });

    group('Issue Resolution Widget Tests', () {
      testWidgets('should display resolution options', (tester) async {
        IssueResolutionStatus selectedStatus = IssueResolutionStatus.unknown;
        
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: IssueResolutionWidget(
                currentStatus: selectedStatus,
                onChanged: (status) {
                  selectedStatus = status;
                },
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check all resolution options are present
        expect(find.textContaining('Yes, issue resolved'), findsOneWidget);
        expect(find.textContaining('Still investigating'), findsOneWidget);
        expect(find.textContaining('No, issue persists'), findsOneWidget);
      });

      testWidgets('should handle selection changes', (tester) async {
        IssueResolutionStatus selectedStatus = IssueResolutionStatus.unknown;
        
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return MaterialApp(
                home: Scaffold(
                  body: IssueResolutionWidget(
                    currentStatus: selectedStatus,
                    onChanged: (status) {
                      setState(() {
                        selectedStatus = status;
                      });
                    },
                  ),
                ),
              );
            },
          ),
        );

        await tester.pumpAndSettle();

        // Select "Yes, issue resolved"
        await tester.tap(find.textContaining('Yes, issue resolved'), warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(selectedStatus, equals(IssueResolutionStatus.resolved));
      });
    });

    group('Session Notes Widget Tests', () {
      testWidgets('should allow adding and editing notes', (tester) async {
        String capturedNotes = '';
        
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SessionNotesWidget(
                initialNotes: '',
                onNotesChanged: (notes) {
                  capturedNotes = notes;
                },
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Find the notes text field and add content
        final notesField = find.byType(TextField);
        await tester.enterText(notesField, 'Test session notes');
        await tester.pumpAndSettle();

        expect(capturedNotes, equals('Test session notes'));
      });

      testWidgets('should show suggestion chips', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SessionNotesWidget(
                initialNotes: '',
                onNotesChanged: (notes) {},
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check for suggestion chips
        expect(find.text('+ Code resolution'), findsOneWidget);
        expect(find.text('+ Parts replaced'), findsOneWidget);
        expect(find.text('+ Customer notes'), findsOneWidget);
      });
    });

    group('Share Session Widget Tests', () {
      testWidgets('should display share options', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ShareSessionWidget(sessionId: testSessionId),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Check share options
        expect(find.text('SHARE SESSION'), findsOneWidget);
        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Email Report'), findsOneWidget);
        expect(find.text('Session ID'), findsOneWidget);
      });
    });

    group('Data Model Tests', () {
      test('StepRating should create and update correctly', () {
        final rating = StepRating(stepId: 'test-step');
        
        expect(rating.stepId, equals('test-step'));
        expect(rating.isGoodSuggestion, isNull);
        expect(rating.isRated, isFalse);
        expect(rating.hasNotes, isFalse);

        final updatedRating = rating.copyWith(
          isGoodSuggestion: true,
          notes: 'Test notes',
          ratedAt: DateTime.now(),
        );

        expect(updatedRating.isRated, isTrue);
        expect(updatedRating.hasNotes, isTrue);
        expect(updatedRating.isGoodSuggestion, isTrue);
      });

      test('SessionCompletionData should manage step ratings', () {
        final completionData = SessionCompletionData(
          sessionId: 'test-session',
          stepRatings: [],
          conversationAnalytics: {},
          completedAt: DateTime.now(),
        );

        expect(completionData.hasAnyStepRatings, isFalse);
        expect(completionData.ratedStepsCount, equals(0));

        final rating = StepRating(stepId: 'step1', isGoodSuggestion: true);
        final updatedData = completionData.updateStepRating(rating);

        expect(updatedData.hasAnyStepRatings, isTrue);
        expect(updatedData.goodRatingsCount, equals(1));
        expect(updatedData.averageRatingScore, equals(1.0));
      });

      test('IssueResolutionStatus should have correct display names', () {
        expect(IssueResolutionStatus.resolved.displayName, equals('Yes, issue resolved'));
        expect(IssueResolutionStatus.stillInvestigating.displayName, equals('Still investigating'));
        expect(IssueResolutionStatus.notResolved.displayName, equals('No, issue persists'));
        
        expect(IssueResolutionStatus.resolved.emoji, equals('✅'));
        expect(IssueResolutionStatus.stillInvestigating.emoji, equals('❓'));
        expect(IssueResolutionStatus.notResolved.emoji, equals('❌'));
      });
    });
  });
}
