import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import 'genogram_layout.dart';
import 'genogram_widgets.dart';
import 'tree_layout.dart';
import 'unified_registry_search.dart';

class FamilyTreeCanvas extends StatefulWidget {
  const FamilyTreeCanvas({super.key});

  @override
  State<FamilyTreeCanvas> createState() => _FamilyTreeCanvasState();
}

class _FamilyTreeCanvasState extends State<FamilyTreeCanvas> {
  static const double _handlePad = 24.0;

  final TransformationController _transformController = TransformationController();
  final GlobalKey _canvasKey = GlobalKey();
  int _handledCenterRequestId = -1;
  Size _viewportSize = Size.zero;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _centerOn(Offset canvasPoint, {double scale = 1.0}) {
    if (_viewportSize == Size.zero) return;
    final tx = _viewportSize.width / 2 - canvasPoint.dx * scale;
    final ty = _viewportSize.height / 2 - canvasPoint.dy * scale;
    final matrix = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(scale, scale, 1.0);
    _transformController.value = matrix;
  }

  void _zoomBy(double factor) {
    final current = _transformController.value.clone();
    final curScale = current.getMaxScaleOnAxis();
    final nextScale = (curScale * factor).clamp(0.3, 2.4);
    final ratio = nextScale / curScale;

    final focal = Offset(_viewportSize.width / 2, _viewportSize.height / 2);
    final focalMatrix = Matrix4.identity()
      ..translate(focal.dx, focal.dy)
      ..scale(ratio, ratio, 1.0)
      ..translate(-focal.dx, -focal.dy);
    _transformController.value = focalMatrix * current;
  }

