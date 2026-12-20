import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import 'entity_forms.dart';
import 'genogram_layout.dart';
import 'genogram_widgets.dart';
import 'tree_layout.dart';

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

  Offset? _globalToCanvas(Offset globalPosition) {
    final renderBox = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return null;
    return renderBox.globalToLocal(globalPosition);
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

  Offset? _edgeMidpoint(
    GraphEdge edge,
    Map<int, Offset> positions,
    Map<int, HouseholdFrame> frameById,
    CanvasDisplayMode displayMode,
  ) {
    final isGenogram = displayMode == CanvasDisplayMode.genogram;
    final nodeW = isGenogram ? GenogramMetrics.boxWidth : TreeLayoutMetrics.nodeWidth;
    final nodeH = isGenogram ? GenogramMetrics.boxHeight : TreeLayoutMetrics.nodeHeight;

    final srcPos = positions[edge.sourceId];
    if (srcPos == null) return null;

    if (isGenogram && (edge.edgeType == EdgeType.spouseOf || edge.edgeType == EdgeType.formerSpouseOf)) {
      final dstPos = positions[edge.targetId];
      if (dstPos == null) return null;
      final barY = math.max(srcPos.dy + nodeH, dstPos.dy + nodeH) + 18.0;
      return Offset((srcPos.dx + dstPos.dx + nodeW) / 2, barY);
    }

    final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, nodeW, nodeH);
    final Rect? dstRect = edge.edgeType == EdgeType.previousHouseholdLink
        ? frameById[edge.targetId]?.rect
        : (positions[edge.targetId] != null
            ? Rect.fromLTWH(positions[edge.targetId]!.dx, positions[edge.targetId]!.dy, nodeW, nodeH)
            : null);
    if (dstRect == null) return null;

    final (start, end, verticalAxis) = computeDynamicPorts(srcRect, dstRect);
    final path = buildConnectorPath(start, end, verticalAxis);
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return (start + end) / 2;
    return metrics.first.getTangentForOffset(metrics.first.length / 2)?.position ?? (start + end) / 2;
  }

  Future<void> _confirmUnlink(BuildContext context, WorkstationController controller, GraphEdge edge) async {
    final palette = MyanPassPalette.of(context);
    final src = controller.findNodeById(edge.sourceId)?.fullNameEn ?? '#${edge.sourceId}';
    final dst = controller.findNodeById(edge.targetId)?.fullNameEn ?? '#${edge.targetId}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ဆက်စပ်မှု ချိတ်ဆက်ချက် ဖျက်သိမ်းမည်', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: Text(
          '"$src" နှင့် "$dst" အကြား ${edge.edgeType.label} ချိတ်ဆက်မှုကို ဖြုတ်သိမ်းမည်လား?\nနိုင်ငံသားမှတ်တမ်း နှစ်ခုစလုံးကို မဖျက်ပါ။',
          style: TextStyle(fontSize: 13, color: palette.textSecondary, height: 1.35),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('မလုပ်တော့ပါ')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('ဖြုတ်သိမ်းမည်'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.unlinkEdge(edge);
    }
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

        final isLinking = controller.activeLinkSourceId != null;
        final isInteracting = controller.draggingNodeId != null || isLinking;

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
        final selectedEdgeMid = selectedEdge == null
            ? null
            : _edgeMidpoint(selectedEdge, positions, frameById, controller.displayMode);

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
                          child: IgnorePointer(
                            ignoring: isLinking,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (details) {
                                if (isLinking || controller.draggingNodeId != null) return;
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
                                        highlightedFrameId: controller.hoveredHouseholdFrameId,
                                        selectedHouseholdId: controller.selectedHousehold?.id,
                                      ),
                              ),
                            ),
                          ),
                        ),

                        // 2. Household frame headers (Cards mode ONLY)
                        if (!isGenogram)
                          for (final frame in frames)
                            Positioned(
                              left: frame.rect.left + 10,
                              top: frame.rect.top + 6,
                              child: IgnorePointer(
                                ignoring: isLinking,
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
                                        const SizedBox(width: 4),
                                        Icon(Icons.edit_outlined, size: 11, color: palette.textMuted),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                        // 3. Draggable citizen nodes (zero hover-dimming; click selects & dims unrelated)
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
                                isLinkSource: controller.activeLinkSourceId == node.id,
                                isLinkTargetHovered: controller.linkingHoveredTargetNodeId == node.id,
                                isAnyLinkActive: isLinking,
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
                                onPanEnd: () async {
                                  final targetFrame = controller.endDraggingNode();
                                  if (!isGenogram && targetFrame != null && mounted) {
                                    await showMoveHouseholdDialog(context, member: node, targetFrame: targetFrame);
                                  }
                                },
                                onLinkPointerDown: (globalPos) {
                                  final pt = _globalToCanvas(globalPos);
                                  if (pt != null) controller.startLinking(node.id, pt);
                                },
                                onLinkPointerMove: (globalPos) {
                                  final pt = _globalToCanvas(globalPos);
                                  if (pt != null) controller.updateLinkingCursor(pt);
                                },
                                onLinkPointerUp: () async {
                                  final targetNodeId = controller.linkingHoveredTargetNodeId;
                                  final targetHhId = controller.hoveredHouseholdFrameId;
                                  controller.cancelLinking();

                                  if (!mounted) return;
                                  if (targetNodeId != null) {
                                    final targetNode = controller.findNodeById(targetNodeId);
                                    if (targetNode != null) {
                                      await showLinkRelationDialog(context, source: node, target: targetNode);
                                    }
                                  } else if (!isGenogram && targetHhId != null && targetHhId != node.householdId) {
                                    HouseholdFrame? frame;
                                    for (final f in controller.activeFrames) {
                                      if (f.householdId == targetHhId) {
                                        frame = f;
                                        break;
                                      }
                                    }
                                    if (frame != null) {
                                      await showMoveHouseholdDialog(context, member: node, targetFrame: frame);
                                    }
                                  }
                                },
                                onLinkCancel: controller.cancelLinking,
                                onToggleCollapse: () => controller.toggleCollapseBranch(node.id),
                                onExpand: (dir) => controller.expandDirection(node.id, dir),
                              ),
                            ),

                        // 4. Floating Unlink chip anchored to selected edge midpoint
                        if (selectedEdge != null &&
                            selectedEdgeMid != null &&
                            !isLinking &&
                            selectedEdge.edgeType != EdgeType.formerSpouseOf)
                          Positioned(
                            left: selectedEdgeMid.dx - 52,
                            top: selectedEdgeMid.dy - 18,
                            child: Material(
                              elevation: 4,
                              color: palette.errorBg,
                              borderRadius: BorderRadius.circular(999),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _confirmUnlink(context, controller, selectedEdge),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: palette.errorFg),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.link_off_rounded, size: 13, color: palette.errorFg),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${selectedEdge.edgeType.label} ဖြုတ်သိမ်းမည်',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: palette.errorFg,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // 5. Dedicated top-level IgnorePointer rubber-band preview line
                        if (controller.activeLinkSourceId != null && controller.activeLinkCursorPosition != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _ActiveLinkPreviewPainter(
                                  sourcePos: positions[controller.activeLinkSourceId],
                                  sourceWidth: nodeW,
                                  cursorPos: controller.activeLinkCursorPosition!,
                                  color: palette.accentTeal,
                                  hasValidTarget: controller.linkingHoveredTargetNodeId != null ||
                                      (!isGenogram && controller.hoveredHouseholdFrameId != null),
                                ),
                              ),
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
                  onTryNrc: () {
                    controller.setLookupType(LookupType.nrc);
                    controller.searchStructured('12/TaMaNa(N)142856');
                  },
                  onTryHousehold: () {
                    controller.setLookupType(LookupType.serialNumber);
                    controller.searchStructured('HH-101');
                  },
                  onTryAddPerson: () => showPersonFormDialog(context),
                  onTryAi: () => controller.runNaturalLanguageQuery('Show profession hierarchy for HH-101'),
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

            if (controller.isLoadingGraph || controller.isSaving)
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

