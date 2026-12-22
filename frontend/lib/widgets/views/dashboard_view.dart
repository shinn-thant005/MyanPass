import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/graph_models.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../export_household_menu.dart';
import '../unified_registry_search.dart';

/// Clean, read-only Dashboard (`ပင်မစာမျက်နှာ`) combining:
/// 1. Modern university-style KPI stat cards with smooth count-up typography.
/// 2. Generous Burmese title/subtitle line spacing.
/// 3. Enterprise server-side Unified Registry Lookup & Read-Only Detail Inspector
///    (replacing the cluttered 15-region grid).
class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _replayTrigger = 0;

  // Read-only inspector state (isolated from Linkage Graph canvas).
  bool _isLoadingDetail = false;
  String? _detailError;
  HouseholdHeader? _selectedHousehold;
  List<MemberNode> _householdMembers = const [];
  MemberNode? _selectedCitizen;
  UnifiedSearchResults? _inlineResults;
  String? _activeSearchLabel;
  int _lookupSeq = 0;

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

  void _clearInspector() {
    _lookupSeq++;
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoadingDetail = false;
      _detailError = null;
      _selectedHousehold = null;
      _householdMembers = const [];
      _selectedCitizen = null;
      _inlineResults = null;
      _activeSearchLabel = null;
    });
  }

  Future<void> _loadHouseholdDetail(String serialNumber, {String? label}) async {
    final clean = serialNumber.trim();
    if (clean.isEmpty) return;
    final seq = ++_lookupSeq;
    setState(() {
      _isLoadingDetail = true;
      _detailError = null;
      _inlineResults = null;
      _selectedCitizen = null;
      _activeSearchLabel = label ?? clean;
    });

    try {
      final controller = context.read<WorkstationController>();
      final snapshot = await controller.fetchRegistrySnapshot(serialNumber: clean);
      if (!mounted || seq != _lookupSeq) return;
      final members = [...snapshot.nodes]..sort((a, b) => a.srNo.compareTo(b.srNo));
      HouseholdHeader? header;
      for (final m in members) {
        if (m.household != null) {
          header = m.household;
          break;
        }
      }
      if (header == null && members.isEmpty) {
        setState(() {
          _selectedHousehold = null;
          _householdMembers = const [];
          _detailError = '"$clean" အိမ်ထောင်စု မှတ်တမ်း မတွေ့ရှိပါ။';
          _isLoadingDetail = false;
        });
        return;
      }
      setState(() {
        _selectedHousehold = header ??
            HouseholdHeader(
              id: members.first.householdId ?? 0,
              serialNumber: members.first.serialNumber ?? clean,
            );
        _householdMembers = members;
        _selectedCitizen = null;
        _isLoadingDetail = false;
      });
    } catch (e) {
      if (!mounted || seq != _lookupSeq) return;
      setState(() {
        _detailError = e.toString();
        _isLoadingDetail = false;
      });
    }
  }

  Future<void> _loadCitizenDetail({
    String? nrc,
    String? uid,
    String? serialNumber,
    String? label,
  }) async {
    final seq = ++_lookupSeq;
    setState(() {
      _isLoadingDetail = true;
      _detailError = null;
      _inlineResults = null;
      _activeSearchLabel = label ?? nrc ?? uid ?? serialNumber;
    });

    try {
      final controller = context.read<WorkstationController>();
      final snapshot = await controller.fetchRegistrySnapshot(
        nrc: nrc,
        uid: uid,
        serialNumber: (nrc == null && uid == null) ? serialNumber : null,
      );
      if (!mounted || seq != _lookupSeq) return;
      if (snapshot.nodes.isEmpty) {
        setState(() {
          _selectedCitizen = null;
          _selectedHousehold = null;
          _householdMembers = const [];
          _detailError = 'ကိုက်ညီသော နိုင်ငံသား မှတ်တမ်း မတွေ့ရှိပါ။';
          _isLoadingDetail = false;
        });
        return;
      }
      final person = snapshot.nodes.first;
      setState(() {
        _selectedCitizen = person;
        _selectedHousehold = person.household;
        _householdMembers = snapshot.nodes.length > 1
            ? ([...snapshot.nodes]..sort((a, b) => a.srNo.compareTo(b.srNo)))
            : const [];
        _isLoadingDetail = false;
      });
    } catch (e) {
      if (!mounted || seq != _lookupSeq) return;
      setState(() {
        _detailError = e.toString();
        _isLoadingDetail = false;
      });
    }
  }

  Future<void> _handleCitizenSuggestion(MemberLookupItem item) async {
    final nrc = item.nrcNumber?.trim();
    if (nrc != null && nrc.isNotEmpty) {
      await _loadCitizenDetail(nrc: nrc.replaceAll(RegExp(r'\s+'), ''), label: nrc);
      return;
    }
    final serial = item.serialNumber?.trim();
    if (serial != null && serial.isNotEmpty) {
      final seq = ++_lookupSeq;
      setState(() {
        _isLoadingDetail = true;
        _detailError = null;
        _inlineResults = null;
        _activeSearchLabel = item.fullNameMm ?? item.fullNameEn;
      });
      try {
        final controller = context.read<WorkstationController>();
        final snapshot = await controller.fetchRegistrySnapshot(serialNumber: serial);
        if (!mounted || seq != _lookupSeq) return;
        final members = [...snapshot.nodes]..sort((a, b) => a.srNo.compareTo(b.srNo));
        final match = members.where((m) => m.id == item.id).toList();
        if (match.isNotEmpty) {
          setState(() {
            _selectedCitizen = match.first;
            _selectedHousehold = match.first.household;
            _householdMembers = members;
            _isLoadingDetail = false;
          });
        } else if (members.isNotEmpty) {
          setState(() {
            _selectedHousehold = members.first.household;
            _householdMembers = members;
            _selectedCitizen = null;
            _isLoadingDetail = false;
          });
        } else {
          setState(() {
            _detailError = 'ကိုက်ညီသော နိုင်ငံသား မှတ်တမ်း မတွေ့ရှိပါ။';
            _isLoadingDetail = false;
          });
        }
      } catch (e) {
        if (!mounted || seq != _lookupSeq) return;
        setState(() {
          _detailError = e.toString();
          _isLoadingDetail = false;
        });
      }
      return;
    }
    setState(() {
      _detailError = 'ဤနိုင်ငံသားအတွက် မှတ်ပုံတင် သို့မဟုတ် အိမ်ထောင်စုအမှတ်စဉ် မရှိသေးပါ။';
    });
  }

  Future<void> _handleRawSearch(String rawInput) async {
    final value = rawInput.trim();
    if (value.isEmpty) return;
    final kind = detectRegistryQueryKind(value);
    switch (kind) {
      case RegistryQueryKind.uid:
        setState(() {
          _inlineResults = null;
          _selectedHousehold = null;
          _householdMembers = const [];
          _selectedCitizen = null;
          _detailError = 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ်ဖြင့်သာ ရှာဖွေနိုင်ပါသည်။';
        });
        return;
      case RegistryQueryKind.nrc:
        await _loadCitizenDetail(nrc: value.replaceAll(RegExp(r'\s+'), ''), label: value);
        return;
      case RegistryQueryKind.serialNumber:
        await _loadHouseholdDetail(value, label: value);
        return;
      case RegistryQueryKind.text:
        final seq = ++_lookupSeq;
        setState(() {
          _isLoadingDetail = true;
          _detailError = null;
          _selectedHousehold = null;
          _householdMembers = const [];
          _selectedCitizen = null;
          _activeSearchLabel = value;
        });
        try {
          final controller = context.read<WorkstationController>();
          final results = await controller.searchRegistry(value);
          if (!mounted || seq != _lookupSeq) return;
          if (results.isEmpty) {
            setState(() {
              _inlineResults = null;
              _detailError = 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ်ဖြင့်သာ ရှာဖွေနိုင်ပါသည်။';
              _isLoadingDetail = false;
            });
            return;
          }
          if (results.households.length == 1 && results.citizens.isEmpty) {
            _isLoadingDetail = false;
            await _loadHouseholdDetail(results.households.first.serialNumber);
            return;
          }
          if (results.citizens.length == 1 && results.households.isEmpty) {
            _isLoadingDetail = false;
            await _handleCitizenSuggestion(results.citizens.first);
            return;
          }
          setState(() {
            _inlineResults = results;
            _isLoadingDetail = false;
          });
        } catch (e) {
          if (!mounted || seq != _lookupSeq) return;
          setState(() {
            _detailError = e.toString();
            _isLoadingDetail = false;
          });
        }
    }
  }

  void _openHouseholdInGraph(String serialNumber) {
    final controller = context.read<WorkstationController>();
    controller.setActiveSection(AppSection.linkageGraph);
    controller.selectHouseholdForGraph(serialNumber);
  }

  void _openHouseholdCrossCheck(String serialNumber) {
    final controller = context.read<WorkstationController>();
    controller.setActiveSection(AppSection.crossCheck);
    controller.runCrossCheck(openDrawer: false, overrideSerialNumber: serialNumber);
  }

  void _openCitizenInGraph(MemberNode member) {
    final controller = context.read<WorkstationController>();
    controller.setActiveSection(AppSection.linkageGraph);
    final nrc = member.nrcNumber?.trim();
    final uid = member.uidNumber?.trim();
    final serial = member.serialNumber?.trim();
    if (nrc != null && nrc.isNotEmpty) {
      controller.searchUnified(nrc);
    } else if (uid != null && uid.isNotEmpty) {
      controller.searchUnified(uid);
    } else if (serial != null && serial.isNotEmpty) {
      controller.selectHouseholdForGraph(serial);
    }
  }

  void _openCitizenCrossCheck(MemberNode member) {
    final controller = context.read<WorkstationController>();
    controller.setActiveSection(AppSection.crossCheck);
    final nrc = member.nrcNumber?.trim();
    final uid = member.uidNumber?.trim();
    final serial = member.serialNumber?.trim();
    controller.runCrossCheck(
      openDrawer: false,
      overrideNrc: (nrc != null && nrc.isNotEmpty) ? nrc : null,
      overrideUid: ((nrc == null || nrc.isEmpty) && uid != null && uid.isNotEmpty) ? uid : null,
      overrideSerialNumber: ((nrc == null || nrc.isEmpty) && (uid == null || uid.isEmpty)) ? serial : null,
    );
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
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header row with generous Myanmar vertical line spacing
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'အိမ်ထောင်စုနှင့် လူဦးရေ စာရင်းချုပ်',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.45,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'ပုံစံ ၆၆/၆ နှင့် e-ID မှတ်တမ်း ရှာဖွေစစ်ဆေးရေး စနစ်',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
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
                const SizedBox(height: 26),

                // Two crisp KPI Stat Cards (Task 1)
                if (error != null && stats == null)
                  _DashboardErrorCard(
                    message: error,
                    palette: palette,
                    onRetry: _onRefresh,
                  )
                else if (stats == null && isLoading)
                  _DashboardKpiSkeleton(palette: palette)
                else if (stats != null) ...[
                  if (error != null)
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
                        style: TextStyle(fontSize: 12.5, color: palette.errorFg, height: 1.4),
                      ),
                    ),
                  _TopSummaryRow(
                    stats: stats,
                    palette: palette,
                    replayTrigger: _replayTrigger,
                  ),
                ],

                const SizedBox(height: 24),

                // Enterprise Read-Only Registry Lookup & Detail Inspector (Task 3)
                _RegistryLookupPanel(
                  palette: palette,
                  activeSearchLabel: _activeSearchLabel,
                  isLoading: _isLoadingDetail,
                  errorMessage: _detailError,
                  inlineResults: _inlineResults,
                  selectedHousehold: _selectedHousehold,
                  householdMembers: _householdMembers,
                  selectedCitizen: _selectedCitizen,
                  onHouseholdSuggested: (hh) => _loadHouseholdDetail(hh.serialNumber, label: hh.serialNumber),
                  onCitizenSuggested: _handleCitizenSuggestion,
                  onSubmitRaw: _handleRawSearch,
                  onCleared: _clearInspector,
                  onSelectMemberRow: (member) => setState(() => _selectedCitizen = member),
                  onBackToHousehold: () => setState(() => _selectedCitizen = null),
                  onOpenHouseholdGraph: _openHouseholdInGraph,
                  onOpenHouseholdCrossCheck: _openHouseholdCrossCheck,
                  onOpenCitizenGraph: _openCitizenInGraph,
                  onOpenCitizenCrossCheck: _openCitizenCrossCheck,
                ),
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
        final householdsCard = _ModernKpiCard(
          label: 'စုစုပေါင်း အိမ်ထောင်စု',
          unitLabel: 'အိမ်ထောင်စု',
          value: stats.totalHouseholds,
          icon: Icons.home_work_outlined,
          accentColor: palette.accent,
          palette: palette,
          replayTrigger: replayTrigger,
        );
        final citizensCard = _ModernKpiCard(
          label: 'စုစုပေါင်း လူဦးရေ',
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
              const SizedBox(width: 18),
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

class _ModernKpiCard extends StatelessWidget {
  const _ModernKpiCard({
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

  static String _formatWithCommas(int number) {
    final raw = number.toString();
    if (raw.length <= 3) return raw;
    final sb = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) {
        sb.write(',');
      }
      sb.write(raw[i]);
    }
    return sb.toString();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations ? Duration.zero : const Duration(milliseconds: 850);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.isDark ? const Color(0x28000000) : const Color(0x0A0F172A),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    TweenAnimationBuilder<int>(
                      key: ValueKey('kpi-$label-$replayTrigger'),
                      tween: IntTween(begin: 0, end: value < 0 ? 0 : value),
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedValue, _) {
                        return Text(
                          _formatWithCommas(animatedValue),
                          style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            letterSpacing: -1.0,
                            color: palette.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text(
                        unitLabel,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accentColor.withAlpha(palette.isDark ? 36 : 20),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 28, color: accentColor),
          ),
        ],
      ),
    );
  }
}

