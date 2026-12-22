import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/graph_models.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../unified_registry_search.dart';

/// Clean standalone view for triggering and inspecting the active cross-check run.
/// Past runs are saved automatically on the backend and viewed on the `History` page.
class CrossCheckView extends StatefulWidget {
  const CrossCheckView({super.key});

  @override
  State<CrossCheckView> createState() => _CrossCheckViewState();
}

class _CrossCheckViewState extends State<CrossCheckView> {
  String _queryText = '';
  HouseholdSummary? _selectedHousehold;
  MemberLookupItem? _selectedCitizen;
  int _degree = 2;

  void _executeCheck(WorkstationController controller) {
    final raw = _queryText.trim();
    if (_selectedCitizen != null) {
      final nrc = _selectedCitizen!.nrcNumber?.trim();
      final serial = _selectedCitizen!.serialNumber?.trim();
      controller.runCrossCheck(
        openDrawer: false,
        overrideNrc: (nrc != null && nrc.isNotEmpty) ? nrc : null,
        overrideSerialNumber: (nrc == null || nrc.isEmpty) ? serial : null,
        degree: _degree,
      );
      return;
    }
    if (_selectedHousehold != null) {
      controller.runCrossCheck(
        openDrawer: false,
        overrideSerialNumber: _selectedHousehold!.serialNumber,
        degree: _degree,
      );
      return;
    }
    if (raw.isNotEmpty) {
      final kind = detectRegistryQueryKind(raw);
      controller.runCrossCheck(
        openDrawer: false,
        overrideNrc: kind == RegistryQueryKind.nrc ? raw.replaceAll(RegExp(r'\s+'), '') : null,
        overrideUid: kind == RegistryQueryKind.uid ? raw.replaceAll(RegExp(r'\s+'), '') : null,
        overrideSerialNumber: (kind == RegistryQueryKind.serialNumber || kind == RegistryQueryKind.text) ? raw : null,
        degree: _degree,
      );
      return;
    }
    controller.runCrossCheck(openDrawer: false, degree: _degree);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final report = controller.crossCheckReport;
    final effectiveSerial = _selectedHousehold?.serialNumber ?? controller.activeSerial;

    return ColoredBox(
      color: palette.canvasBg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Unified server-side registry lookup + degree selector + trigger button
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    UnifiedRegistrySearch(
                      width: 440,
                      height: 40,
                      initialText: effectiveSerial,
                      degreeOptions: const [1, 2],
                      selectedDegree: _degree,
                      onDegreeChanged: (d) => setState(() => _degree = d),
                      onHouseholdSelected: (hh) => setState(() {
                        _selectedHousehold = hh;
                        _selectedCitizen = null;
                        _queryText = hh.serialNumber;
                      }),
                      onCitizenSelected: (item) => setState(() {
                        _selectedCitizen = item;
                        _selectedHousehold = null;
                        _queryText = item.nrcNumber ?? item.serialNumber ?? item.fullNameEn;
                      }),
                      onSubmitRaw: (raw) {
                        setState(() {
                          _selectedHousehold = null;
                          _selectedCitizen = null;
                          _queryText = raw;
                        });
                        _executeCheck(controller);
                      },
                      onCleared: () => setState(() {
                        _selectedHousehold = null;
                        _selectedCitizen = null;
                        _queryText = '';
                      }),
                    ),
                    FilledButton.icon(
                      onPressed: controller.isRunningCrossCheck
                          ? null
                          : () => _executeCheck(controller),
                      icon: controller.isRunningCrossCheck
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.verified_user_outlined, size: 17),
                      label: Text(
                        controller.isRunningCrossCheck ? 'စစ်ဆေးနေပါသည်...' : 'တိုက်ဆိုင်စစ်ဆေးမည်',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (report == null)
                Container(
                  padding: const EdgeInsets.all(36),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.shield_outlined, size: 40, color: palette.textMuted),
                      const SizedBox(height: 10),
                      Text(
                        'တိုက်ဆိုင်စစ်ဆေးမှု အစီရင်ခံစာ မရှိသေးပါ',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'အမည်ရှေ့ဆက် ကွဲလွဲမှု၊ မိဘအမည် မကိုက်ညီမှုနှင့် ဖြစ်နိုင်ချေမရှိသော မိဘ-သားသမီး အသက်ကွာဟချက်များကို စစ်ဆေးရန် အိမ်ထောင်စု သို့မဟုတ် မှတ်ပုံတင် ရွေးချယ်ပါ။',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, height: 1.4, color: palette.textMuted),
                      ),
                    ],
                  ),
                )
              else ...[
                if (report.historyId != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.history_rounded, size: 16, color: palette.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'အမှုတွဲ #${report.historyId} အဖြစ် စစ်ဆေးမှုမှတ်တမ်းတွင် သိမ်းဆည်းပြီးပါပြီ။',
                            style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.3),
                          ),
                        ),
                        TextButton(
                          onPressed: () => controller.openHistoryCase(report.historyId!),
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          child: const Text('မှတ်တမ်းတွင် ကြည့်မည်', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _RiskSummaryCard(report: report, palette: palette),
                const SizedBox(height: 16),
                if (report.findings.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: palette.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'ဆက်စပ်နေသော အိမ်ထောင်စုမှတ်တမ်းအားလုံး စည်းမျဉ်းစစ်ဆေးမှု အောင်မြင်ပါသည်။',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                      ),
                    ),
                  )
                else
                  for (final finding in report.findings)
                    _FindingTile(
                      finding: finding,
                      palette: palette,
                      findNodeName: (id) {
                        final node = controller.findNodeById(id);
                        if (node == null) return 'နိုင်ငံသား #$id';
                        final mm = node.fullNameMm?.trim();
                        return (mm != null && mm.isNotEmpty) ? mm : node.fullNameEn;
                      },
                      onInspectOnGraph: (id) {
                        controller.setActiveSection(AppSection.linkageGraph);
                        if (controller.findNodeById(id) != null) {
                          controller.selectNodeById(id, center: true);
                        } else if (effectiveSerial != null) {
                          controller.selectHouseholdForGraph(effectiveSerial);
                        }
                      },
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RiskSummaryCard extends StatelessWidget {
  const _RiskSummaryCard({required this.report, required this.palette});

  final CrossCheckResponse report;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    final accent = palette.severityAccent(report.severity);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.severitySurface(report.severity),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withAlpha(120)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'အန္တရာယ်အဆင့် ရမှတ်: ${report.riskScore} / 100',
                style: TextStyle(fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w800, color: accent),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  report.severity.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: report.riskScore / 100.0,
              minHeight: 8,
              backgroundColor: palette.isDark ? const Color(0x550F172A) : Colors.white.withAlpha(180),
              color: accent,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _localizedSummary(report),
            style: TextStyle(fontSize: 13, height: 1.45, color: palette.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'စစ်ဆေးပြီးသူ ${report.checkedNodeCount} ဦး · တွေ့ရှိချက် ${report.findings.length} ခု · ${report.aiStatus.badgeLabel}',
            style: TextStyle(fontSize: 11.5, height: 1.4, color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
  static String _localizedSummary(CrossCheckResponse report) {
    final s = report.summary?.trim();
    if (s != null && s.isNotEmpty && RegExp(r'[\u1000-\u109F]').hasMatch(s)) {
      return s;
    }
    return report.findings.isEmpty
        ? 'ကွဲလွဲချက် မတွေ့ရှိပါ'
        : 'တိုက်ဆိုင်စစ်ဆေးမှု ပြီးဆုံးပါပြီ — စစ်ဆေးချက် ${report.findings.length} ခု တွေ့ရှိပါသည်';
  }
}

class _FindingTile extends StatelessWidget {
  const _FindingTile({
    required this.finding,
    required this.palette,
    required this.findNodeName,
    required this.onInspectOnGraph,
  });

  final CrossCheckFinding finding;
  final MyanPassPalette palette;
  final String Function(int id) findNodeName;
  final ValueChanged<int> onInspectOnGraph;

  static String? _fieldLabelMm(String? fieldName) {
    return switch (fieldName) {
      'fatherNameRaw' => 'ဖခင်အမည်',
      'motherNameRaw' => 'မိခင်အမည်',
      'dateOfBirth' => 'မွေးသက္ကရာဇ်',
      'dateOfDeath' => 'ကွယ်လွန်သည့်ရက်',
      'fullNameMm' || 'fullNameEn' => 'အမည်',
      'remark' => 'မှတ်ချက်',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = palette.severityAccent(finding.severity);
    final fieldMm = _fieldLabelMm(finding.fieldName);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withAlpha(110), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(5)),
                child: Text(
                  finding.severity.label,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ),
              if (fieldMm != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.surfaceSubtle,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Text(
                    fieldMm,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  finding.title,
                  style: TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            finding.description,
            style: TextStyle(fontSize: 12.5, height: 1.45, color: palette.textSecondary),
          ),
          if (finding.expectedValue != null || finding.actualValue != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (finding.expectedValue != null)
                  _Pill(
                    text: 'မျှော်မှန်းတန်ဖိုး: ${finding.expectedValue}',
                    bg: palette.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
                    fg: palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                  ),
                if (finding.actualValue != null)
                  _Pill(
                    text: 'တွေ့ရှိတန်ဖိုး: ${finding.actualValue}',
                    bg: palette.severitySurface(finding.severity),
                    fg: accent,
                  ),
              ],
            ),
          ],
          if (finding.recommendation != null && finding.recommendation!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'အကြံပြုချက်: ${finding.recommendation}',
              style: TextStyle(fontSize: 11.8, height: 1.4, fontStyle: FontStyle.italic, color: palette.textMuted),
            ),
          ],
          if (finding.affectedNodeIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in finding.affectedNodeIds)
                  ActionChip(
                    avatar: const Icon(Icons.account_tree_outlined, size: 14),
                    label: Text(findNodeName(id), style: const TextStyle(fontSize: 11.5)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onInspectOnGraph(id),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}
