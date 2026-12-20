import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';

class TreeLayoutMetrics {
  const TreeLayoutMetrics._();

  static const double canvasWidth = 3400;
  static const double canvasHeight = 2400;
  static const double nodeWidth = 224;
  static const double nodeHeight = 104;
  static const double horizontalGap = 42;
  static const double verticalGap = 86;
}

class HouseholdFrame {
  const HouseholdFrame({
    required this.householdId,
    required this.serialNumber,
    required this.subtitle,
    required this.rect,
  });

  final int householdId;
  final String serialNumber;
  final String subtitle;
  final Rect rect;
}

/// Computes clean centered initial positions for:
/// - 1 node (NRC lookup) -> placed at exact center of the canvas.
/// - 1 household (Serial lookup) -> arranged neatly by generation around center.
/// - Multiple households (NL query / Reset Layout) -> side-by-side generation lanes centered.
Map<int, Offset> computeInitialPositions(List<MemberNode> nodes, Offset center) {
  if (nodes.isEmpty) return const {};

  const nodeW = TreeLayoutMetrics.nodeWidth;
  const nodeH = TreeLayoutMetrics.nodeHeight;
  const hGap = TreeLayoutMetrics.horizontalGap;
  const vGap = TreeLayoutMetrics.verticalGap;

  if (nodes.length == 1) {
    return {
      nodes.first.id: Offset(center.dx - nodeW / 2, center.dy - nodeH / 2),
    };
  }

  final byId = <int, MemberNode>{for (final n in nodes) n.id: n};

  // Compute global kinship generation rows.
  final genMap = <int, int>{};
  final visiting = <int>{};

  int computeGen(int id) {
    if (genMap.containsKey(id)) return genMap[id]!;
    if (visiting.contains(id)) return 0;
    visiting.add(id);

    final node = byId[id];
    int gen = 0;
    if (node != null) {
      if (node.fatherId != null && byId.containsKey(node.fatherId)) {
        gen = math.max(gen, computeGen(node.fatherId!) + 1);
      }
      if (node.motherId != null && byId.containsKey(node.motherId)) {
        gen = math.max(gen, computeGen(node.motherId!) + 1);
      }
    }
    visiting.remove(id);
    genMap[id] = gen;
    return gen;
  }

  for (final n in nodes) {
    computeGen(n.id);
  }
  for (int pass = 0; pass < 3; pass++) {
    for (final n in nodes) {
      final sId = n.spouseId;
      if (sId != null && byId.containsKey(sId)) {
        final maxG = math.max(genMap[n.id] ?? 0, genMap[sId] ?? 0);
        genMap[n.id] = maxG;
        genMap[sId] = maxG;
      }
    }
  }
  final minGen = genMap.values.reduce(math.min);
  for (final k in genMap.keys.toList()) {
    genMap[k] = (genMap[k] ?? 0) - minGen;
  }
  final maxGen = genMap.values.reduce(math.max);

  // Group into households ordered cleanly; standalone citizens (null householdId) sit in their own bucket.
  final byHh = <int, List<MemberNode>>{};
  for (final n in nodes) {
    final groupKey = n.householdId ?? -(n.id);
    byHh.putIfAbsent(groupKey, () => []).add(n);
  }
  final hhIds = byHh.keys.toList()
    ..sort((a, b) {
      final sa = byHh[a]!.first.serialNumber ?? 'ZZZ-${a.abs()}';
      final sb = byHh[b]!.first.serialNumber ?? 'ZZZ-${b.abs()}';
      return sa.compareTo(sb);
    });

  const laneGap = 96.0;
  final laneWidths = <int, double>{};
  final laneRows = <int, Map<int, List<MemberNode>>>{};
  double totalWidth = 0;

  for (final hhId in hhIds) {
    final members = byHh[hhId]!;
    final rows = <int, List<MemberNode>>{};
    int maxCols = 1;
    for (final m in members) {
      rows.putIfAbsent(genMap[m.id] ?? 0, () => []).add(m);
    }
    for (final row in rows.values) {
      maxCols = math.max(maxCols, row.length);
      row.sort((a, b) {
        if (a.spouseId == b.id || b.spouseId == a.id) {
          return -a.sex.compareTo(b.sex); // M left, F right
        }
        return a.srNo.compareTo(b.srNo);
      });
    }
    final width = maxCols * nodeW + (maxCols - 1) * hGap;
    laneWidths[hhId] = width;
    laneRows[hhId] = rows;
    totalWidth += width;
  }
  totalWidth += (hhIds.length - 1) * laneGap;
  final totalHeight = (maxGen + 1) * nodeH + maxGen * vGap;

  double cursorX = center.dx - totalWidth / 2;
  final startY = center.dy - totalHeight / 2;
  final positions = <int, Offset>{};

  for (final hhId in hhIds) {
    final width = laneWidths[hhId]!;
    final rows = laneRows[hhId]!;

    for (final entry in rows.entries) {
      final gen = entry.key;
      final row = entry.value;
      final rowW = row.length * nodeW + (row.length - 1) * hGap;
      final rowStartX = cursorX + (width - rowW) / 2;
      final y = startY + gen * (nodeH + vGap);

      for (int i = 0; i < row.length; i++) {
        positions[row[i].id] = Offset(
          (rowStartX + i * (nodeW + hGap)).clamp(48.0, TreeLayoutMetrics.canvasWidth - nodeW - 48.0),
          y.clamp(48.0, TreeLayoutMetrics.canvasHeight - nodeH - 48.0),
        );
      }
    }
    cursorX += width + laneGap;
  }

  return positions;
}

