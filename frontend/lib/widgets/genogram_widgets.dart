import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../theme/myanpass_theme.dart';
import 'genogram_layout.dart';

/// Draws the standardized civil-registry genogram symbol with light/dark palette support:
/// - Male ('M'):      Rounded square (44×44)
/// - Female ('F'):    Circle (44×44)
/// - Unknown / other: Diamond (44×44)
/// - Deceased:        Muted slate fill + crisp centered diagonal 'X'
class GenogramSymbol extends StatelessWidget {
  const GenogramSymbol({
    super.key,
    required this.sex,
    required this.isDeceased,
    required this.palette,
    this.isSelected = false,
    this.isLinkTarget = false,
    this.flaggedSeverity,
  });

  final String sex;
  final bool isDeceased;
  final MyanPassPalette palette;
  final bool isSelected;
  final bool isLinkTarget;
  final Severity? flaggedSeverity;

  @override
  Widget build(BuildContext context) {
    final normalized = sex.trim().toUpperCase();
    final isMale = normalized == 'M';
    final isFemale = normalized == 'F';

    final fillColor = isDeceased
        ? palette.deceasedFill
        : (isMale
            ? palette.maleFill
            : (isFemale ? palette.femaleFill : palette.unknownFill));

    final baseBorder = isDeceased
        ? palette.deceasedBorder
        : (isMale
            ? palette.maleBorder
            : (isFemale ? palette.femaleBorder : palette.unknownBorder));

    final ringColor = isLinkTarget
        ? palette.accentTeal
        : (flaggedSeverity != null
            ? palette.severityAccent(flaggedSeverity!)
            : (isSelected ? palette.accent : null));

    return SizedBox(
      width: GenogramMetrics.shapeSize + 8,
      height: GenogramMetrics.shapeSize + 8,
      child: CustomPaint(
        painter: _GenogramSymbolPainter(
          isMale: isMale,
          isFemale: isFemale,
          isDeceased: isDeceased,
          fillColor: fillColor,
          borderColor: baseBorder,
          deceasedXColor: palette.deceasedX,
          ringColor: ringColor,
        ),
      ),
    );
  }
}

class _GenogramSymbolPainter extends CustomPainter {
  _GenogramSymbolPainter({
    required this.isMale,
    required this.isFemale,
    required this.isDeceased,
    required this.fillColor,
    required this.borderColor,
    required this.deceasedXColor,
    this.ringColor,
  });

  final bool isMale;
  final bool isFemale;
  final bool isDeceased;
  final Color fillColor;
  final Color borderColor;
  final Color deceasedXColor;
  final Color? ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const s = GenogramMetrics.shapeSize;
    final rect = Rect.fromCenter(center: center, width: s, height: s);

    if (ringColor != null) {
      final ringRect = rect.inflate(4);
      final ringPaint = Paint()
        ..color = ringColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      if (isMale) {
        canvas.drawRRect(RRect.fromRectAndRadius(ringRect, const Radius.circular(10)), ringPaint);
      } else if (isFemale) {
        canvas.drawCircle(center, ringRect.width / 2, ringPaint);
      } else {
        canvas.drawPath(_diamondPath(center, ringRect.width / 2), ringPaint);
      }
    }

    final fillPaint = Paint()..color = fillColor;
    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65;

    Path shapePath;
    if (isMale) {
      shapePath = Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(7)));
    } else if (isFemale) {
      shapePath = Path()..addOval(rect);
    } else {
      shapePath = _diamondPath(center, s / 2);
    }

    canvas.drawPath(shapePath, fillPaint);
    canvas.drawPath(shapePath, strokePaint);

    // Classic genogram deceased 'X' clearly readable in both Light and Dark modes
    if (isDeceased) {
      final xPaint = Paint()
        ..color = deceasedXColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeCap = StrokeCap.round;
      final pad = isFemale ? s * 0.23 : (isMale ? s * 0.20 : s * 0.30);
      final inner = rect.deflate(pad);
      canvas.drawLine(inner.topLeft, inner.bottomRight, xPaint);
      canvas.drawLine(inner.topRight, inner.bottomLeft, xPaint);
    }
  }

  Path _diamondPath(Offset center, double r) {
    return Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _GenogramSymbolPainter oldDelegate) {
    return oldDelegate.isMale != isMale ||
        oldDelegate.isFemale != isFemale ||
        oldDelegate.isDeceased != isDeceased ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.deceasedXColor != deceasedXColor ||
        oldDelegate.ringColor != ringColor;
  }
}

