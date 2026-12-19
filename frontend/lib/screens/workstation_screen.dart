import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/workstation_controller.dart';
import '../widgets/ai_status_badge.dart';
import '../widgets/family_tree_canvas.dart';
import '../widgets/inspector_panel.dart';
import '../widgets/top_toolbar.dart';

class WorkstationScreen extends StatelessWidget {
  const WorkstationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const TopToolbar(),
            if (controller.errorMessage != null)
              MaterialBanner(
                backgroundColor: const Color(0xFFFEF2F2),
                leading: const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
                content: Text(
                  controller.errorMessage!,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF991B1B)),
                ),
                actions: [
                  TextButton(
                    onPressed: controller.clearError,
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            if (controller.isAiBannerVisible && controller.aiBannerText != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF2FF),
                  border: Border(bottom: BorderSide(color: Color(0xFFC7D2FE))),
                ),
                child: Row(
                  children: [
                    AiStatusBadge(status: controller.aiStatus, compact: true),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        controller.aiBannerText!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF312E81),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss AI banner',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF4338CA)),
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
                              ? const Row(
                                  children: [
                                    VerticalDivider(width: 1, thickness: 1),
                                    SizedBox(width: 390, child: InspectorPanel()),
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
                        const Divider(height: 1, thickness: 1),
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
