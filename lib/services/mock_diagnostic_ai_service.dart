import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_selected_node.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/vehicle.dart';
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
import 'package:uuid/uuid.dart';
import 'dart:math';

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

    // Mock analysis based on result text - determine which path to take
    late TestAnalysisDecision decision;
    late String reasoning;
    late int confidenceAdjustment;
    late String nextStepSuggestion;

    final resultLower = request.resultText.toLowerCase();

    // Option 3: PIVOT - Results don't support hypothesis
    if (resultLower.contains('clean') ||
        resultLower.contains('no') ||
        resultLower.contains('not') ||
        resultLower.contains('normal') ||
        resultLower.contains('appears normal')) {
      decision = TestAnalysisDecision.pivot;
      reasoning =
          'Test result does not support the current hypothesis. '
          'The component appears normal, indicating we should explore alternative causes.';
      confidenceAdjustment = -30;
      nextStepSuggestion =
          'Pivoting to alternative hypotheses based on test results.';
    }
    // Option 2: READY FOR DIAGNOSIS - Strong evidence + high confidence
    // (Mechanic decides if they want to diagnose, test more, or pivot)
    else if ((resultLower.contains('damage') ||
            resultLower.contains('crack') ||
            resultLower.contains('leak') ||
            resultLower.contains('dirty') ||
            resultLower.contains('buildup') ||
            resultLower.contains('contamination') ||
            resultLower.contains('stuck') ||
            resultLower.contains('failed') ||
            resultLower.contains('confirmed')) &&
        (request.currentConfidence + 20 > 75)) {
      decision = TestAnalysisDecision.readyForDiagnosis;
      reasoning =
          'Test results strongly support the current hypothesis with physical evidence. '
          'You\'re ready to diagnose, but can run more tests or try a different hypothesis if needed.';
      confidenceAdjustment = 25;
      nextStepSuggestion =
          'Consider the evidence and choose your next action: diagnose, test more, or pivot.';
    }
    // Option 1: CONTINUE TESTING - Supporting or inconclusive results
    else {
      decision = TestAnalysisDecision.continueTesting;
      reasoning =
          'Test results suggest further investigation along this diagnostic path. '
          'More testing will help confirm or refine the hypothesis.';
      confidenceAdjustment = request.currentConfidence > 60 ? 10 : 5;
      nextStepSuggestion =
          'Perform additional diagnostic test to confirm the hypothesis.';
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
  Future<DiagnosisNode> generateDiagnosis({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required List<String> testsPerformed,
    required List<String> testResults,
  }) async {
    await _simulateDelay();

    // Generate mock diagnosis based on hypothesis
    if (hypothesisName.toLowerCase().contains('maf')) {
      return DiagnosisNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: parentId,
        diagnosis: 'Faulty Mass Airflow Sensor',
        confidence: 85,
        reasoning: [
          'The MAF sensor is contaminated/failing, causing incorrect air measurement',
          'Incorrect air measurement leads to improper fuel delivery',
          'This explains the rough engine operation and DTC codes',
          'Test results confirm sensor contamination or malfunction',
        ],
        repairRecommendation:
            'Replace MAF sensor with OEM or quality aftermarket part. '
            'Clean throttle body and inspect air intake system for any leaks. '
            'Replace air filter if dirty to prevent future contamination.',
        repairSteps: [
          RepairStep(
            step: 1,
            description: 'Disconnect battery negative terminal',
            estimatedTimeMinutes: 2,
          ),
          RepairStep(
            step: 2,
            description: 'Remove air intake tube to access MAF sensor',
            estimatedTimeMinutes: 5,
          ),
          RepairStep(
            step: 3,
            description: 'Disconnect MAF sensor electrical connector',
            estimatedTimeMinutes: 2,
          ),
          RepairStep(
            step: 4,
            description: 'Remove MAF sensor mounting screws/bolts',
            estimatedTimeMinutes: 3,
          ),
          RepairStep(
            step: 5,
            description: 'Install new MAF sensor with new gasket',
            estimatedTimeMinutes: 5,
          ),
          RepairStep(
            step: 6,
            description: 'Reconnect electrical connector and air intake',
            estimatedTimeMinutes: 5,
          ),
          RepairStep(
            step: 7,
            description: 'Reconnect battery and start engine',
            estimatedTimeMinutes: 3,
          ),
          RepairStep(
            step: 8,
            description: 'Clear diagnostic codes and verify repair',
            estimatedTimeMinutes: 5,
          ),
        ],
        costEstimate: CostEstimate(
          partsMin: 120.0,
          partsMax: 350.0,
          laborHours: 0.5,
          laborRate: 100.0,
        ),
        createdAt: DateTime.now(),
      );
    } else if (hypothesisName.toLowerCase().contains('vacuum')) {
      return DiagnosisNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: parentId,
        diagnosis: 'Vacuum Leak in Intake System',
        confidence: 80,
        reasoning: [
          'Unmetered air is entering the engine through a damaged hose or gasket',
          'This causes a lean air/fuel mixture condition',
          'Lean condition results in rough idle and performance issues',
          'Visual and audible inspection confirmed the leak location',
        ],
        repairRecommendation:
            'Replace damaged vacuum hose or intake manifold gasket. '
            'Inspect all other vacuum lines for age-related deterioration. '
            'Verify repair by checking for smooth idle and absence of hissing sounds.',
        repairSteps: [
          RepairStep(
            step: 1,
            description: 'Identify exact location of vacuum leak',
            estimatedTimeMinutes: 10,
          ),
          RepairStep(
            step: 2,
            description: 'Obtain correct replacement hose or gasket',
            estimatedTimeMinutes: 5,
          ),
          RepairStep(
            step: 3,
            description: 'Remove damaged vacuum hose or component',
            estimatedTimeMinutes: 10,
          ),
          RepairStep(
            step: 4,
            description: 'Install new hose or gasket ensuring proper seal',
            estimatedTimeMinutes: 15,
          ),
          RepairStep(
            step: 5,
            description: 'Start engine and verify leak is fixed',
            estimatedTimeMinutes: 5,
          ),
        ],
        costEstimate: CostEstimate(
          partsMin: 15.0,
          partsMax: 150.0,
          laborHours: 1.0,
          laborRate: 100.0,
        ),
        createdAt: DateTime.now(),
      );
    } else {
      // Generic diagnosis
      return DiagnosisNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: parentId,
        diagnosis: hypothesisName,
        confidence: 70,
        reasoning: [
          'Based on the diagnostic tests performed, this component/system has been identified as faulty',
          'Test results support this conclusion',
          'Symptoms align with known failure patterns for this issue',
        ],
        repairRecommendation:
            'Follow manufacturer service procedures for repair. '
            'Verify diagnosis before replacing parts. Test system after repair to confirm fix.',
        repairSteps: [
          RepairStep(
            step: 1,
            description: 'Verify the diagnosis with final inspection',
            estimatedTimeMinutes: 10,
          ),
          RepairStep(
            step: 2,
            description: 'Obtain necessary parts and tools',
            estimatedTimeMinutes: 15,
          ),
          RepairStep(
            step: 3,
            description:
                'Perform the repair following service manual procedures',
            estimatedTimeMinutes: 60,
          ),
          RepairStep(
            step: 4,
            description: 'Test and verify repair completion',
            estimatedTimeMinutes: 15,
          ),
        ],
        costEstimate: CostEstimate(
          partsMin: 50.0,
          partsMax: 200.0,
          laborHours: 1.5,
          laborRate: 100.0,
        ),
        createdAt: DateTime.now(),
      );
    }
  }

  @override
  Future<List<String>> generateOptionsFromPrompt({
    required String userPrompt,
    required Vehicle vehicle,
    required String? currentHypothesis,
    required List<String> context,
  }) async {
    await _simulateDelay();

    // Mock options based on common scenarios
    return [
      'Test charging system voltage',
      'Check battery condition and connections',
      'Inspect alternator belt tension and condition',
      'Verify ground connections',
      'Test for parasitic drain',
    ];
  }

  @override
  Future<List<Hypothesis>> generatePivotHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required String failedHypothesis,
    required List<String> testsPerformed,
    required List<String> testResults,
  }) async {
    await _simulateDelay();

    // Generate alternative hypotheses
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

    // Shuffle the hypotheses randomly
    hypotheses.shuffle(Random());

    return hypotheses;
  }

  @override
  Future<RootNode> generateCompleteExampleTree({
    required String sessionId,
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
  }) async {
    await _simulateDelay();

    // This generates a complete tree showing all node types and a full diagnostic flow
    // More realistic with multiple tests, pivot, and deeper investigation

    // Create IDs for all nodes
    final rootId = _uuid.v4();
    final hypothesesNode1Id = _uuid.v4();
    final selectedHypothesis1Id = _uuid.v4();
    final test1Id = _uuid.v4();
    final testResult1Id = _uuid.v4();
    final test2Id = _uuid.v4();
    final testResult2Id = _uuid.v4();
    final userPrompt1Id = _uuid.v4();
    final aiOptions1Id = _uuid.v4();
    final test3Id = _uuid.v4();
    final testResult3Id = _uuid.v4();
    final pivotHypothesesNodeId = _uuid.v4();
    final selectedHypothesis2Id = _uuid.v4();
    final test4Id = _uuid.v4();
    final testResult4Id = _uuid.v4();
    final diagnosisId = _uuid.v4();

    // Create initial hypothesis options (4 hypotheses)
    final hypothesis1 = Hypothesis(
      id: _uuid.v4(),
      name: 'Faulty Mass Airflow Sensor',
      confidence: 75,
      reasoning:
          'P0101 code indicates MAF sensor circuit range/performance issue. '
          'Symptoms of rough idle and poor acceleration align with MAF failure.',
      estimatedTimeMinutes: 30,
      difficulty: DifficultyLevel.easy,
    );

    final hypothesis2 = Hypothesis(
      id: _uuid.v4(),
      name: 'Vacuum Leak in Intake System',
      confidence: 68,
      reasoning:
          'Rough idle and lean codes can indicate unmetered air entering engine. '
          'Common on vehicles with 100k+ miles.',
      estimatedTimeMinutes: 45,
      difficulty: DifficultyLevel.moderate,
    );

    final hypothesis3 = Hypothesis(
      id: _uuid.v4(),
      name: 'Dirty Throttle Body',
      confidence: 55,
      reasoning:
          'Carbon buildup restricts airflow causing lean condition and idle issues. '
          'Common maintenance item often overlooked.',
      estimatedTimeMinutes: 30,
      difficulty: DifficultyLevel.easy,
    );

    final hypothesis4 = Hypothesis(
      id: _uuid.v4(),
      name: 'Faulty O2 Sensor',
      confidence: 50,
      reasoning:
          'Failed oxygen sensor can cause incorrect fuel trim adjustments. '
          'May trigger MAF-related codes due to compensation.',
      estimatedTimeMinutes: 40,
      difficulty: DifficultyLevel.easy,
    );

    // Create the initial hypothesis options node
    final hypothesesNode1 = HypothesisOptionsNode(
      id: hypothesesNode1Id,
      sessionId: sessionId,
      parentId: rootId,
      options: [hypothesis1, hypothesis2, hypothesis3, hypothesis4],
      source: HypothesisSource.aiInitial,
      createdAt: DateTime.now(),
    );

    // User selected first hypothesis (MAF sensor)
    final selectedNode1 = HypothesisSelectedNode(
      id: selectedHypothesis1Id,
      sessionId: sessionId,
      parentId: hypothesesNode1Id,
      selectedOptionId: hypothesis1.id,
      selectedName: hypothesis1.name,
      confidence: hypothesis1.confidence,
      createdAt: DateTime.now(),
    );

    // TEST 1 - MAF sensor inspection
    final test1 = TestNode(
      id: test1Id,
      sessionId: sessionId,
      parentId: selectedHypothesis1Id,
      instruction: 'Inspect MAF Sensor and Wiring',
      details:
          '1. Locate MAF sensor between air filter and throttle body\n'
          '2. Disconnect electrical connector\n'
          '3. Inspect sensor element for dirt, oil contamination, or damage\n'
          '4. Check wiring harness for damage, corrosion, or loose connections\n'
          '5. Check voltage signal with multimeter (should be 0.5-1.0V at idle)',
      toolsRequired: ['Flashlight', 'Multimeter', 'Basic hand tools'],
      safetyWarnings: [
        'Engine must be OFF and cool',
        'Do not touch sensor element with fingers',
      ],
      possibleResults: [
        TestResult(
          id: _uuid.v4(),
          text: 'Wiring shows corrosion or damage',
          interpretation:
              'Wiring issue found. Repair or replace wiring harness and continue testing.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'MAF sensor appears clean, wiring is intact, voltage normal',
          interpretation: 'MAF sensor likely okay - investigate other causes.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'MAF sensor is visibly dirty or contaminated',
          interpretation:
              'Confirmed contamination - cleaning or replacement needed immediately.',
        ),
      ],
      estimatedTimeMinutes: 20,
      createdAt: DateTime.now(),
    );
    test1.startedAt = DateTime.now().subtract(const Duration(minutes: 30));
    test1.completedAt = DateTime.now().subtract(const Duration(minutes: 25));

    // Result: MAF looks okay - inconclusive
    final testResult1 = TestResultNode(
      id: testResult1Id,
      sessionId: sessionId,
      parentId: test1Id,
      testNodeId: test1Id,
      selectedResultId: test1.possibleResults[1].id,
      selectedText: test1.possibleResults[1].text,
      interpretation: test1.possibleResults[1].interpretation,
      notes: 'MAF sensor clean, no obvious issues. Voltage reads 0.8V at idle.',
      createdAt: DateTime.now(),
    );

    // TEST 2 - Vacuum leak check
    final test2 = TestNode(
      id: test2Id,
      sessionId: sessionId,
      parentId: testResult1Id,
      instruction: 'Check for Vacuum Leaks',
      details:
          '1. Start engine and let idle\n'
          '2. Listen for hissing sounds around intake manifold\n'
          '3. Use propane enrichment method or smoke machine if available\n'
          '4. Inspect all vacuum hoses for cracks or loose connections\n'
          '5. Check intake manifold gasket area\n'
          '6. Test brake booster vacuum line',
      toolsRequired: ['Flashlight', 'Propane torch (unlit)', 'Safety glasses'],
      safetyWarnings: [
        'Never light propane torch during test',
        'Keep hands away from belts and pulleys',
        'Work in well-ventilated area',
      ],
      possibleResults: [
        TestResult(
          id: _uuid.v4(),
          text: 'Found small vacuum leak at PCV hose',
          interpretation:
              'Minor leak found. Fix and continue testing to confirm hypothesis.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'No vacuum leaks detected',
          interpretation:
              'Vacuum system appears sealed. Investigate other causes.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Found significant vacuum leak at intake manifold',
          interpretation:
              'Major leak confirmed. Gasket replacement needed immediately.',
        ),
      ],
      estimatedTimeMinutes: 25,
      createdAt: DateTime.now(),
    );
    test2.startedAt = DateTime.now().subtract(const Duration(minutes: 24));
    test2.completedAt = DateTime.now().subtract(const Duration(minutes: 19));

    // Result: Small leak found but doesn't fully explain symptoms
    final testResult2 = TestResultNode(
      id: testResult2Id,
      sessionId: sessionId,
      parentId: test2Id,
      testNodeId: test2Id,
      selectedResultId: test2.possibleResults[1].id,
      selectedText: test2.possibleResults[1].text,
      interpretation: test2.possibleResults[1].interpretation,
      notes: 'Found small crack in PCV hose. Fixed it but still having issues.',
      createdAt: DateTime.now(),
    );

    // USER PROMPT 1 - AI asks for more info
    final userPrompt1 = UserPromptNode(
      id: userPrompt1Id,
      sessionId: sessionId,
      parentId: testResult2Id,
      promptText:
          'You fixed the PCV hose leak. After fixing it and test driving, have you noticed '
          'any improvement? Also, have you observed any unusual smells or changes in fuel economy?',
      context: PromptContext(
        currentHypothesis: hypothesis1.name,
        testsCompleted: 2,
        mechanicObservations: [
          'MAF sensor appears clean',
          'Small PCV vacuum leak found and fixed',
        ],
      ),
      createdAt: DateTime.now(),
    );

    // AI OPTIONS 1 - Based on user's response about fuel economy
    final aiOptions1 = AIGeneratedOptionsNode(
      id: aiOptions1Id,
      sessionId: sessionId,
      parentId: userPrompt1Id,
      prompt:
          'User mentioned: "Slight improvement but still rough. Definitely using more gas than normal. '
          'Sometimes smell fuel when stopped at lights."',
      options: [
        'Check fuel trim values with scanner',
        'Inspect fuel injectors for leaks',
        'Test fuel pressure',
        'Check O2 sensor operation',
      ],
      createdAt: DateTime.now(),
    );

    // TEST 3 - Check fuel trim with scanner
    final test3 = TestNode(
      id: test3Id,
      sessionId: sessionId,
      parentId: aiOptions1Id,
      instruction: 'Analyze Fuel Trim Data',
      details:
          '1. Connect OBD-II scanner to vehicle\n'
          '2. Start engine and let reach operating temperature\n'
          '3. Check Short Term Fuel Trim (STFT) at idle and 2000 RPM\n'
          '4. Check Long Term Fuel Trim (LTFT) at idle and 2000 RPM\n'
          '5. Normal range: -10% to +10%\n'
          '6. Positive values = engine running lean (adding fuel)\n'
          '7. Negative values = engine running rich (removing fuel)',
      toolsRequired: ['OBD-II Scanner with live data'],
      safetyWarnings: [
        'Ensure vehicle is in park/neutral',
        'Keep clear of cooling fan',
      ],
      possibleResults: [
        TestResult(
          id: _uuid.v4(),
          text: 'Fuel trims showing lean condition (+15% to +20%)',
          interpretation:
              'Engine running lean - more investigation needed before diagnosis.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Fuel trims are within normal range (-5% to +5%)',
          interpretation:
              'Fuel system compensating properly - looking elsewhere for problem.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Fuel trims showing rich condition (-15% to -22%)',
          interpretation:
              'Engine running rich - confirms fuel system issue. Ready for diagnosis.',
        ),
      ],
      estimatedTimeMinutes: 15,
      createdAt: DateTime.now(),
    );
    test3.startedAt = DateTime.now().subtract(const Duration(minutes: 18));
    test3.completedAt = DateTime.now().subtract(const Duration(minutes: 13));

    // Result: Running RICH
    final testResult3 = TestResultNode(
      id: testResult3Id,
      sessionId: sessionId,
      parentId: test3Id,
      testNodeId: test3Id,
      selectedResultId: test3.possibleResults[2].id,
      selectedText: test3.possibleResults[2].text,
      interpretation: test3.possibleResults[2].interpretation,
      notes:
          'STFT: -18%, LTFT: -22%. Definitely running rich. Explains fuel smell.',
      createdAt: DateTime.now(),
    );

    // PIVOT - New hypotheses based on rich condition
    final pivotHypothesis1 = Hypothesis(
      id: _uuid.v4(),
      name: 'Faulty Upstream O2 Sensor',
      confidence: 85,
      reasoning:
          'Rich fuel condition with high negative fuel trims. Failed O2 sensor '
          'reading incorrectly could be telling ECU to add more fuel. This would '
          'also trigger MAF-related codes as ECU tries to compensate.',
      estimatedTimeMinutes: 30,
      difficulty: DifficultyLevel.easy,
    );

    final pivotHypothesis2 = Hypothesis(
      id: _uuid.v4(),
      name: 'Leaking Fuel Injector',
      confidence: 70,
      reasoning:
          'Stuck-open injector could cause rich condition and rough idle. '
          'Would explain fuel smell.',
      estimatedTimeMinutes: 60,
      difficulty: DifficultyLevel.moderate,
    );

    final pivotHypothesis3 = Hypothesis(
      id: _uuid.v4(),
      name: 'High Fuel Pressure',
      confidence: 55,
      reasoning:
          'Faulty fuel pressure regulator could cause excessive fuel delivery. '
          'Less likely but possible.',
      estimatedTimeMinutes: 45,
      difficulty: DifficultyLevel.moderate,
    );

    final pivotHypothesesNode = HypothesisOptionsNode(
      id: pivotHypothesesNodeId,
      sessionId: sessionId,
      parentId: testResult3Id,
      options: [pivotHypothesis1, pivotHypothesis2, pivotHypothesis3],
      source: HypothesisSource.aiPivot,
      createdAt: DateTime.now(),
    );

    // User selects O2 sensor hypothesis
    final selectedNode2 = HypothesisSelectedNode(
      id: selectedHypothesis2Id,
      sessionId: sessionId,
      parentId: pivotHypothesesNodeId,
      selectedOptionId: pivotHypothesis1.id,
      selectedName: pivotHypothesis1.name,
      confidence: pivotHypothesis1.confidence,
      createdAt: DateTime.now(),
    );

    // TEST 4 - O2 sensor inspection and testing
    final test4 = TestNode(
      id: test4Id,
      sessionId: sessionId,
      parentId: selectedHypothesis2Id,
      instruction: 'Test Oxygen Sensor Operation',
      details:
          '1. Raise vehicle safely on jack stands\n'
          '2. Locate upstream O2 sensor (Bank 1 Sensor 1)\n'
          '3. Inspect for physical damage or excessive carbon buildup\n'
          '4. Check wiring for damage\n'
          '5. Connect scanner and view O2 sensor live data\n'
          '6. At operating temp, O2 should toggle 0.1V-0.9V rapidly (1-2 times/sec)\n'
          '7. Slow or stuck readings indicate failure',
      toolsRequired: ['OBD-II Scanner', 'Jack and stands', 'Flashlight'],
      safetyWarnings: [
        'Allow exhaust to cool completely before touching',
        'Secure vehicle properly on jack stands',
        'Block wheels and set parking brake',
      ],
      possibleResults: [
        TestResult(
          id: _uuid.v4(),
          text: 'O2 sensor showing slow response time, not toggling properly',
          interpretation:
              'Sensor is failing - needs replacement and further testing.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'O2 sensor toggling normally (0.1-0.9V, 1-2 times per second)',
          interpretation:
              'O2 sensor functioning correctly - problem is elsewhere.',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'O2 sensor stuck at high voltage (0.8-0.9V)',
          interpretation:
              'Sensor failed completely - confirmed diagnosis, ready for repair.',
        ),
      ],
      estimatedTimeMinutes: 25,
      createdAt: DateTime.now(),
    );
    test4.startedAt = DateTime.now().subtract(const Duration(minutes: 12));
    test4.completedAt = DateTime.now().subtract(const Duration(minutes: 2));

    // Result: O2 sensor confirmed faulty
    final testResult4 = TestResultNode(
      id: testResult4Id,
      sessionId: sessionId,
      parentId: test4Id,
      testNodeId: test4Id,
      selectedResultId: test4.possibleResults[2].id,
      selectedText: test4.possibleResults[2].text,
      interpretation: test4.possibleResults[2].interpretation,
      notes:
          'Bank 1 Sensor 1 stuck at 0.85V, not toggling at all. This is definitely the problem.',
      createdAt: DateTime.now(),
    );

    // Final diagnosis
    final diagnosis = DiagnosisNode(
      id: diagnosisId,
      sessionId: sessionId,
      parentId: testResult4Id,
      diagnosis: 'Faulty Upstream Oxygen Sensor (Bank 1 Sensor 1)',
      confidence: 95,
      reasoning: [
        'O2 sensor confirmed stuck at high voltage (0.85V) with no toggling',
        'Negative fuel trims (-22% LTFT) indicate rich condition',
        'ECU unable to properly adjust fuel mixture due to bad sensor data',
        'P0101 MAF code triggered as ECU tries to compensate for bad O2 data',
        'Poor fuel economy and gasoline smell consistent with rich running condition',
        'Small PCV leak was contributing but not primary cause',
      ],
      repairRecommendation:
          'Replace Bank 1 Sensor 1 (upstream) oxygen sensor with OEM or high-quality '
          'aftermarket part. Clear all diagnostic trouble codes. Reset fuel trims. '
          'Test drive for 20-30 minutes to allow ECU to relearn. Verify fuel economy '
          'improves and rough idle resolves.',
      repairSteps: [
        RepairStep(
          step: 1,
          description:
              'Allow exhaust system to cool completely (at least 30 minutes)',
          estimatedTimeMinutes: 30,
        ),
        RepairStep(
          step: 2,
          description:
              'Raise vehicle safely on jack stands and secure with wheel blocks',
          estimatedTimeMinutes: 10,
        ),
        RepairStep(
          step: 3,
          description:
              'Locate Bank 1 Sensor 1 (upstream O2 sensor before catalytic converter)',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 4,
          description: 'Disconnect O2 sensor electrical connector',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 5,
          description:
              'Apply penetrating oil to O2 sensor threads and let sit 10 minutes',
          estimatedTimeMinutes: 10,
        ),
        RepairStep(
          step: 6,
          description:
              'Use O2 sensor socket to carefully remove old sensor (if stuck, apply heat)',
          estimatedTimeMinutes: 15,
        ),
        RepairStep(
          step: 7,
          description:
              'Clean threads in exhaust pipe and apply anti-seize compound to new sensor threads',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 8,
          description:
              'Install new O2 sensor and torque to spec (30-35 ft-lbs)',
          estimatedTimeMinutes: 10,
        ),
        RepairStep(
          step: 9,
          description:
              'Reconnect electrical connector ensuring positive locking click',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 10,
          description: 'Lower vehicle safely',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 11,
          description:
              'Connect scanner, clear all DTCs, and reset fuel trim values',
          estimatedTimeMinutes: 5,
        ),
        RepairStep(
          step: 12,
          description:
              'Start engine and verify O2 sensor is toggling properly (0.1-0.9V)',
          estimatedTimeMinutes: 10,
        ),
        RepairStep(
          step: 13,
          description:
              'Test drive 20-30 minutes, varying speeds to allow ECU relearn',
          estimatedTimeMinutes: 30,
        ),
        RepairStep(
          step: 14,
          description:
              'Re-scan for codes and verify fuel trims returning to normal (-5% to +5%)',
          estimatedTimeMinutes: 10,
        ),
      ],
      costEstimate: CostEstimate(
        partsMin: 85.0,
        partsMax: 220.0,
        laborHours: 1.5,
        laborRate: 110.0,
      ),
      createdAt: DateTime.now(),
    );
    diagnosis.confirm(); // Mark as confirmed

    // Build the tree structure (bottom to top)
    testResult4.addChild(diagnosis);
    test4.addChild(testResult4);
    selectedNode2.addChild(test4);
    pivotHypothesesNode.addChild(selectedNode2);
    testResult3.addChild(pivotHypothesesNode);
    test3.addChild(testResult3);
    aiOptions1.addChild(test3);
    userPrompt1.addChild(aiOptions1);
    testResult2.addChild(userPrompt1);
    test2.addChild(testResult2);
    testResult1.addChild(test2);
    test1.addChild(testResult1);
    selectedNode1.addChild(test1);
    hypothesesNode1.addChild(selectedNode1);

    // Create and return root node with complete tree
    final root = RootNode(
      id: rootId,
      sessionId: sessionId,
      vehicleInfo: vehicle,
      dtcCodes: dtcCodes,
      symptoms: symptoms,
      createdAt: DateTime.now(),
      children: [hypothesesNode1],
    );

    return root;
  }

  @override
  Future<UserPromptNode> generateUserPrompt({
    required String sessionId,
    required String parentId,
    required String currentContext,
    required int testsCompletedCount,
  }) async {
    await _simulateDelay();

    // Generate contextual prompts based on what's been done
    final prompts = [
      'Have you noticed any unusual sounds when the issue occurs?',
      'When did you first notice this problem? Has it gotten worse over time?',
      'Have you recently had any work done on the vehicle?',
      'Does the problem occur when the engine is cold, hot, or both?',
      'Have you noticed any fluid leaks under the vehicle?',
      'Is there anything else unusual about how the vehicle is behaving?',
    ];

    return UserPromptNode(
      id: _uuid.v4(),
      sessionId: sessionId,
      parentId: parentId,
      promptText: prompts[testsCompletedCount % prompts.length],
      context: PromptContext(
        currentHypothesis: currentContext,
        testsCompleted: testsCompletedCount,
      ),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<AIGeneratedOptionsNode> generateAIOptions({
    required String sessionId,
    required String parentId,
    required String userResponse,
    required String originalPrompt,
  }) async {
    await _simulateDelay();

    // Generate relevant options based on user's response
    List<String> options;

    if (userResponse.toLowerCase().contains('sound') ||
        userResponse.toLowerCase().contains('noise') ||
        userResponse.toLowerCase().contains('rattle') ||
        userResponse.toLowerCase().contains('knock') ||
        userResponse.toLowerCase().contains('click') ||
        userResponse.toLowerCase().contains('squeal')) {
      options = [
        'Inspect belt tensioner and pulleys for bearing noise',
        'Check exhaust system for loose/broken brackets causing rattle',
        'Examine engine mounts for wear (metal-on-metal contact)',
        'Test for bearing failures in water pump or alternator',
        'Check for valve train noise (lifters or timing chain)',
      ];
    } else if (userResponse.toLowerCase().contains('leak') ||
        userResponse.toLowerCase().contains('fluid') ||
        userResponse.toLowerCase().contains('drip') ||
        userResponse.toLowerCase().contains('puddle')) {
      options = [
        'Check oil pan and drain plug for leaks',
        'Inspect coolant hoses and radiator for leaks',
        'Examine transmission pan and seals',
        'Look for power steering fluid leaks at pump/rack',
        'Check brake fluid at master cylinder and calipers',
      ];
    } else if (userResponse.toLowerCase().contains('smell') ||
        userResponse.toLowerCase().contains('odor') ||
        userResponse.toLowerCase().contains('burning') ||
        userResponse.toLowerCase().contains('smoke')) {
      options = [
        'Check for fuel system leaks (raw gas smell)',
        'Inspect catalytic converter for overheating (rotten egg smell)',
        'Examine coolant system for leaks (sweet smell)',
        'Check for oil leaking onto hot exhaust manifold',
        'Inspect clutch for excessive wear (burning smell)',
      ];
    } else if (userResponse.toLowerCase().contains('vibrat') ||
        userResponse.toLowerCase().contains('shak')) {
      options = [
        'Check engine mounts for wear or damage',
        'Inspect wheel balance and tire condition',
        'Examine driveshaft and U-joints',
        'Check for misfiring cylinder causing vibration',
        'Inspect transmission mounts',
      ];
    } else if (userResponse.toLowerCase().contains('pressure') ||
        userResponse.toLowerCase().contains('psi')) {
      options = [
        'Test fuel pressure with gauge (should be 45-60 PSI)',
        'Check oil pressure with mechanical gauge',
        'Test cooling system pressure for leaks',
        'Measure compression pressure in cylinders',
      ];
    } else if (userResponse.toLowerCase().contains('wire') ||
        userResponse.toLowerCase().contains('connector') ||
        userResponse.toLowerCase().contains('electrical')) {
      options = [
        'Inspect wiring harness for damage or chafing',
        'Check connectors for corrosion or looseness',
        'Test circuits with multimeter for continuity',
        'Look for rodent damage to wiring',
        'Check ground connections',
      ];
    } else {
      options = [
        'Continue with current diagnostic path',
        'Perform additional visual inspection based on observation',
        'Connect diagnostic scanner for live data',
        'Consult service manual for related issues',
        'Review previous test results (use navigation to jump back)',
      ];
    }

    return AIGeneratedOptionsNode(
      id: _uuid.v4(),
      sessionId: sessionId,
      parentId: parentId,
      prompt: 'User response: "$userResponse"',
      options: options,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<List<Hypothesis>> generateAdditionalHypotheses({
    required Vehicle vehicle,
    required List<String> dtcCodes,
    required String symptoms,
    required List<String> existingHypotheses,
    required String additionalContext,
  }) async {
    await _simulateDelay();

    // Generate new hypotheses based on the additional context
    final newHypotheses = <Hypothesis>[];

    // Check what additional context mentions
    final lowerContext = additionalContext.toLowerCase();

    if (lowerContext.contains('fuel') || lowerContext.contains('gas')) {
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Fuel Pressure Regulator Issue',
          confidence: 60,
          reasoning:
              'Based on your mention of fuel-related concerns. Faulty regulator can cause '
              'pressure inconsistencies leading to poor performance.',
          estimatedTimeMinutes: 35,
          difficulty: DifficultyLevel.moderate,
        ),
      );
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Clogged Fuel Filter',
          confidence: 55,
          reasoning:
              'Restricted fuel flow from clogged filter can cause symptoms similar to '
              'sensor issues. Often overlooked maintenance item.',
          estimatedTimeMinutes: 25,
          difficulty: DifficultyLevel.easy,
        ),
      );
    }

    if (lowerContext.contains('spark') || lowerContext.contains('ignition')) {
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Ignition Coil Failure',
          confidence: 68,
          reasoning:
              'Given your focus on ignition system. Failing coils cause misfires that '
              'can mimic other issues and trigger multiple codes.',
          estimatedTimeMinutes: 45,
          difficulty: DifficultyLevel.moderate,
        ),
      );
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Worn Spark Plug Wires',
          confidence: 50,
          reasoning:
              'Deteriorated plug wires cause weak spark, leading to performance issues. '
              'Common on higher mileage vehicles.',
          estimatedTimeMinutes: 30,
          difficulty: DifficultyLevel.easy,
        ),
      );
    }

    if (lowerContext.contains('sensor') ||
        lowerContext.contains('electrical')) {
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Throttle Position Sensor Fault',
          confidence: 62,
          reasoning:
              'TPS problems can cause idle and acceleration issues. Your electrical '
              'concern suggests checking all sensor inputs.',
          estimatedTimeMinutes: 30,
          difficulty: DifficultyLevel.easy,
        ),
      );
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Engine Coolant Temperature Sensor',
          confidence: 55,
          reasoning:
              'ECT sensor affects fuel mixture calculations. Faulty readings cause '
              'incorrect fuel delivery and performance problems.',
          estimatedTimeMinutes: 25,
          difficulty: DifficultyLevel.easy,
        ),
      );
    }

    if (lowerContext.contains('mechanical') ||
        lowerContext.contains('compression')) {
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Low Cylinder Compression',
          confidence: 65,
          reasoning:
              'Your mention of mechanical issues. Low compression from worn rings or '
              'valves causes power loss and rough running.',
          estimatedTimeMinutes: 60,
          difficulty: DifficultyLevel.complex,
        ),
      );
      newHypotheses.add(
        Hypothesis(
          id: _uuid.v4(),
          name: 'Timing Chain/Belt Issue',
          confidence: 58,
          reasoning:
              'Stretched or jumped timing components cause poor performance and '
              'can set multiple codes.',
          estimatedTimeMinutes: 90,
          difficulty: DifficultyLevel.complex,
        ),
      );
    }

    // If no specific keywords, provide generic additional options
    if (newHypotheses.isEmpty) {
      newHypotheses.addAll([
        Hypothesis(
          id: _uuid.v4(),
          name: 'EGR Valve Malfunction',
          confidence: 52,
          reasoning:
              'Stuck EGR valve can cause rough idle and emissions codes. '
              'Based on your additional context.',
          estimatedTimeMinutes: 40,
          difficulty: DifficultyLevel.moderate,
        ),
        Hypothesis(
          id: _uuid.v4(),
          name: 'EVAP System Leak',
          confidence: 48,
          reasoning:
              'Evaporative emissions system leak can trigger codes and affect '
              'engine performance indirectly.',
          estimatedTimeMinutes: 45,
          difficulty: DifficultyLevel.moderate,
        ),
      ]);
    }

    return newHypotheses;
  }

  @override
  Future<TestNode> generateCustomTest({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
    required Vehicle vehicle,
    required String userRequest,
    required List<String> priorTests,
  }) async {
    await _simulateDelay();

    final lowerRequest = userRequest.toLowerCase();

    // Generate test based on user's specific request
    if (lowerRequest.contains('pressure') || lowerRequest.contains('psi')) {
      if (lowerRequest.contains('fuel')) {
        return TestNode(
          id: _uuid.v4(),
          sessionId: sessionId,
          parentId: parentId,
          instruction: 'Measure Fuel Pressure',
          details:
              '1. Locate fuel pressure test port on fuel rail\n'
              '2. Attach fuel pressure gauge with proper adapter\n'
              '3. Turn ignition to ON (do not start engine)\n'
              '4. Note pressure reading - should be 45-60 PSI for most vehicles\n'
              '5. Start engine and check pressure at idle\n'
              '6. Rev engine to 2000 RPM and note if pressure drops or increases',
          toolsRequired: [
            'Fuel pressure gauge',
            'Fuel line adapter set',
            'Shop towels',
          ],
          safetyWarnings: [
            'Fuel under pressure - wear safety glasses',
            'No smoking or open flames',
            'Have fire extinguisher nearby',
            'Work in well-ventilated area',
          ],
          possibleResults: [
            TestResult(
              id: _uuid.v4(),
              text: 'Pressure within specification (45-60 PSI)',
              interpretation: 'Fuel pressure is normal',
            ),
            TestResult(
              id: _uuid.v4(),
              text: 'Pressure too low (below 45 PSI)',
              interpretation: 'Weak fuel pump or clogged filter',
            ),
            TestResult(
              id: _uuid.v4(),
              text: 'Pressure too high (above 60 PSI)',
              interpretation: 'Faulty pressure regulator',
            ),
          ],
          estimatedTimeMinutes: 25,
          createdAt: DateTime.now(),
        );
      } else if (lowerRequest.contains('compression')) {
        return TestNode(
          id: _uuid.v4(),
          sessionId: sessionId,
          parentId: parentId,
          instruction: 'Perform Compression Test',
          details:
              '1. Warm engine to operating temperature\n'
              '2. Remove all spark plugs\n'
              '3. Disable ignition system\n'
              '4. Thread compression gauge into cylinder 1\n'
              '5. Have assistant hold throttle wide open\n'
              '6. Crank engine 5-6 compression strokes\n'
              '7. Record reading and repeat for all cylinders\n'
              '8. Compare readings - should be within 10% of each other',
          toolsRequired: ['Compression tester', 'Spark plug socket', 'Ratchet'],
          safetyWarnings: [
            'Disable ignition to prevent sparks',
            'Keep hands clear of fan and belts',
            'Battery must be fully charged',
          ],
          possibleResults: [
            TestResult(
              id: _uuid.v4(),
              text: 'All cylinders 140-160 PSI, within 10% of each other',
              interpretation: 'Compression is good',
            ),
            TestResult(
              id: _uuid.v4(),
              text: 'One or more cylinders low (below 100 PSI)',
              interpretation: 'Worn rings, valves, or head gasket issue',
            ),
            TestResult(
              id: _uuid.v4(),
              text: 'Compression readings vary by more than 15%',
              interpretation: 'Uneven wear or mechanical problem',
            ),
          ],
          estimatedTimeMinutes: 45,
          createdAt: DateTime.now(),
        );
      }
    }

    if (lowerRequest.contains('volt') ||
        lowerRequest.contains('multimeter') ||
        lowerRequest.contains('electrical')) {
      return TestNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: parentId,
        instruction: 'Electrical System Voltage Tests',
        details:
            '1. Set multimeter to DC voltage\n'
            '2. Check battery voltage (should be 12.4-12.8V engine off)\n'
            '3. Start engine and check charging voltage (13.8-14.4V)\n'
            '4. Check for voltage drops across connections\n'
            '5. Test ground connections for resistance',
        toolsRequired: ['Digital multimeter', 'Test leads'],
        safetyWarnings: [
          'Do not touch battery terminals together',
          'Keep meter leads away from moving parts',
        ],
        possibleResults: [
          TestResult(
            id: _uuid.v4(),
            text: 'All voltages within specification',
            interpretation: 'Electrical system is functioning properly',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Low battery or charging voltage',
            interpretation: 'Battery or alternator problem',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Voltage drops detected',
            interpretation: 'Poor connections or corroded terminals',
          ),
        ],
        estimatedTimeMinutes: 20,
        createdAt: DateTime.now(),
      );
    }

    if (lowerRequest.contains('visual') ||
        lowerRequest.contains('inspect') ||
        lowerRequest.contains('look')) {
      return TestNode(
        id: _uuid.v4(),
        sessionId: sessionId,
        parentId: parentId,
        instruction: 'Detailed Visual Inspection',
        details:
            '1. Inspect all vacuum hoses for cracks, splits, or disconnections\n'
            '2. Check all electrical connectors for tightness and corrosion\n'
            '3. Look for fluid leaks under vehicle and in engine bay\n'
            '4. Examine belts and pulleys for wear or damage\n'
            '5. Check air filter and intake system for restrictions\n'
            '6. Look for any obvious damage or modifications',
        toolsRequired: ['Flashlight', 'Inspection mirror'],
        safetyWarnings: [
          'Engine must be cool',
          'Wear gloves when handling components',
        ],
        possibleResults: [
          TestResult(
            id: _uuid.v4(),
            text: 'No issues found - everything appears normal',
            interpretation:
                'Visual inspection clear - issue is likely internal',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Found loose connections or damaged hoses',
            interpretation: 'Identified issue requiring repair',
          ),
          TestResult(
            id: _uuid.v4(),
            text: 'Found evidence of previous repairs or modifications',
            interpretation: 'May need to investigate work quality',
          ),
        ],
        estimatedTimeMinutes: 15,
        createdAt: DateTime.now(),
      );
    }

    // Default custom test if request doesn't match specific keywords
    return TestNode(
      id: _uuid.v4(),
      sessionId: sessionId,
      parentId: parentId,
      instruction: 'Custom Diagnostic Check Based on Your Request',
      details:
          'Based on your input: "$userRequest"\n\n'
          '1. Review the component/system mentioned\n'
          '2. Check related sensors and connections\n'
          '3. Verify proper operation\n'
          '4. Document any abnormalities\n'
          '5. Compare findings to service manual specifications',
      toolsRequired: ['Basic hand tools', 'Flashlight', 'Service manual'],
      safetyWarnings: [
        'Follow proper safety procedures',
        'Disconnect battery if needed',
      ],
      possibleResults: [
        TestResult(
          id: _uuid.v4(),
          text: 'System checks out - no issues found',
          interpretation: 'Component appears to be functioning correctly',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Found potential issue requiring further testing',
          interpretation: 'Additional diagnosis needed',
        ),
        TestResult(
          id: _uuid.v4(),
          text: 'Confirmed problem with requested component',
          interpretation: 'Issue identified - repair recommended',
        ),
      ],
      estimatedTimeMinutes: 30,
      createdAt: DateTime.now(),
    );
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
}
