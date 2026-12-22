import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';

/// Fixed print-ready single-household family diagram sized to exact Landscape A4
/// proportions (`1122 × 794` logical px → `2805 × 1985` at `pixelRatio: 2.5`).
///
/// Always renders in a crisp light print palette so PNG and PDF exports remain
/// legible on paper regardless of whether the app is in light or dark mode.
class SingleHouseholdDiagramCard extends StatelessWidget {
  const SingleHouseholdDiagramCard({
    super.key,
    required this.household,
    required this.members,
    required this.viewMode,
    this.exportedDateText,
  });

  static const double canvasWidth = 1122.0;
  static const double canvasHeight = 794.0;

  final HouseholdHeader household;
  final List<MemberNode> members;
  final ViewMode viewMode;
  final String? exportedDateText;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0F172A);
    const inkMuted = Color(0xFF475569);
    const inkSoft = Color(0xFF64748B);
    const primary = Color(0xFF0F4C5C);
    const border = Color(0xFFCBD5E1);
    const subtleBg = Color(0xFFF8FAFC);

    final sortedMembers = [...members]..sort((a, b) => a.srNo.compareTo(b.srNo));
    final maleCount = sortedMembers.where((m) => m.sex.toUpperCase() == 'M').length;
    final femaleCount = sortedMembers.where((m) => m.sex.toUpperCase() == 'F').length;
    final head = _findHead(sortedMembers);
    final headName = head == null
        ? '—'
        : ((head.fullNameMm != null && head.fullNameMm!.trim().isNotEmpty)
            ? head.fullNameMm!.trim()
            : head.fullNameEn);
    final today = exportedDateText ?? _todayIso();
    final edition = (household.formEdition != null && household.formEdition!.trim().isNotEmpty)
        ? household.formEdition!.trim()
        : 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)';
    final officerTitle = (household.officerTitle != null && household.officerTitle!.trim().isNotEmpty)
        ? household.officerTitle!.trim()
        : 'မြို့နယ်ဦးစီးမှူး';

    return Container(
      width: canvasWidth,
      height: canvasHeight,
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: primary.withAlpha(110), width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Official Header Block ────────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.account_tree_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ပြည်ထောင်စု သမ္မတမြန်မာနိုင်ငံတော်  ·  အမျိုးသားမှတ်ပုံတင်နှင့် နိုင်ငံသားဦးစီးဌာန',
                          style: TextStyle(
                            fontSize: 10.8,
                            fontWeight: FontWeight.w600,
                            color: inkMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'အိမ်ထောင်စု မိသားစုဇယား  —  $edition',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ink,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          household.serialNumber ?? 'HH-${household.id}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.35,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      if (viewMode != ViewMode.standard) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4F1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: primary.withAlpha(80)),
                          ),
                          child: Text(
                            viewMode.label,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: primary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Metadata Strip ───────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: subtleBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _MetaCell(label: 'အိမ်ထောင်ဦးစီး', value: headName),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _MetaCell(label: 'ရဲစခန်း', value: household.policeStation ?? '—'),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _MetaCell(label: 'ဖွင့်လှစ်သည့်ရက်', value: household.dateOfEntry ?? '—'),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _MetaCell(label: 'နောက်ဆုံးစစ်ဆေးရက်', value: household.lastInspectedDate ?? '—'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: _MetaCell(label: 'လိပ်စာ', value: household.formattedAddress, maxLines: 2),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _MetaCell(label: 'သ.က.စ / လဝက', value: _combineRef(household.thaKaSaBlock, household.laWaSheetNo)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: _MetaCell(
                            label: 'လူဦးရေ',
                            value: 'ကျား $maleCount · မ $femaleCount · စုစုပေါင်း ${sortedMembers.length}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Clean Orthogonal Family-Tree Diagram ─────────────────────
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: sortedMembers.isEmpty
                      ? const Center(
                          child: Text(
                            'ဤအိမ်ထောင်စုတွင် အိမ်ထောင်စုဝင် စာရင်းမရှိသေးပါ။',
                            style: TextStyle(fontSize: 13, color: inkSoft, fontWeight: FontWeight.w600, height: 1.45),
                          ),
                        )
                      : _SingleHouseholdTreeArea(
                          members: sortedMembers,
                          viewMode: viewMode,
                        ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Legend & Footer ──────────────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const _LegendDot(color: Color(0xFFDBEAFE), border: Color(0xFF2563EB), circle: false, label: 'ကျား'),
                  const SizedBox(width: 14),
                  const _LegendDot(color: Color(0xFFFCE7F3), border: Color(0xFFDB2777), circle: true, label: 'မ'),
                  const SizedBox(width: 14),
                  const _LegendDeceased(label: 'ကွယ်လွန်'),
                  const SizedBox(width: 16),
                  Container(width: 18, height: 2, color: primary),
                  const SizedBox(width: 6),
                  const Text(
                    'အိမ်ထောင်ရှိ',
                    style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: inkMuted, height: 1.4),
                  ),
                  const SizedBox(width: 14),
                  Container(width: 18, height: 1.5, color: const Color(0xFF64748B)),
                  const SizedBox(width: 6),
                  const Text(
                    'မိဘ → သားသမီး',
                    style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: inkMuted, height: 1.4),
                  ),
                  const Spacer(),
                  Text(
                    'ထုတ်ယူသည့်ရက်: $today  ·  MyanPass',
                    style: const TextStyle(fontSize: 9.8, color: inkSoft, fontWeight: FontWeight.w600, height: 1.4),
                  ),
                  const SizedBox(width: 18),
                  Text(
                    household.officerSignedDate != null && household.officerSignedDate!.isNotEmpty
                        ? '$officerTitle (${household.officerSignedDate})'
                        : officerTitle,
                    style: const TextStyle(fontSize: 10.2, color: ink, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static MemberNode? _findHead(List<MemberNode> members) {
    for (final m in members) {
      final rel = m.relationshipToHead.trim();
      if (rel.toLowerCase() == 'head' || rel == 'အိမ်ထောင်ဦးစီး') return m;
    }
    return members.isEmpty ? null : members.first;
  }

  static String _combineRef(String? a, String? b) {
    final parts = [
      if (a != null && a.trim().isNotEmpty) a.trim(),
      if (b != null && b.trim().isNotEmpty) b.trim(),
    ];
    return parts.isEmpty ? '—' : parts.join(' / ');
  }

  static String _todayIso() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }
}

class _MetaCell extends StatelessWidget {
  const _MetaCell({
    required this.label,
    required this.value,
    this.maxLines = 1,
  });

  final String label;
  final String value;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: const TextStyle(fontSize: 10.6, color: Color(0xFF0F172A), height: 1.45),
        children: [
          TextSpan(
            text: '$label : ',
            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF475569), height: 1.45),
          ),
          TextSpan(
            text: value.trim().isEmpty ? '—' : value.trim(),
            style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0F172A), height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.border,
    required this.circle,
    required this.label,
  });

  final Color color;
  final Color border;
  final bool circle;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: circle ? null : BorderRadius.circular(2.5),
            border: Border.all(color: border, width: 1.4),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: Color(0xFF475569), height: 1.4)),
      ],
    );
  }
}

