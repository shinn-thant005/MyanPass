import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import 'ai_status_badge.dart';
import 'entity_forms.dart';

class TopToolbar extends StatefulWidget {
  const TopToolbar({super.key});

  @override
  State<TopToolbar> createState() => _TopToolbarState();
}

class _TopToolbarState extends State<TopToolbar> {
  final TextEditingController _structuredController = TextEditingController();
  final TextEditingController _aiPromptController = TextEditingController();
  bool _aiBarExpanded = false;

  @override
  void dispose() {
    _structuredController.dispose();
    _aiPromptController.dispose();
    super.dispose();
  }

  void _runStructured(WorkstationController controller) {
    controller.searchStructured(_structuredController.text);
  }

  void _runAi(WorkstationController controller) {
    controller.runNaturalLanguageQuery(_aiPromptController.text);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final isDark = palette.isDark;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              // Minimal brand mark
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F4C5C),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.account_tree_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'MyanPass',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),

              // 1. Structured Lookup (NRC | Household Serial) + single input + Search
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                padding: const EdgeInsets.only(left: 10, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownButton<LookupType>(
                        value: controller.lookupType,
                        dropdownColor: palette.surface,
                        isDense: true,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                        items: [
                          for (final type in LookupType.values)
                            DropdownMenuItem<LookupType>(
                              value: type,
                              child: Text(type.label),
                            ),
                        ],
                        onChanged: (next) {
                          if (next != null) controller.setLookupType(next);
                        },
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: palette.border,
                    ),
                    SizedBox(
                      width: 215,
                      child: TextField(
                        controller: _structuredController,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _runStructured(controller),
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: controller.lookupType.hint,
                          hintStyle: TextStyle(fontSize: 12, color: palette.textMuted),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    if (_structuredController.text.isNotEmpty)
                      IconButton(
                        tooltip: 'စာသား ရှင်းလင်းမည်',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close_rounded, size: 15, color: palette.textMuted),
                        onPressed: () => setState(() => _structuredController.clear()),
                      ),
                    const SizedBox(width: 2),
                    FilledButton(
                      onPressed: controller.isLoadingGraph ? null : () => _runStructured(controller),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                      ),
                      child: const Text('ရှာဖွေရန်', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),

              // 2. Compact + Add dropdown menu
              PopupMenuButton<String>(
                tooltip: 'နိုင်ငံသား သို့မဟုတ် အိမ်ထောင်စု ထည့်မည်',
                color: palette.surface,
                onSelected: (choice) {
                  if (choice == 'person') {
                    showPersonFormDialog(context);
                  } else if (choice == 'household') {
                    showHouseholdFormDialog(context);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'person',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_add_alt_1_outlined, size: 18, color: palette.accent),
                      title: Text('နိုင်ငံသားအသစ်', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary)),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'household',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_home_work_outlined, size: 18, color: palette.accent),
                      title: Text('အိမ်ထောင်စုအသစ်', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.textPrimary)),
                    ),
                  ),
                ],
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F4C5C),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 16, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'ထည့်မည်',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Separate "Ask AI..." toggle pill
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() => _aiBarExpanded = !_aiBarExpanded),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _aiBarExpanded ? palette.aiBannerBg : palette.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _aiBarExpanded ? palette.aiBannerBorder : palette.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: _aiBarExpanded ? palette.aiBannerFg : palette.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'AI မေးရန်...',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _aiBarExpanded ? palette.aiBannerFg : palette.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _aiBarExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 16,
                        color: _aiBarExpanded ? palette.aiBannerFg : palette.textMuted,
                      ),
                    ],
                  ),
                ),
              ),

              // View mode dropdown
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ViewMode>(
                    value: controller.viewMode,
                    dropdownColor: palette.surface,
                    isDense: true,
                    icon: Icon(Icons.unfold_more_rounded, size: 16, color: palette.textMuted),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                    items: [
                      for (final mode in ViewMode.values)
                        DropdownMenuItem<ViewMode>(
                          value: mode,
                          child: Text(mode.label),
                        ),
                    ],
                    onChanged: (next) {
                      if (next != null) controller.setViewMode(next);
                    },
                  ),
                ),
              ),

              // Layout toggle (Genogram default | Cards)
              SegmentedButton<CanvasDisplayMode>(
                segments: [
                  for (final m in CanvasDisplayMode.values)
                    ButtonSegment<CanvasDisplayMode>(value: m, label: Text(m.label)),
                ],
                selected: {controller.displayMode},
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                  textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) controller.setDisplayMode(sel.first);
                },
              ),

              // Show History toggle chip (default OFF)
              FilterChip(
                label: Text(
                  'မှတ်တမ်းဟောင်း ပြမည်',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: controller.showHistory ? palette.historyChipSelectedFg : palette.textPrimary,
                  ),
                ),
                avatar: Icon(
                  Icons.history_rounded,
                  size: 15,
                  color: controller.showHistory ? palette.historyChipSelectedFg : palette.textMuted,
                ),
                selected: controller.showHistory,
                visualDensity: VisualDensity.compact,
                backgroundColor: palette.surface,
                selectedColor: palette.historyChipSelectedBg,
                side: BorderSide(color: controller.showHistory ? palette.pillDivorcedBorder : palette.border),
                onSelected: (value) => controller.toggleShowHistory(value),
              ),

              IconButton(
                tooltip: controller.displayMode == CanvasDisplayMode.genogram ? 'အစီအစဉ်တကျ ညှိမည်' : 'အပြင်အဆင် ပြန်လည်စီမည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.auto_fix_high_outlined, size: 19, color: palette.textSecondary),
                onPressed: controller.hasNodes ? controller.resetLayout : null,
              ),
              IconButton(
                tooltip: 'ဇယား ရှင်းလင်းမည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.layers_clear_outlined, size: 19, color: palette.textSecondary),
                onPressed: controller.hasNodes ? controller.clearCanvas : null,
              ),
              IconButton(
                tooltip: controller.isDrawerOpen ? 'အသေးစိတ်အကွက် ပိတ်မည်' : 'အသေးစိတ်အကွက် ဖွင့်မည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  controller.isDrawerOpen ? Icons.view_sidebar_rounded : Icons.view_sidebar_outlined,
                  size: 19,
                  color: controller.isDrawerOpen ? palette.accent : palette.textSecondary,
                ),
                onPressed: () => controller.setDrawerOpen(!controller.isDrawerOpen),
              ),

              // Light / Dark theme toggle
              IconButton(
                tooltip: isDark ? 'အလင်းရောင်မုဒ်သို့ ပြောင်းမည်' : 'အမှောင်မုဒ်သို့ ပြောင်းမည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 19,
                  color: isDark ? const Color(0xFFFBBF24) : palette.textSecondary,
                ),
                onPressed: controller.toggleTheme,
              ),

              AiStatusBadge(status: controller.aiStatus, compact: true),
            ],
          ),

          // Collapsible Natural Language Prompt Bar (strictly routes to POST /api/v1/query/nl)
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: _aiBarExpanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.aiBannerBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.aiBannerBorder),
                      ),
                      padding: const EdgeInsets.only(left: 12, right: 5),
                      child: Row(
                        children: [
                          Icon(Icons.psychology_outlined, size: 18, color: palette.aiBannerFg),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _aiPromptController,
                              onSubmitted: (_) => _runAi(controller),
                              style: TextStyle(fontSize: 13, color: palette.textPrimary),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hintText:
                                    'မြန်မာ သို့မဟုတ် အင်္ဂလိပ်ဘာသာဖြင့် AI မေးမြန်းပါ (ဥပမာ - "Show profession hierarchy for HH-101")',
                                hintStyle: TextStyle(fontSize: 12, color: palette.aiBannerFg.withAlpha(185)),
                                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: () {
                              _aiPromptController.text = 'Show profession hierarchy for HH-101';
                              _runAi(controller);
                            },
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: palette.aiBannerFg,
                            ),
                            child: const Text('ဥပမာ', style: TextStyle(fontSize: 11.5)),
                          ),
                          const SizedBox(width: 4),
                          FilledButton(
                            onPressed: controller.isLoadingGraph ? null : () => _runAi(controller),
                            style: FilledButton.styleFrom(
                              backgroundColor: isDark ? const Color(0xFF4F46E5) : const Color(0xFF3730A3),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 30),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                            ),
                            child: const Text('မေးမည်', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