/// Computes non-overlapping coordinates for newly branched nodes relative to the anchor node.
Map<int, Offset> placeDirectionalNeighbors(
  Offset anchorPos,
  RelationDirection direction,
  List<MemberNode> newNodes,
  List<Rect> existingRects,
) {
  const nodeW = TreeLayoutMetrics.nodeWidth;
  const nodeH = TreeLayoutMetrics.nodeHeight;
  const hStep = nodeW + 44;
  const vStep = nodeH + 78;

  final occupied = List<Rect>.from(existingRects);
  final placements = <int, Offset>{};

  for (int i = 0; i < newNodes.length; i++) {
    final centeredIndex = i - (newNodes.length - 1) / 2.0;
    Offset candidate;
    Offset nudge;

    switch (direction) {
      case RelationDirection.up:
        candidate = Offset(anchorPos.dx + centeredIndex * hStep, anchorPos.dy - vStep);
        nudge = const Offset(hStep * 0.5, 0);
        break;
      case RelationDirection.down:
        candidate = Offset(anchorPos.dx + centeredIndex * hStep, anchorPos.dy + vStep);
        nudge = const Offset(hStep * 0.5, 0);
        break;
      case RelationDirection.left:
        candidate = Offset(anchorPos.dx - hStep, anchorPos.dy + centeredIndex * (nodeH + 34));
        nudge = const Offset(0, nodeH + 30);
        break;
      case RelationDirection.right:
      case RelationDirection.all:
        candidate = Offset(anchorPos.dx + hStep, anchorPos.dy + centeredIndex * (nodeH + 34));
        nudge = const Offset(0, nodeH + 30);
        break;
    }

    Offset resolved = _clampToCanvas(candidate);
    for (int attempt = 0; attempt < 24; attempt++) {
      final rect = Rect.fromLTWH(resolved.dx, resolved.dy, nodeW, nodeH).inflate(14);
      final collides = occupied.any((other) => other.overlaps(rect));
      if (!collides) break;
      resolved = _clampToCanvas(resolved + nudge);
    }

    occupied.add(Rect.fromLTWH(resolved.dx, resolved.dy, nodeW, nodeH));
    placements[newNodes[i].id] = resolved;
  }

  return placements;
}

Offset _clampToCanvas(Offset pos) {
  return Offset(
    pos.dx.clamp(48.0, TreeLayoutMetrics.canvasWidth - TreeLayoutMetrics.nodeWidth - 48.0),
    pos.dy.clamp(68.0, TreeLayoutMetrics.canvasHeight - TreeLayoutMetrics.nodeHeight - 48.0),
  );
}

