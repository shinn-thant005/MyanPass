import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../ai_status_badge.dart';

/// Clean AI Chat view wired directly to the existing `runNaturalLanguageQuery` flow
/// (no changes to FastAPI / Spring Boot integration).
class AiChatView extends StatefulWidget {
  const AiChatView({super.key});

  @override
  State<AiChatView> createState() => _AiChatViewState();
}

class _AiChatViewState extends State<AiChatView> {
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  static const List<_QuickPrompt> _quickPrompts = [
    _QuickPrompt(
      label: '၁-ဆင့် ဆွေစဉ်မျိုးဆက် စစ်ရန်',
      prompt: '1-degree family tree for HH-101',
    ),
    _QuickPrompt(
      label: 'အလုပ်အကိုင် ဇယားကြည့်ရန်',
      prompt: 'Show profession hierarchy for HH-101',
    ),
    _QuickPrompt(
      label: 'ကွဲလွဲချက် ၂-ဆင့် စစ်ရန်',
      prompt: 'Show 2-degree household tree for HH-102',
    ),
  ];

  @override
  void dispose() {
    _composerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit(WorkstationController controller, String text) async {
    final clean = text.trim();
    if (clean.isEmpty || controller.isLoadingGraph) return;
    _composerController.clear();
    await controller.runNaturalLanguageQuery(clean);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final entries = controller.chatEntries;

    return ColoredBox(
      color: palette.canvasBg,
      child: Column(
        children: [
          Expanded(
            child: entries.isEmpty
                ? _buildEmptyState(controller, palette)
                : _buildThread(controller, palette, entries),
          ),
          // Pinned bottom-center pill composer bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.only(left: 10, right: 8),
                  decoration: BoxDecoration(
                    color: palette.composerBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.border),
                    boxShadow: [
                      BoxShadow(
                        color: palette.isDark ? const Color(0x38000000) : const Color(0x0A0F172A),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'ပုံစံ ၆၆/၆ ပုံရိပ် ပူးတွဲမည် (စကင်ဖတ်ပြီး ထည့်မည်)',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.attach_file_rounded, size: 19, color: palette.textMuted),
                        onPressed: () => controller.setActiveSection(AppSection.scanAdd),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: TextField(
                          controller: _composerController,
                          onSubmitted: (value) => _submit(controller, value),
                          style: TextStyle(fontSize: 14, color: palette.textPrimary),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: 'မေးမြန်းလိုသည်ကို ရိုက်ထည့်ပါ...',
                            hintStyle: TextStyle(fontSize: 13.5, color: palette.textMuted),
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 38,
                        height: 38,
                        child: Material(
                          color: palette.composerSendBg,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: controller.isLoadingGraph
                                ? null
                                : () => _submit(controller, _composerController.text),
                            child: Center(
                              child: controller.isLoadingGraph
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: palette.composerSendFg,
                                      ),
                                    )
                                  : Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 18,
                                      color: palette.composerSendFg,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(WorkstationController controller, MyanPassPalette palette) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ဘာကူညီပေးရမလဲ?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 22),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final item in _quickPrompts)
                  OutlinedButton(
                    onPressed: controller.isLoadingGraph
                        ? null
                        : () => _submit(controller, item.prompt),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: palette.surface,
                      foregroundColor: palette.textSecondary,
                      side: BorderSide(color: palette.border),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                    child: Text(item.label),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThread(
    WorkstationController controller,
    MyanPassPalette palette,
    List<ChatEntry> entries,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            if (entry.isUser) {
              return Align(
                alignment: Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12, left: 64),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    color: palette.sidebarActiveBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Text(
                    entry.text,
                    style: TextStyle(fontSize: 13.5, color: palette.textPrimary, height: 1.4),
                  ),
                ),
              );
            }

            return Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 16, right: 48),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: entry.isError ? palette.errorBg : palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: entry.isError ? palette.errorBorder : palette.borderSubtle,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entry.aiStatus != null) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AiStatusBadge(status: entry.aiStatus!, compact: true),
                          if (entry.viewMode != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: palette.viewPillBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: palette.viewPillBorder),
                              ),
                              child: Text(
                                entry.viewMode!.label,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w700,
                                  color: palette.viewPillFg,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    SelectableText(
                      entry.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: entry.isError ? palette.errorFg : palette.textPrimary,
                      ),
                    ),
                    if (!entry.isError && entry.nodeCount != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'နိုင်ငံသား ${entry.nodeCount} ဦး · ချိတ်ဆက်မှု ${entry.edgeCount ?? 0} ခု',
                            style: TextStyle(fontSize: 11.5, color: palette.textMuted, height: 1.3),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => controller.setActiveSection(AppSection.linkageGraph),
                            icon: const Icon(Icons.account_tree_outlined, size: 15),
                            label: const Text('ဆက်စပ်မှုပြဇယား ဖွင့်မည်', style: TextStyle(fontSize: 12)),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              controller.setActiveSection(AppSection.crossCheck);
                              controller.runCrossCheck(openDrawer: false);
                            },
                            icon: const Icon(Icons.fact_check_outlined, size: 15),
                            label: const Text('တိုက်ဆိုင်စစ်ဆေးမည်', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _QuickPrompt {
  const _QuickPrompt({required this.label, required this.prompt});

  final String label;
  final String prompt;
}