  GraphEdge? _hitTestUnlinkableEdge(
    Offset canvasPoint,
    List<GraphEdge> edges,
    Map<int, Offset> positions,
    CanvasDisplayMode displayMode,
  ) {
    const threshold = 14.0;
    final isGenogram = displayMode == CanvasDisplayMode.genogram;
    final nodeW = isGenogram ? GenogramMetrics.boxWidth : TreeLayoutMetrics.nodeWidth;
    final nodeH = isGenogram ? GenogramMetrics.boxHeight : TreeLayoutMetrics.nodeHeight;

    GraphEdge? best;
    double bestDist = threshold;

    for (final edge in edges) {
      if (edge.edgeType != EdgeType.fatherOf &&
          edge.edgeType != EdgeType.motherOf &&
          edge.edgeType != EdgeType.spouseOf &&
          !(isGenogram && edge.edgeType == EdgeType.formerSpouseOf)) {
        continue;
      }
      final srcPos = positions[edge.sourceId];
      final dstPos = positions[edge.targetId];
      if (srcPos == null || dstPos == null) continue;

      if (isGenogram && (edge.edgeType == EdgeType.spouseOf || edge.edgeType == EdgeType.formerSpouseOf)) {
        final barY = math.max(srcPos.dy + nodeH, dstPos.dy + nodeH) + 18.0;
        final minX = math.min(srcPos.dx + nodeW / 2, dstPos.dx + nodeW / 2);
        final maxX = math.max(srcPos.dx + nodeW / 2, dstPos.dx + nodeW / 2);
        if (canvasPoint.dx >= minX - 8 && canvasPoint.dx <= maxX + 8) {
          final dy = (canvasPoint.dy - barY).abs();
          if (dy < bestDist) {
            bestDist = dy;
            best = edge;
          }
        }
        continue;
      }

      final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, nodeW, nodeH);
      final dstRect = Rect.fromLTWH(dstPos.dx, dstPos.dy, nodeW, nodeH);
      final (start, end, verticalAxis) = computeDynamicPorts(srcRect, dstRect);
      final path = buildConnectorPath(start, end, verticalAxis);
      for (final metric in path.computeMetrics()) {
        const samples = 24;
        for (int i = 0; i <= samples; i++) {
          final tangent = metric.getTangentForOffset(metric.length * i / samples);
          if (tangent == null) continue;
          final d = (tangent.position - canvasPoint).distance;
          if (d < bestDist) {
            bestDist = d;
            best = edge;
          }
        }
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);

        if (controller.centerRequestId != _handledCenterRequestId) {
          _handledCenterRequestId = controller.centerRequestId;
          final target = controller.lastCenterTarget;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final scale = controller.visibleNodes.length <= 1 ? 1.0 : (controller.visibleNodes.length > 8 ? 0.85 : 0.96);
            _centerOn(target, scale: scale);
          });
        }

        final isGenogram = controller.displayMode == CanvasDisplayMode.genogram;
        final nodeW = controller.currentNodeWidth;
        final nodeH = controller.currentNodeHeight;

        final nodes = controller.visibleNodes;
        final positions = controller.nodePositions;
        final edges = controller.edges;
        // Household group frames are rendered ONLY in Cards mode (never behind Genogram shapes).
        final frames = isGenogram ? const <HouseholdFrame>[] : controller.activeFrames;
        final frameById = <int, HouseholdFrame>{for (final f in frames) f.householdId: f};
        final flagged = controller.flaggedSeverityByNodeId;
        // Strictly click-driven selection focus set (null when nothing is selected).
        final focusRelatedIds = controller.activeFocusRelatedIds;

        final isInteracting = controller.draggingNodeId != null;

        final orderedNodes = [...nodes]..sort((a, b) {
            final scoreA = a.id == controller.draggingNodeId
                ? 2
                : (a.id == controller.selectedNode?.id ? 1 : 0);
            final scoreB = b.id == controller.draggingNodeId
                ? 2
                : (b.id == controller.selectedNode?.id ? 1 : 0);
            return scoreA.compareTo(scoreB);
          });

        final selectedEdge = controller.selectedEdge;

        final selectedNodeHasPrevHh = (controller.selectedNodeHistory?.memberId == controller.selectedNode?.id) &&
            (controller.selectedNodeHistory?.previousHouseholds.isNotEmpty ?? false);

        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: palette.canvasBg,
                child: InteractiveViewer(
                  transformationController: _transformController,
                  constrained: false,
                  panEnabled: !isInteracting,
                  scaleEnabled: !isInteracting,
                  boundaryMargin: const EdgeInsets.all(600),
                  minScale: 0.3,
                  maxScale: 2.4,
                  child: SizedBox(
                    key: _canvasKey,
                    width: TreeLayoutMetrics.canvasWidth,
                    height: TreeLayoutMetrics.canvasHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Edge routing, grid, and blank-space click-to-deselect handler
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTapUp: (details) {
                              if (controller.draggingNodeId != null) return;
                              final hit = _hitTestUnlinkableEdge(
                                details.localPosition,
                                edges,
                                positions,
                                controller.displayMode,
                              );
                              if (hit != null) {
                                controller.selectEdge(hit);
                              } else {
                                // Clicking blank canvas clears node selection & restores full opacity.
                                controller.clearSelection();
                              }
                            },
                            child: CustomPaint(
                              painter: isGenogram
                                  ? GenogramEdgesPainter(
                                      nodes: nodes,
                                      positions: positions,
                                      edges: edges,
                                      palette: palette,
                                      selectedEdge: selectedEdge,
                                      focusRelatedIds: focusRelatedIds,
                                    )
                                  : _CardEdgesPainter(
                                      positions: positions,
                                      edges: edges,
                                      frames: frames,
                                      frameById: frameById,
                                      palette: palette,
                                      selectedEdge: selectedEdge,
                                      focusRelatedIds: focusRelatedIds,
                                      selectedHouseholdId: controller.selectedHousehold?.id,
                                    ),
                            ),
                          ),
                        ),

                        // 2. Household frame headers (Cards mode ONLY — read-only inspection)
                        if (!isGenogram)
                          for (final frame in frames)
                            Positioned(
                              left: frame.rect.left + 10,
                              top: frame.rect.top + 6,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => controller.selectHouseholdFrame(frame),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        frame.serialNumber,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: palette.accent,
                                        ),
                                      ),
                                      if (frame.subtitle.isNotEmpty)
                                        Text(
                                          '  ·  ${frame.subtitle}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                            color: palette.textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                        // 3. Read-only citizen nodes (visual rearrangement drag only; zero linking/mutation)
                        for (final node in orderedNodes)
                          if (positions[node.id] case final Offset pos)
                            Positioned(
                              key: ValueKey('node-${node.id}'),
                              left: pos.dx - _handlePad,
                              top: pos.dy - _handlePad,
                              width: nodeW + _handlePad * 2,
                              height: nodeH + _handlePad * 2,
                              child: _DraggableNodeWithHandles(
                                node: node,
                                nodeWidth: nodeW,
                                nodeHeight: nodeH,
                                displayMode: controller.displayMode,
                                viewMode: controller.viewMode,
                                palette: palette,
                                handlePad: _handlePad,
                                isSelected: controller.selectedNode?.id == node.id,
                                isDragging: controller.draggingNodeId == node.id,
                                isDimmed: focusRelatedIds != null && !focusRelatedIds.contains(node.id),
                                isAiMatch: controller.aiMatchedNodeIds.contains(node.id),
                                showPrevHhBadge: isGenogram &&
                                    controller.showHistory &&
                                    controller.selectedNode?.id == node.id &&
                                    selectedNodeHasPrevHh,
                                flaggedSeverity: flagged[node.id],
                                findingCount: controller.findingCountForNode(node.id),
                                hasChildrenOnCanvas: controller.hasChildrenOnCanvas(node.id),
                                isCollapsed: controller.isBranchCollapsed(node.id),
                                hiddenDescendantCount: controller.hiddenDescendantCount(node.id),
                                upState: controller.directionState(node, RelationDirection.up),
                                downState: controller.directionState(node, RelationDirection.down),
                                leftState: controller.directionState(node, RelationDirection.left),
                                rightState: controller.directionState(node, RelationDirection.right),
                                isUpLoading: controller.isDirectionExpanding(node.id, RelationDirection.up),
                                isDownLoading: controller.isDirectionExpanding(node.id, RelationDirection.down),
                                isLeftLoading: controller.isDirectionExpanding(node.id, RelationDirection.left),
                                isRightLoading: controller.isDirectionExpanding(node.id, RelationDirection.right),
                                onTap: () => controller.selectNode(node, openDrawer: true),
                                onPanStart: () => controller.startDraggingNode(node.id),
                                onPanUpdate: (delta) => controller.moveNodeBy(node.id, delta),
                                onPanEnd: controller.endDraggingNode,
                                onToggleCollapse: () => controller.toggleCollapseBranch(node.id),
                                onExpand: (dir) => controller.expandDirection(node.id, dir),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            if (nodes.isEmpty && (isGenogram || controller.emptyHouseholds.isEmpty) && !controller.isLoadingGraph)
              Center(
                child: _EmptyCanvasPrompt(
                  palette: palette,
                  controller: controller,
                ),
              ),

            if (controller.infoMessage != null)
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  elevation: 1,
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.info_outline_rounded, size: 14, color: palette.accent),
                        const SizedBox(width: 6),
                        Text(controller.infoMessage!, style: TextStyle(fontSize: 11.5, color: palette.textSecondary)),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: controller.clearInfo,
                          child: Icon(Icons.close_rounded, size: 14, color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Bottom-left zoom toolbar & collapsible Legend pill
            Positioned(
              bottom: 14,
              left: 14,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Material(
                    elevation: 1.5,
                    color: palette.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'ချုံ့မည်',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.remove_rounded, size: 17, color: palette.textSecondary),
                          onPressed: () => _zoomBy(0.82),
                        ),
                        IconButton(
                          tooltip: 'အလယ်ဗဟိုသို့ ညှိမည်',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.center_focus_strong_rounded, size: 17, color: palette.textSecondary),
                          onPressed: () => _centerOn(controller.lastCenterTarget, scale: 0.95),
                        ),
                        IconButton(
                          tooltip: 'ချဲ့မည်',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.add_rounded, size: 17, color: palette.textSecondary),
                          onPressed: () => _zoomBy(1.22),
                        ),
                      ],
                    ),
                  ),
                  GenogramLegendPill(showHistory: controller.showHistory),
                ],
              ),
            ),

            if (controller.isLoadingGraph)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2.5),
              ),
          ],
        );
      },
    );
  }
}