/// Clean civil-registry Genogram connector painter with NO household background boxes:
/// - Subtle dot grid
/// - Current Marriage: under-name orthogonal U-bracket bar
/// - Divorced Spouse (when Show History ON): dashed U-bracket + centered '//' double slash
/// - Parent(s) -> Child(ren): single vertical stem or shared horizontal sibling bus (±10px staggered)
class GenogramEdgesPainter extends CustomPainter {
  GenogramEdgesPainter({
    required this.nodes,
    required this.positions,
    required this.edges,
    required this.palette,
    this.selectedEdge,
    this.focusRelatedIds,
  });

  final List<MemberNode> nodes;
  final Map<int, Offset> positions;
  final List<GraphEdge> edges;
  final MyanPassPalette palette;
  final GraphEdge? selectedEdge;
  final Set<int>? focusRelatedIds;

  bool _isFocusedPair(int a, int b) {
    if (focusRelatedIds == null) return true;
    return focusRelatedIds!.contains(a) && focusRelatedIds!.contains(b);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle dot grid adapted to light/dark canvas background
    final dotPaint = Paint()..color = palette.canvasGridDot;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }

    const w = GenogramMetrics.boxWidth;
    const h = GenogramMetrics.boxHeight;

    Offset topShapeAnchor(int id) {
      final p = positions[id]!;
      return Offset(p.dx + w / 2, p.dy + GenogramMetrics.shapeTopOffset);
    }

    Offset bottomAnchor(int id) {
      final p = positions[id]!;
      return Offset(p.dx + w / 2, p.dy + h);
    }

    final coupleMidpoints = <String, Offset>{};
    final placedBars = <(double y, double minX, double maxX)>[];

    // 2. Spouse U-brackets (current SPOUSE_OF + optional FORMER_SPOUSE_OF)
    for (final edge in edges) {
      if (edge.edgeType != EdgeType.spouseOf && edge.edgeType != EdgeType.formerSpouseOf) continue;
      if (!positions.containsKey(edge.sourceId) || !positions.containsKey(edge.targetId)) continue;

      final a = topShapeAnchor(edge.sourceId);
      final b = topShapeAnchor(edge.targetId);
      final botA = bottomAnchor(edge.sourceId);
      final botB = bottomAnchor(edge.targetId);
      final minX = math.min(a.dx, b.dx);
      final maxX = math.max(a.dx, b.dx);
      final baseBarY = math.max(botA.dy, botB.dy) + 18.0;
      final barY = resolveBusYOffset(baseBarY, minX, maxX, placedBars);

      final isSelected = selectedEdge != null &&
          selectedEdge!.sourceId == edge.sourceId &&
          selectedEdge!.targetId == edge.targetId &&
          selectedEdge!.edgeType == edge.edgeType;
      final focused = _isFocusedPair(edge.sourceId, edge.targetId);
      final isDivorced = edge.edgeType == EdgeType.formerSpouseOf;
      final opacity = focused ? 1.0 : 0.25;

      final baseColor = isSelected
          ? palette.severityAccent(Severity.critical)
          : (isDivorced ? palette.lineDivorced : palette.linePrimary);
      final strokeColor = baseColor.withAlpha((opacity * (isDivorced ? 210 : 235)).round());

      final paint = Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.6 : (isDivorced ? 1.65 : 1.75)
        ..strokeJoin = StrokeJoin.round;

      final path = _roundedUBracket(botA, botB, barY, radius: 5);
      if (isDivorced) {
        _drawDashedPath(canvas, path, paint, dash: 5, gap: 4);
      } else {
        canvas.drawPath(path, paint);
      }

      final mid = Offset((a.dx + b.dx) / 2, barY);
      final pairKey = '${math.min(edge.sourceId, edge.targetId)}:${math.max(edge.sourceId, edge.targetId)}';
      coupleMidpoints[pairKey] = mid;

      // Double diagonal slash '//' marker for divorced couples
      if (isDivorced) {
        final slashPaint = Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(mid + const Offset(-5.5, 6), mid + const Offset(-0.5, -6), slashPaint);
        canvas.drawLine(mid + const Offset(0.5, 6), mid + const Offset(5.5, -6), slashPaint);
        if (isSelected) {
          _drawPillLabel(
            canvas,
            mid + const Offset(0, -18),
            edge.label ?? 'ကွာရှင်းပြီး',
            bg: palette.pillDivorcedBg,
            fg: palette.pillDivorcedFg,
            border: palette.pillDivorcedBorder,
          );
        }
      }
    }

