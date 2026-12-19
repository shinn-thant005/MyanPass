import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../state/workstation_controller.dart';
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
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant.withAlpha(180))),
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
                  const Text(
                    'MyanPass',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),

              // 1. Structured Lookup (NRC | Household Serial) + single input + Search
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                padding: const EdgeInsets.only(left: 10, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownButton<LookupType>(
                        value: controller.lookupType,
                        isDense: true,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F4C5C),
                        ),
                        items: [
                          for (final type in LookupType.values)
                            DropdownMenuItem<LookupType>(
                              value: type,
                              child: Text(type.label),
                            ),
                        ],
                        onChanged: (next) {
                          if (next != null) {
                            controller.setLookupType(next);
                          }
                        },
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: const Color(0xFFCBD5E1),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _structuredController,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _runStructured(controller),
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: controller.lookupType.hint,
                          hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    if (_structuredController.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear input',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 15, color: Color(0xFF94A3B8)),
                        onPressed: () {
                          setState(() => _structuredController.clear());
                        },
                      ),
                    const SizedBox(width: 2),
                    FilledButton(
                      onPressed: controller.isLoadingGraph ? null : () => _runStructured(controller),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                      ),
                      child: const Text('Search', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),

              // 2. Compact + Add dropdown menu (New Person | New Household)
              PopupMenuButton<String>(
                tooltip: 'Add Person or Household',
                onSelected: (choice) {
                  if (choice == 'person') {
                    showPersonFormDialog(context);
                  } else if (choice == 'household') {
                    showHouseholdFormDialog(context);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem<String>(
                    value: 'person',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_add_alt_1_outlined, size: 18, color: Color(0xFF0F4C5C)),
                      title: Text('New Person', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'household',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_home_work_outlined, size: 18, color: Color(0xFF0F4C5C)),
                      title: Text('New Household', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                        'Add',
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
                    color: _aiBarExpanded ? const Color(0xFFEEF2FF) : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _aiBarExpanded ? const Color(0xFF818CF8) : const Color(0xFFCBD5E1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: _aiBarExpanded ? const Color(0xFF4338CA) : const Color(0xFF475569),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Ask AI...',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _aiBarExpanded ? const Color(0xFF3730A3) : const Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _aiBarExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 16,
                        color: _aiBarExpanded ? const Color(0xFF4338CA) : const Color(0xFF64748B),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Compact utility controls
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ViewMode>(
                    value: controller.viewMode,
                    isDense: true,
                    icon: const Icon(Icons.unfold_more_rounded, size: 16, color: Color(0xFF64748B)),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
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

              IconButton(
                tooltip: 'Reset Layout',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.grid_view_outlined, size: 19, color: Color(0xFF475569)),
                onPressed: controller.hasNodes ? controller.resetLayout : null,
              ),
              IconButton(
                tooltip: 'Clear Canvas',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.layers_clear_outlined, size: 19, color: Color(0xFF475569)),
                onPressed: controller.hasNodes ? controller.clearCanvas : null,
              ),
              IconButton(
                tooltip: controller.isDrawerOpen ? 'Hide Inspector' : 'Show Inspector',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  controller.isDrawerOpen ? Icons.view_sidebar_rounded : Icons.view_sidebar_outlined,
                  size: 19,
                  color: controller.isDrawerOpen ? const Color(0xFF0F4C5C) : const Color(0xFF475569),
                ),
                onPressed: () => controller.setDrawerOpen(!controller.isDrawerOpen),
              ),

              AiStatusBadge(status: controller.aiStatus, compact: true),
            ],
          ),

          // Collapsible sleek Natural Language Retrieval bar (strictly routes to POST /api/v1/query/nl)
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: _aiBarExpanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF).withAlpha(140),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFC7D2FE)),
                      ),
                      padding: const EdgeInsets.only(left: 12, right: 5),
                      child: Row(
                        children: [
                          const Icon(Icons.psychology_outlined, size: 18, color: Color(0xFF4338CA)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _aiPromptController,
                              onSubmitted: (_) => _runAi(controller),
                              style: const TextStyle(fontSize: 13),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText:
                                    'Ask AI in English or Burmese (e.g. "Show profession hierarchy for HH-101")',
                                hintStyle: TextStyle(fontSize: 12, color: Color(0xFF6366F1)),
                                contentPadding: EdgeInsets.symmetric(vertical: 8),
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
                              foregroundColor: const Color(0xFF4338CA),
                            ),
                            child: const Text('Example', style: TextStyle(fontSize: 11.5)),
                          ),
                          const SizedBox(width: 4),
                          FilledButton(
                            onPressed: controller.isLoadingGraph ? null : () => _runAi(controller),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF3730A3),
                              minimumSize: const Size(0, 30),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                            ),
                            child: const Text('Ask', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