/// Computes dynamic bounding-box frames wrapping member cards of each household.
/// Frames update live as users drag individual person cards around the canvas.
List<HouseholdFrame> computeDynamicHouseholdFrames(
  List<MemberNode> nodes,
  Map<int, Offset> positions, {
  required bool showSingleNodeFrames,
  Map<int, HouseholdHeader> emptyHouseholds = const {},
  Map<int, Offset> emptyHouseholdPositions = const {},
  double nodeWidth = TreeLayoutMetrics.nodeWidth,
  double nodeHeight = TreeLayoutMetrics.nodeHeight,
}) {
  final byHh = <int, List<MemberNode>>{};
  for (final n in nodes) {
    final hhId = n.householdId;
    if (hhId == null || !positions.containsKey(n.id)) continue;
    byHh.putIfAbsent(hhId, () => []).add(n);
  }

  const padLeft = 22.0;
  const padRight = 22.0;
  const padTop = 42.0;
  const padBottom = 22.0;

  final frames = <HouseholdFrame>[];
  for (final entry in byHh.entries) {
    final members = entry.value;
    if (!showSingleNodeFrames && members.length < 2) continue;

    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final m in members) {
      final p = positions[m.id]!;
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx + nodeWidth);
      maxY = math.max(maxY, p.dy + nodeHeight);
    }

    final sample = members.first;
    final serial = sample.serialNumber ?? 'HH#${sample.householdId}';
    final township = sample.household?.township;
    final state = sample.household?.stateDivision;
    final subtitleParts = [
      if (township != null && township.isNotEmpty) township,
      if (state != null && state.isNotEmpty) state,
    ];

    frames.add(
      HouseholdFrame(
        householdId: entry.key,
        serialNumber: serial,
        subtitle: subtitleParts.join(' · '),
        rect: Rect.fromLTRB(
          minX - padLeft,
          minY - padTop,
          maxX + padRight,
          maxY + padBottom,
        ),
      ),
    );
  }

  // Also draw newly created empty household frames so users can drag citizens straight into them.
  for (final entry in emptyHouseholds.entries) {
    if (byHh.containsKey(entry.key)) continue;
    final origin = emptyHouseholdPositions[entry.key];
    if (origin == null) continue;
    final header = entry.value;
    final subtitleParts = [
      if (header.township != null && header.township!.isNotEmpty) header.township!,
      if (header.stateDivision != null && header.stateDivision!.isNotEmpty) header.stateDivision!,
      'အိမ်ထောင်စုဝင် မရှိသေး — ဤနေရာသို့ ဆွဲထည့်ပါ',
    ];
    frames.add(
      HouseholdFrame(
        householdId: entry.key,
        serialNumber: header.serialNumber ?? 'HH#${header.id}',
        subtitle: subtitleParts.join(' · '),
        rect: Rect.fromLTWH(
          origin.dx,
          origin.dy,
          nodeWidth + padLeft + padRight,
          nodeHeight + padTop + padBottom,
        ),
      ),
    );
  }

  return frames;
}

/// Chooses dynamic anchor ports based on relative position so connectors stay clean while dragging.
(Offset start, Offset end, bool verticalAxis) computeDynamicPorts(Rect src, Rect dst) {
  final dx = dst.center.dx - src.center.dx;
  final dy = dst.center.dy - src.center.dy;

  if (dy.abs() >= dx.abs() * 0.72) {
    if (dy >= 0) {
      return (src.bottomCenter, dst.topCenter, true);
    } else {
      return (src.topCenter, dst.bottomCenter, true);
    }
  } else {
    if (dx >= 0) {
      return (src.centerRight, dst.centerLeft, false);
    } else {
      return (src.centerLeft, dst.centerRight, false);
    }
  }
}

Color edgeColor(EdgeType type) {
  switch (type) {
    case EdgeType.fatherOf:
      return const Color(0xFF2563EB);
    case EdgeType.motherOf:
      return const Color(0xFFDB2777);
    case EdgeType.spouseOf:
      return const Color(0xFF059669);
    case EdgeType.sameHousehold:
      return const Color(0xFF94A3B8);
    case EdgeType.crossHouseholdLink:
      return const Color(0xFFD97706);
    case EdgeType.formerSpouseOf:
      return const Color(0xFF92400E).withAlpha(165);
    case EdgeType.previousHouseholdLink:
      return const Color(0xFF64748B).withAlpha(165);
  }
}

Color severityAccent(Severity severity) {
  switch (severity) {
    case Severity.low:
      return const Color(0xFF0284C7);
    case Severity.medium:
      return const Color(0xFFD97706);
    case Severity.high:
      return const Color(0xFFEA580C);
    case Severity.critical:
      return const Color(0xFFDC2626);
  }
}

Color severitySurface(Severity severity) {
  switch (severity) {
    case Severity.low:
      return const Color(0xFFF0F9FF);
    case Severity.medium:
      return const Color(0xFFFFFBEB);
    case Severity.high:
      return const Color(0xFFFFF7ED);
    case Severity.critical:
      return const Color(0xFFFEF2F2);
  }
}
