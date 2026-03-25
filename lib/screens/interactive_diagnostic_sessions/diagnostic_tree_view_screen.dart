import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mychanic/models/decision_tree/decision_node.dart';
import 'package:mychanic/models/decision_tree/decision_root_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_options_node.dart';
import 'package:mychanic/models/decision_tree/hypothesis_selected_node.dart';
import 'package:mychanic/models/decision_tree/test_node.dart';
import 'package:mychanic/models/decision_tree/test_result_node.dart';
import 'package:mychanic/models/decision_tree/initial_questions_node.dart';
import 'package:mychanic/models/decision_tree/user_prompt_node.dart';
import 'package:mychanic/models/decision_tree/ai_generate_options_node.dart';
import 'package:mychanic/models/decision_tree/diagnosis_node.dart';
import 'package:mychanic/providers/diagnostic_session_provider.dart';
import 'package:mychanic/utils/app_theme.dart';

/// Screen for visualizing the entire diagnostic tree structure
class DiagnosticTreeViewScreen extends ConsumerStatefulWidget {
  /// When true, this screen is the entry point for a resumed session.
  /// The back button is hidden and node taps navigate to the flow screen
  /// instead of popping.
  final bool isResuming;

  const DiagnosticTreeViewScreen({super.key, this.isResuming = false});

  @override
  ConsumerState<DiagnosticTreeViewScreen> createState() =>
      _DiagnosticTreeViewScreenState();
}