class _DraggableNodeWithHandles extends StatefulWidget {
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
    required this.isLinkSource,
    required this.isLinkTargetHovered,
    required this.isAnyLinkActive,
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
    required this.onLinkPointerDown,
    required this.onLinkPointerMove,
    required this.onLinkPointerUp,
    required this.onLinkCancel,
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
  final bool isLinkSource;
  final bool isLinkTargetHovered;
  final bool isAnyLinkActive;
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
  final ValueChanged<Offset> onLinkPointerDown;
  final ValueChanged<Offset> onLinkPointerMove;
  final VoidCallback onLinkPointerUp;
  final VoidCallback onLinkCancel;
  final VoidCallback onToggleCollapse;
  final ValueChanged<RelationDirection> onExpand;

  @override
  State<_DraggableNodeWithHandles> createState() => _DraggableNodeWithHandlesState();
}

class _DraggableNodeWithHandlesState extends State<_DraggableNodeWithHandles> {
  int? _activeLinkPointerId;

  @override
  Widget build(BuildContext context) {
    // Strictly click-selection driven controls (zero hover rebuilds or dimming).
    final showHandles = widget.isSelected ||
        widget.isLinkSource ||
        widget.isUpLoading ||
        widget.isDownLoading ||
        widget.isLeftLoading ||
        widget.isRightLoading;

    final node = widget.node;
    final palette = widget.palette;
    final isGenogram = widget.displayMode == CanvasDisplayMode.genogram;
    final isDeceased = node.effectiveDeceased;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 140),
      opacity: widget.isDimmed && !widget.isLinkTargetHovered ? 0.25 : 1.0,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.all(widget.handlePad),
            child: IgnorePointer(
              ignoring: widget.isAnyLinkActive && !widget.isLinkSource,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.isAnyLinkActive ? null : widget.onTap,
                onPanStart: widget.isAnyLinkActive ? null : (_) => widget.onPanStart(),
                onPanUpdate: widget.isAnyLinkActive ? null : (details) => widget.onPanUpdate(details.delta),
                onPanEnd: widget.isAnyLinkActive ? null : (_) => widget.onPanEnd(),
                onPanCancel: widget.isAnyLinkActive ? null : widget.onPanEnd,
                child: MouseRegion(
                  cursor: widget.isDragging ? SystemMouseCursors.grabbing : SystemMouseCursors.click,
                  child: isGenogram
                      ? _buildGenogramNodeBody(node, isDeceased, palette)
                      : _buildCardNodeBody(node, isDeceased, palette),
                ),
              ),
            ),
          ),

          // Raw Listener on corner Link port (visible on selected node)
          if (showHandles && !widget.isDragging)
            Positioned(
              top: widget.handlePad - 10,
              right: widget.handlePad - 10,
              child: Tooltip(
                message: isGenogram
                    ? 'အခြားသူတစ်ဦးနှင့် ချိတ်ဆက်ရန် ဆွဲယူပါ'
                    : 'အခြားသူနှင့် ချိတ်ဆက်ရန် သို့မဟုတ် အိမ်ထောင်စုသို့ ပြောင်းရွှေ့ရန် ဆွဲယူပါ',
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    if (_activeLinkPointerId != null) return;
                    _activeLinkPointerId = event.pointer;
                    widget.onLinkPointerDown(event.position);
                  },
                  onPointerMove: (event) {
                    if (event.pointer != _activeLinkPointerId) return;
                    widget.onLinkPointerMove(event.position);
                  },
                  onPointerUp: (event) {
                    if (event.pointer != _activeLinkPointerId) return;
                    _activeLinkPointerId = null;
                    widget.onLinkPointerUp();
                  },
                  onPointerCancel: (event) {
                    if (event.pointer != _activeLinkPointerId) return;
                    _activeLinkPointerId = null;
                    widget.onLinkCancel();
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.precise,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: palette.accentTeal,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.surface, width: 1.8),
                        boxShadow: const [BoxShadow(color: Color(0x350F172A), blurRadius: 4, offset: Offset(0, 1))],
                      ),
                      child: Icon(
                        Icons.link_rounded,
                        size: 12,
                        color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Highlight pill badge on nodes matched by an AI Chat attribute filter
          if (widget.isAiMatch && !widget.isDragging)
            Positioned(
              top: widget.handlePad - 10,
              left: widget.handlePad - 6,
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
          if (widget.showPrevHhBadge && !widget.isDragging)
            Positioned(
              top: widget.handlePad - 8,
              left: widget.handlePad - 8,
              child: Tooltip(
                message: 'ယခင်အိမ်ထောင်စု မှတ်တမ်းရှိပါသည် — စစ်ဆေးရေးအကွက်ရှိ မှတ်တမ်းဟောင်းကို ကြည့်ပါ',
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
          if (widget.hasChildrenOnCanvas && (showHandles || widget.isCollapsed) && !widget.isDragging && !widget.isAnyLinkActive)
            Positioned(
              bottom: widget.handlePad - 10,
              right: widget.handlePad - 6,
              child: Tooltip(
                message: widget.isCollapsed
                    ? 'ဖုံးကွယ်ထားသော မျိုးဆက် ${widget.hiddenDescendantCount} ဦးကို ဖြန့်ပြမည်'
                    : 'အကိုင်းအခက်ကို ခေါက်သိမ်းမည်',
                child: Material(
                  color: widget.isCollapsed ? palette.accent : palette.surface,
                  shape: StadiumBorder(side: BorderSide(color: palette.accent, width: 1.1)),
                  elevation: 1.5,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: widget.onToggleCollapse,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      child: Text(
                        widget.isCollapsed ? '+${widget.hiddenDescendantCount}' : '−',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: widget.isCollapsed
                              ? (palette.isDark ? const Color(0xFF0F172A) : Colors.white)
                              : palette.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // 4-way click-to-branch directional buttons (shown on selected node)
          if (showHandles && !widget.isDragging && !widget.isAnyLinkActive) ...[
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_up_rounded,
                  palette: palette,
                  enabled: widget.upState.$1,
                  tooltip: widget.upState.$2,
                  loading: widget.isUpLoading,
                  onTap: () => widget.onExpand(RelationDirection.up),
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
                  enabled: widget.downState.$1,
                  tooltip: widget.downState.$2,
                  loading: widget.isDownLoading,
                  onTap: () => widget.onExpand(RelationDirection.down),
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
                  enabled: widget.leftState.$1,
                  tooltip: widget.leftState.$2,
                  loading: widget.isLeftLoading,
                  onTap: () => widget.onExpand(RelationDirection.left),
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
                  enabled: widget.rightState.$1,
                  tooltip: widget.rightState.$2,
                  loading: widget.isRightLoading,
                  onTap: () => widget.onExpand(RelationDirection.right),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGenogramNodeBody(MemberNode node, bool isDeceased, MyanPassPalette palette) {
    final projected = node.projectedPrimaryLabel(widget.viewMode);
    return SizedBox(
      width: widget.nodeWidth,
      height: widget.nodeHeight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: widget.isAiMatch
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
              isSelected: widget.isSelected,
              isLinkTarget: widget.isLinkTargetHovered,
              flaggedSeverity: widget.flaggedSeverity,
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
          if (widget.viewMode != ViewMode.standard) ...[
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
    final borderColor = widget.isLinkTargetHovered
        ? palette.accentTeal
        : (widget.isLinkSource
            ? palette.accentTeal
            : (widget.isAiMatch
                ? palette.accentTeal
                : (widget.flaggedSeverity != null
                    ? palette.severityAccent(widget.flaggedSeverity!)
                    : (widget.isSelected
                        ? palette.accent
                        : (isDeceased ? palette.deceasedBorder : palette.border)))));
    final bgColor = widget.isLinkTargetHovered
        ? palette.linkTargetBg
        : (widget.flaggedSeverity != null
            ? palette.severitySurface(widget.flaggedSeverity!)
            : (isDeceased ? palette.deceasedFill : palette.surface));
    final isMovedOut = node.recordStatus == RecordStatus.movedOut;
    final primary = node.projectedPrimaryLabel(widget.viewMode);
    final secondary = node.projectedSecondaryLabel(widget.viewMode);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: widget.nodeWidth,
      height: widget.nodeHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: (widget.isSelected || widget.isAiMatch || widget.flaggedSeverity != null || widget.isLinkTargetHovered) ? 2.2 : 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.isDragging
                ? const Color(0x38000000)
                : (palette.isDark ? const Color(0x28000000) : const Color(0x120F172A)),
            blurRadius: widget.isDragging ? 14 : 4,
            offset: Offset(0, widget.isDragging ? 6 : 2),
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
              if (widget.flaggedSeverity != null)
                _SmallStatusTag(
                  label: widget.findingCount > 1
                      ? '${widget.flaggedSeverity!.label} (${widget.findingCount})'
                      : widget.flaggedSeverity!.label,
                  bg: palette.severityAccent(widget.flaggedSeverity!),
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

class _ActiveLinkPreviewPainter extends CustomPainter {
  _ActiveLinkPreviewPainter({
    required this.sourcePos,
    required this.sourceWidth,
    required this.cursorPos,
    required this.color,
    required this.hasValidTarget,
  });

  final Offset? sourcePos;
  final double sourceWidth;
  final Offset cursorPos;
  final Color color;
  final bool hasValidTarget;

  @override
  void paint(Canvas canvas, Size size) {
    if (sourcePos == null) return;
    final start = Offset(sourcePos!.dx + sourceWidth, sourcePos!.dy);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(cursorPos.dx, cursorPos.dy);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = hasValidTarget ? 2.8 : 2.2
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + 7.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + 5.0;
      }
    }

    canvas.drawCircle(start, 4.5, Paint()..color = color);
    canvas.drawCircle(cursorPos, hasValidTarget ? 7.5 : 5.0, Paint()..color = color.withAlpha(hasValidTarget ? 70 : 220));
    if (hasValidTarget) {
      canvas.drawCircle(
        cursorPos,
        7.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ActiveLinkPreviewPainter oldDelegate) {
    return oldDelegate.sourcePos != sourcePos ||
        oldDelegate.cursorPos != cursorPos ||
        oldDelegate.color != color ||
        oldDelegate.hasValidTarget != hasValidTarget;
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
    this.highlightedFrameId,
    this.selectedHouseholdId,
  });

  final Map<int, Offset> positions;
  final List<GraphEdge> edges;
  final List<HouseholdFrame> frames;
  final Map<int, HouseholdFrame> frameById;
  final MyanPassPalette palette;
  final GraphEdge? selectedEdge;
  final Set<int>? focusRelatedIds;
  final int? highlightedFrameId;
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
      final isHighlighted = frame.householdId == highlightedFrameId;
      final isSelected = frame.householdId == selectedHouseholdId;
      final rrect = RRect.fromRectAndRadius(frame.rect, const Radius.circular(16));
      canvas.drawRRect(
        rrect,
        Paint()..color = isHighlighted ? palette.linkTargetBg.withAlpha(155) : palette.frameFill,
      );
      _drawDashedPath(
        canvas,
        Path()..addRRect(rrect),
        Paint()
          ..color = isHighlighted
              ? palette.accentTeal
              : (isSelected ? palette.accent : palette.frameBorder)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isHighlighted || isSelected) ? 2.4 : 1.2,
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
    required this.onTryNrc,
    required this.onTryHousehold,
    required this.onTryAddPerson,
    required this.onTryAi,
  });

  final MyanPassPalette palette;
  final VoidCallback onTryNrc;
  final VoidCallback onTryHousehold;
  final VoidCallback onTryAddPerson;
  final VoidCallback onTryAi;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.isDark ? const Color(0x40000000) : const Color(0x0D0F172A),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: palette.surfaceSubtle, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.account_tree_outlined, color: palette.accent),
          ),
          const SizedBox(height: 12),
          Text(
            'နိုင်ငံသားမှတ်ပုံတင် မျိုးဆက်ပြပုံ ဇယား',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: palette.textPrimary, height: 1.35),
          ),
          const SizedBox(height: 6),
          Text(
            'မှတ်ပုံတင်အမှတ်ဖြင့် နိုင်ငံသားတစ်ဦးကို ထည့်သွင်းပါ၊ HH-101 ကို ဖွင့်၍ ချိတ်ဆက်မှုလိုင်းများနှင့် ကွယ်လွန်သူ အမှတ်အသား (X) ကို ကြည့်ရှုပါ သို့မဟုတ် AI ကို မေးမြန်းပါ။',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: palette.textMuted, height: 1.45),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onTryNrc,
                icon: const Icon(Icons.person_outline_rounded, size: 16),
                label: const Text('မှတ်ပုံတင် ၁ ခု ထည့်မည်', style: TextStyle(fontSize: 12)),
              ),
              FilledButton.icon(
                onPressed: onTryHousehold,
                icon: const Icon(Icons.home_outlined, size: 16),
                label: const Text('HH-101 ဖွင့်မည်', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                onPressed: onTryAddPerson,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 15),
                label: const Text('နိုင်ငံသားအသစ်', style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: onTryAi,
                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                label: const Text('AI မေးမည်', style: TextStyle(fontSize: 12)),
              ),
            ],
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