class _RegistryLookupPanel extends StatelessWidget {
  const _RegistryLookupPanel({
    required this.palette,
    required this.activeSearchLabel,
    required this.isLoading,
    required this.errorMessage,
    required this.inlineResults,
    required this.selectedHousehold,
    required this.householdMembers,
    required this.selectedCitizen,
    required this.onHouseholdSuggested,
    required this.onCitizenSuggested,
    required this.onSubmitRaw,
    required this.onCleared,
    required this.onSelectMemberRow,
    required this.onBackToHousehold,
    required this.onOpenHouseholdGraph,
    required this.onOpenHouseholdCrossCheck,
    required this.onOpenCitizenGraph,
    required this.onOpenCitizenCrossCheck,
  });

  final MyanPassPalette palette;
  final String? activeSearchLabel;
  final bool isLoading;
  final String? errorMessage;
  final UnifiedSearchResults? inlineResults;
  final HouseholdHeader? selectedHousehold;
  final List<MemberNode> householdMembers;
  final MemberNode? selectedCitizen;
  final ValueChanged<HouseholdSummary> onHouseholdSuggested;
  final ValueChanged<MemberLookupItem> onCitizenSuggested;
  final ValueChanged<String> onSubmitRaw;
  final VoidCallback onCleared;
  final ValueChanged<MemberNode> onSelectMemberRow;
  final VoidCallback onBackToHousehold;
  final ValueChanged<String> onOpenHouseholdGraph;
  final ValueChanged<String> onOpenHouseholdCrossCheck;
  final ValueChanged<MemberNode> onOpenCitizenGraph;
  final ValueChanged<MemberNode> onOpenCitizenCrossCheck;

