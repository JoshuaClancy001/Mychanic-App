import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/services/diagnostic_ai_service.dart';
import 'package:mychanic/models/requests/tsb_request.dart';
import 'package:mychanic/models/responses/tsb_response.dart';
import 'package:mychanic/models/requests/initial_hypotheses_request.dart';
import 'package:mychanic/models/responses/initial_hypotheses_response.dart';
import 'package:mychanic/models/requests/generate_test_request.dart';
import 'package:mychanic/models/responses/generate_test_response.dart';
import 'package:mychanic/models/requests/ai_general_question_request.dart';
import 'package:mychanic/models/responses/ai_general_question_response.dart';
import 'package:mychanic/models/requests/test_analysis_request.dart';
import 'package:mychanic/models/responses/test_analysis_response.dart';
import 'package:mychanic/models/requests/follow_up_questions_request.dart';
import 'package:mychanic/models/responses/follow_up_questions_response.dart';
import 'package:mychanic/models/requests/generate_hypothesis_request.dart';
import 'package:mychanic/models/responses/generate_hypothesis_response.dart';
import 'package:mychanic/models/requests/generate_pivot_hypothesis_request.dart';
import 'package:mychanic/models/responses/generate_pivot_hypothesis_response.dart';
import 'package:mychanic/models/requests/generate_pivot_test_request.dart';
import 'package:mychanic/models/responses/generate_pivot_test_response.dart';
import 'package:mychanic/models/requests/generate_diagnosis_request.dart';
import 'package:mychanic/models/responses/generate_diagnosis_response.dart';
import 'package:uuid/uuid.dart';

/// Mock implementation of DiagnosticAIService for testing without AI API calls
///
/// TREE NAVIGATION/REDIRECT FEATURE:
/// Users can redirect/jump to any node in the decision tree at any time during diagnosis.
/// This is useful when:
/// - User wants to revisit a previous test or hypothesis
/// - User realizes they selected the wrong path and wants to backtrack
/// - User wants to explore multiple paths in parallel
/// - User needs to verify information from an earlier node
///
/// Access via navigation icon in the app bar (compass/navigation icon).
///
/// USER INPUT REDIRECT FEATURE:
/// Users can add their own observations or questions at ANY TIME during diagnosis.
/// A floating action button "Add Input" is always visible at the bottom right.
/// When clicked, users can:
/// - Describe symptoms they're observing (e.g., "I smell burning oil")
/// - Ask to investigate specific components (e.g., "I want to check fuel pressure")
/// - Report new findings (e.g., "I found a loose wire")
/// - Request specific tests (e.g., "Can we test the alternator?")
///
/// The system will:
/// 1. Create a new branch from the current node
/// 2. Generate relevant options based on the user's input
/// 3. Present those options for the user to choose from
/// 4. Continue the diagnostic flow from there
///
/// This allows users to:
/// - Take control when they have specific knowledge or observations
/// - Redirect the diagnostic path based on real-time findings
/// - Add context that the AI might not have considered
/// - Follow their mechanic intuition while still getting AI assistance
class MockDiagnosticAIService implements DiagnosticAIService {
  final _uuid = const Uuid();

  // Simulate API delay
  Future<void> _simulateDelay() async {
    await Future.delayed(const Duration(milliseconds: 800));
  }

  @override
  Future<String> getGeneralResponse({
    required String sessionId,
    required String userQuestion,
    required String context,
  }) async {
    // Delegate to new method and extract answer
    final request = AIGeneralQuestionRequest(
      userQuestion: userQuestion,
      diagnosticContext: context,
      model: 'gpt-4',
    );
    final response = await generateAIGeneralQuestionAnswerFromRequest(request);
    return response.answer;
  }

