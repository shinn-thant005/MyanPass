import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import 'ai_status_badge.dart';
import 'entity_forms.dart';
import 'tree_layout.dart';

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
    final findingBadgeCount = controller.crossCheckReport?.findings.length ?? 0;

    if (_tabController.index != controller.activeDrawerTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabController.index != controller.activeDrawerTab) {
          _tabController.animateTo(controller.activeDrawerTab);
        }
      });
    }

    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 6, top: 6),
            child: Row(
              children: [
                Text(
                  controller.selectedHousehold != null && controller.selectedNode == null
                      ? 'HOUSEHOLD'
                      : 'INSPECTOR',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: Color(0xFF64748B),
                  ),
                ),
                const Spacer(),
                if (controller.selectedNode != null) ...[
                  IconButton(
                    tooltip: 'Link to another person',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.link_rounded, size: 18, color: Color(0xFF0F766E)),
                    onPressed: () => showManualLinkPickerDialog(context, source: controller.selectedNode!),
                  ),
                  IconButton(
                    tooltip: 'Edit Form 66/6 record',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 17, color: Color(0xFF0F4C5C)),
                    onPressed: () => showPersonFormDialog(context, editing: controller.selectedNode!),
                  ),
                ] else if (controller.selectedHousehold != null)
                  IconButton(
                    tooltip: 'Edit household header',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 17, color: Color(0xFF0F4C5C)),
                    onPressed: () => showHouseholdFormDialog(context, editing: controller.selectedHousehold!),
                  ),
                IconButton(
                  tooltip: 'Collapse Inspector',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF64748B)),
                  onPressed: () => controller.setDrawerOpen(false),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            tabs: [
              const Tab(text: 'Form 66/6'),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Cross-Check'),
                    if (findingBadgeCount > 0) ...[
                      const SizedBox(width: 5),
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
              const Tab(text: 'AI Status'),
            ],
          ),
          const Divider(height: 1),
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
    final node = controller.selectedNode;
    final selectedHh = controller.selectedHousehold;

    if (node == null && selectedHh != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              children: [
                const Icon(Icons.home_work_outlined, size: 24, color: Color(0xFF0F4C5C)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedHh.serialNumber ?? 'HH#${selectedHh.id}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                      Text(
                        selectedHh.township ?? selectedHh.stateDivision ?? 'Form 66/6 Household',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => showHouseholdFormDialog(context, editing: selectedHh),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader(title: 'Household Header (Form 66/6)', icon: Icons.fact_check_outlined),
          _CopyableFieldRow(label: 'Serial Number', value: selectedHh.serialNumber ?? 'Legacy / Unassigned'),
          _FieldRow(label: 'Tha Ka Sa Block', value: selectedHh.thaKaSaBlock),
          _FieldRow(label: 'La Wa Sheet No.', value: selectedHh.laWaSheetNo),
          _FieldRow(label: 'Date of Entry', value: selectedHh.dateOfEntry),
          _FieldRow(label: 'Address', value: selectedHh.formattedAddress),
          _FieldRow(label: 'Police Station', value: selectedHh.policeStation),
          _FieldRow(
            label: 'Reported Headcount',
            value: 'Male: ${selectedHh.totalMaleReported ?? '—'}  |  Female: ${selectedHh.totalFemaleReported ?? '—'}',
          ),
          _FieldRow(label: 'Last Inspected', value: selectedHh.lastInspectedDate),
        ],
      );
    }

    if (node == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Click any citizen card or household frame header to inspect and edit Form 66/6 details.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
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
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: flaggedSeverity != null
                  ? severityAccent(flaggedSeverity)
                  : const Color(0xFFE2E8F0),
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
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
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
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _MiniChip(label: 'Sr. #${node.srNo}'),
                  _MiniChip(label: node.relationshipToHead),
                  _MiniChip(label: 'Degree ${node.degree}°'),
                  if (flaggedSeverity != null)
                    _MiniChip(
                      label: 'FLAGGED: ${flaggedSeverity.label}',
                      bg: severitySurface(flaggedSeverity),
                      fg: severityAccent(flaggedSeverity),
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'NRC & e-ID Identifiers', icon: Icons.badge_outlined),
        _CopyableFieldRow(label: 'NRC Number', value: node.nrcNumber ?? 'None (Minor / Unissued)'),
        _FieldRow(label: 'NRC Township Code', value: node.nrcTownshipCode),
        _FieldRow(label: 'NRC Symbol', value: node.nrcSymbol),
        _FieldRow(label: 'NRC Serial', value: node.nrcSerial),
        _CopyableFieldRow(label: 'e-ID UID', value: node.uidNumber ?? '—'),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'Form 66/6 Citizen Fields', icon: Icons.fact_check_outlined),
        _FieldRow(label: 'Alternate Names (@)', value: node.aliases),
        _FieldRow(label: 'Date of Birth (D/M/Y)', value: node.formattedDobParts),
        _FieldRow(label: 'Normalized Date', value: node.dateOfBirth),
        _FieldRow(label: 'Sex', value: node.sex == 'M' ? 'Male (M)' : 'Female (F)'),
        _FieldRow(label: 'Occupation', value: node.occupation),
        _FieldRow(label: 'Race', value: node.race),
        _FieldRow(label: 'Nationality', value: node.nationality),
        _FieldRow(label: 'Religion', value: node.religion),
        _FieldRow(label: 'Current City', value: node.currentCity),
        _FieldRow(label: 'Origin City', value: node.originCity),
        _FieldRow(label: 'Remark', value: node.remark),

        const SizedBox(height: 16),
        const _SectionHeader(title: 'Lineage Links', icon: Icons.family_restroom_outlined),
        _LinkedMemberRow(
          label: 'Father (Raw Form 66/6)',
          rawName: node.fatherNameRaw,
          linkedMember: controller.findNodeById(node.fatherId),
          onJump: (id) => controller.selectNodeById(id, center: true),
        ),
        _LinkedMemberRow(
          label: 'Mother (e-ID Extension)',
          rawName: node.motherNameRaw,
          linkedMember: controller.findNodeById(node.motherId),
          onJump: (id) => controller.selectNodeById(id, center: true),
        ),
        _LinkedMemberRow(
          label: 'Spouse',
          rawName: null,
          linkedMember: controller.findNodeById(node.spouseId),
          onJump: (id) => controller.selectNodeById(id, center: true),
        ),

        if (hh != null) ...[
          const SizedBox(height: 16),
          const _SectionHeader(title: 'Household Header (Form 66/6)', icon: Icons.home_work_outlined),
          _CopyableFieldRow(label: 'Serial Number', value: hh.serialNumber ?? 'Legacy / Unassigned'),
          _FieldRow(label: 'Tha Ka Sa Block', value: hh.thaKaSaBlock),
          _FieldRow(label: 'La Wa Sheet No.', value: hh.laWaSheetNo),
          _FieldRow(label: 'Date of Entry', value: hh.dateOfEntry),
          _FieldRow(label: 'Address', value: hh.formattedAddress),
          _FieldRow(label: 'Police Station', value: hh.policeStation),
          _FieldRow(
            label: 'Reported Headcount',
            value: 'Male: ${hh.totalMaleReported ?? '—'}  |  Female: ${hh.totalFemaleReported ?? '—'}',
          ),
          _FieldRow(label: 'Last Inspected', value: hh.lastInspectedDate),
        ],
      ],
    );
  }
}

