import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import '../widgets/ai_status_badge.dart';
import '../widgets/views/ai_chat_view.dart';
import '../widgets/views/cross_check_view.dart';
import '../widgets/views/history_view.dart';
import '../widgets/views/linkage_graph_view.dart';
import '../widgets/views/records_view.dart';
import '../widgets/views/scan_add_view.dart';

/// Persistent two-column MyanPass workspace shell:
/// - Gmail-style collapsible left sidebar rail on desktop/web (`>= 900px`), `Drawer` on narrow viewports.
/// - Clean top header bar with hamburger toggle, active section title, compact AI/backend status dot,
///   and Light/Dark mode toggle.
class AppShellScreen extends StatelessWidget {
  const AppShellScreen({super.key});

  static const double _sidebarWidth = 240;
  static const double _collapsedSidebarWidth = 68;
  static const double _headerHeight = 56;
  static const double _sidebarHorizontalPadding = 10;
  static const double _iconSlotWidth = 48;
  static const Duration _sidebarAnimDuration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        final isCollapsed = isWide && controller.isNavCollapsed;

        Widget buildSidebar({required bool collapsed}) {
          return _Sidebar(
            activeSection: controller.activeSection,
            collapsed: collapsed,
            onSelect: (section) {
              controller.setActiveSection(section);
              if (!isWide) {
                Navigator.of(context).maybePop();
              }
            },
          );
        }

