import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../ai_status_badge.dart';
import '../entity_forms.dart';
import '../family_tree_canvas.dart';
import '../household_search_picker.dart';
import '../inspector_panel.dart';

/// Clean wrapper around the existing [FamilyTreeCanvas] and [InspectorPanel].
/// Visualization internals, custom painters, gestures, and zoom/fit controls
/// remain completely untouched inside `family_tree_canvas.dart`.
class LinkageGraphView extends StatefulWidget {
  const LinkageGraphView({super.key});

  @override
  State<LinkageGraphView> createState() => _LinkageGraphViewState();
}

class _LinkageGraphViewState extends State<LinkageGraphView> {
  final TextEditingController _nrcController = TextEditingController();
  bool _showNrcLookup = false;

  @override
  void dispose() {
    _nrcController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    final activeSerial = controller.activeSerial;
    final pickerLabel = controller.selectedGraphHousehold?.serialNumber == activeSerial &&
            controller.selectedGraphHousehold != null
        ? controller.selectedGraphHousehold!.displayLabel
        : activeSerial;

    return ColoredBox(
      color: palette.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Minimal sub-toolbar matching reference design
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: palette.headerBg,
              border: Border(bottom: BorderSide(color: palette.borderSubtle)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Reusable debounced searchable household picker (scales to thousands of records)
                    HouseholdSearchPicker(
                      selectedLabel: pickerLabel,
                      hintText: 'အိမ်ထောင်စု ရှာဖွေရန် (အမှတ်စဉ်၊ အိမ်ဦးစီး၊ မှတ်ပုံတင်)...',
                      width: 280,
                      onSelected: (hh) => controller.selectHouseholdForGraph(
                        hh.serialNumber,
                        summary: hh,
                      ),
                      onCleared: controller.clearSelectedGraphHousehold,
                    ),

                    // View mode pills: မိသားစု / အလုပ်အကိုင် / မြို့
                    _ModePill(
                      label: 'မိသားစု',
                      selected: controller.viewMode == ViewMode.standard,
                      palette: palette,
                      onTap: () => controller.setViewMode(ViewMode.standard),
                    ),
                    _ModePill(
                      label: 'အလုပ်အကိုင်',
                      selected: controller.viewMode == ViewMode.profession,
                      palette: palette,
                      onTap: () => controller.setViewMode(ViewMode.profession),
                    ),
                    _ModePill(
                      label: 'မြို့',
                      selected: controller.viewMode == ViewMode.city,
                      palette: palette,
                      onTap: () => controller.setViewMode(ViewMode.city),
                    ),

                    // Compact right-side controls keeping existing graph utilities accessible
                    IconButton(
                      tooltip: 'မှတ်ပုံတင်ဖြင့် ရှာဖွေရန်',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: _showNrcLookup ? palette.accent : palette.textMuted,
                      ),
                      onPressed: () => setState(() => _showNrcLookup = !_showNrcLookup),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'ဇယား ရွေးချယ်မှုများ',
                      color: palette.surface,
                      icon: Icon(Icons.more_horiz_rounded, size: 19, color: palette.textMuted),
                      onSelected: (value) {
                        switch (value) {
                          case 'origin_city':
                            controller.setViewMode(ViewMode.originCity);
                            break;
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
                          case 'add_person':
                            showPersonFormDialog(context);
                            break;
                          case 'add_household':
                            showHouseholdFormDialog(context);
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
                          value: 'origin_city',
                          child: Row(
                            children: [
                              Icon(
                                controller.viewMode == ViewMode.originCity
                                    ? Icons.check_rounded
                                    : Icons.location_on_outlined,
                                size: 16,
                                color: palette.accent,
                              ),
                              const SizedBox(width: 8),
                              const Text('ဇာတိမြို့ အမြင်', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'toggle_display',
                          child: Row(
                            children: [
                              Icon(Icons.view_module_outlined, size: 16, color: palette.textSecondary),
                              const SizedBox(width: 8),
                              Text(
                                controller.displayMode == CanvasDisplayMode.genogram
                                    ? 'ကတ်ပုံစံသို့ ပြောင်းမည်'
                                    : 'မျိုးဆက်ပြပုံသို့ ပြောင်းမည်',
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
                                controller.showHistory ? 'မှတ်တမ်းဟောင်း လိုင်းများ ဝှက်မည်' : 'မှတ်တမ်းဟောင်း လိုင်းများ ပြမည်',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem<String>(
                          value: 'tidy',
                          enabled: controller.hasNodes,
                          child: const Text('အစီအစဉ်တကျ ညှိမည် / ပြန်လည်စီမည်', style: TextStyle(fontSize: 13)),
                        ),
                        const PopupMenuItem<String>(
                          value: 'add_person',
                          child: Text('နိုင်ငံသားအသစ်', style: TextStyle(fontSize: 13)),
                        ),
                        const PopupMenuItem<String>(
                          value: 'add_household',
                          child: Text('အိမ်ထောင်စုအသစ်', style: TextStyle(fontSize: 13)),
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
                if (_showNrcLookup) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          controller: _nrcController,
                          style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                          onSubmitted: (val) {
                            controller.setLookupType(LookupType.nrc);
                            controller.searchStructured(val);
                          },
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'မှတ်ပုံတင် ဥပမာ - 12/TaMaNa(N)142856',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: controller.isLoadingGraph
                            ? null
                            : () {
                                controller.setLookupType(LookupType.nrc);
                                controller.searchStructured(_nrcController.text);
                              },
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('ဇယားပေါ် ထည့်မည်', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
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
                  AiStatusBadge(status: controller.aiStatus, compact: true),
                  const SizedBox(width: 10),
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
                    tooltip: 'AI သတင်းစကား ပိတ်မည်',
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: controller.hasNodes ? controller.focusSelectedOrCenter : null,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: palette.accent,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              child: const Text('ဤနေရာကို အဓိကထားမည်'),
                            ),
                            Container(width: 1, height: 18, color: palette.borderSubtle),
                            TextButton(
                              onPressed: (controller.hasNodes && !controller.isRunningCrossCheck)
                                  ? () => controller.runCrossCheck(openDrawer: true)
                                  : null,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: palette.accent,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              child: const Text('တိုက်ဆိုင်စစ်ဆေးမှု'),
                            ),
                          ],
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

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final MyanPassPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? palette.chipActiveBg : palette.surface;
    final fg = selected ? palette.chipActiveFg : palette.textSecondary;
    final border = selected ? palette.chipActiveBg : palette.border;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 15, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