class _DraggableNodeWithHandles extends StatelessWidget {
  const _DraggableNodeWithHandles({
    required this.node,
    required this.nodeWidth,
    required this.nodeHeight,
    required this.displayMode,
    required this.viewMode,
    required this.palette,
    required this.handlePad,
    required this.isSelected,
    required this.isDragging,
    required this.isDimmed,
    this.isAiMatch = false,
    required this.showPrevHhBadge,
    this.flaggedSeverity,
    required this.findingCount,
    required this.hasChildrenOnCanvas,
    required this.isCollapsed,
    required this.hiddenDescendantCount,
    required this.upState,
    required this.downState,
    required this.leftState,
    required this.rightState,
    required this.isUpLoading,
    required this.isDownLoading,
    required this.isLeftLoading,
    required this.isRightLoading,
    required this.onTap,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onToggleCollapse,
    required this.onExpand,
  });

  final MemberNode node;
  final double nodeWidth;
  final double nodeHeight;
  final CanvasDisplayMode displayMode;
  final ViewMode viewMode;
  final MyanPassPalette palette;
  final double handlePad;
  final bool isSelected;
  final bool isDragging;
  final bool isDimmed;
  final bool isAiMatch;
  final bool showPrevHhBadge;
  final Severity? flaggedSeverity;
  final int findingCount;
  final bool hasChildrenOnCanvas;
  final bool isCollapsed;
  final int hiddenDescendantCount;
  final (bool, String) upState;
  final (bool, String) downState;
  final (bool, String) leftState;
  final (bool, String) rightState;
  final bool isUpLoading;
  final bool isDownLoading;
  final bool isLeftLoading;
  final bool isRightLoading;
  final VoidCallback onTap;
  final VoidCallback onPanStart;
  final ValueChanged<Offset> onPanUpdate;
  final VoidCallback onPanEnd;
  final VoidCallback onToggleCollapse;
  final ValueChanged<RelationDirection> onExpand;

