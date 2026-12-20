import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import '../widgets/ai_status_badge.dart';
import '../widgets/family_tree_canvas.dart';
import '../widgets/inspector_panel.dart';
import '../widgets/top_toolbar.dart';

class WorkstationScreen extends StatelessWidget {
  const WorkstationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    return Scaffold(
      backgroundColor: palette.canvasBg,
      body: SafeArea(
        child: Column(
          children: [
            const TopToolbar(),
            if (controller.errorMessage != null)
              MaterialBanner(
                backgroundColor: palette.errorBg,
                leading: Icon(Icons.error_outline_rounded, color: palette.errorFg),
                content: Text(
                  controller.errorMessage!,
                  style: TextStyle(fontSize: 12.5, color: palette.errorFg),
                ),
                actions: [
                  TextButton(
                    onPressed: controller.clearError,
                    child: const Text('ပိတ်မည်'),
                  ),
                ],
              ),
            if (controller.isAiBannerVisible && controller.aiBannerText != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 900;
                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Expanded(child: FamilyTreeCanvas()),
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
                      const Expanded(child: FamilyTreeCanvas()),
                      if (controller.isDrawerOpen) ...[
                        Divider(height: 1, thickness: 1, color: palette.border),
                        const SizedBox(height: 320, child: InspectorPanel()),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