class _DiagnosticTreeViewScreenState
    extends ConsumerState<DiagnosticTreeViewScreen> {
  final TransformationController _transformationController =
      TransformationController();
  final GlobalKey _viewerChildKey = GlobalKey();
  bool _initialScrollDone = false;

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  /// After the first frame, position the view so the root node (top‑center
  /// of the tree content) is visible at the top of the viewport.
  void _scrollToRoot(BuildContext viewerContext) {
    if (_initialScrollDone) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final childBox =
          _viewerChildKey.currentContext?.findRenderObject() as RenderBox?;
      final viewerBox = viewerContext.findRenderObject() as RenderBox?;
      if (childBox == null || viewerBox == null) return;

      final childWidth = childBox.size.width;
      final viewportWidth = viewerBox.size.width;

      // Center horizontally, start at the very top of the content.
      final tx = -(childWidth / 2 - viewportWidth / 2);
      const ty = -32.0; // offset by the padding so root node is near the top

      _transformationController.value = Matrix4.identity()..translate(tx, ty);

      _initialScrollDone = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(diagnosticSessionProvider);

    if (state.rootNode == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Diagnostic Tree')),
        body: const Center(child: Text('No diagnostic tree available')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Diagnostic Tree'),
            if (widget.isResuming)
              const Text(
                'Tap a node to resume from that point',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: !widget.isResuming,
      ),
      body: Column(
        children: [
          // Legend
          Container(
            padding: const EdgeInsets.all(16),
            color: AppTheme.backgroundGray,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tree Legend',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                Column(
                  children: [
                    // Row 1
                    Row(
                      children: [
                        Expanded(
                          child: _buildLegendItem(
                            Icons.source,
                            'Session Start',
                            AppTheme.mychanicBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildLegendItem(
                            Icons.hub,
                            'Hypotheses',
                            AppTheme.techBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildLegendItem(
                            Icons.check_circle,
                            'Selected Hyp.',
                            AppTheme.dtcCode,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Row 2
                    Row(
                      children: [
                        Expanded(
                          child: _buildLegendItem(
                            Icons.science,
                            'Test',
                            AppTheme.warningOrange,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildLegendItem(
                            Icons.assessment,
                            'Test Result',
                            AppTheme.errorRed,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildLegendItem(
                            Icons.question_answer,
                            'User Pivot',
                            AppTheme.vehicleInfo,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Row 3
                    Row(
                      children: [
                        Expanded(
                          child: _buildLegendItem(
                            Icons.medical_services,
                            'Diagnosis',
                            AppTheme.successGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Row 4
                    Row(
                      children: [
                        Expanded(
                          child: _buildLegendItem(
                            Icons.list_alt,
                            'Initial Questions',
                            const Color(0xFF6366F1),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Tree content
          Expanded(
            child: Builder(
              builder: (viewerContext) {
                _scrollToRoot(viewerContext);
                return InteractiveViewer(
                  transformationController: _transformationController,
                  boundaryMargin: const EdgeInsets.all(100),
                  minScale: 0.1,
                  maxScale: 4.0,
                  constrained: false,
                  child: Center(
                    child: Padding(
                      key: _viewerChildKey,
                      padding: const EdgeInsets.all(32),
                      child: _buildVerticalTreeNode(
                        context,
                        ref,
                        state.rootNode!,
                        state.currentNode,
                        widget.isResuming,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  /// Height of the vertical stub from parent down to the horizontal bar
  static const double _stubHeight = 16.0;

  /// Height of each child's drop connector (horizontal bar to child node)
  static const double _dropHeight = 16.0;

  /// Horizontal padding on each side of a child subtree (half the gap between siblings)
  static const double _childPadH = 20.0;

  /// Connector line thickness
  static const double _lineWidth = 2.5;

  /// Connector line color
  static const Color _lineColor = AppTheme.mediumGray;

  Widget _buildVerticalTreeNode(
    BuildContext context,
    WidgetRef ref,
    DecisionNode node,
    DecisionNode? currentNode,
    bool isResuming,
  ) {
    final isCurrent = node.id == currentNode?.id;
    final (icon, color, label) = _getNodeDisplay(node);
    final hasChildren = node.children.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Node card
        _buildNodeCard(context, ref, node, isCurrent, icon, color, label, isResuming),

        // Children with connectors
        if (hasChildren) ...[
          // Vertical stub from parent down
          Container(width: _lineWidth, height: _stubHeight, color: _lineColor),
          if (node.children.length == 1)
            // Single child — just a vertical line continuing down
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _lineWidth,
                  height: _dropHeight,
                  color: _lineColor,
                ),
                _buildVerticalTreeNode(
                  context,
                  ref,
                  node.children[0],
                  currentNode,
                  isResuming,
                ),
              ],
            )
          else
            // Multiple children with branching connectors
            // Use a Stack to overlay a single horizontal bar across all children
            _buildMultiChildBranch(context, ref, node.children, currentNode, isResuming),
        ],
      ],
    );
  }

  /// Builds the multi-child branching section.
  ///
  /// Delegates to [_MultiChildBranch] so it can use GlobalKeys to
  /// measure each child's center position after layout and paint the
  /// horizontal bar exactly from first child center to last child center.
  Widget _buildMultiChildBranch(
    BuildContext context,
    WidgetRef ref,
    List<DecisionNode> children,
    DecisionNode? currentNode,
    bool isResuming,
  ) {
    return _MultiChildBranch(
      lineColor: _lineColor,
      lineWidth: _lineWidth,
      childPadH: _childPadH,
      dropHeight: _dropHeight,
      children: [
        for (final child in children)
          _buildVerticalTreeNode(context, ref, child, currentNode, isResuming),
      ],
    );
  }

  // _buildChildBranch is no longer used; children are built directly
  // inside _buildMultiChildBranch → _MultiChildBranch.

  Widget _buildNodeCard(
    BuildContext context,
    WidgetRef ref,
    DecisionNode node,
    bool isCurrent,
    IconData icon,
    Color color,
    String label,
    bool isResuming,
  ) {
    final isRootNode = node is RootNode;
    final isHypothesisSelected = node is HypothesisSelectedNode;
    final isTestResult = node is TestResultNode;
    final isInitialQuestions = node is InitialQuestionsNode;
    final isNonClickable = isRootNode || isHypothesisSelected || isTestResult || isInitialQuestions;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: isNonClickable
          ? null
          : () {
              ref
                  .read(diagnosticSessionProvider.notifier)
                  .navigateToNode(node, pushToHistory: true);
              if (isResuming) {
                context.go('/interactive-diagnostic-flow');
              } else {
                Navigator.pop(context);
              }
            },
      child: Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isCurrent ? color.withOpacity(0.15) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCurrent ? color : AppTheme.lightGray,
            width: isCurrent ? 3 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isCurrent ? color : Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              _getNodeSummary(node),
              style: const TextStyle(fontSize: 10, color: AppTheme.mediumGray),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            if (isCurrent) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'CURRENT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  (IconData, Color, String) _getNodeDisplay(DecisionNode node) {
    if (node is RootNode) {
      return (Icons.source, AppTheme.mychanicBlue, 'Session Start');
    } else if (node is HypothesisOptionsNode) {
      return (Icons.hub, AppTheme.techBlue, 'Hypothesis Options');
    } else if (node is HypothesisSelectedNode) {
      return (Icons.check_circle, AppTheme.dtcCode, 'Selected Hypothesis');
    } else if (node is InitialQuestionsNode) {
      return (Icons.list_alt, const Color(0xFF6366F1), 'Initial Questions');
    } else if (node is TestNode) {
      return (Icons.science, AppTheme.warningOrange, 'Test');
    } else if (node is TestResultNode) {
      return (Icons.assessment, AppTheme.errorRed, 'Test Result');
    } else if (node is UserPromptNode) {
      return (Icons.question_answer, AppTheme.vehicleInfo, 'User Pivot');
    } else if (node is DiagnosisNode) {
      return (Icons.medical_services, AppTheme.successGreen, 'Diagnosis');
    }
    return (Icons.help, AppTheme.mediumGray, 'Unknown');
  }

  String _getNodeSummary(DecisionNode node) {
    if (node is RootNode) {
      return '${node.vehicleInfo.year} ${node.vehicleInfo.make} ${node.vehicleInfo.model}';
    } else if (node is HypothesisOptionsNode) {
      return '${node.options.length} options';
    } else if (node is HypothesisSelectedNode) {
      return node.selectedName;
    } else if (node is InitialQuestionsNode) {
      return 'Initial diagnostic questions';
    } else if (node is TestNode) {
      return node.instruction;
    } else if (node is TestResultNode) {
      return 'Result: ${node.selectedText}';
    } else if (node is UserPromptNode) {
      return node.promptText;
    } else if (node is AIGeneratedOptionsNode) {
      return '${node.options.length} options';
    } else if (node is DiagnosisNode) {
      return '${node.confidence}% - ${node.repairRecommendation}';
    }
    return '';
  }
}

/// A StatefulWidget that lays out multiple child subtrees in a Row,
/// then paints a horizontal bar exactly from the center of the first
/// child column to the center of the last child column.
///
/// Each child also gets a vertical drop line from the bar down to the
/// subtree below it.
class _MultiChildBranch extends StatefulWidget {
  final List<Widget> children;
  final Color lineColor;
  final double lineWidth;
  final double childPadH;
  final double dropHeight;

  const _MultiChildBranch({
    required this.children,
    required this.lineColor,
    required this.lineWidth,
    required this.childPadH,
    required this.dropHeight,
  });

  @override
  State<_MultiChildBranch> createState() => _MultiChildBranchState();
}

class _MultiChildBranchState extends State<_MultiChildBranch> {
  late List<GlobalKey> _keys;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.children.length, (_) => GlobalKey());
  }

  @override
  void didUpdateWidget(covariant _MultiChildBranch old) {
    super.didUpdateWidget(old);
    if (old.children.length != widget.children.length) {
      _keys = List.generate(widget.children.length, (_) => GlobalKey());
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _MeasuredBarPainter(
        keys: _keys,
        lineColor: widget.lineColor,
        lineWidth: widget.lineWidth,
        dropHeight: widget.dropHeight,
        repaintNotifier: ValueNotifier(0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < widget.children.length; i++)
            IntrinsicWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Anchor key on the vertical drop so we can measure its center
                  SizedBox(
                    key: _keys[i],
                    height: widget.dropHeight,
                    child: Center(
                      child: Container(
                        width: widget.lineWidth,
                        height: widget.dropHeight,
                        color: widget.lineColor,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: widget.childPadH),
                    child: widget.children[i],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Painter that reads the center-X of each child's drop-line SizedBox
/// (via GlobalKey) and draws the horizontal bar between the first and last.
class _MeasuredBarPainter extends CustomPainter {
  final List<GlobalKey> keys;
  final Color lineColor;
  final double lineWidth;
  final double dropHeight;
  final ValueNotifier<int> repaintNotifier;

  _MeasuredBarPainter({
    required this.keys,
    required this.lineColor,
    required this.lineWidth,
    required this.dropHeight,
    required this.repaintNotifier,
  }) : super(repaint: repaintNotifier);

  double? _centerX(GlobalKey key, RenderBox ancestor) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final offset = box.localToGlobal(Offset.zero, ancestor: ancestor);
    return offset.dx + box.size.width / 2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (keys.length < 2) return;

    // Find this painter's own RenderBox as the coordinate ancestor
    final firstCtx = keys.first.currentContext;
    if (firstCtx == null) return;
    RenderBox? ancestor;
    firstCtx.visitAncestorElements((element) {
      final obj = element.renderObject;
      if (obj is RenderBox && obj.hasSize && obj.size.width >= size.width - 1) {
        ancestor = obj;
        return false; // stop
      }
      return true;
    });
    if (ancestor == null) return;

    final firstX = _centerX(keys.first, ancestor!);
    final lastX = _centerX(keys.last, ancestor!);
    if (firstX == null || lastX == null) return;

    final y = lineWidth / 2; // top of the drop area
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = lineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(firstX, y), Offset(lastX, y), paint);
  }

  @override
  bool shouldRepaint(covariant _MeasuredBarPainter old) => true;
}
