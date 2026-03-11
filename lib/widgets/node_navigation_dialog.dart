import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Dialog for searching and navigating to different nodes in the decision tree
class NodeNavigationDialog extends ConsumerStatefulWidget {
  const NodeNavigationDialog({super.key});

  @override
  ConsumerState<NodeNavigationDialog> createState() =>
      _NodeNavigationDialogState();
}

class _NodeNavigationDialogState extends ConsumerState<NodeNavigationDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<DecisionNode> _searchResults = [];
  bool _showAllNodes = false;

  @override
  void initState() {
    super.initState();
    _loadAllNodes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadAllNodes() {
    final notifier = ref.read(diagnosticSessionProvider.notifier);
    final allNodes = notifier.getAllNodes();
    setState(() {
      _searchResults = allNodes;
      _showAllNodes = true;
    });
  }

  void _performSearch(String query) {
    if (query.isEmpty) {
      _loadAllNodes();
      return;
    }

    final notifier = ref.read(diagnosticSessionProvider.notifier);
    final results = notifier.searchNodesByLabel(query);
    setState(() {
      _searchResults = results;
      _showAllNodes = false;
    });
  }

  void _navigateToNode(DecisionNode node) {
    ref
        .read(diagnosticSessionProvider.notifier)
        .navigateToNode(node, pushToHistory: true);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final sessionState = ref.watch(diagnosticSessionProvider);

    return Dialog(
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.navigation, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                const Text(
                  'Navigate to Node',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by node label or description...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadAllNodes();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: _performSearch,
            ),
            const SizedBox(height: 16),

            // Results count
            Text(
              _showAllNodes
                  ? 'All nodes (${_searchResults.length})'
                  : 'Found ${_searchResults.length} result(s)',
              style: const TextStyle(fontSize: 14, color: AppTheme.mediumGray),
            ),
            const SizedBox(height: 8),

            // Results list
            Expanded(
              child: _searchResults.isEmpty
                  ? const Center(
                      child: Text(
                        'No nodes found',
                        style: TextStyle(color: AppTheme.mediumGray),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final node = _searchResults[index];
                        final isCurrent =
                            node.id == sessionState.currentNode?.id;

                        return Card(
                          color: isCurrent
                              ? AppTheme.primaryColor.withOpacity(0.1)
                              : null,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: _getNodeIcon(node),
                            title: Text(
                              node.getLabel(),
                              style: TextStyle(
                                fontWeight: isCurrent
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Type: ${node.type.name}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  'ID: ${node.id.substring(0, 8)}...',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppTheme.mediumGray,
                                  ),
                                ),
                              ],
                            ),
                            trailing: isCurrent
                                ? const Chip(
                                    label: Text(
                                      'Current',
                                      style: TextStyle(fontSize: 10),
                                    ),
                                    backgroundColor: AppTheme.primaryColor,
                                    labelStyle: TextStyle(color: Colors.white),
                                  )
                                : const Icon(Icons.arrow_forward),
                            onTap: () => _navigateToNode(node),
                          ),
                        );
                      },
                    ),
            ),

            // Quick filters
            const SizedBox(height: 8),
            const Text(
              'Quick filters:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip('Tests', Icons.science, (nodes) {
                  return nodes.where((n) => n is TestNode).toList();
                }),
                _buildFilterChip('Hypotheses', Icons.lightbulb, (nodes) {
                  return nodes
                      .where((n) => n is HypothesisOptionsNode)
                      .toList();
                }),
                _buildFilterChip('Diagnoses', Icons.check_circle, (nodes) {
                  return nodes.where((n) => n is DiagnosisNode).toList();
                }),
                _buildFilterChip('Prompts', Icons.chat, (nodes) {
                  return nodes.where((n) => n is UserPromptNode).toList();
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    String label,
    IconData icon,
    List<DecisionNode> Function(List<DecisionNode>) filter,
  ) {
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: () {
        final notifier = ref.read(diagnosticSessionProvider.notifier);
        final allNodes = notifier.getAllNodes();
        final filtered = filter(allNodes);
        setState(() {
          _searchResults = filtered;
          _showAllNodes = false;
          _searchController.clear();
        });
      },
    );
  }

  Widget _getNodeIcon(DecisionNode node) {
    IconData iconData;
    Color iconColor;

    if (node is HypothesisOptionsNode) {
      iconData = Icons.lightbulb_outline;
      iconColor = AppTheme.primaryColor;
    } else if (node is TestNode) {
      iconData = Icons.science;
      iconColor = AppTheme.warningOrange;
    } else if (node is UserPromptNode) {
      iconData = Icons.chat_bubble_outline;
      iconColor = AppTheme.primaryColor;
    } else if (node is AIGeneratedOptionsNode) {
      iconData = Icons.smart_toy;
      iconColor = AppTheme.primaryColor;
    } else if (node is DiagnosisNode) {
      iconData = Icons.check_circle;
      iconColor = AppTheme.successGreen;
    } else {
      iconData = Icons.circle;
      iconColor = AppTheme.mediumGray;
    }

    return Icon(iconData, color: iconColor);
  }
}