  @override
  Widget build(BuildContext context) {
    final hasActiveResult = selectedHousehold != null ||
        selectedCitizen != null ||
        (inlineResults != null && !inlineResults!.isEmpty) ||
        errorMessage != null;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: palette.isDark ? const Color(0x28000000) : const Color(0x0A0F172A),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.manage_search_rounded, size: 21, color: palette.accent),
                  const SizedBox(width: 8),
                  Text(
                    'မှတ်တမ်း ရှာဖွေစစ်ဆေးရန်',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
              if (hasActiveResult)
                TextButton.icon(
                  onPressed: onCleared,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('ရှင်းလင်းမည်', style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: palette.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          UnifiedRegistrySearch(
            height: 44,
            initialText: activeSearchLabel ?? '',
            hintText: 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ် ရှာဖွေပါ...',
            onHouseholdSelected: onHouseholdSuggested,
            onCitizenSelected: onCitizenSuggested,
            onSubmitRaw: onSubmitRaw,
            onCleared: onCleared,
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: palette.borderSubtle),
          const SizedBox(height: 20),

          if (isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(strokeWidth: 2.5, color: palette.accent),
                    const SizedBox(height: 12),
                    Text(
                      'e-ID မှတ်တမ်း အသေးစိတ်ကို ရယူနေပါသည်...',
                      style: TextStyle(fontSize: 13, color: palette.textMuted, height: 1.4),
                    ),
                  ],
                ),
              ),
            )
          else if (errorMessage != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.errorBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.errorBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 20, color: palette.errorFg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      errorMessage!,
                      style: TextStyle(fontSize: 13, color: palette.errorFg, height: 1.4),
                    ),
                  ),
                  TextButton(
                    onPressed: onCleared,
                    child: const Text('ရှင်းလင်းမည်'),
                  ),
                ],
              ),
            )
          else if (inlineResults != null && !inlineResults!.isEmpty)
            _InlineSearchResultsList(
              results: inlineResults!,
              palette: palette,
              onSelectHousehold: onHouseholdSuggested,
              onSelectCitizen: onCitizenSuggested,
            )
          else if (selectedCitizen != null)
            _CitizenDetailInspector(
              citizen: selectedCitizen!,
              hasParentHouseholdMembers: householdMembers.length > 1,
              palette: palette,
              onBackToHousehold: onBackToHousehold,
              onOpenGraph: () => onOpenCitizenGraph(selectedCitizen!),
              onOpenCrossCheck: () => onOpenCitizenCrossCheck(selectedCitizen!),
            )
          else if (selectedHousehold != null)
            _HouseholdDetailInspector(
              household: selectedHousehold!,
              members: householdMembers,
              palette: palette,
              onSelectMember: onSelectMemberRow,
              onOpenGraph: () {
                final serial = selectedHousehold!.serialNumber?.trim();
                if (serial != null && serial.isNotEmpty) onOpenHouseholdGraph(serial);
              },
              onOpenCrossCheck: () {
                final serial = selectedHousehold!.serialNumber?.trim();
                if (serial != null && serial.isNotEmpty) onOpenHouseholdCrossCheck(serial);
              },
            )
          else
            _LookupEmptyState(palette: palette),
        ],
      ),
    );
  }
}