  @override
  Future<FollowUpQuestionsResponse> generateFollowUpQuestionsFromRequest(
    FollowUpQuestionsRequest request,
  ) async {
    await _simulateDelay();

    // Return hardcoded follow-up questions for rough idle diagnosis
    final questions = [
      FollowUpQuestion(
        question: 'When does the rough idle occur?',
        options: ['Only when cold', 'Only when warm', 'All the time'],
        answerKey: 'rough_idle_when',
      ),
      FollowUpQuestion(
        question: 'Any unusual smells from exhaust?',
        options: ['Rotten eggs (sulfur)', 'Fuel smell', 'No unusual smell'],
        answerKey: 'exhaust_smell',
      ),
      FollowUpQuestion(
        question: 'How long has check engine light been on?',
        options: ['Less than 1 week', '1-2 weeks', 'More than 2 weeks'],
        answerKey: 'check_engine_light_duration',
      ),
    ];

    return FollowUpQuestionsResponse(
      rawContent: 'Mock follow-up questions for diagnostic context',
      questions: questions,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<GenerateHypothesisResponse> generateHypothesisFromRequest(
    GenerateHypothesisRequest request,
  ) async {
    await _simulateDelay();

    // Return hardcoded hypotheses based on vehicle and symptoms
    final hypotheses = [
      Hypothesis(
        id: _uuid.v4(),
        name: 'Faulty MAF Sensor',
        confidence: 92,
        reasoning:
            'P0101 code directly indicates Mass Air Flow sensor issues. Rough idle and poor fuel economy are classic MAF symptoms.',
        estimatedTimeMinutes: 30,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Vacuum Leak',
        confidence: 78,
        reasoning:
            'Rough idle with potential fuel trim issues suggests unmetered air entering engine. Check vacuum lines and intake gaskets.',
        estimatedTimeMinutes: 45,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Dirty Fuel Injectors',
        confidence: 65,
        reasoning:
            'Poor fuel atomization from clogged injectors causes rough idle. Chemical cleaning or replacement may be needed.',
        estimatedTimeMinutes: 60,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Spark Plug or Ignition Coil Issue',
        confidence: 58,
        reasoning:
            'Misfires from worn plugs or faulty coils produce rough idle. Check plug condition and coil pack resistance.',
        estimatedTimeMinutes: 20,
        difficulty: DifficultyLevel.easy,
      ),
    ];

    return GenerateHypothesisResponse(
      rawContent: 'Mock generated hypotheses for diagnosis',
      hypotheses: hypotheses,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<GenerateTestResponse> generateTestFromRequest(
    GenerateTestRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    await _simulateDelay();

    // Generate hardcoded test based on hypothesis name
    final testId = _uuid.v4();
    final hypothesisName = request.selectedHypothesis.name.toLowerCase();

    late TestNode testNode;
    if (hypothesisName.contains('maf') ||
        hypothesisName.contains('mass airflow')) {
      testNode = TestNode(
        id: testId,
        sessionId: sessionId,
        parentId: parentId,
        instruction: 'Inspect MAF Sensor and Wiring',
        details:
            '1. Locate MAF sensor between air filter and throttle body\n'
            '2. Disconnect electrical connector\n'
            '3. Inspect sensor element for dirt, oil contamination, or damage\n'
            '4. Check wiring harness for damage, corrosion, or loose connections\n'
            '5. Reconnect and check for proper seating',
        toolsRequired: ['Flashlight', 'Basic hand tools'],
        safetyWarnings: [
          'Ensure engine is cool before touching components',
          'Disconnect negative battery terminal first',
        ],
        possibleResults: [
          TestResult(
            id: _uuid.v4(),
            text: 'Wiring connections are loose or corroded',
            interpretation:
                'Clean connections and ensure proper contact. More testing needed to confirm.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'MAF sensor and wiring appear normal',
            interpretation:
                'May indicate electrical/software issue. Check other systems.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'MAF sensor is dirty or contaminated',
            interpretation:
                'Visual confirmation of contamination. Replace MAF sensor immediately.',
          ),
        ],
        estimatedTimeMinutes: 15,
        createdAt: DateTime.now(),
      );
    } else if (hypothesisName.contains('vacuum')) {
      testNode = TestNode(
        id: testId,
        sessionId: sessionId,
        parentId: parentId,
        instruction: 'Check for Vacuum Leaks',
        details:
            '1. Start engine and listen for hissing sounds\n'
            '2. Visually inspect vacuum hoses for cracks or splits\n'
            '3. Check intake manifold gasket for leaks (look for oil seepage)\n'
            '4. Apply soapy water to suspected leak areas while engine runs\n'
            '5. Bubbles indicate a leak location',
        toolsRequired: ['Spray bottle', 'Soap', 'Flashlight'],
        safetyWarnings: [
          'Keep hands and loose clothing away from moving engine parts',
          'Ensure proper ventilation',
        ],
        possibleResults: [
          TestResult(
            id: _uuid.v4(),
            text: 'Hissing sound detected but source unclear',
            interpretation:
                'Partial leak found. Need to identify exact location before repair.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'No visible leaks detected',
            interpretation:
                'Vacuum system appears sealed. Investigate other causes.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Significant vacuum leak found at intake manifold',
            interpretation:
                'Confirmed major leak. Gasket replacement needed immediately.',
          ),
        ],
        estimatedTimeMinutes: 20,
        createdAt: DateTime.now(),
      );
    } else {
      testNode = TestNode(
        id: testId,
        sessionId: sessionId,
        parentId: parentId,
        instruction: 'Perform Visual and Physical Inspection',
        details:
            '1. Inspect component for obvious damage or wear\n'
            '2. Check connections and mounting\n'
            '3. Test operation if applicable\n'
            '4. Document findings with photos if possible\n'
            '5. Note any unusual wear patterns or anomalies',
        toolsRequired: ['Flashlight', 'Multimeter (optional)'],
        safetyWarnings: [
          'Ensure engine is off before starting inspection',
          'Allow engine to cool if recently running',
        ],
        possibleResults: [
          TestResult(
            id: _uuid.v4(),
            text: 'Connections are loose or corroded',
            interpretation:
                'Clean and tighten connections. Verify with additional testing.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Component appears normal',
            interpretation: 'Issue may be elsewhere. Check other systems.',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Component is visibly damaged and needs replacement',
            interpretation:
                'Physical damage confirmed. Order replacement part and complete repair.',
          ),
        ],
        estimatedTimeMinutes: 15,
        createdAt: DateTime.now(),
      );
    }

    return GenerateTestResponse(
      rawContent: testNode.instruction,
      generatedAt: DateTime.now(),
      test: testNode,
    );
  }

  @override
  Future<TSBResponse> getTechnicalServiceBulletinsFromRequest(
    TSBRequest request,
  ) async {
    await _simulateDelay();

    // Generate hardcoded TSBs inline in the mock service
    final hardcodedTSBs = [
      TechnicalServiceBulletin(
        title: 'Honda Civic Engine Rough Idle TSB',
        number: 'TSB-2015-001',
        url: 'https://example.com/tsb/2015-001',
      ),
      TechnicalServiceBulletin(
        title: 'MAF Sensor Circuit Performance Issues',
        number: 'TSB-P0101-002',
        url: 'https://example.com/tsb/p0101-002',
      ),
      TechnicalServiceBulletin(
        title: 'Fuel System Lean Condition Diagnosis',
        number: 'TSB-P0171-003',
        url: 'https://example.com/tsb/p0171-003',
      ),
      TechnicalServiceBulletin(
        title: 'Intake Manifold Gasket Leak Inspection',
        number: 'TSB-2015-004',
        url: 'https://example.com/tsb/2015-004',
      ),
      TechnicalServiceBulletin(
        title: 'Vacuum System Leak Detection Procedure',
        number: 'TSB-2015-005',
        url: 'https://example.com/tsb/2015-005',
      ),
    ];

    return TSBResponse(
      rawContent: 'Mock TSB data - using hardcoded bulletins',
      tsbs: hardcodedTSBs,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<InitialHypothesesResponse> generateInitialHypothesesFromRequest(
    InitialHypothesesRequest request,
  ) async {
    await _simulateDelay();

    // Generate hardcoded hypotheses for mock service
    final hypotheses = [
      Hypothesis(
        id: _uuid.v4(),
        name: 'Faulty Mass Airflow Sensor',
        confidence: 75,
        reasoning:
            'P0101 code indicates MAF sensor circuit range/performance issue. '
            'Symptoms of rough idle and poor acceleration align with MAF failure.',
        estimatedTimeMinutes: 30,
        difficulty: DifficultyLevel.easy,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Vacuum Leak in Intake System',
        confidence: 65,
        reasoning:
            'Rough idle and lean codes can indicate unmetered air entering engine. '
            'Check for cracked hoses or intake manifold gasket leak.',
        estimatedTimeMinutes: 45,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Dirty Throttle Body',
        confidence: 50,
        reasoning:
            'Carbon buildup on throttle body can cause idle issues and trigger MAF codes. '
            'Less likely but worth checking if other tests are negative.',
        estimatedTimeMinutes: 20,
        difficulty: DifficultyLevel.easy,
      ),
    ];

    // Return as response (no factory - pure data container)
    return InitialHypothesesResponse(
      rawContent: request.userPrompt,
      hypotheses: hypotheses,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<AIGeneralQuestionResponse> generateAIGeneralQuestionAnswerFromRequest(
    AIGeneralQuestionRequest request,
  ) async {
    await _simulateDelay();

    // Generate hardcoded responses based on question keywords
    final lowerQuestion = request.userQuestion.toLowerCase();
    late String answer;

    if (lowerQuestion.contains('symptom')) {
      answer =
          'Symptoms are often the first indication of a vehicle malfunction. Common symptoms include check engine light, unusual noises, performance issues, or warning lights. Each symptom can be associated with multiple causes, which is why systematic testing is important.';
    } else if (lowerQuestion.contains('test') ||
        lowerQuestion.contains('procedure')) {
      answer =
          'Tests are designed to gather specific data about vehicle systems. Each test follows a defined procedure with safety precautions. Results should be interpreted against manufacturer specifications. Always use appropriate tools and follow safety guidelines.';
    } else if (lowerQuestion.contains('hypothesis') ||
        lowerQuestion.contains('cause')) {
      answer =
          'A hypothesis is an educated guess about what might be causing the vehicle\'s symptoms based on available evidence. Multiple hypotheses should be considered and tested systematically to identify the actual root cause.';
    } else if (lowerQuestion.contains('dtc') ||
        lowerQuestion.contains('code')) {
      answer =
          'Diagnostic Trouble Codes (DTCs) are alphanumeric codes generated by the vehicle\'s onboard diagnostic system when a component falls outside acceptable parameters. P codes relate to powertrain, B codes to body systems, C codes to chassis, and U codes to network/communication. The specific code number points to more detailed information.';
    } else if (lowerQuestion.contains('safe')) {
      answer =
          'Safety should always be your priority. Use appropriate protective equipment, follow manufacturer procedures, disconnect battery when needed, support vehicle properly with jack stands, and maintain awareness of moving parts and fluid pressures. Never work alone on complex repairs.';
    } else {
      answer =
          'Based on your question about "${request.userQuestion}": In the context of ${request.diagnosticContext}, continue following the diagnostic procedure. Each test result helps narrow down the possible causes. Document your findings and proceed systematically through the diagnostic tree.';
    }

    return AIGeneralQuestionResponse(
      answer: answer,
      rawContent: answer,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<TestAnalysisResponse> generateTestAnalysisFromRequest(
    TestAnalysisRequest request,
  ) async {
    await _simulateDelay();

    late TestAnalysisDecision decision;
    late String reasoning;
    late int confidenceAdjustment;
    late String nextStepSuggestion;

    final resultLower = request.resultText.toLowerCase();

    // --- PIVOT (2nd / middle option) ---
    // Unique phrases that only appear in middle results across all mock tests:
    // 'appear normal', 'no visible', 'low fuel pressure detected', 'fouled', 'erratic'
    if (resultLower.contains('appear normal') ||
        resultLower.contains('no visible') ||
        resultLower.contains('low fuel pressure detected') ||
        resultLower.contains('fouled') ||
        resultLower.contains('erratic')) {
      decision = TestAnalysisDecision.pivot;
      reasoning =
          'Test result does not support the current hypothesis. '
          'The evidence points away from this path — exploring alternative causes is the best next step.';
      confidenceAdjustment = -30;
      nextStepSuggestion =
          'Consider pivoting to alternative hypotheses based on these findings.';

    // --- READY FOR DIAGNOSIS (3rd / bottom option) ---
    // Unique phrases that only appear in last results across all mock tests:
    // 'dirty or contaminated', 'significant vacuum leak', 'visibly damaged',
    // 'low flow', 'resistance out of range', 'voltage missing'
    } else if (resultLower.contains('dirty or contaminated') ||
        resultLower.contains('significant vacuum leak') ||
        resultLower.contains('visibly damaged') ||
        resultLower.contains('low flow') ||
        resultLower.contains('resistance out of range') ||
        resultLower.contains('voltage missing')) {
      decision = TestAnalysisDecision.readyForDiagnosis;
      reasoning =
          'Test results provide strong physical evidence supporting the current hypothesis. '
          'You have enough information to confirm a diagnosis.';
      confidenceAdjustment = 25;
      nextStepSuggestion =
          'The evidence supports a confirmed diagnosis — proceed when ready.';

    // --- CONTINUE TESTING (1st / top option) ---
    // Covers: 'loose or corroded', 'source unclear', 'within spec',
    //         'within specification', 'within normal range'
    } else {
      decision = TestAnalysisDecision.continueTesting;
      reasoning =
          'Test results are partially consistent with the current hypothesis '
          'but are not yet conclusive. Additional testing will help confirm the diagnosis.';
      confidenceAdjustment = 10;
      nextStepSuggestion =
          'Run another diagnostic test to gather more supporting evidence.';
    }

    return TestAnalysisResponse(
      decision: decision,
      reasoning: reasoning,
      confidenceAdjustment: confidenceAdjustment,
      nextStepSuggestion: nextStepSuggestion,
      rawContent: reasoning,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<GeneratePivotHypothesisResponse> generatePivotHypothesisFromRequest(
    GeneratePivotHypothesisRequest request,
  ) async {
    await _simulateDelay();

    // Generate alternative hypotheses based on the failed hypothesis
    final hypotheses = [
      Hypothesis(
        id: _uuid.v4(),
        name: 'Faulty Engine Control Module',
        confidence: 60,
        reasoning:
            'Previous tests ruled out mechanical issues. ECM may be sending '
            'incorrect signals or have corrupted software.',
        estimatedTimeMinutes: 45,
        difficulty: DifficultyLevel.complex,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Wiring Harness Issues',
        confidence: 55,
        reasoning:
            'Multiple systems affected could indicate damaged or corroded '
            'wiring harness connections.',
        estimatedTimeMinutes: 60,
        difficulty: DifficultyLevel.moderate,
      ),
      Hypothesis(
        id: _uuid.v4(),
        name: 'Fuel System Problem',
        confidence: 50,
        reasoning:
            'Symptoms could also align with fuel delivery issues such as '
            'weak fuel pump or clogged fuel filter.',
        estimatedTimeMinutes: 40,
        difficulty: DifficultyLevel.moderate,
      ),
    ];

    return GeneratePivotHypothesisResponse(
      rawContent: 'Mock pivot hypotheses for diagnosis',
      hypotheses: hypotheses,
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<GeneratePivotTestResponse> generatePivotTestFromRequest(
    GeneratePivotTestRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    await _simulateDelay();

    final testId = _uuid.v4();
    final hypothesisName = request.hypothesisName.toLowerCase();
    final userContext = request.userContext?.toLowerCase() ?? '';

    // Pick a test that hasn't been done yet, informed by user context
    late String instruction;
    late String details;
    late List<String> toolsRequired;
    late List<TestResult> possibleResults;

    if (userContext.contains('fuel') || hypothesisName.contains('fuel') || hypothesisName.contains('injector')) {
      instruction = 'Fuel Pressure and Injector Flow Test';
      details =
          '1. Connect fuel pressure gauge to the fuel rail Schrader valve\n'
          '2. Start engine and record idle fuel pressure (spec: 40-60 PSI typically)\n'
          '3. Pinch return line briefly and check pressure holds\n'
          '4. Compare pressure across cylinders with KOEO injector balance test\n'
          '5. Note any cylinders with low flow or pressure drop';
      toolsRequired = ['Fuel pressure gauge', 'Injector balance tester', 'Safety glasses'];
      possibleResults = [
        TestResult(
          id: _uuid.v4(),
          text: 'Fuel pressure within spec, injectors balanced',
          interpretation: 'Fuel delivery is normal. Investigate other causes.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Low fuel pressure detected',
          interpretation: 'Fuel pump or regulator failure likely. Further testing needed.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'One or more injectors showing low flow',
          interpretation: 'Clogged injector(s) confirmed. Cleaning or replacement required.',
        ),
      ];
    } else if (userContext.contains('spark') || userContext.contains('ignition') || hypothesisName.contains('spark') || hypothesisName.contains('coil')) {
      instruction = 'Spark Plug and Coil Pack Inspection';
      details =
          '1. Remove spark plugs one at a time\n'
          '2. Inspect electrode gap, color, and condition (normal: tan/gray)\n'
          '3. Measure plug gap (spec per service manual)\n'
          '4. Test coil pack resistance with multimeter (primary: 0.5-2 ohm, secondary: 6-10k ohm)\n'
          '5. Check coil connector pins for corrosion or damage';
      toolsRequired = ['Spark plug socket', 'Torque wrench', 'Multimeter', 'Feeler gauge'];
      possibleResults = [
        TestResult(
          id: _uuid.v4(),
          text: 'Spark plugs and coils within specification',
          interpretation: 'Ignition system is functioning correctly. Check other systems.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Spark plug(s) fouled or gap out of spec',
          interpretation: 'Replace spark plugs. Retest for misfires after replacement.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Coil pack resistance out of range',
          interpretation: 'Faulty ignition coil confirmed. Replace coil pack.',
        ),
      ];
    } else {
      instruction = 'Live Data Scan and Component Voltage Test';
      details =
          '1. Connect scan tool and check live PIDs for relevant sensors\n'
          '2. Record values at idle and under light throttle\n'
          '3. Compare sensor readings to manufacturer specifications\n'
          '4. Backprobe sensor connectors and measure reference/signal voltages\n'
          '5. Check for intermittent dropouts or out-of-range values';
      toolsRequired = ['OBD-II scan tool with live data', 'Digital multimeter', 'Backprobe pins'];
      possibleResults = [
        TestResult(
          id: _uuid.v4(),
          text: 'All sensor readings within normal range',
          interpretation: 'No sensor faults detected. Investigate wiring or mechanical causes.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Sensor signal erratic or out of range',
          interpretation: 'Faulty sensor or wiring detected. Pinpoint and replace.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Reference voltage missing at sensor connector',
          interpretation: 'Wiring or ECM supply issue. Trace circuit back to ECM.',
        ),
      ];
    }

    final testNode = TestNode(
      id: testId,
      sessionId: sessionId,
      parentId: parentId,
      instruction: instruction,
      details: details,
      toolsRequired: toolsRequired,
      safetyWarnings: [
        'Ensure engine is safe to access before starting',
        'Wear appropriate PPE',
      ],
      possibleResults: possibleResults,
      estimatedTimeMinutes: 20,
      createdAt: DateTime.now(),
    );

    return GeneratePivotTestResponse(
      rawContent: instruction,
      generatedAt: DateTime.now(),
      test: testNode,
    );
  }

  @override
  Future<GenerateDiagnosisResponse> generateDiagnosisFromRequest(
    GenerateDiagnosisRequest request, {
    required String sessionId,
    required String parentId,
  }) async {
    await _simulateDelay();

    final hypothesis = request.hypothesisName;
    final hypothesisLower = hypothesis.toLowerCase();
    final confidence = (request.currentConfidence + 20).clamp(0, 100);

    late List<RepairStep> repairSteps;
    late CostEstimate costEstimate;
    late String repairRecommendation;

    if (hypothesisLower.contains('fuel') || hypothesisLower.contains('injector')) {
      repairRecommendation =
          'Replace the faulty fuel injector(s) and clean the fuel rail. '
          'Verify fuel pressure meets manufacturer specifications after repair.';
      repairSteps = [
        RepairStep(step: 1, description: 'Depressurise the fuel system safely', estimatedTimeMinutes: 10),
        RepairStep(step: 2, description: 'Remove the fuel rail and identify the faulty injector(s)', estimatedTimeMinutes: 30),
        RepairStep(step: 3, description: 'Replace injector(s) with OEM or equivalent parts', estimatedTimeMinutes: 45),
        RepairStep(step: 4, description: 'Reinstall fuel rail and check for leaks', estimatedTimeMinutes: 20),
        RepairStep(step: 5, description: 'Clear DTCs and perform a fuel trim test drive', estimatedTimeMinutes: 20),
      ];
      costEstimate = CostEstimate(partsMin: 80, partsMax: 250, laborHours: 2.0, laborRate: 120);
    } else if (hypothesisLower.contains('spark') || hypothesisLower.contains('coil') || hypothesisLower.contains('ignition')) {
      repairRecommendation =
          'Replace spark plugs and inspect or replace ignition coil(s). '
          'Verify no misfires remain after replacement.';
      repairSteps = [
        RepairStep(step: 1, description: 'Remove ignition coil(s) and spark plugs', estimatedTimeMinutes: 20),
        RepairStep(step: 2, description: 'Install new OEM spark plugs at correct torque spec', estimatedTimeMinutes: 25),
        RepairStep(step: 3, description: 'Replace any out-of-spec ignition coils', estimatedTimeMinutes: 20),
        RepairStep(step: 4, description: 'Clear DTCs and verify no misfires on test drive', estimatedTimeMinutes: 20),
      ];
      costEstimate = CostEstimate(partsMin: 60, partsMax: 180, laborHours: 1.5, laborRate: 120);
    } else if (hypothesisLower.contains('sensor') || hypothesisLower.contains('o2') || hypothesisLower.contains('oxygen') || hypothesisLower.contains('maf')) {
      repairRecommendation =
          'Replace the faulty sensor and clear DTCs. '
          'Confirm normal long-term fuel trim readings after repair.';
      repairSteps = [
        RepairStep(step: 1, description: 'Locate and disconnect the faulty sensor connector', estimatedTimeMinutes: 10),
        RepairStep(step: 2, description: 'Remove old sensor (use sensor socket to avoid damage)', estimatedTimeMinutes: 15),
        RepairStep(step: 3, description: 'Install new sensor and torque to spec', estimatedTimeMinutes: 15),
        RepairStep(step: 4, description: 'Clear DTCs and drive to complete readiness monitors', estimatedTimeMinutes: 30),
      ];
      costEstimate = CostEstimate(partsMin: 40, partsMax: 150, laborHours: 1.0, laborRate: 120);
    } else {
      repairRecommendation =
          'Repair or replace the component identified as the root cause: $hypothesis. '
          'Clear all DTCs and verify the repair with a comprehensive test drive.';
      repairSteps = [
        RepairStep(step: 1, description: 'Order replacement part for $hypothesis', estimatedTimeMinutes: 15),
        RepairStep(step: 2, description: 'Remove and replace the faulty component', estimatedTimeMinutes: 60),
        RepairStep(step: 3, description: 'Clear DTCs and verify repair with a test drive', estimatedTimeMinutes: 30),
      ];
      costEstimate = CostEstimate(partsMin: 50, partsMax: 200, laborHours: 1.5, laborRate: 120);
    }

    final reasoning = [
      'Hypothesis "$hypothesis" was supported by ${request.testsPerformed.length} test(s).',
      if (request.testsPerformed.isNotEmpty)
        'Tests performed: ${request.testsPerformed.join(", ")}.',
      if (request.testResults.isNotEmpty)
        'Key findings: ${request.testResults.join("; ")}.',
      'Confidence level: $confidence%.',
    ];

    final diagnosisNode = DiagnosisNode(
      id: _uuid.v4(),
      sessionId: sessionId,
      parentId: parentId,
      diagnosis: hypothesis,
      confidence: confidence,
      reasoning: reasoning,
      repairRecommendation: repairRecommendation,
      repairSteps: repairSteps,
      costEstimate: costEstimate,
      createdAt: DateTime.now(),
    );

    return GenerateDiagnosisResponse(
      diagnosis: diagnosisNode,
      rawContent: 'Mock diagnosis for $hypothesis',
      generatedAt: DateTime.now(),
    );
  }

}