        return Scaffold(
          backgroundColor: palette.canvasBg,
          drawer: isWide
              ? null
              : Drawer(
                  width: _sidebarWidth,
                  backgroundColor: palette.sidebarBg,
                  shape: const RoundedRectangleBorder(),
                  child: SafeArea(child: buildSidebar(collapsed: false)),
                ),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  AnimatedContainer(
                    duration: _sidebarAnimDuration,
                    curve: Curves.easeInOut,
                    width: isCollapsed ? _collapsedSidebarWidth : _sidebarWidth,
                    color: palette.sidebarBg,
                    child: ClipRect(
                      child: buildSidebar(collapsed: isCollapsed),
                    ),
                  ),
                if (isWide)
                  VerticalDivider(width: 1, thickness: 1, color: palette.borderSubtle),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TopHeaderBar(
                        height: _headerHeight,
                        isWide: isWide,
                        isNavCollapsed: isCollapsed,
                      ),
                      if (controller.errorMessage != null)
                        MaterialBanner(
                          backgroundColor: palette.errorBg,
                          leading: Icon(Icons.error_outline_rounded, color: palette.errorFg, size: 20),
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
                      Expanded(
                        child: IndexedStack(
                          index: controller.activeSection.index,
                          children: const [
                            AiChatView(),
                            RecordsView(),
                            ScanAddView(),
                            LinkageGraphView(),
                            CrossCheckView(),
                            HistoryView(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.activeSection,
    required this.collapsed,
    required this.onSelect,
  });

  final AppSection activeSection;
  final bool collapsed;
  final ValueChanged<AppSection> onSelect;

  static IconData _iconFor(AppSection section) {
    return switch (section) {
      AppSection.aiChat => Icons.chat_bubble_outline_rounded,
      AppSection.records => Icons.folder_outlined,
      AppSection.scanAdd => Icons.add_box_outlined,
      AppSection.linkageGraph => Icons.account_tree_outlined,
      AppSection.crossCheck => Icons.fact_check_outlined,
      AppSection.history => Icons.history_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    const contentWidth = AppShellScreen._sidebarWidth - (AppShellScreen._sidebarHorizontalPadding * 2);

    final brandRow = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: SizedBox(
        width: contentWidth,
        height: AppShellScreen._headerHeight,
        child: Row(
          children: [
            SizedBox(
              width: AppShellScreen._iconSlotWidth,
              child: Center(
                child: _BrandMark(palette: palette),
              ),
            ),
            Expanded(
              child: IgnorePointer(
                ignoring: collapsed,
                child: ExcludeSemantics(
                  excluding: collapsed,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeInOut,
                    opacity: collapsed ? 0 : 1,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        'MyanPass',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return ColoredBox(
      color: palette.sidebarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppShellScreen._sidebarHorizontalPadding,
            ),
            child: collapsed
                ? Tooltip(
                    message: 'MyanPass',
                    waitDuration: const Duration(milliseconds: 250),
                    child: brandRow,
                  )
                : brandRow,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppShellScreen._sidebarHorizontalPadding,
                6,
                AppShellScreen._sidebarHorizontalPadding,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final section in AppSection.values) ...[
                    _NavTile(
                      icon: _iconFor(section),
                      label: section.title,
                      selected: section == activeSection,
                      collapsed: collapsed,
                      contentWidth: contentWidth,
                      palette: palette,
                      onTap: () => onSelect(section),
                    ),
                    const SizedBox(height: 3),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.palette});

  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: palette.chipActiveBg,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.hub_outlined,
        size: 16,
        color: palette.chipActiveFg,
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.contentWidth,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool collapsed;
  final double contentWidth;
  final MyanPassPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.sidebarActiveFg : palette.textMuted;
    final tile = Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? palette.sidebarActiveBg : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ClipRect(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(
                width: contentWidth,
                height: 42,
                child: Row(
                  children: [
                    SizedBox(
                      width: AppShellScreen._iconSlotWidth,
                      child: Center(
                        child: Icon(icon, size: 18, color: fg),
                      ),
                    ),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: collapsed,
                        child: ExcludeSemantics(
                          excluding: collapsed,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeInOut,
                            opacity: collapsed ? 0 : 1,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: selected
                                      ? (palette.isDark ? palette.textPrimary : palette.sidebarActiveFg)
                                      : palette.textMuted,
                                ),
                              ),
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
      ),
    );

    if (!collapsed) {
      return tile;
    }
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 250),
      child: tile,
    );
  }
}

class _TopHeaderBar extends StatelessWidget {
  const _TopHeaderBar({
    required this.height,
    required this.isWide,
    required this.isNavCollapsed,
  });

  final double height;
  final bool isWide;
  final bool isNavCollapsed;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final isDark = palette.isDark;

    final isAiOnline = controller.systemStatus != null &&
        controller.systemStatus!.status.toUpperCase() == 'UP' &&
        controller.aiStatus == AiStatus.fastApiConnected;
    final dotColor = isAiOnline ? palette.statusOnline : palette.statusFallback;
    final statusTooltip = controller.systemStatus == null
        ? 'နောက်ခံစနစ်သို့ ချိတ်ဆက်၍ မရသေးပါ သို့မဟုတ် စတင်နေပါသည် (${controller.aiStatus.badgeLabel})'
        : (isAiOnline
            ? 'ချိတ်ဆက်ပြီး · ${controller.aiStatus.badgeLabel}'
            : 'အစမ်း / အရန်စနစ် · ${controller.aiStatus.badgeLabel}');

    return Container(
      height: height,
      padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
      decoration: BoxDecoration(
        color: palette.headerBg,
        border: Border(bottom: BorderSide(color: palette.borderSubtle)),
      ),
      child: Row(
        children: [
          Builder(
            builder: (ctx) => IconButton(
              tooltip: !isWide
                  ? 'လမ်းညွှန်မီနူး ဖွင့်မည်'
                  : (isNavCollapsed ? 'လမ်းညွှန်မီနူး ချဲ့မည်' : 'လမ်းညွှန်မီနူး ချုံ့မည်'),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.menu_rounded, size: 20, color: palette.textSecondary),
              onPressed: () {
                if (isWide) {
                  controller.toggleNavCollapsed();
                } else {
                  Scaffold.of(ctx).openDrawer();
                }
              },
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              controller.activeSection.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: palette.textPrimary,
              ),
            ),
          ),
          Tooltip(
            message: statusTooltip,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _showStatusDialog(context, controller, palette),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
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
        ],
      ),
    );
  }

  void _showStatusDialog(
    BuildContext context,
    WorkstationController controller,
    MyanPassPalette palette,
  ) {
    final sys = controller.systemStatus;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('စနစ်နှင့် AI အခြေအနေ', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AiStatusBadge(status: controller.aiStatus),
              const SizedBox(height: 12),
              _StatusLine('Backend API', controller.apiBaseUrl, palette),
              _StatusLine('စနစ်အခြေအနေ', sys?.status ?? 'ချိတ်ဆက်မရပါ', palette),
              _StatusLine('AI မုဒ်', sys?.aiModeConfigured.toUpperCase() ?? 'မသိရှိ', palette),
              _StatusLine('အိမ်ထောင်စုများ', '${sys?.householdCount ?? '—'}', palette),
              _StatusLine('နိုင်ငံသားများ', '${sys?.memberCount ?? '—'}', palette),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              controller.refreshHouseholds();
              Navigator.of(ctx).pop();
            },
            child: const Text('ပြန်လည်ရယူမည်'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ပိတ်မည်'),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine(this.label, this.value, this.palette);

  final String label;
  final String value;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textMuted, height: 1.3),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
