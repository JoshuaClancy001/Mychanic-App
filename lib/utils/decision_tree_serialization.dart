import 'package:mychanic/models/decision_tree/decision_node.dart';

/// Helper functions for serializing and deserializing decision tree nodes
/// Converts between Dart models and database JSON representations
class DecisionTreeSerialization {
  /// Convert DateTime to milliseconds since epoch (for DB storage)
  static int dateTimeToMillis(DateTime dateTime) {
    return dateTime.millisecondsSinceEpoch;
  }

  /// Convert milliseconds since epoch back to DateTime
  static DateTime millisToDateTime(int millis) {
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// Serialize a DecisionNode to a database-compatible map
  static Map<String, dynamic> nodeToJson(DecisionNode node) {
    return {
      'id': node.id,
      'session_id': node.sessionId,
      'parent_id': node.parentId,
      'node_type': _getNodeType(node),
      'depth': _calculateDepth(node),
      'created_at': node.createdAt.toUtc().toIso8601String(),
      'node_data': <String, dynamic>{},
    };
  }

  /// Get the node type string for a node instance
  static String _getNodeType(DecisionNode node) {
    final type = node.runtimeType.toString();

    if (type.contains('RootNode')) return 'root';
    if (type.contains('InitialQuestionsNode')) return 'initialQuestions';
    if (type.contains('HypothesisOptionsNode')) return 'hypothesisOptions';
    if (type.contains('HypothesisSelectedNode')) return 'hypothesisSelected';
    if (type.contains('TestNode')) return 'test';
    if (type.contains('TestResultNode')) return 'testResult';
    if (type.contains('DiagnosisNode')) return 'diagnosis';
    if (type.contains('UserPromptNode')) return 'userPrompt';
    if (type.contains('AIGeneratedOptionsNode')) return 'aiGeneratedOptions';

    return 'unknown';
  }

  /// Calculate depth of a node (distance from root)
  static int _calculateDepth(DecisionNode node) {
    // Estimate based on node type
    final nodeType = _getNodeType(node);
    switch (nodeType) {
      case 'root':
        return 0;
      case 'initialQuestions':
        return 1;
      case 'hypothesisOptions':
      case 'userPrompt':
        return 2;
      case 'hypothesisSelected':
        return 3;
      case 'test':
        return 4;
      case 'testResult':
      case 'aiGeneratedOptions':
        return 5;
      case 'diagnosis':
        return 6;
      default:
        return 1;
    }
  }

  /// Reconstruct a decision tree from a flat list of node rows
  /// Returns the root node with all children attached
  static DecisionNode? reconstructTreeFromNodes(
    List<Map<String, dynamic>> nodeRows,
  ) {
    if (nodeRows.isEmpty) return null;

    // Create map of all nodes by ID for quick lookup
    final nodesById = <String, DecisionNode>{};
    DecisionNode? rootNode;

    // First pass: Create all node objects
    for (final row in nodeRows) {
      final node = _deserializeNode(row);
      if (node != null) {
        nodesById[node.id] = node;

        // Find root
        if (node.parentId == null || row['node_type'] == 'root') {
          rootNode = node;
        }
      }
    }

    if (rootNode == null) return null;

    // Second pass: Link parent-child relationships
    for (final row in nodeRows) {
      final nodeId = row['id'] as String;
      final parentId = row['parent_id'] as String?;

      if (parentId != null) {
        final child = nodesById[nodeId];
        final parent = nodesById[parentId];

        if (child != null && parent != null) {
          parent.addChild(child);
        }
      }
    }

    return rootNode;
  }

  /// Deserialize a database node row to a DecisionNode
  /// Uses the existing DecisionNode.fromJson factory which handles all node types
  static DecisionNode? _deserializeNode(Map<String, dynamic> row) {
    try {
      final nodeData = row['node_data'] as Map<String, dynamic>;
      // Add the node type to the data so fromJson can deserialize correctly
      nodeData['type'] = row['node_type'];
      return DecisionNode.fromJson(nodeData);
    } catch (e) {
      return null;
    }
  }

  /// Convert a batch of DecisionNode objects to database format
  static List<Map<String, dynamic>> nodesToJsonList(List<DecisionNode> nodes) {
    return nodes.map((node) => nodeToJson(node)).toList();
  }
}
