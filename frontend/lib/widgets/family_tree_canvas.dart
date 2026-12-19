import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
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
        final frames = computeDynamicHouseholdFrames(
          nodes,
          positions,
          showSingleNodeFrames: controller.alwaysShowSingleHouseholdFrame,
        );
        final flagged = controller.flaggedSeverityByNodeId;

        // Layer ordering: regular nodes first, selected node above them, dragged node on top.
        final orderedNodes = [...nodes]..sort((a, b) {
            final scoreA = a.id == controller.draggingNodeId
                ? 2
                : (a.id == controller.selectedNode?.id ? 1 : 0);
            final scoreB = b.id == controller.draggingNodeId
                ? 2
                : (b.id == controller.selectedNode?.id ? 1 : 0);
            return scoreA.compareTo(scoreB);
          });

        return Stack(
          children: [
            // Background + Interactive zoom/pan canvas
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFFF8FAFC),
                child: InteractiveViewer(
                  transformationController: _transformController,
                  constrained: false,
                  panEnabled: controller.draggingNodeId == null,
                  boundaryMargin: const EdgeInsets.all(600),
                  minScale: 0.3,
                  maxScale: 2.4,
                  child: SizedBox(
                    width: TreeLayoutMetrics.canvasWidth,
                    height: TreeLayoutMetrics.canvasHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Dot grid, dynamic household frames, and live dynamic connectors
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _CanvasPainter(
                              positions: positions,
                              edges: edges,
                              frames: frames,
                            ),
                          ),
                        ),

                        // Draggable citizen cards with 4-way click-to-branch controls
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
                                viewMode: controller.viewMode,
                                handlePad: _handlePad,
                                isSelected: controller.selectedNode?.id == node.id,
                                isDragging: controller.draggingNodeId == node.id,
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
                                onPanEnd: controller.endDraggingNode,
                                onExpand: (dir) => controller.expandDirection(node.id, dir),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Minimal empty-canvas prompt when no nodes are dropped yet
            if (nodes.isEmpty && !controller.isLoadingGraph)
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
                  onTryAi: () => controller.runNaturalLanguageQuery('Show profession hierarchy for HH-101'),
                ),
              ),

            // Subtle floating canvas status toast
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
                        Text(
                          controller.infoMessage!,
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                        ),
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

            // Bottom-left compact zoom toolbar & edge legend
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

class _DraggableNodeWithHandles extends StatefulWidget {
  const _DraggableNodeWithHandles({
    required this.node,
    required this.viewMode,
    required this.handlePad,
    required this.isSelected,
    required this.isDragging,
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
    required this.onExpand,
  });

  final MemberNode node;
  final ViewMode viewMode;
  final double handlePad;
  final bool isSelected;
  final bool isDragging;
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
  final ValueChanged<RelationDirection> onExpand;

  @override
  State<_DraggableNodeWithHandles> createState() => _DraggableNodeWithHandlesState();
}

class _DraggableNodeWithHandlesState extends State<_DraggableNodeWithHandles> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final showHandles = _isHovered ||
        widget.isSelected ||
        widget.isUpLoading ||
        widget.isDownLoading ||
        widget.isLeftLoading ||
        widget.isRightLoading;

    final node = widget.node;
    final borderColor = widget.flaggedSeverity != null
        ? severityAccent(widget.flaggedSeverity!)
        : (widget.isSelected ? const Color(0xFF0F4C5C) : const Color(0xFFCBD5E1));
    final bgColor = widget.flaggedSeverity != null ? severitySurface(widget.flaggedSeverity!) : Colors.white;
    final isMovedOut = node.recordStatus == RecordStatus.movedOut;
    final primary = node.projectedPrimaryLabel(widget.viewMode);
    final secondary = node.projectedSecondaryLabel(widget.viewMode);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Main draggable citizen card inset inside the hit-testable handle halo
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
                  duration: const Duration(milliseconds: 120),
                  width: TreeLayoutMetrics.nodeWidth,
                  height: TreeLayoutMetrics.nodeHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: borderColor,
                      width: (widget.isSelected || widget.flaggedSeverity != null) ? 2.0 : 1.15,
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '${node.serialNumber ?? 'HH'} · ${node.relationshipToHead}',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF475569),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Spacer(),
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

          // 4-way click-to-branch directional buttons (Up / Down / Left / Right)
          if (showHandles && !widget.isDragging) ...[
            // UP (Parents)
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
            // DOWN (Children)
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
            // LEFT (Spouse / Siblings)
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
            // RIGHT (Linked Household)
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
  });

  final Map<int, Offset> positions;
  final List<GraphEdge> edges;
  final List<HouseholdFrame> frames;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Minimal draw.io dot grid
    final dotPaint = Paint()..color = const Color(0xFFCBD5E1).withAlpha(115);
    const double step = 28;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }

    // 2. Dynamic household group frames (live-tracked to member card offsets)
    for (final frame in frames) {
      final rrect = RRect.fromRectAndRadius(frame.rect, const Radius.circular(16));
      canvas.drawRRect(rrect, Paint()..color = Colors.white.withAlpha(140));
      final borderPath = Path()..addRRect(rrect);
      _drawDashedPath(
        canvas,
        borderPath,
        Paint()
          ..color = const Color(0xFF94A3B8).withAlpha(150)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
        dash: 6,
        gap: 5,
      );

      final labelPainter = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: frame.serialNumber,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F4C5C),
              ),
            ),
            if (frame.subtitle.isNotEmpty)
              TextSpan(
                text: '  ·  ${frame.subtitle}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
          ],
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(120, frame.rect.width - 24));
      labelPainter.paint(canvas, Offset(frame.rect.left + 14, frame.rect.top + 12));
    }

    // 3. Dynamic connectors anchored to live node rects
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

      final color = edgeColor(edge.edgeType);
      final paint = Paint()
        ..color = edge.edgeType == EdgeType.crossHouseholdLink ? color.withAlpha(225) : color.withAlpha(190)
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge.edgeType == EdgeType.crossHouseholdLink ? 2.2 : 1.75;

      if (edge.edgeType == EdgeType.spouseOf && !verticalAxis) {
        final offset = const Offset(0, 2.5);
        canvas.drawLine(start - offset, end - offset, paint);
        canvas.drawLine(start + offset, end + offset, paint);
        continue;
      }

      final path = _buildSmoothPath(start, end, verticalAxis);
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
  }

  Path _buildSmoothPath(Offset p1, Offset p2, bool verticalAxis) {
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
    required this.onTryAi,
  });

  final VoidCallback onTryNrc;
  final VoidCallback onTryHousehold;
  final VoidCallback onTryAi;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(235),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x0D0F172A), blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.drag_indicator_rounded, color: Color(0xFF0F4C5C)),
          ),
          const SizedBox(height: 12),
          const Text(
            'Interactive Linkage Canvas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 6),
          const Text(
            'Drop a single citizen by NRC and expand relatives in any direction, load an entire Form 66/6 household, or ask AI.',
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
      child: Text(
        label,
        style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: fg),
      ),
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
