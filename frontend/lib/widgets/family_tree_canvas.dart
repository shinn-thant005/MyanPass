import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import 'entity_forms.dart';
import 'tree_layout.dart';

class FamilyTreeCanvas extends StatefulWidget {
  const FamilyTreeCanvas({super.key});

  @override
  State<FamilyTreeCanvas> createState() => _FamilyTreeCanvasState();
}

class _FamilyTreeCanvasState extends State<FamilyTreeCanvas> {
  static const double _handlePad = 24.0;

  final TransformationController _transformController = TransformationController();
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
  ) {
    const threshold = 12.0;
    GraphEdge? best;
    double bestDist = threshold;

    for (final edge in edges) {
      if (edge.edgeType != EdgeType.fatherOf &&
          edge.edgeType != EdgeType.motherOf &&
          edge.edgeType != EdgeType.spouseOf) {
        continue;
      }
      final srcPos = positions[edge.sourceId];
      final dstPos = positions[edge.targetId];
      if (srcPos == null || dstPos == null) continue;

      final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
      final dstRect = Rect.fromLTWH(dstPos.dx, dstPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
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

  Offset? _edgeMidpoint(GraphEdge edge, Map<int, Offset> positions) {
    final srcPos = positions[edge.sourceId];
    final dstPos = positions[edge.targetId];
    if (srcPos == null || dstPos == null) return null;
    final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
    final dstRect = Rect.fromLTWH(dstPos.dx, dstPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
    final (start, end, verticalAxis) = computeDynamicPorts(srcRect, dstRect);
    final path = buildConnectorPath(start, end, verticalAxis);
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return (start + end) / 2;
    return metrics.first.getTangentForOffset(metrics.first.length / 2)?.position ?? (start + end) / 2;
  }

  Future<void> _confirmUnlink(BuildContext context, WorkstationController controller, GraphEdge edge) async {
    final src = controller.findNodeById(edge.sourceId)?.fullNameEn ?? '#${edge.sourceId}';
    final dst = controller.findNodeById(edge.targetId)?.fullNameEn ?? '#${edge.targetId}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Relationship Link', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: Text(
          'Unlink ${edge.edgeType.label} relationship between "$src" and "$dst"?\nNeither citizen record will be deleted.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Unlink'),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);

        if (controller.centerRequestId != _handledCenterRequestId) {
          _handledCenterRequestId = controller.centerRequestId;
          final target = controller.lastCenterTarget;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final scale = controller.nodes.length <= 1 ? 1.0 : (controller.nodes.length > 8 ? 0.82 : 0.94);
            _centerOn(target, scale: scale);
          });
        }

        final nodes = controller.nodes;
        final positions = controller.nodePositions;
        final edges = controller.edges;
        final frames = controller.activeFrames;
        final flagged = controller.flaggedSeverityByNodeId;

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
        final selectedEdgeMid = selectedEdge == null ? null : _edgeMidpoint(selectedEdge, positions);

        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFFF8FAFC),
                child: InteractiveViewer(
                  transformationController: _transformController,
                  constrained: false,
                  panEnabled: controller.draggingNodeId == null && controller.linkingSourceNodeId == null,
                  boundaryMargin: const EdgeInsets.all(600),
                  minScale: 0.3,
                  maxScale: 2.4,
                  child: SizedBox(
                    width: TreeLayoutMetrics.canvasWidth,
                    height: TreeLayoutMetrics.canvasHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Background grid, household frames, live edges, and temp link drag line
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTapUp: (details) {
                              final hit = _hitTestUnlinkableEdge(details.localPosition, edges, positions);
                              controller.selectEdge(hit);
                            },
                            child: CustomPaint(
                              painter: _CanvasPainter(
                                positions: positions,
                                edges: edges,
                                frames: frames,
                                selectedEdge: selectedEdge,
                                highlightedFrameId: controller.hoveredHouseholdFrameId,
                                selectedHouseholdId: controller.selectedHousehold?.id,
                                linkingSourceId: controller.linkingSourceNodeId,
                                linkingCursor: controller.linkingCursorPos,
                              ),
                            ),
                          ),
                        ),

                        // Clickable household frame header pills (click to inspect/edit household)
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
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F4C5C),
                                      ),
                                    ),
                                    if (frame.subtitle.isNotEmpty)
                                      Text(
                                        '  ·  ${frame.subtitle}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    const SizedBox(width: 5),
                                    const Icon(Icons.edit_outlined, size: 12, color: Color(0xFF94A3B8)),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // Draggable citizen cards with 4-way branching + Link mode port dot
                        for (final node in orderedNodes)
                          if (positions[node.id] case final Offset pos)
                            Positioned(
                              key: ValueKey('node-${node.id}'),
                              left: pos.dx - _handlePad,
                              top: pos.dy - _handlePad,
                              width: TreeLayoutMetrics.nodeWidth + _handlePad * 2,
                              height: TreeLayoutMetrics.nodeHeight + _handlePad * 2,
                              child: _DraggableNodeWithHandles(
                                node: node,
                                nodeTopLeft: pos,
                                viewMode: controller.viewMode,
                                handlePad: _handlePad,
                                isSelected: controller.selectedNode?.id == node.id,
                                isDragging: controller.draggingNodeId == node.id,
                                isLinkTargetHovered: controller.linkingHoveredTargetNodeId == node.id,
                                flaggedSeverity: flagged[node.id],
                                findingCount: controller.findingCountForNode(node.id),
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
                                  if (targetFrame != null && mounted) {
                                    await showMoveHouseholdDialog(
                                      context,
                                      member: node,
                                      targetFrame: targetFrame,
                                    );
                                  }
                                },
                                onLinkStart: (canvasStart) => controller.startLinking(node.id, canvasStart),
                                onLinkUpdate: (canvasPos) => controller.updateLinkingCursor(canvasPos),
                                onLinkEnd: () async {
                                  final targetNodeId = controller.linkingHoveredTargetNodeId;
                                  final targetHhId = controller.hoveredHouseholdFrameId;
                                  controller.cancelLinking();

                                  if (!mounted) return;
                                  if (targetNodeId != null) {
                                    final targetNode = controller.findNodeById(targetNodeId);
                                    if (targetNode != null) {
                                      await showLinkRelationDialog(context, source: node, target: targetNode);
                                    }
                                  } else if (targetHhId != null && targetHhId != node.householdId) {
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
                                onExpand: (dir) => controller.expandDirection(node.id, dir),
                              ),
                            ),

                        // Floating Unlink chip anchored to selected edge midpoint
                        if (selectedEdge != null && selectedEdgeMid != null)
                          Positioned(
                            left: selectedEdgeMid.dx - 52,
                            top: selectedEdgeMid.dy - 18,
                            child: Material(
                              elevation: 4,
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(999),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _confirmUnlink(context, controller, selectedEdge),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: const Color(0xFFDC2626)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.link_off_rounded, size: 13, color: Color(0xFFDC2626)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Unlink ${selectedEdge.edgeType.label}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF991B1B),
                                        ),
                                      ),
                                    ],
                                  ),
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

            if (nodes.isEmpty && controller.emptyHouseholds.isEmpty && !controller.isLoadingGraph)
              Center(
                child: _EmptyCanvasPrompt(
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
                  color: Colors.white.withAlpha(245),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF0F4C5C)),
                        const SizedBox(width: 6),
                        Text(controller.infoMessage!, style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155))),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: controller.clearInfo,
                          child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            Positioned(
              bottom: 14,
              left: 14,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Material(
                    elevation: 1.5,
                    color: Colors.white.withAlpha(248),
                    borderRadius: BorderRadius.circular(10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Zoom Out',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.remove_rounded, size: 17),
                          onPressed: () => _zoomBy(0.82),
                        ),
                        IconButton(
                          tooltip: 'Center Canvas',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.center_focus_strong_rounded, size: 17),
                          onPressed: () => _centerOn(controller.lastCenterTarget, scale: 0.95),
                        ),
                        IconButton(
                          tooltip: 'Zoom In',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.add_rounded, size: 17),
                          onPressed: () => _zoomBy(1.22),
                        ),
                      ],
                    ),
                  ),
                  if (nodes.isNotEmpty) const _MinimalLegend(),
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
    required this.nodeTopLeft,
    required this.viewMode,
    required this.handlePad,
    required this.isSelected,
    required this.isDragging,
    required this.isLinkTargetHovered,
    this.flaggedSeverity,
    required this.findingCount,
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
    required this.onLinkStart,
    required this.onLinkUpdate,
    required this.onLinkEnd,
    required this.onExpand,
  });

  final MemberNode node;
  final Offset nodeTopLeft;
  final ViewMode viewMode;
  final double handlePad;
  final bool isSelected;
  final bool isDragging;
  final bool isLinkTargetHovered;
  final Severity? flaggedSeverity;
  final int findingCount;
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
  final ValueChanged<Offset> onLinkStart;
  final ValueChanged<Offset> onLinkUpdate;
  final VoidCallback onLinkEnd;
  final ValueChanged<RelationDirection> onExpand;

  @override
  State<_DraggableNodeWithHandles> createState() => _DraggableNodeWithHandlesState();
}

