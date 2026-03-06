import 'package:mychanic/models/responses/ai_response.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';

/// Response containing a generated diagnostic test
///
/// Contains the TestNode with all the information needed to perform
/// the diagnostic test (instructions, tools, possible outcomes, etc.)
class GenerateTestResponse extends AIResponse {
  /// The generated test node with all diagnostic information
  final TestNode test;

  GenerateTestResponse({
    required this.test,
    required super.rawContent,
    required super.generatedAt,
    super.error,
  });

  Map<String, dynamic> toJson() => {
        'rawContent': rawContent,
        'generatedAt': generatedAt.toIso8601String(),
        'error': error,
        'test': test.toJson(),
      };

  factory GenerateTestResponse.fromJson(Map<String, dynamic> json) {
    return GenerateTestResponse(
      rawContent: json['rawContent'] ?? '',
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      error: json['error'] as String?,
      test: TestNode.fromJson(json['test']),
    );
  }

  /// Factory constructor for hardcoded test data (useful for demo/testing)
  factory GenerateTestResponse.withHardcodedData({
    required String sessionId,
    required String parentId,
    required String hypothesisName,
  }) {
    final testId = '${DateTime.now().millisecondsSinceEpoch}';

    late TestNode testNode;
    if (hypothesisName.toLowerCase().contains('maf') ||
        hypothesisName.toLowerCase().contains('mass airflow')) {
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
            id: '1',
            text: 'MAF sensor is dirty or contaminated',
            interpretation:
                'Clean or replace MAF sensor. Do not touch the sensor element with bare hands.',
          ),
          TestResult(
            id: '2',
            text: 'Wiring connections are loose or corroded',
            interpretation: 'Clean connections and ensure proper contact.',
          ),
          TestResult(
            id: '3',
            text: 'MAF sensor and wiring appear normal',
            interpretation: 'May indicate electrical/software issue. Proceed to sensor replacement test.',
          ),
        ],
        estimatedTimeMinutes: 15,
        createdAt: DateTime.now(),
      );
    } else if (hypothesisName.toLowerCase().contains('vacuum')) {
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
            id: '1',
            text: 'Vacuum leak found in hoses',
            interpretation: 'Replace damaged vacuum hoses.',
          ),
          TestResult(
            id: '2',
            text: 'Intake manifold gasket appears to be leaking',
            interpretation: 'Schedule intake manifold gasket replacement.',
          ),
          TestResult(
            id: '3',
            text: 'No visible leaks found',
            interpretation: 'Leak may be internal or intermittent. Consider scope test.',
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
            id: '1',
            text: 'Component is damaged and needs replacement',
            interpretation: 'Order replacement part.',
          ),
          TestResult(
            id: '2',
            text: 'Connections are loose or corroded',
            interpretation: 'Clean and tighten connections.',
          ),
          TestResult(
            id: '3',
            text: 'Component appears normal',
            interpretation: 'Issue may be elsewhere. Continue diagnosis.',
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
}
