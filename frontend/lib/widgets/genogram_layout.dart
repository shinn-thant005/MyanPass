import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/graph_models.dart';

/// Geometry & spacing constants for the standardized civil-registry Genogram view.
class GenogramMetrics {
  const GenogramMetrics._();

  static const double boxWidth = 132.0;
  static const double boxHeight = 108.0;
  static const double shapeSize = 44.0;
  static const double shapeTopOffset = 6.0;
  static const double spouseGap = 14.0; // tight horizontal spacing (~146px center-to-center)
  static const double unitGap = 46.0; // wider separation between unrelated family units
  static const double rowPitch = 178.0; // generous clearance for labels + U-brackets + sibling buses
}

/// Computes a tidy generation-row layout (`TidyTreeLayout`):
/// - Grandparents/parents in rows above, spouses paired tightly side-by-side, children below.
/// - Bottom-up centering of parents over the horizontal midpoint of their shared children.
/// - Strict horizontal sweep preventing any overlapping label boxes.
Map<int, Offset> computeTidyGenogramLayout(
  List<MemberNode> nodes,
  Offset center, {
  bool includeFormerSpouses = false,
  List<GraphEdge> edges = const [],
}) {
  if (nodes.isEmpty) return const {};

  const w = GenogramMetrics.boxWidth;
  const h = GenogramMetrics.boxHeight;
  const rowPitch = GenogramMetrics.rowPitch;

  if (nodes.length == 1) {
    return {nodes.first.id: Offset(center.dx - w / 2, center.dy - h / 2)};
  }

  final byId = <int, MemberNode>{for (final n in nodes) n.id: n};

  // Build effective partner map (current spouse + optional former spouses for same-row alignment).
  final partners = <int, Set<int>>{};
  for (final n in nodes) {
    if (n.spouseId != null && byId.containsKey(n.spouseId)) {
      partners.putIfAbsent(n.id, () => {}).add(n.spouseId!);
      partners.putIfAbsent(n.spouseId!, () => {}).add(n.id);
    }
  }
  if (includeFormerSpouses) {
    for (final e in edges) {
      if (e.edgeType.name == 'formerSpouseOf' && byId.containsKey(e.sourceId) && byId.containsKey(e.targetId)) {
        partners.putIfAbsent(e.sourceId, () => {}).add(e.targetId);
        partners.putIfAbsent(e.targetId, () => {}).add(e.sourceId);
      }
    }
  }

  // 1. Compute generation row (memoized ancestor depth + spouse alignment passes).
  final gen = <int, int>{};
  final visiting = <int>{};

  int computeGen(int id) {
    if (gen.containsKey(id)) return gen[id]!;
    if (visiting.contains(id)) return 0;
    visiting.add(id);

    final m = byId[id];
    int g = 0;
    if (m != null) {
      if (m.fatherId != null && byId.containsKey(m.fatherId)) {
        g = math.max(g, computeGen(m.fatherId!) + 1);
      }
      if (m.motherId != null && byId.containsKey(m.motherId)) {
        g = math.max(g, computeGen(m.motherId!) + 1);
      }
    }
    visiting.remove(id);
    gen[id] = g;
    return g;
  }

  for (final n in nodes) {
    computeGen(n.id);
  }
  for (int pass = 0; pass < 4; pass++) {
    for (final entry in partners.entries) {
      int maxG = gen[entry.key] ?? 0;
      for (final p in entry.value) {
        maxG = math.max(maxG, gen[p] ?? 0);
      }
      gen[entry.key] = maxG;
      for (final p in entry.value) {
        gen[p] = maxG;
      }
    }
  }

  final minGen = gen.values.reduce(math.min);
  for (final k in gen.keys.toList()) {
    gen[k] = (gen[k] ?? 0) - minGen;
  }
  final maxGen = gen.values.reduce(math.max);

  // 2. Group nodes by generation row into tight spouse units (M on left, F on right).
  final rowUnits = <int, List<List<MemberNode>>>{};
  for (int r = 0; r <= maxGen; r++) {
    final rowNodes = nodes.where((n) => gen[n.id] == r).toList()
      ..sort((a, b) {
        final hhCmp = (a.serialNumber ?? '').compareTo(b.serialNumber ?? '');
        if (hhCmp != 0) return hhCmp;
        return a.srNo.compareTo(b.srNo);
      });

    final used = <int>{};
    final units = <List<MemberNode>>[];
    for (final n in rowNodes) {
      if (used.contains(n.id)) continue;
      final unit = <MemberNode>[n];
      used.add(n.id);

      final linked = partners[n.id];
      if (linked != null) {
        for (final pid in linked) {
          final partner = byId[pid];
          if (partner != null && gen[pid] == r && !used.contains(pid)) {
            unit.add(partner);
            used.add(pid);
          }
        }
      }
      // Standard genogram convention: Male left, Female right.
      unit.sort((a, b) {
        final rankA = a.sex.toUpperCase() == 'M' ? 0 : (a.sex.toUpperCase() == 'F' ? 1 : 2);
        final rankB = b.sex.toUpperCase() == 'M' ? 0 : (b.sex.toUpperCase() == 'F' ? 1 : 2);
        if (rankA != rankB) return rankA.compareTo(rankB);
        return a.id.compareTo(b.id);
      });
      units.add(unit);
    }
    rowUnits[r] = units;
  }

  // 3. Initial left-to-right placement per row.
  final xPos = <int, double>{};
  double unitWidth(List<MemberNode> u) =>
      u.length * w + (u.length - 1) * GenogramMetrics.spouseGap;

  for (int r = 0; r <= maxGen; r++) {
    final units = rowUnits[r] ?? const [];
    double totalRowW = 0;
    for (final u in units) {
      totalRowW += unitWidth(u);
    }
    if (units.length > 1) {
      totalRowW += (units.length - 1) * GenogramMetrics.unitGap;
    }

    double cursor = center.dx - totalRowW / 2;
    for (final u in units) {
      for (final m in u) {
        xPos[m.id] = cursor;
        cursor += w + GenogramMetrics.spouseGap;
      }
      cursor += GenogramMetrics.unitGap - GenogramMetrics.spouseGap;
    }
  }

  // 4. Bottom-up pass: center each parent couple/unit over the horizontal midpoint of their shared children.
  for (int pass = 0; pass < 2; pass++) {
    for (int r = maxGen - 1; r >= 0; r--) {
      final units = rowUnits[r] ?? const [];
      for (final u in units) {
        final unitIds = u.map((m) => m.id).toSet();
        final children = nodes.where((c) =>
            (c.fatherId != null && unitIds.contains(c.fatherId)) ||
            (c.motherId != null && unitIds.contains(c.motherId)));
        if (children.isEmpty) continue;

        double minC = double.infinity;
        double maxC = double.negativeInfinity;
        for (final c in children) {
          final cx = (xPos[c.id] ?? 0) + w / 2;
          minC = math.min(minC, cx);
          maxC = math.max(maxC, cx);
        }
        final desiredCenter = (minC + maxC) / 2;
        final uw = unitWidth(u);
        double left = desiredCenter - uw / 2;
        for (final m in u) {
          xPos[m.id] = left;
          left += w + GenogramMetrics.spouseGap;
        }
      }

      // Resolve any horizontal collisions strictly left-to-right.
      units.sort((a, b) => (xPos[a.first.id] ?? 0).compareTo(xPos[b.first.id] ?? 0));
      double? prevRight;
      for (final u in units) {
        double curLeft = xPos[u.first.id] ?? 0;
        if (prevRight != null && curLeft < prevRight + GenogramMetrics.unitGap) {
          curLeft = prevRight + GenogramMetrics.unitGap;
        }
        for (final m in u) {
          xPos[m.id] = curLeft;
          curLeft += w + GenogramMetrics.spouseGap;
        }
        prevRight = curLeft - GenogramMetrics.spouseGap;
      }
    }
  }

  // 5. Recenter whole diagram around `center`.
  double minX = double.infinity;
  double maxX = double.negativeInfinity;
  for (final n in nodes) {
    final x = xPos[n.id] ?? 0;
    minX = math.min(minX, x);
    maxX = math.max(maxX, x + w);
  }
  final shiftX = center.dx - (minX + maxX) / 2;
  final totalHeight = maxGen * rowPitch + h;
  final startY = center.dy - totalHeight / 2;

  final result = <int, Offset>{};
  for (final n in nodes) {
    final x = (xPos[n.id] ?? center.dx) + shiftX;
    final y = startY + (gen[n.id] ?? 0) * rowPitch;
    result[n.id] = Offset(x, y);
  }
  return result;
}

/// Helper to assign small ±10 px vertical offsets so nearby horizontal sibling buses
/// on the same row never draw on top of each other.
double resolveBusYOffset(
  double baseY,
  double spanMinX,
  double spanMaxX,
  List<(double y, double minX, double maxX)> placedBuses,
) {
  double candidateY = baseY;
  const candidateDeltas = [0.0, -10.0, 10.0, -20.0, 20.0, -30.0, 30.0];
  for (final delta in candidateDeltas) {
    final y = baseY + delta;
    final clashes = placedBuses.any((b) {
      final sameBand = (b.$1 - y).abs() < 6.0;
      final overlapsX = !(spanMaxX < b.$2 - 12 || spanMinX > b.$3 + 12);
      return sameBand && overlapsX;
    });
    if (!clashes) {
      candidateY = y;
      break;
    }
  }
  placedBuses.add((candidateY, spanMinX, spanMaxX));
  return candidateY;
}
