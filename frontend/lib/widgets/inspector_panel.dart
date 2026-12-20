import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import 'ai_status_badge.dart';
import 'entity_forms.dart';

class InspectorPanel extends StatefulWidget {
  const InspectorPanel({super.key});

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        context.read<WorkstationController>().setDrawerTab(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final findingBadgeCount = controller.crossCheckReport?.findings.length ?? 0;

    if (_tabController.index != controller.activeDrawerTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabController.index != controller.activeDrawerTab) {
          _tabController.animateTo(controller.activeDrawerTab);
        }
      });
    }

    return ColoredBox(
      color: palette.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 6, top: 6),
            child: Row(
              children: [
                Text(
                  controller.selectedHousehold != null && controller.selectedNode == null
                      ? 'အိမ်ထောင်စု'
                      : 'အသေးစိတ် စစ်ဆေးရန်',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: palette.textMuted,
                  ),
                ),
                const Spacer(),
                if (controller.selectedNode != null) ...[
                  IconButton(
                    tooltip: 'အခြားသူနှင့် ချိတ်ဆက်မည်',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.link_rounded, size: 18, color: palette.accentTeal),
                    onPressed: () => showManualLinkPickerDialog(context, source: controller.selectedNode!),
                  ),
                  IconButton(
                    tooltip: 'ပုံစံ ၆၆/၆ မှတ်တမ်း ပြင်ဆင်မည်',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.edit_outlined, size: 17, color: palette.accent),
                    onPressed: () => showPersonFormDialog(context, editing: controller.selectedNode!),
                  ),
                ] else if (controller.selectedHousehold != null)
                  IconButton(
                    tooltip: 'အိမ်ထောင်စု ခေါင်းစဉ် ပြင်ဆင်မည်',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.edit_outlined, size: 17, color: palette.accent),
                    onPressed: () => showHouseholdFormDialog(context, editing: controller.selectedHousehold!),
                  ),
                IconButton(
                  tooltip: 'အသေးစိတ်အကွက် ပိတ်မည်',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 18, color: palette.textMuted),
                  onPressed: () => controller.setDrawerOpen(false),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: palette.accent,
            unselectedLabelColor: palette.textMuted,
            indicatorColor: palette.accent,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            labelStyle: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w700, height: 1.3),
            unselectedLabelStyle: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w500, height: 1.3),
            tabs: [
              const Tab(
                child: Text('ပုံစံ ၆၆/၆', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Flexible(
                      child: Text('တိုက်ဆိုင်စစ်ဆေးမှု', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (findingBadgeCount > 0) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$findingBadgeCount',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Tab(
                child: Text('AI အခြေအနေ', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          Divider(height: 1, color: palette.borderSubtle),
          Expanded(
            child: SelectionArea(
              child: TabBarView(
                controller: _tabController,
                children: const [
                  _Form66DetailsTab(),
                  _CrossCheckTab(),
                  _AiStatusTab(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Form66DetailsTab extends StatelessWidget {
  const _Form66DetailsTab();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final node = controller.selectedNode;
    final selectedHh = controller.selectedHousehold;

    if (node == null && selectedHh != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Icon(Icons.home_work_outlined, size: 24, color: palette.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedHh.serialNumber ?? 'HH#${selectedHh.id}',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.textPrimary),
                      ),
                      Text(
                        selectedHh.township ?? selectedHh.stateDivision ?? 'ပုံစံ ၆၆/၆ အိမ်ထောင်စု',
                        style: TextStyle(fontSize: 12, color: palette.textMuted),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => showHouseholdFormDialog(context, editing: selectedHh),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('ပြင်ဆင်မည်', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader(title: 'အိမ်ထောင်စု ခေါင်းစဉ်အချက်အလက် (ပုံစံ ၆၆/၆)', icon: Icons.fact_check_outlined),
          _CopyableFieldRow(label: 'အမှတ်စဉ်', value: selectedHh.serialNumber ?? 'မသတ်မှတ်ရသေး'),
          _FieldRow(label: 'သကဆ အကွက်', value: selectedHh.thaKaSaBlock),
          _FieldRow(label: 'လဝ စာရွက်အမှတ်', value: selectedHh.laWaSheetNo),
          _FieldRow(label: 'စာရင်းသွင်းရက်', value: selectedHh.dateOfEntry),
          _FieldRow(label: 'လိပ်စာ', value: selectedHh.formattedAddress),
          _FieldRow(label: 'ရဲစခန်း', value: selectedHh.policeStation),
          _FieldRow(
            label: 'ဖော်ပြထားသော လူဦးရေ',
            value: 'ကျား: ${selectedHh.totalMaleReported ?? '—'}  |  မ: ${selectedHh.totalFemaleReported ?? '—'}',
          ),
          _FieldRow(label: 'နောက်ဆုံးစစ်ဆေးရက်', value: selectedHh.lastInspectedDate),
        ],
      );
    }

    if (node == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'ပုံစံ ၆၆/၆ အသေးစိတ်ကြည့်ရှုရန်နှင့် ပြင်ဆင်ရန် နိုင်ငံသားကတ် သို့မဟုတ် အိမ်ထောင်စုဘောင်ခေါင်းစဉ်ကို နှိပ်ပါ။',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.textMuted),
          ),
        ),
      );
    }

    final hh = node.household;
    final flaggedSeverity = controller.flaggedSeverityByNodeId[node.id];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Citizen header card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: flaggedSeverity != null
                  ? palette.severityAccent(flaggedSeverity)
                  : palette.borderSubtle,
              width: flaggedSeverity != null ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      node.fullNameEn,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  _StatusPill(status: node.recordStatus),
                ],
              ),
              if (node.fullNameMm != null && node.fullNameMm!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  node.fullNameMm!,
                  style: TextStyle(
                    fontSize: 15,
                    color: palette.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _MiniChip(label: 'အမှတ်စဉ် #${node.srNo}'),
                  _MiniChip(label: node.relationshipToHead),
                  if (node.effectiveDeceased)
                    _MiniChip(
                      label: 'ကွယ်လွန်',
                      bg: palette.isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                      fg: palette.isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                    ),
                  _MiniChip(
                    label: node.effectiveDeceased ? 'ကွယ်လွန်ချိန် အသက်: ${node.compactAgeText}' : 'အသက်: ${node.compactAgeText}',
                    bg: palette.surfaceSubtle,
                    fg: palette.textPrimary,
                  ),
                  if (flaggedSeverity != null)
                    _MiniChip(
                      label: 'သတိပေးချက်: ${flaggedSeverity.label}',
                      bg: palette.severitySurface(flaggedSeverity),
                      fg: palette.severityAccent(flaggedSeverity),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // Minimal inline deceased toggle (hidden when alive; only marks "ကွယ်လွန်ပြီး")
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 0.82,
                    alignment: Alignment.centerLeft,
                    child: Switch(
                      value: node.effectiveDeceased,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (target) {
                        if (target != node.effectiveDeceased) {
                          showVitalStatusDialog(context, member: node, targetDeceased: target);
                        }
                      },
                    ),
                  ),
                  Text(
                    'ကွယ်လွန်ပြီး',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textSecondary, height: 1.3),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'မှတ်ပုံတင်နှင့် e-ID အချက်အလက်', icon: Icons.badge_outlined),
        _CopyableFieldRow(label: 'မှတ်ပုံတင်အမှတ်', value: node.nrcNumber ?? 'မရှိသေး (ကလေး / မထုတ်ရသေး)'),
        _FieldRow(label: 'မြို့နယ်ကုဒ်', value: node.nrcTownshipCode),
        _FieldRow(label: 'နိုင်ငံသား သင်္ကေတ', value: node.nrcSymbol),
        _FieldRow(label: 'မှတ်ပုံတင် အမှတ်စဉ်', value: node.nrcSerial),
        _CopyableFieldRow(label: 'e-ID UID', value: node.uidNumber ?? '—'),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'ပုံစံ ၆၆/၆ နိုင်ငံသား အချက်အလက်', icon: Icons.fact_check_outlined),
        _FieldRow(label: 'အခြားအမည်များ (@)', value: node.aliases),
        _FieldRow(label: 'မွေးသက္ကရာဇ် (ရက်/လ/နှစ်)', value: node.formattedDobParts),
        _FieldRow(label: 'စံနှုန်းပြု ရက်စွဲ', value: node.dateOfBirth),
        _FieldRow(
          label: node.effectiveDeceased ? 'ကွယ်လွန်ချိန် အသက်' : 'လက်ရှိ အသက်',
          value: node.compactAgeText,
        ),
        if (node.effectiveDeceased || node.dateOfDeath != null)
          _FieldRow(label: 'ကွယ်လွန်သည့်ရက်', value: node.dateOfDeath),
        if (node.deathRemark != null && node.deathRemark!.isNotEmpty)
          _FieldRow(label: 'ကွယ်လွန်မှု မှတ်ချက်', value: node.deathRemark),
        _FieldRow(label: 'ကျား/မ', value: node.sex == 'M' ? 'ကျား (M)' : 'မ (F)'),
        _FieldRow(label: 'အလုပ်အကိုင်', value: node.occupation),
        _FieldRow(label: 'လူမျိုး', value: node.race),
        _FieldRow(label: 'နိုင်ငံသား', value: node.nationality),
        _FieldRow(label: 'ကိုးကွယ်သည့်ဘာသာ', value: node.religion),
        _FieldRow(label: 'လက်ရှိနေထိုင်ရာမြို့', value: node.currentCity),
        _FieldRow(label: 'ဇာတိမြို့', value: node.originCity),
        _FieldRow(label: 'မှတ်ချက်', value: node.remark),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'ဆွေစဉ်မျိုးဆက် ချိတ်ဆက်မှု', icon: Icons.family_restroom_outlined),
        _LinkedMemberRow(
          label: 'ဖခင် (ပုံစံ ၆၆/၆ မူရင်း)',
          rawName: node.fatherNameRaw,
          linkedMember: controller.findNodeById(node.fatherId),
          onJump: (id) => controller.selectNodeById(id, center: true),
        ),
        _LinkedMemberRow(
          label: 'မိခင် (e-ID ထပ်တိုး)',
          rawName: node.motherNameRaw,
          linkedMember: controller.findNodeById(node.motherId),
          onJump: (id) => controller.selectNodeById(id, center: true),
        ),
        _LinkedMemberRow(
          label: 'အိမ်ထောင်ဖက်',
          rawName: null,
          linkedMember: controller.findNodeById(node.spouseId),
          onJump: (id) => controller.selectNodeById(id, center: true),
          trailingAction: node.spouseId != null
              ? TextButton.icon(
                  onPressed: () => showDivorceConfirmDialog(
                    context,
                    member: node,
                    spouse: controller.findNodeById(node.spouseId),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: palette.lineDivorced,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  icon: const Icon(Icons.heart_broken_outlined, size: 14),
                  label: const Text('ကွာရှင်းပြီး မှတ်သားမည်', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                )
              : null,
        ),

        if (hh != null) ...[
          const SizedBox(height: 16),
          const _SectionHeader(title: 'အိမ်ထောင်စု ခေါင်းစဉ်အချက်အလက် (ပုံစံ ၆၆/၆)', icon: Icons.home_work_outlined),
          _CopyableFieldRow(label: 'အမှတ်စဉ်', value: hh.serialNumber ?? 'မသတ်မှတ်ရသေး'),
          _FieldRow(label: 'သကဆ အကွက်', value: hh.thaKaSaBlock),
          _FieldRow(label: 'လဝ စာရွက်အမှတ်', value: hh.laWaSheetNo),
          _FieldRow(label: 'စာရင်းသွင်းရက်', value: hh.dateOfEntry),
          _FieldRow(label: 'လိပ်စာ', value: hh.formattedAddress),
          _FieldRow(label: 'ရဲစခန်း', value: hh.policeStation),
          _FieldRow(
            label: 'ဖော်ပြထားသော လူဦးရေ',
            value: 'ကျား: ${hh.totalMaleReported ?? '—'}  |  မ: ${hh.totalFemaleReported ?? '—'}',
          ),
          _FieldRow(label: 'နောက်ဆုံးစစ်ဆေးရက်', value: hh.lastInspectedDate),
        ],

        const SizedBox(height: 12),
        _HistorySection(member: node),
      ],
    );
  }
}

class _CrossCheckTab extends StatelessWidget {
  const _CrossCheckTab();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final report = controller.crossCheckReport;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: controller.isRunningCrossCheck ? null : () => controller.runCrossCheck(),
          icon: controller.isRunningCrossCheck
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.verified_user_outlined, size: 18),
          label: Text(
            controller.isRunningCrossCheck
                ? 'စစ်ဆေးနေပါသည်...'
                : 'တိုက်ဆိုင်စစ်ဆေးမည်',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'ဆက်စပ်နေသော ၁–၂ ဆင့် အိမ်ထောင်စုများအတွင်း အမည်ရှေ့ဆက် ကွဲလွဲမှု (U နှင့် Maung)၊ မိဘအမည် မကိုက်ညီမှု၊ မဖြစ်နိုင်သော အသက်ကွာဟချက်နှင့် အိမ်ထောင်စုဖြတ်ကျော် ထပ်နေမှုများကို စစ်ဆေးပါသည်။',
          style: TextStyle(fontSize: 11.5, color: palette.textMuted, height: 1.4),
        ),
        const SizedBox(height: 16),

        if (report == null)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Column(
              children: [
                Icon(Icons.shield_outlined, size: 36, color: palette.textMuted),
                const SizedBox(height: 8),
                Text(
                  'အစီရင်ခံစာ မထုတ်ရသေးပါ',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'ကွဲလွဲချက်များကို ဇယားပေါ်တွင် အဝါ/အနီရောင်ဖြင့် မီးမောင်းထိုးပြရန် စစ်ဆေးမှုကို စတင်ပါ။',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: palette.textMuted, height: 1.35),
                ),
              ],
            ),
          )
        else ...[
          // Risk summary card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.severitySurface(report.severity),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.severityAccent(report.severity).withAlpha(120)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'အန္တရာယ်အဆင့် ရမှတ်: ${report.riskScore} / 100',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: palette.severityAccent(report.severity),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: palette.severityAccent(report.severity),
                        borderRadius: BorderRadius.circular(999),
                      ),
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
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: report.riskScore / 100.0,
                    minHeight: 8,
                    backgroundColor: palette.isDark ? const Color(0x550F172A) : Colors.white.withAlpha(180),
                    color: palette.severityAccent(report.severity),
                  ),
                ),
                if (report.summary != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    report.summary!,
                    style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AiStatusBadge(status: report.aiStatus, compact: true),
                    Text(
                      'စစ်ဆေးပြီး မှတ်တမ်း ${report.checkedNodeCount} ခု',
                      style: TextStyle(fontSize: 11, color: palette.textSecondary, height: 1.3),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (report.findings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'ဆက်စပ်နေသော အိမ်ထောင်စုမှတ်တမ်းအားလုံး စည်းမျဉ်းစစ်ဆေးမှု အောင်မြင်ပါသည်။',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            for (final finding in report.findings)
              _FindingCard(
                finding: finding,
                findNodeById: controller.findNodeById,
                onSelectNode: (id) => controller.selectNodeById(id, center: true),
              ),
        ],
      ],
    );
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({
    required this.finding,
    required this.findNodeById,
    required this.onSelectNode,
  });

  final CrossCheckFinding finding;
  final MemberNode? Function(int?) findNodeById;
  final ValueChanged<int> onSelectNode;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final accent = palette.severityAccent(finding.severity);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.surfaceMuted : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withAlpha(110), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  finding.severity.label,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  finding.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            finding.description,
            style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.35),
          ),
          if (finding.expectedValue != null || finding.actualValue != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (finding.expectedValue != null)
                  _MiniChip(
                    label: 'မျှော်မှန်းတန်ဖိုး: ${finding.expectedValue}',
                    bg: palette.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
                    fg: palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                  ),
                if (finding.actualValue != null)
                  _MiniChip(
                    label: 'တွေ့ရှိတန်ဖိုး: ${finding.actualValue}',
                    bg: palette.severitySurface(finding.severity),
                    fg: accent,
                  ),
              ],
            ),
          ],
          if (finding.recommendation != null) ...[
            const SizedBox(height: 6),
            Text(
              'အကြံပြုချက်: ${finding.recommendation}',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: palette.textMuted,
              ),
            ),
          ],
          if (finding.affectedNodeIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final id in finding.affectedNodeIds)
                  ActionChip(
                    avatar: const Icon(Icons.person_search_outlined, size: 14),
                    label: Text(
                      findNodeById(id)?.fullNameEn ?? 'နိုင်ငံသား #$id',
                      style: const TextStyle(fontSize: 11),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onSelectNode(id),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AiStatusTab extends StatelessWidget {
  const _AiStatusTab();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final sys = controller.systemStatus;
    final parsed = controller.lastParsedIntent;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _SectionHeader(title: 'လက်ရှိ AI အင်ဂျင်', icon: Icons.memory_rounded),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: AiStatusBadge(status: controller.aiStatus),
        ),
        const SizedBox(height: 12),
        _FieldRow(label: 'Backend API လိပ်စာ', value: controller.apiBaseUrl),
        _FieldRow(label: 'သတ်မှတ်ထားသော မုဒ်', value: sys?.aiModeConfigured.toUpperCase() ?? 'မသိရှိ'),
        _FieldRow(
          label: 'FastAPI လိပ်စာ',
          value: (sys?.fastApiBaseUrl.isNotEmpty ?? false) ? sys!.fastApiBaseUrl : 'http://localhost:8000',
        ),
        _FieldRow(label: 'အိမ်ထောင်စု အရေအတွက်', value: '${sys?.householdCount ?? '—'}'),
        _FieldRow(label: 'နိုင်ငံသား အရေအတွက်', value: '${sys?.memberCount ?? '—'}'),

        if (parsed != null) ...[
          const SizedBox(height: 18),
          const _SectionHeader(title: 'နောက်ဆုံး AI ခွဲခြမ်းစိတ်ဖြာမှု', icon: Icons.psychology_outlined),
          _FieldRow(label: 'ရရှိသော အမှတ်စဉ်', value: parsed.serialNumber),
          _FieldRow(label: 'ရရှိသော မှတ်ပုံတင်', value: parsed.nrcNumber),
          _FieldRow(label: 'ရရှိသော UID', value: parsed.uidNumber),
          _FieldRow(label: 'အဆင့် / မြင်ကွင်းမုဒ်', value: '${parsed.degree}° / ${parsed.viewMode.label}'),
          _FieldRow(label: 'ယုံကြည်ရမှု', value: '${(parsed.confidence * 100).round()}%'),
          _FieldRow(label: 'ရှင်းလင်းချက်', value: parsed.explanation),
        ],

        const SizedBox(height: 18),
        const _SectionHeader(title: 'စနစ်ချိတ်ဆက်မှု မှတ်စု', icon: Icons.integration_instructions_outlined),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: MyanPassPalette.of(context).surfaceMuted,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: MyanPassPalette.of(context).borderSubtle),
          ),
          child: Text(
            'ဤ Flutter စနစ်သည် Spring Boot (/api/v1/*) နှင့်သာ တိုက်ရိုက်ချိတ်ဆက်ထားပါသည်။\n\n'
            'Python FastAPI + ဒေသတွင်း LLM စနစ်ကို ချိတ်ဆက်ရန်-\n'
            '၁။ POST /api/ai/query နှင့် POST /ai/v1/cross-check endpoint များကို ချိတ်ဆက်ပါ။\n'
            '၂။ APP_AI_MODE=http ဖြင့် Spring Boot ကို စတင်ပါ။\n'
            '၃။ FastAPI ချိတ်ဆက်မှု ပြတ်တောက်ပါက စည်းမျဉ်းအခြေခံ အရန်စနစ်သို့ အလိုအလျောက် ပြောင်းလဲလုပ်ဆောင်ပါမည်။',
            style: TextStyle(fontSize: 12, height: 1.5, color: MyanPassPalette.of(context).textSecondary),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: palette.accent),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: palette.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final display = (value == null || value!.trim().isEmpty) ? '—' : value!.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: palette.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              display,
              style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyableFieldRow extends StatelessWidget {
  const _CopyableFieldRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final canCopy = value != '—' && !value.startsWith('မရှိသေး') && !value.startsWith('မသတ်မှတ်');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: palette.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          if (canCopy)
            IconButton(
              tooltip: '$label ကူးယူမည်',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: Icon(Icons.copy_rounded, size: 15, color: palette.textMuted),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$label ကူးယူပြီးပါပြီ: $value'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _LinkedMemberRow extends StatelessWidget {
  const _LinkedMemberRow({
    required this.label,
    required this.rawName,
    required this.linkedMember,
    required this.onJump,
    this.trailingAction,
  });

  final String label;
  final String? rawName;
  final MemberNode? linkedMember;
  final ValueChanged<int> onJump;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: palette.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (rawName != null && rawName!.isNotEmpty)
                  Text(rawName!, style: TextStyle(fontSize: 12.5, color: palette.textPrimary)),
                if (linkedMember != null)
                  ActionChip(
                    avatar: const Icon(Icons.link_rounded, size: 14),
                    label: Text(
                      '${linkedMember!.fullNameEn} (${linkedMember!.serialNumber ?? ''})',
                      style: const TextStyle(fontSize: 11),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onJump(linkedMember!.id),
                  )
                else if (rawName == null || rawName!.isEmpty)
                  Text('—', style: TextStyle(fontSize: 12.5, color: palette.textMuted)),
                if (trailingAction != null) trailingAction!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.member});

  final MemberNode member;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final history = controller.selectedNodeHistory?.memberId == member.id
        ? controller.selectedNodeHistory
        : null;
    final totalCount = (history?.previousHouseholds.length ?? 0) + (history?.formerSpouses.length ?? 0);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      iconColor: palette.textSecondary,
      collapsedIconColor: palette.textMuted,
      leading: Icon(Icons.history_rounded, size: 18, color: palette.textMuted),
      title: Row(
        children: [
          Text(
            'မှတ်တမ်းဟောင်း',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: palette.textSecondary,
            ),
          ),
          if (totalCount > 0) ...[
            const SizedBox(width: 6),
            _MiniChip(label: '$totalCount'),
          ],
        ],
      ),
      children: [
        if (controller.isLoadingHistory && history == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (history == null || history.isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'ယခင်အိမ်ထောင်စု သို့မဟုတ် အိမ်ထောင်ဖက်ဟောင်း မှတ်တမ်း မရှိပါ။',
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              ),
            ),
          )
        else ...[
          if (history.previousHouseholds.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: Text(
                  'ယခင် အိမ်ထောင်စုများ',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: palette.textSecondary),
                ),
              ),
            ),
            for (final hh in history.previousHouseholds)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => controller.showHouseholdOnCanvas(hh.householdId, hh.serialNumber),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.surfaceMuted,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.home_outlined, size: 16, color: palette.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${hh.serialNumber ?? 'HH#${hh.householdId}'}${hh.township != null ? ' · ${hh.township}' : ''}',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.textPrimary),
                            ),
                            Text(
                              [
                                'တော်စပ်ပုံ: ${hh.relationshipToHead}',
                                if (hh.endDate != null) 'ပြီးဆုံးရက် ${hh.endDate}',
                                if (hh.reason != null && hh.reason!.isNotEmpty) hh.reason!,
                              ].join(' · '),
                              style: TextStyle(fontSize: 11, color: palette.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.open_in_new_rounded, size: 14, color: palette.accent),
                    ],
                  ),
                ),
              ),
          ],
          if (history.formerSpouses.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 6),
                child: Text(
                  'အိမ်ထောင်ဖက်ဟောင်းများ',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: palette.textSecondary),
                ),
              ),
            ),
            for (final sp in history.formerSpouses)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.pillDivorcedBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.pillDivorcedBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.heart_broken_outlined, size: 16, color: palette.pillDivorcedFg),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sp.fullNameEn,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.textPrimary),
                          ),
                          Text(
                            [
                              if (sp.nrcNumber != null && sp.nrcNumber!.isNotEmpty) sp.nrcNumber!,
                              if (sp.endDate != null) 'ပြီးဆုံးရက် ${sp.endDate}',
                              if (sp.note != null && sp.note!.isNotEmpty) sp.note!,
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _MiniChip(
                      label: sp.status == 'WIDOWED' ? 'မုဆိုးဖို/မုဆိုးမ' : 'ကွာရှင်းပြီး',
                      bg: palette.historyChipSelectedBg,
                      fg: palette.historyChipSelectedFg,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final RecordStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == RecordStatus.active) {
      return const SizedBox.shrink();
    }
    final isDark = MyanPassPalette.of(context).isDark;
    final (bg, fg) = switch (status) {
      RecordStatus.active => (Colors.transparent, Colors.transparent),
      RecordStatus.movedOut => isDark
          ? (const Color(0xFF334155), const Color(0xFFE2E8F0))
          : (const Color(0xFFE2E8F0), const Color(0xFF334155)),
      RecordStatus.deceased => isDark
          ? (const Color(0xFF4C1D24), const Color(0xFFFCA5A5))
          : (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: fg, height: 1.3),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    this.bg,
    this.fg,
  });

  final String label;
  final Color? bg;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg ?? palette.textSecondary,
        ),
      ),
    );
  }
}