class _LookupEmptyState extends StatelessWidget {
  const _LookupEmptyState({required this.palette});

  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Icon(Icons.search_rounded, size: 22, color: palette.accent),
          ),
          const SizedBox(height: 12),
          Text(
            'အိမ်ထောင်စု သို့မဟုတ် နိုင်ငံသား ရှာဖွေပါ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              height: 1.4,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'အိမ်ထောင်စုအမှတ်စဉ် သို့မဟုတ် မှတ်ပုံတင်အမှတ်ဖြင့် ရှာဖွေပါ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.2,
              height: 1.45,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineSearchResultsList extends StatelessWidget {
  const _InlineSearchResultsList({
    required this.results,
    required this.palette,
    required this.onSelectHousehold,
    required this.onSelectCitizen,
  });

  final UnifiedSearchResults results;
  final MyanPassPalette palette;
  final ValueChanged<HouseholdSummary> onSelectHousehold;
  final ValueChanged<MemberLookupItem> onSelectCitizen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (results.households.isNotEmpty) ...[
          _SectionTitle(
            title: 'အိမ်ထောင်စုများ (${results.households.length})',
            icon: Icons.home_work_outlined,
            palette: palette,
          ),
          const SizedBox(height: 8),
          for (final hh in results.households)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: ListTile(
                dense: true,
                leading: Icon(Icons.home_outlined, color: palette.accent),
                title: Text(
                  hh.displayLabel,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                subtitle: hh.locationSubtitle.isNotEmpty
                    ? Text(hh.locationSubtitle, style: TextStyle(fontSize: 11.8, color: palette.textMuted))
                    : null,
                trailing: Text(
                  '${hh.memberCount} ဦး',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: palette.textSecondary),
                ),
                onTap: () => onSelectHousehold(hh),
              ),
            ),
        ],
        if (results.households.isNotEmpty && results.citizens.isNotEmpty)
          const SizedBox(height: 14),
        if (results.citizens.isNotEmpty) ...[
          _SectionTitle(
            title: 'နိုင်ငံသားများ (${results.citizens.length})',
            icon: Icons.badge_outlined,
            palette: palette,
          ),
          const SizedBox(height: 8),
          for (final item in results.citizens)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: ListTile(
                dense: true,
                leading: Icon(Icons.person_outline_rounded, color: palette.accentTeal),
                title: Text(
                  (item.fullNameMm != null && item.fullNameMm!.trim().isNotEmpty)
                      ? '${item.fullNameMm} (${item.fullNameEn})'
                      : item.fullNameEn,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
                subtitle: item.subtitle.isNotEmpty
                    ? Text(item.subtitle, style: TextStyle(fontSize: 11.8, color: palette.textMuted))
                    : null,
                trailing: Icon(Icons.chevron_right_rounded, color: palette.textMuted),
                onTap: () => onSelectCitizen(item),
              ),
            ),
        ],
      ],
    );
  }
}