    // 3. Parent(s) -> Children grouped into shared orthogonal sibling buses
    final childrenByParentSet = <String, List<MemberNode>>{};
    for (final child in nodes) {
      if (!positions.containsKey(child.id)) continue;
      final fId = (child.fatherId != null && positions.containsKey(child.fatherId)) ? child.fatherId : null;
      final mId = (child.motherId != null && positions.containsKey(child.motherId)) ? child.motherId : null;
      if (fId == null && mId == null) continue;
      final key = '${fId ?? ''}|${mId ?? ''}';
      childrenByParentSet.putIfAbsent(key, () => []).add(child);
    }

    for (final entry in childrenByParentSet.entries) {
      final parts = entry.key.split('|');
      final fId = parts[0].isEmpty ? null : int.parse(parts[0]);
      final mId = parts[1].isEmpty ? null : int.parse(parts[1]);
      final children = entry.value;

      Offset origin;
      if (fId != null && mId != null) {
        final pairKey = '${math.min(fId, mId)}:${math.max(fId, mId)}';
        if (coupleMidpoints.containsKey(pairKey)) {
          origin = coupleMidpoints[pairKey]!;
        } else {
          final fa = bottomAnchor(fId);
          final ma = bottomAnchor(mId);
          final virtualBarY = math.max(fa.dy, ma.dy) + 14;
          final bridge = _roundedUBracket(fa, ma, virtualBarY, radius: 5);
          final bridgeFocused = focusRelatedIds == null ||
              (focusRelatedIds!.contains(fId) && focusRelatedIds!.contains(mId));
          canvas.drawPath(
            bridge,
            Paint()
              ..color = palette.lineSecondary.withAlpha(bridgeFocused ? 195 : 58)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4,
          );
          origin = Offset((fa.dx + ma.dx) / 2, virtualBarY);
        }
      } else {
        origin = bottomAnchor((fId ?? mId)!);
      }

      final childTops = children.map((c) => topShapeAnchor(c.id)).toList();
      final minChildY = childTops.map((o) => o.dy).reduce(math.min);
      final minSpanX = math.min(origin.dx, childTops.map((o) => o.dx).reduce(math.min));
      final maxSpanX = math.max(origin.dx, childTops.map((o) => o.dx).reduce(math.max));

      final anyFocused = focusRelatedIds == null ||
          (fId != null && focusRelatedIds!.contains(fId)) ||
          (mId != null && focusRelatedIds!.contains(mId)) ||
          children.any((c) => focusRelatedIds!.contains(c.id));

      final linePaint = Paint()
        ..color = palette.lineSecondary.withAlpha(anyFocused ? 220 : 56)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.55
        ..strokeJoin = StrokeJoin.round;

      if (children.length == 1 && (childTops.first.dx - origin.dx).abs() < 3.0) {
        canvas.drawLine(origin, childTops.first, linePaint);
      } else {
        final midBusY = origin.dy + (minChildY - origin.dy) * 0.56;
        final busY = resolveBusYOffset(midBusY, minSpanX, maxSpanX, placedBars);

        canvas.drawLine(origin, Offset(origin.dx, busY), linePaint);
        canvas.drawLine(Offset(minSpanX, busY), Offset(maxSpanX, busY), linePaint);
        for (final top in childTops) {
          canvas.drawLine(Offset(top.dx, busY), top, linePaint);
        }
      }
    }
  }

  Path _roundedUBracket(Offset a, Offset b, double barY, {double radius = 5}) {
    final left = a.dx <= b.dx ? a : b;
    final right = a.dx <= b.dx ? b : a;
    final r = math.min(radius, (right.dx - left.dx).abs() / 2);
    return Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(left.dx, barY - r)
      ..quadraticBezierTo(left.dx, barY, left.dx + r, barY)
      ..lineTo(right.dx - r, barY)
      ..quadraticBezierTo(right.dx, barY, right.dx, barY - r)
      ..lineTo(right.dx, right.dy);
  }

  void _drawDashedPath(Canvas canvas, Path source, Paint paint, {double dash = 5, double gap = 4}) {
    for (final metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  void _drawPillLabel(
    Canvas canvas,
    Offset center,
    String text, {
    required Color bg,
    required Color fg,
    required Color border,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg, height: 1.3),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(center: center, width: tp.width + 12, height: tp.height + 5);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(999));
    canvas.drawRRect(rr, Paint()..color = bg);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    tp.paint(canvas, Offset(rect.left + 6, rect.top + 2.5));
  }

  @override
  bool shouldRepaint(covariant GenogramEdgesPainter oldDelegate) => true;
}