class _DraggableNodeWithHandlesState extends State<_DraggableNodeWithHandles> {
  bool _isHovered = false;
  Offset _linkCursor = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final showHandles = _isHovered ||
        widget.isSelected ||
        widget.isUpLoading ||
        widget.isDownLoading ||
        widget.isLeftLoading ||
        widget.isRightLoading;

    final node = widget.node;
    final borderColor = widget.isLinkTargetHovered
        ? const Color(0xFF0F766E)
        : (widget.flaggedSeverity != null
            ? severityAccent(widget.flaggedSeverity!)
            : (widget.isSelected ? const Color(0xFF0F4C5C) : const Color(0xFFCBD5E1)));
    final bgColor = widget.isLinkTargetHovered
        ? const Color(0xFFCCFBF1)
        : (widget.flaggedSeverity != null ? severitySurface(widget.flaggedSeverity!) : Colors.white);
    final isMovedOut = node.recordStatus == RecordStatus.movedOut;
    final primary = node.projectedPrimaryLabel(widget.viewMode);
    final secondary = node.projectedSecondaryLabel(widget.viewMode);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.all(widget.handlePad),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              onPanStart: (_) => widget.onPanStart(),
              onPanUpdate: (details) => widget.onPanUpdate(details.delta),
              onPanEnd: (_) => widget.onPanEnd(),
              onPanCancel: widget.onPanEnd,
              child: MouseRegion(
                cursor: widget.isDragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 110),
                  width: TreeLayoutMetrics.nodeWidth,
                  height: TreeLayoutMetrics.nodeHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: borderColor,
                      width: (widget.isSelected || widget.flaggedSeverity != null || widget.isLinkTargetHovered) ? 2.2 : 1.15,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.isDragging
                            ? const Color(0x280F172A)
                            : (widget.isSelected ? const Color(0x240F4C5C) : const Color(0x120F172A)),
                        blurRadius: widget.isDragging ? 14 : (widget.isSelected ? 10 : 4),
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
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${node.serialNumber ?? 'Unassigned'} · ${node.relationshipToHead}',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF475569),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (widget.flaggedSeverity != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: severityAccent(widget.flaggedSeverity!),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.findingCount > 1
                                    ? '${widget.flaggedSeverity!.label} (${widget.findingCount})'
                                    : widget.flaggedSeverity!.label,
                                style: const TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          else if (isMovedOut)
                            const _SmallStatusTag(label: 'MOVED', bg: Color(0xFFE2E8F0), fg: Color(0xFF475569))
                          else if (node.isMinorWithoutNrc)
                            const _SmallStatusTag(label: 'NO NRC', bg: Color(0xFFDBEAFE), fg: Color(0xFF1D4ED8)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            primary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            secondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(
                            node.sex == 'M' ? Icons.male_rounded : Icons.female_rounded,
                            size: 13,
                            color: node.sex == 'M' ? const Color(0xFF2563EB) : const Color(0xFFDB2777),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              node.nrcNumber ?? (node.dateOfBirth ?? 'No NRC'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Link mode port dot (top-right corner: drag onto another person or household frame)
          if (showHandles && !widget.isDragging)
            Positioned(
              top: widget.handlePad - 10,
              right: widget.handlePad - 10,
              child: Tooltip(
                message: 'Drag to link to a person or move into a household',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    _linkCursor = Offset(
                      widget.nodeTopLeft.dx + TreeLayoutMetrics.nodeWidth,
                      widget.nodeTopLeft.dy,
                    );
                    widget.onLinkStart(_linkCursor);
                  },
                  onPanUpdate: (details) {
                    _linkCursor += details.delta;
                    widget.onLinkUpdate(_linkCursor);
                  },
                  onPanEnd: (_) => widget.onLinkEnd(),
                  onPanCancel: widget.onLinkEnd,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.precise,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F766E),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: const [
                          BoxShadow(color: Color(0x300F172A), blurRadius: 4, offset: Offset(0, 1)),
                        ],
                      ),
                      child: const Icon(Icons.link_rounded, size: 13, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),

          // 4-way click-to-branch directional buttons
          if (showHandles && !widget.isDragging) ...[
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: _BranchButton(
                  icon: Icons.keyboard_arrow_up_rounded,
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
}

Path buildConnectorPath(Offset p1, Offset p2, bool verticalAxis) {
  final path = Path()..moveTo(p1.dx, p1.dy);
  if (verticalAxis) {
    final ctrl = math.max(36.0, (p2.dy - p1.dy).abs() * 0.48);
    final c1y = p2.dy >= p1.dy ? p1.dy + ctrl : p1.dy - ctrl;
    final c2y = p2.dy >= p1.dy ? p2.dy - ctrl : p2.dy + ctrl;
    path.cubicTo(p1.dx, c1y, p2.dx, c2y, p2.dx, p2.dy);
  } else {
    final ctrl = math.max(36.0, (p2.dx - p1.dx).abs() * 0.48);
    final c1x = p2.dx >= p1.dx ? p1.dx + ctrl : p1.dx - ctrl;
    final c2x = p2.dx >= p1.dx ? p2.dx - ctrl : p2.dx + ctrl;
    path.cubicTo(c1x, p1.dy, c2x, p2.dy, p2.dx, p2.dy);
  }
  return path;
}

class _BranchButton extends StatelessWidget {
  const _BranchButton({
    required this.icon,
    required this.enabled,
    required this.tooltip,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final String tooltip;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = enabled ? Colors.white : const Color(0xFFF1F5F9);
    final border = enabled ? const Color(0xFF0F4C5C) : const Color(0xFFCBD5E1);
    final fg = enabled ? const Color(0xFF0F4C5C) : const Color(0xFF94A3B8);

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
            width: 22,
            height: 22,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 11,
                      height: 11,
                      child: CircularProgressIndicator(strokeWidth: 1.8),
                    )
                  : Icon(icon, size: 15, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({
    required this.positions,
    required this.edges,
    required this.frames,
    this.selectedEdge,
    this.highlightedFrameId,
    this.selectedHouseholdId,
    this.linkingSourceId,
    this.linkingCursor,
  });

  final Map<int, Offset> positions;
  final List<GraphEdge> edges;
  final List<HouseholdFrame> frames;
  final GraphEdge? selectedEdge;
  final int? highlightedFrameId;
  final int? selectedHouseholdId;
  final int? linkingSourceId;
  final Offset? linkingCursor;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = const Color(0xFFCBD5E1).withAlpha(115);
    const double step = 28;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }

    // Household group frames with drop-target & selected highlights
    for (final frame in frames) {
      final isHighlighted = frame.householdId == highlightedFrameId;
      final isSelected = frame.householdId == selectedHouseholdId;
      final rrect = RRect.fromRectAndRadius(frame.rect, const Radius.circular(16));
      canvas.drawRRect(
        rrect,
        Paint()..color = isHighlighted ? const Color(0xFFCCFBF1).withAlpha(120) : Colors.white.withAlpha(140),
      );
      final borderPath = Path()..addRRect(rrect);
      _drawDashedPath(
        canvas,
        borderPath,
        Paint()
          ..color = isHighlighted
              ? const Color(0xFF0F766E)
              : (isSelected ? const Color(0xFF0F4C5C) : const Color(0xFF94A3B8).withAlpha(155))
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isHighlighted || isSelected) ? 2.2 : 1.2,
        dash: 6,
        gap: 5,
      );
    }

    final sorted = [...edges]
      ..sort((a, b) => (a.edgeType == EdgeType.crossHouseholdLink ? 1 : 0)
          .compareTo(b.edgeType == EdgeType.crossHouseholdLink ? 1 : 0));

    for (final edge in sorted) {
      final srcPos = positions[edge.sourceId];
      final dstPos = positions[edge.targetId];
      if (srcPos == null || dstPos == null) continue;

      final srcRect = Rect.fromLTWH(srcPos.dx, srcPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
      final dstRect = Rect.fromLTWH(dstPos.dx, dstPos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
      final (start, end, verticalAxis) = computeDynamicPorts(srcRect, dstRect);

      final isSelected = selectedEdge != null &&
          selectedEdge!.sourceId == edge.sourceId &&
          selectedEdge!.targetId == edge.targetId &&
          selectedEdge!.edgeType == edge.edgeType;

      final color = isSelected ? const Color(0xFFDC2626) : edgeColor(edge.edgeType);
      final paint = Paint()
        ..color = isSelected ? color : color.withAlpha(edge.edgeType == EdgeType.crossHouseholdLink ? 225 : 190)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 3.0 : (edge.edgeType == EdgeType.crossHouseholdLink ? 2.2 : 1.75);

      if (edge.edgeType == EdgeType.spouseOf && !verticalAxis) {
        const offset = Offset(0, 2.5);
        canvas.drawLine(start - offset, end - offset, paint);
        canvas.drawLine(start + offset, end + offset, paint);
        continue;
      }

      final path = buildConnectorPath(start, end, verticalAxis);
      if (edge.edgeType == EdgeType.crossHouseholdLink) {
        _drawDashedPath(canvas, path, paint, dash: 7, gap: 5);
        _drawOrientedArrowHead(canvas, path, color.withAlpha(225));
      } else if (edge.edgeType == EdgeType.sameHousehold) {
        _drawDashedPath(canvas, path, paint, dash: 4, gap: 4);
      } else {
        canvas.drawPath(path, paint);
        _drawOrientedArrowHead(canvas, path, color.withAlpha(215));
      }
    }

    // Live temporary dashed line while dragging from a node's Link port
    if (linkingSourceId != null && linkingCursor != null && positions.containsKey(linkingSourceId)) {
      final srcPos = positions[linkingSourceId]!;
      final start = Offset(srcPos.dx + TreeLayoutMetrics.nodeWidth, srcPos.dy);
      final tempPath = Path()
        ..moveTo(start.dx, start.dy)
        ..lineTo(linkingCursor!.dx, linkingCursor!.dy);
      _drawDashedPath(
        canvas,
        tempPath,
        Paint()
          ..color = const Color(0xFF0F766E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
        dash: 6,
        gap: 4,
      );
      canvas.drawCircle(linkingCursor!, 5, Paint()..color = const Color(0xFF0F766E));
    }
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

  void _drawOrientedArrowHead(Canvas canvas, Path path, Color color) {
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.last;
    if (metric.length < 4) return;
    final tangent = metric.getTangentForOffset(metric.length);
    if (tangent == null) return;

    final tip = tangent.position;
    final angle = math.atan2(tangent.vector.dy, tangent.vector.dx);
    const arrowLen = 8.0;
    const spread = 0.48;

    final pLeft = Offset(tip.dx - arrowLen * math.cos(angle - spread), tip.dy - arrowLen * math.sin(angle - spread));
    final pRight = Offset(tip.dx - arrowLen * math.cos(angle + spread), tip.dy - arrowLen * math.sin(angle + spread));
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(pLeft.dx, pLeft.dy)
      ..lineTo(pRight.dx, pRight.dy)
      ..close();
    canvas.drawPath(arrow, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter oldDelegate) => true;
}

class _EmptyCanvasPrompt extends StatelessWidget {
  const _EmptyCanvasPrompt({
    required this.onTryNrc,
    required this.onTryHousehold,
    required this.onTryAddPerson,
    required this.onTryAi,
  });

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
        color: Colors.white.withAlpha(235),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [BoxShadow(color: Color(0x0D0F172A), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: const Color(0xFFF0F9FF), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.drag_indicator_rounded, color: Color(0xFF0F4C5C)),
          ),
          const SizedBox(height: 12),
          const Text(
            'Interactive Linkage Canvas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 6),
          const Text(
            'Drop a citizen by NRC, load or create a household, drag link ports to connect relatives, or ask AI.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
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
                label: const Text('Drop 1 NRC', style: TextStyle(fontSize: 12)),
              ),
              FilledButton.icon(
                onPressed: onTryHousehold,
                icon: const Icon(Icons.home_outlined, size: 16),
                label: const Text('Load HH-101', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                onPressed: onTryAddPerson,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 15),
                label: const Text('New Person', style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: onTryAi,
                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                label: const Text('Ask AI', style: TextStyle(fontSize: 12)),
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
      child: Text(label, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

class _MinimalLegend extends StatelessWidget {
  const _MinimalLegend();

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 1,
      color: Colors.white.withAlpha(240),
      borderRadius: BorderRadius.circular(10),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Wrap(
          spacing: 11,
          children: [
            _LegendChip(label: 'Father', color: Color(0xFF2563EB)),
            _LegendChip(label: 'Mother', color: Color(0xFFDB2777)),
            _LegendChip(label: 'Spouse', color: Color(0xFF059669)),
            _LegendChip(label: 'Cross-HH', color: Color(0xFFD97706)),
          ],
        ),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
      ],
    );
  }
}
