import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../export_household_menu.dart';
import '../family_tree_canvas.dart';
import '../inspector_panel.dart';
import '../unified_registry_search.dart';
import '../view_mode_dropdown.dart';

/// Clean read-only wrapper around [FamilyTreeCanvas] and [InspectorPanel].
class LinkageGraphView extends StatelessWidget {
  const LinkageGraphView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    return ColoredBox(
      color: palette.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clean unified read-only toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: palette.headerBg,
              border: Border(bottom: BorderSide(color: palette.borderSubtle)),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Unified debounced server-side search (Serial / NRC / UID / Name) + degree selector
                UnifiedRegistrySearch(
                  width: 340,
                  height: 36,
                  initialText: controller.activeSerial,
                  degreeOptions: const [1, 2, 3],
                  selectedDegree: controller.selectedDegree,
                  onDegreeChanged: controller.setSelectedDegree,
                  onHouseholdSelected: (hh) => controller.selectHouseholdForGraph(
                    hh.serialNumber,
                    summary: hh,
                  ),
                  onCitizenSelected: controller.selectCitizenForGraph,
                  onSubmitRaw: controller.searchUnified,
                  onCleared: controller.clearSelectedGraphHousehold,
                ),

                // Compact grouped ViewMode dropdown (7 modes)
                ViewModeDropdown(
                  value: controller.viewMode,
                  onChanged: controller.setViewMode,
                ),

                // Single-household export menu (PNG / Landscape A4 PDF / 17-col Form 66/6 Excel)
                const ExportHouseholdMenuButton(),

                PopupMenuButton<String>(
                  tooltip: 'ဇယား ရွေးချယ်မှုများ',
                  color: palette.surface,
                  icon: Icon(Icons.more_horiz_rounded, size: 19, color: palette.textMuted),
                  onSelected: (value) {
                    switch (value) {
                      case 'toggle_display':
                        controller.setDisplayMode(
                          controller.displayMode == CanvasDisplayMode.genogram
                              ? CanvasDisplayMode.cards
                              : CanvasDisplayMode.genogram,
                        );
                        break;
                      case 'toggle_history':
                        controller.toggleShowHistory(!controller.showHistory);
                        break;
                      case 'tidy':
                        controller.resetLayout();
                        break;
                      case 'inspector':
                        controller.setDrawerOpen(!controller.isDrawerOpen);
                        break;
                      case 'clear':
                        controller.clearCanvas();
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      value: 'toggle_display',
                      child: Row(
                        children: [
                          Icon(Icons.view_module_outlined, size: 16, color: palette.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                            controller.displayMode == CanvasDisplayMode.genogram
                                ? 'ကတ်ပုံစံသို့ ပြောင်းမည်'
                                : 'မိသားစုဇယားသို့ ပြောင်းမည်',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'toggle_history',
                      child: Row(
                        children: [
                          Icon(Icons.history_rounded, size: 16, color: palette.textSecondary),
                          const SizedBox(width: 8),
                          Text(
                            controller.showHistory ? 'ယခင်မှတ်တမ်းမျဉ်းများ ဝှက်မည်' : 'ယခင်မှတ်တမ်းများပြမည်',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'tidy',
                      enabled: controller.hasNodes,
                      child: const Text('ဇယားအလိုအလျောက်စီမည်', style: TextStyle(fontSize: 13)),
                    ),
                    PopupMenuItem<String>(
                      value: 'inspector',
                      child: Text(
                        controller.isDrawerOpen ? 'အသေးစိတ်အကွက် ပိတ်မည်' : 'အသေးစိတ်အကွက် ဖွင့်မည်',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'clear',
                      enabled: controller.hasNodes,
                      child: const Text('ဇယား ရှင်းလင်းမည်', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (controller.aiFilterSummary != null && controller.aiMatchedNodeIds.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: palette.viewPillBg,
                border: Border(bottom: BorderSide(color: palette.viewPillBorder)),
              ),
              child: Row(
                children: [
                  Icon(Icons.filter_alt_rounded, size: 15, color: palette.accentTeal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.aiFilterSummary!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.viewPillFg,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: controller.clearAiFilter,
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('စစ်ထုတ်မှု ရှင်းလင်းမည်', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),

          if (controller.isAiBannerVisible && controller.aiBannerText != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: palette.aiBannerBg,
                border: Border(bottom: BorderSide(color: palette.aiBannerBorder)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: palette.aiBannerFg),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.aiBannerText!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.aiBannerFg,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'အသိပေးချက် ပိတ်မည်',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 16, color: palette.aiBannerFg),
                    onPressed: controller.dismissAiBanner,
                  ),
                ],
              ),
            ),

          // Existing untouched FamilyTreeCanvas + optional InspectorPanel drawer
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final wrappedCanvas = Stack(
                  children: [
                    const Positioned.fill(child: FamilyTreeCanvas()),
                    // Bottom-left quick canvas action bar above existing zoom/legend controls
                    Positioned(
                      bottom: 62,
                      left: 14,
                      child: Material(
                        elevation: 1.5,
                        color: palette.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: palette.border),
                        ),
                        child: TextButton(
                          onPressed: controller.hasNodes ? controller.focusSelectedOrCenter : null,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: palette.accent,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          child: const Text('ဤနေရာကို အဓိကထားမည်'),
                        ),
                      ),
                    ),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: wrappedCanvas),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.centerRight,
                        child: controller.isDrawerOpen
                            ? Row(
                                children: [
                                  VerticalDivider(width: 1, thickness: 1, color: palette.border),
                                  const SizedBox(width: 390, child: InspectorPanel()),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    Expanded(child: wrappedCanvas),
                    if (controller.isDrawerOpen) ...[
                      Divider(height: 1, thickness: 1, color: palette.border),
                      const SizedBox(height: 300, child: InspectorPanel()),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