class _LegendDeceased extends StatelessWidget {
  const _LegendDeceased({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(2.5),
            border: Border.all(color: const Color(0xFF475569), width: 1.2),
          ),
          child: const Center(
            child: Icon(Icons.close_rounded, size: 8.5, color: Color(0xFF334155)),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: Color(0xFF475569), height: 1.4)),
      ],
    );
  }
}

class _SingleHouseholdTreeArea extends StatelessWidget {
  const _SingleHouseholdTreeArea({
    required this.members,
    required this.viewMode,
  });

  final List<MemberNode> members;
  final ViewMode viewMode;

  static const double boxW = 198.0;
  static const double boxH = 116.0;
  static const double colGap = 44.0;
  static const double coupleGap = 36.0;
  static const double rowGap = 68.0;
  static const double pad = 36.0;

  @override
  Widget build(BuildContext context) {
    final layout = computeSingleHouseholdPrintLayout(members);
    final size = layout.bounds;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _PrintTreeConnectorsPainter(
                      members: members,
                      positions: layout.positions,
                    ),
                  ),
                ),
                for (final member in members)
                  if (layout.positions[member.id] case final Offset pos)
                    Positioned(
                      left: pos.dx,
                      top: pos.dy,
                      width: boxW,
                      height: boxH,
                      child: _PrintMemberBox(member: member, viewMode: viewMode),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SingleHouseholdPrintLayout {
  const SingleHouseholdPrintLayout({
    required this.positions,
    required this.bounds,
  });

  final Map<int, Offset> positions;
  final Size bounds;
}

/// Deterministic, overlap-free intra-household generation layout for print exports.
SingleHouseholdPrintLayout computeSingleHouseholdPrintLayout(List<MemberNode> members) {
  const boxW = _SingleHouseholdTreeArea.boxW;
  const boxH = _SingleHouseholdTreeArea.boxH;
  const colGap = _SingleHouseholdTreeArea.colGap;
  const coupleGap = _SingleHouseholdTreeArea.coupleGap;
  const rowGap = _SingleHouseholdTreeArea.rowGap;
  const pad = _SingleHouseholdTreeArea.pad;

  if (members.isEmpty) {
    return const SingleHouseholdPrintLayout(positions: {}, bounds: Size(400, 200));
  }

  final byId = <int, MemberNode>{for (final m in members) m.id: m};
  final levelById = <int, int>{};

  int roleFallbackLevel(MemberNode m) {
    final rel = m.relationshipToHead.trim().toLowerCase();
    if (rel.contains('grandparent') || rel.contains('ယောက္ခမ') || rel.contains('မိဘ') || rel == 'father' || rel == 'mother' || rel.contains('mother-in-law') || rel.contains('father-in-law')) {
      return 0;
    }
    if (rel.contains('grandchild') || rel.contains('မြေး')) {
      return 3;
    }
    if (rel.contains('son') || rel.contains('daughter') || rel.contains('သား') || rel.contains('သမီး') || rel.contains('child')) {
      return 2;
    }
    return 1;
  }

  // Assign generation levels via intra-household parent pointers first.
  int resolveLevel(int id, Set<int> visiting) {
    if (levelById.containsKey(id)) return levelById[id]!;
    if (!visiting.add(id)) return 1;
    final m = byId[id]!;
    int? best;
    if (m.fatherId != null && byId.containsKey(m.fatherId)) {
      best = resolveLevel(m.fatherId!, visiting) + 1;
    }
    if (m.motherId != null && byId.containsKey(m.motherId)) {
      final candidate = resolveLevel(m.motherId!, visiting) + 1;
      best = best == null ? candidate : math.max(best, candidate);
    }
    visiting.remove(id);
    final level = best ?? roleFallbackLevel(m);
    levelById[id] = level;
    return level;
  }

  for (final m in members) {
    resolveLevel(m.id, <int>{});
  }

  // Equalize spouse rows so couples sit cleanly side by side.
  for (int pass = 0; pass < 3; pass++) {
    for (final m in members) {
      if (m.spouseId != null && byId.containsKey(m.spouseId)) {
        final sLevel = levelById[m.spouseId!]!;
        final mLevel = levelById[m.id]!;
        if (mLevel != sLevel) {
          final target = math.max(mLevel, sLevel);
          levelById[m.id] = target;
          levelById[m.spouseId!] = target;
        }
      }
    }
  }

  // Normalize levels to 0..k
  final uniqueLevels = levelById.values.toSet().toList()..sort();
  final rows = <int, List<MemberNode>>{};
  for (int i = 0; i < uniqueLevels.length; i++) {
    final orig = uniqueLevels[i];
    rows[i] = members.where((m) => levelById[m.id] == orig).toList()
      ..sort((a, b) => a.srNo.compareTo(b.srNo));
  }

  // Order within each row keeping spouses adjacent (male left, female right).
  final rowWidths = <int, double>{};
  final orderedRows = <int, List<List<MemberNode>>>{};
  double maxRowW = 0;

  for (final entry in rows.entries) {
    final used = <int>{};
    final units = <List<MemberNode>>[];
    for (final m in entry.value) {
      if (used.contains(m.id)) continue;
      if (m.spouseId != null &&
          entry.value.any((x) => x.id == m.spouseId) &&
          !used.contains(m.spouseId)) {
        final sp = byId[m.spouseId!]!;
        used.add(m.id);
        used.add(sp.id);
        final mMale = m.sex.toUpperCase() == 'M';
        final spMale = sp.sex.toUpperCase() == 'M';
        if (spMale && !mMale) {
          units.add([sp, m]);
        } else {
          units.add([m, sp]);
        }
      } else {
        used.add(m.id);
        units.add([m]);
      }
    }
    orderedRows[entry.key] = units;
    double w = 0;
    for (int i = 0; i < units.length; i++) {
      if (i > 0) w += colGap;
      w += units[i].length == 2 ? (boxW * 2 + coupleGap) : boxW;
    }
    rowWidths[entry.key] = w;
    maxRowW = math.max(maxRowW, w);
  }

  final totalW = math.max(maxRowW + pad * 2, 520.0);
  final totalH = rows.length * boxH + math.max(0, rows.length - 1) * rowGap + pad * 2;

  final positions = <int, Offset>{};
  for (final entry in orderedRows.entries) {
    final rowIdx = entry.key;
    final units = entry.value;
    final w = rowWidths[rowIdx]!;
    double cursorX = (totalW - w) / 2.0;
    final y = pad + rowIdx * (boxH + rowGap);
    for (int i = 0; i < units.length; i++) {
      if (i > 0) cursorX += colGap;
      final unit = units[i];
      for (int j = 0; j < unit.length; j++) {
        if (j > 0) cursorX += coupleGap;
        positions[unit[j].id] = Offset(cursorX, y);
        cursorX += boxW;
      }
    }
  }

  return SingleHouseholdPrintLayout(
    positions: positions,
    bounds: Size(totalW, totalH),
  );
}

class _PrintTreeConnectorsPainter extends CustomPainter {
  _PrintTreeConnectorsPainter({
    required this.members,
    required this.positions,
  });

  final List<MemberNode> members;
  final Map<int, Offset> positions;

  @override
  void paint(Canvas canvas, Size size) {
    const boxW = _SingleHouseholdTreeArea.boxW;
    const boxH = _SingleHouseholdTreeArea.boxH;
    const coupleColor = Color(0xFF0F4C5C);
    const lineageColor = Color(0xFF64748B);

    final couplePaint = Paint()
      ..color = coupleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    final lineagePaint = Paint()
      ..color = lineageColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    final coupleMidpoints = <String, Offset>{};
    final drawnPairs = <String>{};

    // 1. Spouse U-brackets
    for (final m in members) {
      if (m.spouseId == null) continue;
      if (!positions.containsKey(m.id) || !positions.containsKey(m.spouseId)) continue;
      final aId = math.min(m.id, m.spouseId!);
      final bId = math.max(m.id, m.spouseId!);
      final key = '$aId:$bId';
      if (!drawnPairs.add(key)) continue;

      final pa = positions[aId]!;
      final pb = positions[bId]!;
      final botA = Offset(pa.dx + boxW / 2, pa.dy + boxH);
      final botB = Offset(pb.dx + boxW / 2, pb.dy + boxH);
      final barY = math.max(botA.dy, botB.dy) + 16.0;
      final left = botA.dx <= botB.dx ? botA : botB;
      final right = botA.dx <= botB.dx ? botB : botA;

      final path = Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(left.dx, barY - 4)
        ..quadraticBezierTo(left.dx, barY, left.dx + 4, barY)
        ..lineTo(right.dx - 4, barY)
        ..quadraticBezierTo(right.dx, barY, right.dx, barY - 4)
        ..lineTo(right.dx, right.dy);
      canvas.drawPath(path, couplePaint);

      coupleMidpoints[key] = Offset((left.dx + right.dx) / 2, barY);
    }

    // 2. Parent(s) -> Children orthogonal sibling buses
    final groups = <String, List<MemberNode>>{};
    for (final child in members) {
      if (!positions.containsKey(child.id)) continue;
      final fId = (child.fatherId != null && positions.containsKey(child.fatherId)) ? child.fatherId : null;
      final mId = (child.motherId != null && positions.containsKey(child.motherId)) ? child.motherId : null;
      if (fId == null && mId == null) continue;
      groups.putIfAbsent('${fId ?? ''}|${mId ?? ''}', () => []).add(child);
    }

    for (final entry in groups.entries) {
      final parts = entry.key.split('|');
      final fId = parts[0].isEmpty ? null : int.parse(parts[0]);
      final mId = parts[1].isEmpty ? null : int.parse(parts[1]);
      final children = entry.value;

      Offset origin;
      if (fId != null && mId != null) {
        final key = '${math.min(fId, mId)}:${math.max(fId, mId)}';
        if (coupleMidpoints.containsKey(key)) {
          origin = coupleMidpoints[key]!;
        } else {
          final pf = positions[fId]!;
          final pm = positions[mId]!;
          final bf = Offset(pf.dx + boxW / 2, pf.dy + boxH);
          final bm = Offset(pm.dx + boxW / 2, pm.dy + boxH);
          final barY = math.max(bf.dy, bm.dy) + 12.0;
          canvas.drawLine(bf, Offset(bf.dx, barY), lineagePaint);
          canvas.drawLine(bm, Offset(bm.dx, barY), lineagePaint);
          canvas.drawLine(Offset(bf.dx, barY), Offset(bm.dx, barY), lineagePaint);
          origin = Offset((bf.dx + bm.dx) / 2, barY);
        }
      } else {
        final pid = (fId ?? mId)!;
        final pp = positions[pid]!;
        origin = Offset(pp.dx + boxW / 2, pp.dy + boxH);
      }

      final childTops = children.map((c) {
        final cp = positions[c.id]!;
        return Offset(cp.dx + boxW / 2, cp.dy);
      }).toList();

      final minChildY = childTops.map((o) => o.dy).reduce(math.min);
      if (children.length == 1 && (childTops.first.dx - origin.dx).abs() < 3.0) {
        canvas.drawLine(origin, childTops.first, lineagePaint);
      } else {
        final busY = origin.dy + (minChildY - origin.dy) * 0.52;
        final minX = math.min(origin.dx, childTops.map((o) => o.dx).reduce(math.min));
        final maxX = math.max(origin.dx, childTops.map((o) => o.dx).reduce(math.max));
        canvas.drawLine(origin, Offset(origin.dx, busY), lineagePaint);
        canvas.drawLine(Offset(minX, busY), Offset(maxX, busY), lineagePaint);
        for (final top in childTops) {
          canvas.drawLine(Offset(top.dx, busY), top, lineagePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PrintTreeConnectorsPainter oldDelegate) => true;
}

class _PrintMemberBox extends StatelessWidget {
  const _PrintMemberBox({required this.member, required this.viewMode});

  final MemberNode member;
  final ViewMode viewMode;

  static String _formatCompactDob(MemberNode m) {
    final iso = m.dateOfBirth?.trim();
    if (iso != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
      final parts = iso.split('-');
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    if (m.dobDay != null && m.dobMonth != null && m.dobYear != null) {
      final d = m.dobDay!.toString().padLeft(2, '0');
      final mo = m.dobMonth!.toString().padLeft(2, '0');
      return '$d/$mo/${m.dobYear}';
    }
    if (m.dobYear != null) return '${m.dobYear}';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isMale = member.sex.toUpperCase() == 'M';
    final isDeceased = member.effectiveDeceased;
    final isMoved = member.recordStatus == RecordStatus.movedOut;

    final accentBorder = isDeceased
        ? const Color(0xFF64748B)
        : (isMale ? const Color(0xFF2563EB) : const Color(0xFFDB2777));
    final badgeBg = isDeceased
        ? const Color(0xFFE2E8F0)
        : (isMale ? const Color(0xFFDBEAFE) : const Color(0xFFFCE7F3));
    final cardBg = isDeceased
        ? const Color(0xFFF1F5F9)
        : (isMoved ? const Color(0xFFF8FAFC) : Colors.white);

    final primaryName = (member.fullNameMm != null && member.fullNameMm!.trim().isNotEmpty)
        ? member.fullNameMm!.trim()
        : member.fullNameEn;

    final dobText = _formatCompactDob(member);
    final ageText = member.compactLifespanOrAge;
    final dobAgeLine = [
      if (dobText.isNotEmpty) dobText,
      if (ageText.isNotEmpty && ageText != 'အသက် —') ageText,
    ].join(' · ');

    final standardSubLine = member.occupation != null && member.occupation!.trim().isNotEmpty
        ? member.occupation!.trim()
        : (member.nrcNumber?.trim() ?? '');
    final nonStandardAttr = viewMode == ViewMode.standard
        ? ''
        : member.projectedPrimaryLabel(viewMode).trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDeceased ? const Color(0xFF94A3B8) : accentBorder.withAlpha(140),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              // Sex / vital status marker ("ကျား" for male, "မ" for female)
              Container(
                constraints: BoxConstraints(minWidth: isMale && !isDeceased ? 28 : 22, minHeight: 20),
                padding: EdgeInsets.symmetric(horizontal: isMale && !isDeceased ? 5 : 4, vertical: 1.5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: (!isMale && !isDeceased) ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: (!isMale && !isDeceased) ? null : BorderRadius.circular(5),
                  border: Border.all(color: accentBorder, width: 1.25),
                ),
                child: isDeceased
                    ? const Center(child: Icon(Icons.close_rounded, size: 12, color: Color(0xFF334155)))
                    : Center(
                        child: Text(
                          isMale ? 'ကျား' : 'မ',
                          style: TextStyle(
                            fontSize: 8.6,
                            fontWeight: FontWeight.w800,
                            color: accentBorder,
                            height: 1.35,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  member.relationshipToHead,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ),
              if (isDeceased || isMoved)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDeceased ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isDeceased ? 'ကွယ်လွန်' : 'ပြောင်းရွှေ့',
                    style: TextStyle(
                      fontSize: 8.2,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                      color: isDeceased ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                )
              else
                Text(
                  '#${member.srNo}',
                  style: const TextStyle(fontSize: 9.2, fontWeight: FontWeight.w700, color: Color(0xFF94A3B8), height: 1.35),
                ),
            ],
          ),
          Text(
            primaryName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w800,
              color: isDeceased ? const Color(0xFF475569) : const Color(0xFF0F172A),
              height: 1.4,
            ),
          ),
          if (dobAgeLine.isNotEmpty)
            Text(
              dobAgeLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.4,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
                height: 1.35,
              ),
            ),
          if (viewMode != ViewMode.standard && nonStandardAttr.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4F1),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF0F4C5C).withAlpha(80)),
              ),
              child: Text(
                nonStandardAttr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.0,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: Color(0xFF0F4C5C),
                ),
              ),
            )
          else if (standardSubLine.isNotEmpty)
            Text(
              standardSubLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.0,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: Color(0xFF475569),
              ),
            ),
        ],
      ),
    );
  }
}
