import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/graph_models.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../flip_counter_text.dart';

/// Lightweight National & Regional Overview Dashboard.
///
/// Fetches a single aggregation payload (`GET /api/v1/dashboard/stats`) instead
/// of loading or paginating raw household/citizen lists on startup.
class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _replayTrigger = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WorkstationController>().fetchDashboardStats();
    });
  }

  Future<void> _onRefresh() async {
    final controller = context.read<WorkstationController>();
    await controller.fetchDashboardStats(force: true);
    if (!mounted) return;
    setState(() => _replayTrigger++);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);
    final stats = controller.dashboardStats;
    final isLoading = controller.isLoadingDashboard;
    final error = controller.dashboardError;

    return ColoredBox(
      color: palette.canvasBg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header row
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'အမျိုးသားအဆင့် အိမ်ထောင်စုနှင့် လူဦးရေ ခြုံငုံသုံးသပ်ချက်',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'တိုင်းဒေသကြီး၊ ပြည်နယ်နှင့် နေပြည်တော်ပြည်ထောင်စုနယ်မြေအလိုက် မှတ်ပုံတင်ပြီး စာရင်းချုပ်',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: isLoading ? null : _onRefresh,
                      icon: isLoading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 17),
                      label: const Text('ပြန်လည်ရယူမည်', style: TextStyle(fontSize: 12.5)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.textPrimary,
                        side: BorderSide(color: palette.border),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                if (error != null && stats == null)
                  _DashboardErrorCard(
                    message: error,
                    palette: palette,
                    onRetry: _onRefresh,
                  )
                else if (stats == null && isLoading)
                  _DashboardLoadingView(palette: palette)
                else if (stats != null) ...[
                  if (error != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: palette.errorBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.errorBorder),
                      ),
                      child: Text(
                        error,
                        style: TextStyle(fontSize: 12.5, color: palette.errorFg),
                      ),
                    ),
                  ],
                  _TopSummaryRow(
                    stats: stats,
                    palette: palette,
                    replayTrigger: _replayTrigger,
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Icon(Icons.map_outlined, size: 18, color: palette.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'တိုင်းဒေသကြီးနှင့် ပြည်နယ်အလိုက် အိမ်ထောင်စု စာရင်း (၁၅ ခု)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _RegionalBreakdownGrid(
                    regions: stats.householdsByRegion,
                    palette: palette,
                    replayTrigger: _replayTrigger,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopSummaryRow extends StatelessWidget {
  const _TopSummaryRow({
    required this.stats,
    required this.palette,
    required this.replayTrigger,
  });

  final DashboardStats stats;
  final MyanPassPalette palette;
  final int replayTrigger;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        final householdsCard = _KpiSummaryCard(
          label: 'မှတ်ပုံတင်ပြီး အိမ်ထောင်စု စုစုပေါင်း',
          unitLabel: 'အိမ်ထောင်စု',
          value: stats.totalHouseholds,
          icon: Icons.home_work_outlined,
          accentColor: palette.accent,
          palette: palette,
          replayTrigger: replayTrigger,
        );
        final citizensCard = _KpiSummaryCard(
          label: 'မှတ်ပုံတင်ပြီး လူဦးရေ စုစုပေါင်း',
          unitLabel: 'ဦး',
          value: stats.totalCitizens,
          icon: Icons.groups_outlined,
          accentColor: palette.accentTeal,
          palette: palette,
          replayTrigger: replayTrigger,
        );

        if (isWide) {
          return Row(
            children: [
              Expanded(child: householdsCard),
              const SizedBox(width: 16),
              Expanded(child: citizensCard),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            householdsCard,
            const SizedBox(height: 14),
            citizensCard,
          ],
        );
      },
    );
  }
}

class _KpiSummaryCard extends StatelessWidget {
  const _KpiSummaryCard({
    required this.label,
    required this.unitLabel,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.palette,
    required this.replayTrigger,
  });

  final String label;
  final String unitLabel;
  final int value;
  final IconData icon;
  final Color accentColor;
  final MyanPassPalette palette;
  final int replayTrigger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(palette.isDark ? 38 : 22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            runSpacing: 6,
            children: [
              FlipCounterText(
                value: value,
                replayTrigger: replayTrigger,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  unitLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RegionalBreakdownGrid extends StatelessWidget {
  const _RegionalBreakdownGrid({
    required this.regions,
    required this.palette,
    required this.replayTrigger,
  });

  final List<RegionHouseholdCount> regions;
  final MyanPassPalette palette;
  final int replayTrigger;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final columns = w >= 1120
            ? 5
            : (w >= 860
                ? 4
                : (w >= 620 ? 3 : (w >= 390 ? 2 : 1)));

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: regions.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 122,
          ),
          itemBuilder: (context, index) {
            final region = regions[index];
            return _RegionCard(
              region: region,
              palette: palette,
              replayTrigger: replayTrigger,
            );
          },
        );
      },
    );
  }
}

class _RegionCard extends StatelessWidget {
  const _RegionCard({
    required this.region,
    required this.palette,
    required this.replayTrigger,
  });

  final RegionHouseholdCount region;
  final MyanPassPalette palette;
  final int replayTrigger;

  @override
  Widget build(BuildContext context) {
    final hasData = region.householdCount > 0;
    final bg = hasData
        ? palette.surface
        : palette.surfaceMuted.withAlpha(palette.isDark ? 165 : 210);
    final borderColor = hasData
        ? palette.accent.withAlpha(palette.isDark ? 115 : 85)
        : palette.borderSubtle;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: hasData ? 1.2 : 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(top: 6, right: 7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasData ? palette.accentTeal : palette.border,
                ),
              ),
              Expanded(
                child: Text(
                  region.regionNameMm,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: hasData ? FontWeight.w700 : FontWeight.w500,
                    height: 1.35,
                    color: hasData ? palette.textPrimary : palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FlipCounterText(
                value: region.householdCount,
                compact: true,
                muted: !hasData,
                replayTrigger: replayTrigger,
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  'စု',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: hasData ? palette.textSecondary : palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardLoadingView extends StatelessWidget {
  const _DashboardLoadingView({required this.palette});

  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 64),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(strokeWidth: 2.6, color: palette.accent),
          const SizedBox(height: 12),
          Text(
            'စာရင်းချုပ် အချက်အလက်များကို ရယူနေပါသည်...',
            style: TextStyle(fontSize: 13, color: palette.textMuted),
          ),
        ],
      ),
    );
  }
}

class _DashboardErrorCard extends StatelessWidget {
  const _DashboardErrorCard({
    required this.message,
    required this.palette,
    required this.onRetry,
  });

  final String message;
  final MyanPassPalette palette;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: palette.errorBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.errorBorder),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_outlined, size: 32, color: palette.errorFg),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.errorFg, height: 1.4),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('ပြန်လည်ကြိုးစားမည်'),
          ),
        ],
      ),
    );
  }
}