/// Compact collapsible bottom-left Legend pill adapted for Light & Dark modes.
class GenogramLegendPill extends StatefulWidget {
  const GenogramLegendPill({super.key, required this.showHistory});

  final bool showHistory;

  @override
  State<GenogramLegendPill> createState() => _GenogramLegendPillState();
}

class _GenogramLegendPillState extends State<GenogramLegendPill> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);

    return Material(
      elevation: 1.5,
      color: palette.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: palette.accent),
                  const SizedBox(width: 5),
                  Text(
                    'သင်္ကေတ အညွှန်း',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.textPrimary, height: 1.3),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _expanded ? Icons.expand_more_rounded : Icons.expand_less_rounded,
                    size: 14,
                    color: palette.textMuted,
                  ),
                ],
              ),
              if (_expanded) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _LegendItem(label: 'အမျိုးသား', palette: palette, child: _MiniShape(type: 'M', palette: palette)),
                    _LegendItem(label: 'အမျိုးသမီး', palette: palette, child: _MiniShape(type: 'F', palette: palette)),
                    _LegendItem(label: 'မသိရှိ', palette: palette, child: _MiniShape(type: 'U', palette: palette)),
                    _LegendItem(label: 'ကွယ်လွန်', palette: palette, child: _MiniShape(type: 'X', palette: palette)),
                    _LegendItem(
                      label: 'အိမ်ထောင်ရှိ',
                      palette: palette,
                      child: Text('⊔', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: palette.linePrimary)),
                    ),
                    _LegendItem(
                      label: 'ကွာရှင်းပြီး',
                      palette: palette,
                      child: Text('//', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: palette.lineDivorced)),
                    ),
                    _LegendItem(
                      label: 'ယခင်မှတ်တမ်းများ',
                      palette: palette,
                      child: Text('┄┄', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: palette.lineHistory)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.palette, required this.child});

  final String label;
  final MyanPassPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 16, height: 14, child: Center(child: child)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: palette.textSecondary)),
      ],
    );
  }
}

class _MiniShape extends StatelessWidget {
  const _MiniShape({required this.type, required this.palette});

  final String type;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    if (type == 'F') {
      return Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: palette.femaleFill,
          shape: BoxShape.circle,
          border: Border.all(color: palette.femaleBorder, width: 1.3),
        ),
      );
    }
    if (type == 'U') {
      return Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: palette.unknownFill,
            border: Border.all(color: palette.unknownBorder, width: 1.2),
          ),
        ),
      );
    }
    if (type == 'X') {
      return Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: palette.deceasedFill,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: palette.deceasedBorder, width: 1.2),
        ),
        child: Center(
          child: Icon(Icons.close_rounded, size: 9, color: palette.deceasedX),
        ),
      );
    }
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: palette.maleFill,
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(color: palette.maleBorder, width: 1.3),
      ),
    );
  }
}