  @override
  Widget build(BuildContext context) {
    // Strictly click-selection driven controls (read-only directional expansion).
    final showHandles = isSelected ||
        isUpLoading ||
        isDownLoading ||
        isLeftLoading ||
        isRightLoading;

    final isGenogram = displayMode == CanvasDisplayMode.genogram;
    final isDeceased = node.effectiveDeceased;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 140),
      opacity: isDimmed ? 0.25 : 1.0,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.all(handlePad),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onPanStart: (_) => onPanStart(),
              onPanUpdate: (details) => onPanUpdate(details.delta),
              onPanEnd: (_) => onPanEnd(),
              onPanCancel: onPanEnd,
              child: MouseRegion(
                cursor: isDragging ? SystemMouseCursors.grabbing : SystemMouseCursors.click,
                child: isGenogram
                    ? _buildGenogramNodeBody(node, isDeceased, palette)
                    : _buildCardNodeBody(node, isDeceased, palette),
              ),
            ),
          ),

          // Highlight pill badge on nodes matched by an AI Chat attribute filter
          if (isAiMatch && !isDragging)
            Positioned(
              top: handlePad - 10,
              left: handlePad - 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: palette.accentTeal,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [BoxShadow(color: Color(0x300F172A), blurRadius: 3, offset: Offset(0, 1))],
                ),
                child: Text(
                  'ကိုက်ညီ',
                  style: TextStyle(
                    fontSize: 7.5,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
            ),

          // Subtle tiny badge on selected node in Genogram mode when previous household history exists
          if (showPrevHhBadge && !isDragging)
            Positioned(
              top: handlePad - 8,
              left: handlePad - 8,
              child: Tooltip(
                message: 'ယခင်အိမ်ထောင်စု မှတ်တမ်းရှိပါသည် — အသေးစိတ်အကွက်ရှိ ယခင်မှတ်တမ်းများကို ကြည့်ပါ',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.pillHistoryBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.pillHistoryBorder),
                  ),
                  child: Text(
                    'ယခင်စု',
                    style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: palette.pillHistoryFg, height: 1.25),
                  ),
                ),
              ),
            ),

          // Subtle branch collapse/expand toggle when node has children on canvas
          if (hasChildrenOnCanvas && (showHandles || isCollapsed) && !isDragging)
            Positioned(
              bottom: handlePad - 10,
              right: handlePad - 6,
              child: Tooltip(
                message: isCollapsed
                    ? 'ဖုံးကွယ်ထားသော မျိုးဆက် $hiddenDescendantCount ဦးကို ဖြန့်ပြမည်'
                    : 'အကိုင်းအခက်ကို ခေါက်သိမ်းမည်',
                child: Material(
                  color: isCollapsed ? palette.accent : palette.surface,
                  shape: StadiumBorder(side: BorderSide(color: palette.accent, width: 1.1)),
                  elevation: 1.5,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: onToggleCollapse,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      child: Text(
                        isCollapsed ? '+$hiddenDescendantCount' : '−',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isCollapsed
                              ? (palette.isDark ? const Color(0xFF0F172A) : Colors.white)
                              : palette.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // 4-way click-to-branch directional buttons (read-only expansion on selected node)
          if (showHandles && !isDragging) ...[
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_up_rounded,
                  palette: palette,
                  enabled: upState.$1,
                  tooltip: upState.$2,
                  loading: isUpLoading,
                  onTap: () => onExpand(RelationDirection.up),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  palette: palette,
                  enabled: downState.$1,
                  tooltip: downState.$2,
                  loading: isDownLoading,
                  onTap: () => onExpand(RelationDirection.down),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_left_rounded,
                  palette: palette,
                  enabled: leftState.$1,
                  tooltip: leftState.$2,
                  loading: isLeftLoading,
                  onTap: () => onExpand(RelationDirection.left),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_right_rounded,
                  palette: palette,
                  enabled: rightState.$1,
                  tooltip: rightState.$2,
                  loading: isRightLoading,
                  onTap: () => onExpand(RelationDirection.right),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGenogramNodeBody(MemberNode node, bool isDeceased, MyanPassPalette palette) {
    final projected = node.projectedPrimaryLabel(viewMode);
    return SizedBox(
      width: nodeWidth,
      height: nodeHeight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: isAiMatch
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.accentTeal, width: 2.2),
                    boxShadow: [
                      BoxShadow(
                        color: palette.accentTeal.withAlpha(85),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  )
                : const BoxDecoration(),
            child: GenogramSymbol(
              sex: node.sex,
              isDeceased: isDeceased,
              palette: palette,
              isSelected: isSelected,
              flaggedSeverity: flaggedSeverity,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            (node.fullNameMm != null && node.fullNameMm!.trim().isNotEmpty)
                ? node.fullNameMm!.trim()
                : node.fullNameEn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w800,
              color: isDeceased ? palette.textMuted : palette.textPrimary,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDeceased ? palette.textMuted : const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  node.compactLifespanOrAge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w600,
                    color: isDeceased ? palette.textMuted : palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (viewMode != ViewMode.standard) ...[
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: palette.viewPillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: palette.viewPillBorder),
              ),
              child: Text(
                projected,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9.0, fontWeight: FontWeight.w700, color: palette.viewPillFg),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCardNodeBody(MemberNode node, bool isDeceased, MyanPassPalette palette) {
    final borderColor = isAiMatch
        ? palette.accentTeal
        : (flaggedSeverity != null
            ? palette.severityAccent(flaggedSeverity!)
            : (isSelected
                ? palette.accent
                : (isDeceased ? palette.deceasedBorder : palette.border)));
    final bgColor = flaggedSeverity != null
        ? palette.severitySurface(flaggedSeverity!)
        : (isDeceased ? palette.deceasedFill : palette.surface);
    final isMovedOut = node.recordStatus == RecordStatus.movedOut;
    final primary = node.projectedPrimaryLabel(viewMode);
    final secondary = node.projectedSecondaryLabel(viewMode);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: nodeWidth,
      height: nodeHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: (isSelected || isAiMatch || flaggedSeverity != null) ? 2.2 : 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: isDragging
                ? const Color(0x38000000)
                : (palette.isDark ? const Color(0x28000000) : const Color(0x120F172A)),
            blurRadius: isDragging ? 14 : 4,
            offset: Offset(0, isDragging ? 6 : 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDeceased ? palette.textMuted : const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  '${node.serialNumber ?? 'မသတ်မှတ်ရသေး'} · ${node.relationshipToHead}',
                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: palette.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              if (flaggedSeverity != null)
                _SmallStatusTag(
                  label: findingCount > 1
                      ? '${flaggedSeverity!.label} ($findingCount)'
                      : flaggedSeverity!.label,
                  bg: palette.severityAccent(flaggedSeverity!),
                  fg: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                )
              else if (isDeceased)
                _SmallStatusTag(label: 'ကွယ်လွန်', bg: palette.deceasedBorder, fg: palette.isDark ? const Color(0xFF0F172A) : Colors.white)
              else if (isMovedOut)
                _SmallStatusTag(label: 'ပြောင်းရွှေ့', bg: palette.surfaceSubtle, fg: palette.textSecondary)
              else if (node.isMinorWithoutNrc)
                _SmallStatusTag(label: 'မှတ်ပုံတင်မရှိသေး', bg: palette.viewPillBg, fg: palette.viewPillFg),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                primary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isDeceased ? palette.textSecondary : palette.textPrimary,
                ),
              ),
              Text(
                secondary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: palette.textMuted),
              ),
            ],
          ),
          Row(
            children: [
              Text(
                '${node.sex} · ${node.compactLifespanOrAge}',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: palette.textSecondary),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.nrcNumber ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 9.5, fontFamily: 'monospace', color: palette.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardEdgesPainter extends CustomPainter {
  _CardEdgesPainter({
    required this.positions,
    required this.edges,
    required this.frames,
    required this.frameById,
    required this.palette,
    this.selectedEdge,
    this.focusRelatedIds,
    this.selectedHouseholdId,
  });

  final Map<int, Offset> positions;
  final List<GraphEdge> edges;
  final List<HouseholdFrame> frames;
  final Map<int, HouseholdFrame> frameById;
  final MyanPassPalette palette;
  final GraphEdge? selectedEdge;
  final Set<int>? focusRelatedIds;
  final int? selectedHouseholdId;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = palette.canvasGridDot;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }

    // Household frames (Cards mode ONLY) adapted cleanly to Light & Dark modes
    for (final frame in frames) {
      final isSelected = frame.householdId == selectedHouseholdId;
      final rrect = RRect.fromRectAndRadius(frame.rect, const Radius.circular(16));
      canvas.drawRRect(
        rrect,
        Paint()..color = palette.frameFill,
      );
      _drawDashedPath(
        canvas,
        Path()..addRRect(rrect),
        Paint()
          ..color = isSelected ? palette.accent : palette.frameBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 2.4 : 1.2,
        dash: 6,
        gap: 5,
      );
    }

    for (final edge in edges) {
      final srcPos = positions[edge.sourceId];
      if (srcPos == null) continue;
      final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
      final Rect? dstRect = edge.edgeType == EdgeType.previousHouseholdLink
          ? frameById[edge.targetId]?.rect
          : (positions[edge.targetId] != null
              ? Rect.fromLTWH(
                  positions[edge.targetId]!.dx,
                  positions[edge.targetId]!.dy,
                  TreeLayoutMetrics.nodeWidth,
                  TreeLayoutMetrics.nodeHeight,
                )
              : null);
      if (dstRect == null) continue;

      final focused = focusRelatedIds == null ||
          (focusRelatedIds!.contains(edge.sourceId) &&
              (edge.edgeType == EdgeType.previousHouseholdLink || focusRelatedIds!.contains(edge.targetId)));
      final (start, end, verticalAxis) = computeDynamicPorts(srcRect, dstRect);
      final isSelected = selectedEdge != null &&
          selectedEdge!.sourceId == edge.sourceId &&
          selectedEdge!.targetId == edge.targetId &&
          selectedEdge!.edgeType == edge.edgeType;
      final rawColor = isSelected
          ? palette.severityAccent(Severity.critical)
          : (edge.edgeType == EdgeType.formerSpouseOf
              ? palette.lineDivorced
              : (edge.edgeType == EdgeType.previousHouseholdLink
                  ? palette.lineHistory
                  : edgeColor(edge.edgeType)));
      final color = rawColor.withAlpha(focused ? 225 : 60);
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 3.0 : (edge.edgeType.isHistorical ? 1.6 : 1.8);

      final path = buildConnectorPath(start, end, verticalAxis);
      if (edge.edgeType.isHistorical || edge.edgeType == EdgeType.crossHouseholdLink || edge.edgeType == EdgeType.sameHousehold) {
        _drawDashedPath(canvas, path, paint, dash: 5, gap: 5);
      } else {
        canvas.drawPath(path, paint);
      }

      if (edge.edgeType == EdgeType.previousHouseholdLink || edge.edgeType == EdgeType.formerSpouseOf) {
        final metrics = path.computeMetrics().toList();
        if (metrics.isNotEmpty && metrics.first.length >= 30) {
          final mid = metrics.first.getTangentForOffset(metrics.first.length / 2)?.position;
          if (mid != null) {
            final isDiv = edge.edgeType == EdgeType.formerSpouseOf;
            _drawPill(
              canvas,
              mid,
              isDiv ? (edge.label ?? 'ကွာရှင်းပြီး') : 'ယခင်အိမ်ထောင်စု',
              bg: isDiv ? palette.pillDivorcedBg : palette.pillHistoryBg,
              fg: isDiv ? palette.pillDivorcedFg : palette.pillHistoryFg,
              border: isDiv ? palette.pillDivorcedBorder : palette.pillHistoryBorder,
            );
          }
        }
      }
    }
  }

  void _drawPill(Canvas canvas, Offset center, String text, {required Color bg, required Color fg, required Color border}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg, height: 1.3)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(center: center, width: tp.width + 12, height: tp.height + 5);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(999));
    canvas.drawRRect(rr, Paint()..color = bg);
    canvas.drawRRect(rr, Paint()..color = border..style = PaintingStyle.stroke..strokeWidth = 1.0);
    tp.paint(canvas, Offset(rect.left + 6, rect.top + 2.5));
  }

  void _drawDashedPath(Canvas canvas, Path source, Paint paint, {double dash = 6, double gap = 4}) {
    for (final metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CardEdgesPainter oldDelegate) => true;
}

Path buildConnectorPath(Offset p1, Offset p2, bool verticalAxis) {
  final path = Path()..moveTo(p1.dx, p1.dy);
  if (verticalAxis) {
    final ctrl = math.max(32.0, (p2.dy - p1.dy).abs() * 0.48);
    final c1y = p2.dy >= p1.dy ? p1.dy + ctrl : p1.dy - ctrl;
    final c2y = p2.dy >= p1.dy ? p2.dy - ctrl : p2.dy + ctrl;
    path.cubicTo(p1.dx, c1y, p2.dx, c2y, p2.dx, p2.dy);
  } else {
    final ctrl = math.max(32.0, (p2.dx - p1.dx).abs() * 0.48);
    final c1x = p2.dx >= p1.dx ? p1.dx + ctrl : p1.dx - ctrl;
    final c2x = p2.dx >= p1.dx ? p2.dx - ctrl : p2.dx + ctrl;
    path.cubicTo(c1x, p1.dy, c2x, p2.dy, p2.dx, p2.dy);
  }
  return path;
}

class _BranchButton extends StatelessWidget {
  const _BranchButton({
    required this.icon,
    required this.palette,
    required this.enabled,
    required this.tooltip,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final MyanPassPalette palette;
  final bool enabled;
  final String tooltip;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = enabled ? palette.surface : palette.surfaceSubtle;
    final border = enabled ? palette.accent : palette.border;
    final fg = enabled ? palette.accent : palette.textMuted;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: CircleBorder(side: BorderSide(color: border, width: 1.2)),
        elevation: enabled ? 2 : 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: loading ? null : onTap,
          child: SizedBox(
            width: 21,
            height: 21,
            child: Center(
              child: loading
                  ? const SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.8))
                  : Icon(icon, size: 15, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCanvasPrompt extends StatelessWidget {
  const _EmptyCanvasPrompt({
    required this.palette,
    required this.controller,
  });

  final MyanPassPalette palette;
  final WorkstationController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 500),
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.isDark ? const Color(0x40000000) : const Color(0x0D0F172A),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.account_tree_outlined, color: palette.accent),
          ),
          const SizedBox(height: 14),
          Text(
            'ဆက်စပ်မှုပြဇယား',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်ဖြင့် ရှာဖွေပါ',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.6, color: palette.textMuted, height: 1.45),
          ),
          const SizedBox(height: 20),
          UnifiedRegistrySearch(
            height: 42,
            degreeOptions: const [1, 2, 3],
            selectedDegree: controller.selectedDegree,
            onDegreeChanged: controller.setSelectedDegree,
            onHouseholdSelected: (hh) => controller.selectHouseholdForGraph(
              hh.serialNumber,
              summary: hh,
            ),
            onCitizenSelected: controller.selectCitizenForGraph,
            onSubmitRaw: controller.searchUnified,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => controller.setActiveSection(AppSection.aiChat),
            icon: const Icon(Icons.auto_awesome_rounded, size: 15.5),
            label: const Text(
              'AI ဖြင့် ဆွေမျိုးစဉ်ရှာဖွေခြင်း',
              style: TextStyle(fontSize: 12.4, fontWeight: FontWeight.w700, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallStatusTag extends StatelessWidget {
  const _SmallStatusTag({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: fg, height: 1.25)),
    );
  }
}