class _CrossCheckTab extends StatelessWidget {
  const _CrossCheckTab();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final report = controller.crossCheckReport;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: controller.isRunningCrossCheck ? null : () => controller.runCrossCheck(),
          icon: controller.isRunningCrossCheck
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.verified_user_outlined, size: 18),
          label: Text(
            controller.isRunningCrossCheck
                ? 'Running Verification...'
                : 'Run Cross-Check Report',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Checks 1–2° linked households for honorific drift (U vs Maung), conflicting parent names, impossible parent-child age gaps, and cross-household duplicates.',
          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 16),

        if (report == null)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              children: [
                Icon(Icons.shield_outlined, size: 36, color: Color(0xFF94A3B8)),
                SizedBox(height: 8),
                Text(
                  'No report generated yet',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
                SizedBox(height: 4),
                Text(
                  'Run verification to highlight anomalies on the tree in yellow/red.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          )
        else ...[
          // Risk summary card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: severitySurface(report.severity),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: severityAccent(report.severity).withAlpha(120)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'RISK SCORE: ${report.riskScore} / 100',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: severityAccent(report.severity),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: severityAccent(report.severity),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        report.severity.label,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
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
                    backgroundColor: Colors.white.withAlpha(180),
                    color: severityAccent(report.severity),
                  ),
                ),
                if (report.summary != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    report.summary!,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    AiStatusBadge(status: report.aiStatus, compact: true),
                    const Spacer(),
                    Text(
                      '${report.checkedNodeCount} records checked',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (report.findings.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'All linked household records passed rule-based checks.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF065F46), fontWeight: FontWeight.w600),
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
    final accent = severityAccent(finding.severity);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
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
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  finding.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            finding.description,
            style: const TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.35),
          ),
          if (finding.expectedValue != null || finding.actualValue != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (finding.expectedValue != null)
                  _MiniChip(
                    label: 'Expected: ${finding.expectedValue}',
                    bg: const Color(0xFFECFDF5),
                    fg: const Color(0xFF065F46),
                  ),
                if (finding.actualValue != null)
                  _MiniChip(
                    label: 'Found: ${finding.actualValue}',
                    bg: severitySurface(finding.severity),
                    fg: accent,
                  ),
              ],
            ),
          ],
          if (finding.recommendation != null) ...[
            const SizedBox(height: 6),
            Text(
              'Recommendation: ${finding.recommendation}',
              style: const TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: Color(0xFF475569),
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
                      findNodeById(id)?.fullNameEn ?? 'Citizen #$id',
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
        const _SectionHeader(title: 'Active AI Engine', icon: Icons.memory_rounded),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: AiStatusBadge(status: controller.aiStatus),
        ),
        const SizedBox(height: 12),
        _FieldRow(label: 'Backend API URL', value: controller.apiBaseUrl),
        _FieldRow(label: 'Configured Mode', value: sys?.aiModeConfigured.toUpperCase() ?? 'UNKNOWN'),
        _FieldRow(
          label: 'FastAPI Target URL',
          value: (sys?.fastApiBaseUrl.isNotEmpty ?? false) ? sys!.fastApiBaseUrl : 'http://localhost:8000',
        ),
        _FieldRow(label: 'Seeded Households', value: '${sys?.householdCount ?? '—'}'),
        _FieldRow(label: 'Seeded Citizens', value: '${sys?.memberCount ?? '—'}'),

        if (parsed != null) ...[
          const SizedBox(height: 18),
          const _SectionHeader(title: 'Last NL Query Parse', icon: Icons.psychology_outlined),
          _FieldRow(label: 'Extracted Serial', value: parsed.serialNumber),
          _FieldRow(label: 'Extracted NRC', value: parsed.nrcNumber),
          _FieldRow(label: 'Extracted UID', value: parsed.uidNumber),
          _FieldRow(label: 'Degree / ViewMode', value: '${parsed.degree}° / ${parsed.viewMode.wireValue}'),
          _FieldRow(label: 'Confidence', value: '${(parsed.confidence * 100).round()}%'),
          _FieldRow(label: 'Explanation', value: parsed.explanation),
        ],

        const SizedBox(height: 18),
        const _SectionHeader(title: 'Plug-in Architecture Notes', icon: Icons.integration_instructions_outlined),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: const Text(
            'This Flutter client talks ONLY to Spring Boot (/api/v1/*).\n\n'
            'To connect the upcoming Python FastAPI + local LLM microservice later:\n'
            '1. Implement POST /ai/v1/parse-intent and POST /ai/v1/cross-check matching contracts/ai-contract.json.\n'
            '2. Start Spring Boot with APP_AI_MODE=http (no Flutter or domain refactoring needed).\n'
            '3. If FastAPI goes offline or exceeds 5s timeout, Spring Boot automatically falls back to MockRuleBasedAiClient and emits aiStatus=DEGRADED.',
            style: TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF334155)),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF0F4C5C)),
          const SizedBox(width: 6),
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: Color(0xFF0F4C5C),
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
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              display,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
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
    final canCopy = value != '—' && !value.startsWith('None') && !value.startsWith('Legacy');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          if (canCopy)
            IconButton(
              tooltip: 'Copy $label',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(Icons.copy_rounded, size: 15, color: Color(0xFF64748B)),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Copied $label: $value'),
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
  });

  final String label;
  final String? rawName;
  final MemberNode? linkedMember;
  final ValueChanged<int> onJump;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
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
                  Text(rawName!, style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A))),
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
                  const Text('—', style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final RecordStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      RecordStatus.active => (const Color(0xFFECFDF5), const Color(0xFF065F46)),
      RecordStatus.movedOut => (const Color(0xFFE2E8F0), const Color(0xFF334155)),
      RecordStatus.deceased => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status.label.toUpperCase(),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    this.bg = const Color(0xFFE2E8F0),
    this.fg = const Color(0xFF334155),
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