class _HouseholdDetailInspector extends StatelessWidget {
  const _HouseholdDetailInspector({
    required this.household,
    required this.members,
    required this.palette,
    required this.onSelectMember,
    required this.onOpenGraph,
    required this.onOpenCrossCheck,
  });

  final HouseholdHeader household;
  final List<MemberNode> members;
  final MyanPassPalette palette;
  final ValueChanged<MemberNode> onSelectMember;
  final VoidCallback onOpenGraph;
  final VoidCallback onOpenCrossCheck;

  @override
  Widget build(BuildContext context) {
    final maleLoaded = members.where((m) => m.sex.toUpperCase() == 'M').length;
    final femaleLoaded = members.where((m) => m.sex.toUpperCase() == 'F').length;
    final maleCount = household.totalMaleReported ?? maleLoaded;
    final femaleCount = household.totalFemaleReported ?? femaleLoaded;
    final totalCount = maleCount + femaleCount;
    final hasSerial = household.serialNumber != null && household.serialNumber!.trim().isNotEmpty;

    final officerParts = <String>[
      if (household.officerTitle?.trim().isNotEmpty == true) household.officerTitle!.trim(),
      if (household.officerSignedDate?.trim().isNotEmpty == true) household.officerSignedDate!.trim(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Action header
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      household.serialNumber ?? 'HH-${household.id}',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  household.formattedAddress,
                  style: TextStyle(fontSize: 12.5, height: 1.45, color: palette.textMuted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: hasSerial ? onOpenGraph : null,
                  icon: const Icon(Icons.account_tree_outlined, size: 16),
                  label: const Text('ဆက်စပ်မှုပြဇယား ဖွင့်မည်', style: TextStyle(fontSize: 12.2)),
                ),
                OutlinedButton.icon(
                  onPressed: hasSerial ? onOpenCrossCheck : null,
                  icon: const Icon(Icons.fact_check_outlined, size: 16),
                  label: const Text('တိုက်ဆိုင်စစ်ဆေးမည်', style: TextStyle(fontSize: 12.2)),
                ),
                ExportHouseholdMenuButton(
                  explicitHousehold: household,
                  explicitMembers: members,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Structured Form 66/6 summary grid
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionTitle(
                title: 'ပုံစံ ၆၆/၆ အိမ်ထောင်စု အကျဉ်းချုပ်',
                icon: Icons.description_outlined,
                palette: palette,
              ),
              const SizedBox(height: 12),
              _InfoGrid(
                palette: palette,
                items: [
                  ('အမှတ်စဉ်', household.serialNumber),
                  ('ပုံစံအမျိုးအစား', household.formEdition),
                  ('သ.က.စ အကွက်အမှတ်', household.thaKaSaBlock),
                  ('လဝက စာရွက်အမှတ်', household.laWaSheetNo),
                  ('စလ / မှတ်တမ်းအမှတ်', household.formSlipNo),
                  ('ရဲစခန်း', household.policeStation),
                  ('ဖွင့်လှစ်သည့်ရက်', household.dateOfEntry),
                  ('နောက်ဆုံးစစ်ဆေးရက်', household.lastInspectedDate),
                  ('မြို့နယ်ဦးစီးမှူး / ရက်စွဲ', officerParts.isEmpty ? null : officerParts.join(' · ')),
                  ('ကျား / မ / စုစုပေါင်း', 'ကျား $maleCount · မ $femaleCount · စုစုပေါင်း $totalCount ဦး'),
                ],
              ),
              const SizedBox(height: 10),
              _DetailTile(
                label: 'လိပ်စာအပြည့်အစုံ',
                value: household.formattedAddress,
                palette: palette,
                fullWidth: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Compact read-only member table
        _SectionTitle(
          title: 'အိမ်ထောင်စုဝင် စာရင်း (${members.length} ဦး)',
          icon: Icons.people_outline_rounded,
          palette: palette,
        ),
        const SizedBox(height: 8),
        if (members.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              'ဤအိမ်ထောင်စုတွင် အဖွဲ့ဝင် မှတ်တမ်း မရှိသေးပါ။',
              style: TextStyle(fontSize: 12.5, color: palette.textMuted),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.borderSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                showCheckboxColumn: false,
                headingRowColor: WidgetStateProperty.all(palette.surfaceMuted),
                dataRowMinHeight: 44,
                dataRowMaxHeight: 54,
                columnSpacing: 22,
                horizontalMargin: 16,
                columns: [
                  _tableColumn('စဉ်', palette),
                  _tableColumn('အမည်', palette),
                  _tableColumn('တော်စပ်ပုံ', palette),
                  _tableColumn('မွေးသက္ကရာဇ်', palette),
                  _tableColumn('မှတ်ပုံတင်', palette),
                  _tableColumn('အလုပ်အကိုင်', palette),
                  _tableColumn('အခြေအနေ', palette),
                ],
                rows: [
                  for (final m in members)
                    DataRow(
                      onSelectChanged: (_) => onSelectMember(m),
                      cells: [
                        DataCell(Text('${m.srNo}', style: TextStyle(fontSize: 12.2, color: palette.textSecondary))),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (m.fullNameMm != null && m.fullNameMm!.trim().isNotEmpty)
                                    ? m.fullNameMm!.trim()
                                    : m.fullNameEn,
                                style: TextStyle(
                                  fontSize: 12.6,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              if (m.fullNameMm != null && m.fullNameMm!.trim().isNotEmpty)
                                Text(
                                  m.fullNameEn,
                                  style: TextStyle(fontSize: 10.6, color: palette.textMuted),
                                ),
                            ],
                          ),
                        ),
                        DataCell(Text(m.relationshipToHead, style: TextStyle(fontSize: 12.2, color: palette.textPrimary))),
                        DataCell(Text(
                          m.dateOfBirth ?? m.formattedDobParts,
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        )),
                        DataCell(Text(
                          m.nrcNumber ?? (m.nrcForeignerNo?.isNotEmpty == true ? m.nrcForeignerNo! : '—'),
                          style: TextStyle(
                            fontSize: 11.6,
                            fontFamily: 'monospace',
                            color: palette.textPrimary,
                          ),
                        )),
                        DataCell(Text(m.occupation ?? '—', style: TextStyle(fontSize: 12.2, color: palette.textSecondary))),
                        DataCell(_MemberStatusBadge(member: m, palette: palette)),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  DataColumn _tableColumn(String label, MyanPassPalette palette) {
    return DataColumn(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.8,
          fontWeight: FontWeight.w800,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

class _CitizenDetailInspector extends StatelessWidget {
  const _CitizenDetailInspector({
    required this.citizen,
    required this.hasParentHouseholdMembers,
    required this.palette,
    required this.onBackToHousehold,
    required this.onOpenGraph,
    required this.onOpenCrossCheck,
  });

  final MemberNode citizen;
  final bool hasParentHouseholdMembers;
  final MyanPassPalette palette;
  final VoidCallback onBackToHousehold;
  final VoidCallback onOpenGraph;
  final VoidCallback onOpenCrossCheck;

  @override
  Widget build(BuildContext context) {
    final symbolAndSerial = [
      if (citizen.nrcSymbol?.trim().isNotEmpty == true) citizen.nrcSymbol!.trim(),
      if (citizen.nrcSerial?.trim().isNotEmpty == true) citizen.nrcSerial!.trim(),
    ].join(' ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasParentHouseholdMembers) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onBackToHousehold,
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: Text(
                '${citizen.serialNumber ?? 'အိမ်ထောင်စု'} စာရင်းသို့ ပြန်သွားမည်',
                style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      (citizen.fullNameMm != null && citizen.fullNameMm!.trim().isNotEmpty)
                          ? citizen.fullNameMm!.trim()
                          : citizen.fullNameEn,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                        color: palette.textPrimary,
                      ),
                    ),
                    _MemberStatusBadge(member: citizen, palette: palette),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${citizen.fullNameEn} · ${citizen.relationshipToHead}'
                  '${citizen.serialNumber != null ? ' · ${citizen.serialNumber}' : ''}',
                  style: TextStyle(fontSize: 12.5, height: 1.4, color: palette.textMuted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onOpenGraph,
                  icon: const Icon(Icons.account_tree_outlined, size: 16),
                  label: const Text('ဆက်စပ်မှုပြဇယား ဖွင့်မည်', style: TextStyle(fontSize: 12.2)),
                ),
                OutlinedButton.icon(
                  onPressed: onOpenCrossCheck,
                  icon: const Icon(Icons.fact_check_outlined, size: 16),
                  label: const Text('တိုက်ဆိုင်စစ်ဆေးမည်', style: TextStyle(fontSize: 12.2)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: 'မှတ်ပုံတင်နှင့် e-ID အချက်အလက် (ကော်လံ ၁၁–၁၃)',
          icon: Icons.badge_outlined,
          palette: palette,
          items: [
            ('မှတ်ပုံတင်အမှတ် (အပြည့်အစုံ)', citizen.nrcNumber),
            ('မြို့နယ်သင်္ကေတ (၁၁)', citizen.nrcTownshipCode),
            ('နိုင်ငံသား သင်္ကေတ / အမှတ်စဉ် (၁၂)', symbolAndSerial.isEmpty ? null : symbolAndSerial),
            ('နိုင်ငံခြားသား FRC (၁၃)', citizen.nrcForeignerNo),
            ('e-ID UID', citizen.uidNumber),
          ],
        ),
        const SizedBox(height: 14),
        _SectionCard(
          title: 'ကိုယ်ရေးနှင့် ပုံစံ ၆၆/၆ အချက်အလက်',
          icon: Icons.person_outline_rounded,
          palette: palette,
          items: [
            ('မွေးသက္ကရာဇ် (ရက်/လ/နှစ်)', citizen.formattedDobParts),
            ('စံနှုန်းပြု မွေးရက်', citizen.dateOfBirth),
            (citizen.effectiveDeceased ? 'ကွယ်လွန်ချိန် အသက်' : 'အသက်', citizen.compactAgeText),
            ('ကျား / မ', citizen.sex.toUpperCase() == 'M' ? 'ကျား (M)' : 'မ (F)'),
            ('အသက်ရှင်မှု အခြေအနေ', citizen.effectiveDeceased ? 'ကွယ်လွန်ပြီး' : 'အသက်ရှင်လျက်'),
            if (citizen.effectiveDeceased || citizen.dateOfDeath != null)
              ('ကွယ်လွန်သည့်ရက်', citizen.dateOfDeath),
            if (citizen.deathRemark?.trim().isNotEmpty == true)
              ('ကွယ်လွန်မှု မှတ်ချက်', citizen.deathRemark),
            ('အလုပ်အကိုင်', citizen.occupation),
            ('လက်ရှိမြို့', citizen.currentCity),
            ('ဇာတိမြို့', citizen.originCity),
            ('လူမျိုး', citizen.race),
            ('နိုင်ငံသား', citizen.nationality),
            ('ဘာသာ', citizen.religion),
            ('မှတ်ချက်', citizen.remark),
          ],
        ),
        const SizedBox(height: 14),
        _SectionCard(
          title: 'မိဘနှင့် အိမ်ထောင်စု အချက်အလက်',
          icon: Icons.family_restroom_outlined,
          palette: palette,
          items: [
            ('ဖခင်အမည် (မူရင်း)', citizen.fatherNameRaw),
            ('မိခင်အမည် (e-ID)', citizen.motherNameRaw),
            ('အိမ်ထောင်စုအမှတ်စဉ်', citizen.serialNumber),
            ('အိမ်ထောင်ဦးစီးနှင့် တော်စပ်ပုံ', citizen.relationshipToHead),
          ],
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.palette,
    required this.items,
  });

  final String title;
  final IconData icon;
  final MyanPassPalette palette;
  final List<(String label, String? value)> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle(title: title, icon: icon, palette: palette),
          const SizedBox(height: 12),
          _InfoGrid(items: items, palette: palette),
        ],
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({
    required this.items,
    required this.palette,
  });

  final List<(String label, String? value)> items;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 820 ? 3 : (constraints.maxWidth >= 520 ? 2 : 1);
        final itemWidth = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            for (final entry in items)
              SizedBox(
                width: itemWidth,
                child: _DetailTile(
                  label: entry.$1,
                  value: entry.$2,
                  palette: palette,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.label,
    required this.value,
    required this.palette,
    this.fullWidth = false,
  });

  final String label;
  final String? value;
  final MyanPassPalette palette;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final text = (value == null || value!.trim().isEmpty) ? '—' : value!.trim();
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.8,
              fontWeight: FontWeight.w600,
              height: 1.35,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            text,
            style: TextStyle(
              fontSize: 12.6,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.icon,
    required this.palette,
  });

  final String title;
  final IconData icon;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: palette.accent),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            height: 1.35,
            color: palette.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _MemberStatusBadge extends StatelessWidget {
  const _MemberStatusBadge({
    required this.member,
    required this.palette,
  });

  final MemberNode member;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    final bool isDeceased = member.effectiveDeceased;
    final bool isMovedOut = member.recordStatus == RecordStatus.movedOut;
    final Color bg;
    final Color fg;
    final String label;

    if (isDeceased) {
      bg = palette.isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
      fg = palette.isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
      label = 'ကွယ်လွန်';
    } else if (isMovedOut) {
      bg = palette.isDark ? const Color(0xFF422006) : const Color(0xFFFEF3C7);
      fg = palette.isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
      label = 'ပြောင်းရွှေ့';
    } else {
      bg = palette.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5);
      fg = palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46);
      label = 'အသက်ရှင်';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.8, fontWeight: FontWeight.w700, height: 1.25, color: fg),
      ),
    );
  }
}

class _DashboardKpiSkeleton extends StatelessWidget {
  const _DashboardKpiSkeleton({required this.palette});

  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(strokeWidth: 2.5, color: palette.accent),
          const SizedBox(height: 12),
          Text(
            'စာရင်းချုပ် အချက်အလက်များကို ရယူနေပါသည်...',
            style: TextStyle(fontSize: 13, color: palette.textMuted, height: 1.4),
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.errorBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.errorBorder),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_outlined, size: 30, color: palette.errorFg),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.errorFg, height: 1.45),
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
