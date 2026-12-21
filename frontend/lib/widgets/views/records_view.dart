import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/graph_models.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';
import '../entity_forms.dart';

/// Server-side paginated, sorted, and JPA Specification-filtered Records page
/// supporting both **Households** and **Citizens / Members** tabs.
class RecordsView extends StatefulWidget {
  const RecordsView({super.key});

  @override
  State<RecordsView> createState() => _RecordsViewState();
}

class _RecordsViewState extends State<RecordsView> {
  final TextEditingController _queryCtrl = TextEditingController();
  final TextEditingController _regionCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _townshipCtrl = TextEditingController();
  final TextEditingController _hhSerialCtrl = TextEditingController();
  final TextEditingController _occupationCtrl = TextEditingController();
  final TextEditingController _dateFromCtrl = TextEditingController();
  final TextEditingController _dateToCtrl = TextEditingController();
  final TextEditingController _minAgeCtrl = TextEditingController();
  final TextEditingController _maxAgeCtrl = TextEditingController();

  final GlobalKey _filterButtonKey = GlobalKey();
  bool _showCitizensTab = false;
  bool _filtersOpen = false;

  // Shared pagination & sorting state
  int _page = 0;
  int _pageSize = 20;
  String _hhSort = 'serialNumber:asc';
  String _citizenSort = 'fullNameEn:asc';

  // Filter enum states
  HouseholdRecordStatus? _hhStatusFilter;
  RecordStatus? _citizenStatusFilter;
  MaritalStatusFilter? _maritalFilter;
  MembershipStatusFilter? _membershipFilter;
  bool? _hasNrcFilter;
  String? _sexFilter;

  PageResponse<HouseholdSummary>? _householdPage;
  PageResponse<MemberNode>? _citizenPage;
  bool _loading = false;
  String? _error;

  static const List<(String value, String label)> _householdSortOptions = [
    ('serialNumber:asc', 'အမှတ်စဉ် (A–Z)'),
    ('serialNumber:desc', 'အမှတ်စဉ် (Z–A)'),
    ('township:asc', 'မြို့နယ် (A–Z)'),
    ('stateDivision:asc', 'တိုင်း/ပြည်နယ် (A–Z)'),
    ('dateOfEntry:desc', 'စာရင်းသွင်းရက် (အသစ်ဆုံး)'),
    ('createdAt:desc', 'ဖန်တီးသည့်ရက် (အသစ်ဆုံး)'),
    ('updatedAt:desc', 'ပြင်ဆင်သည့်ရက် (အသစ်ဆုံး)'),
  ];

  static const List<(String value, String label)> _citizenSortOptions = [
    ('fullNameEn:asc', 'အမည် (A–Z)'),
    ('fullNameEn:desc', 'အမည် (Z–A)'),
    ('nrcNumber:asc', 'မှတ်ပုံတင် (A–Z)'),
    ('dateOfBirth:asc', 'မွေးသက္ကရာဇ် (အကြီးဆုံး)'),
    ('dateOfBirth:desc', 'မွေးသက္ကရာဇ် (အငယ်ဆုံး)'),
    ('occupation:asc', 'အလုပ်အကိုင် (A–Z)'),
    ('currentCity:asc', 'မြို့ (A–Z)'),
    ('createdAt:desc', 'ဖန်တီးသည့်ရက် (အသစ်ဆုံး)'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchCurrentPage(resetPage: true);
    });
  }

  @override
  void dispose() {
    for (final c in [
      _queryCtrl,
      _regionCtrl,
      _cityCtrl,
      _townshipCtrl,
      _hhSerialCtrl,
      _occupationCtrl,
      _dateFromCtrl,
      _dateToCtrl,
      _minAgeCtrl,
      _maxAgeCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _blankToNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  int? _intOrNull(TextEditingController c) => int.tryParse(c.text.trim());

  int get _activeFilterCount {
    int count = 0;
    if (_blankToNull(_regionCtrl) != null) count++;
    if (_blankToNull(_cityCtrl) != null) count++;
    if (_blankToNull(_townshipCtrl) != null) count++;
    if (!_showCitizensTab) {
      if (_hhStatusFilter != null) count++;
      if (_blankToNull(_dateFromCtrl) != null) count++;
      if (_blankToNull(_dateToCtrl) != null) count++;
    } else {
      if (_blankToNull(_hhSerialCtrl) != null) count++;
      if (_blankToNull(_occupationCtrl) != null) count++;
      if (_citizenStatusFilter != null) count++;
      if (_maritalFilter != null) count++;
      if (_membershipFilter != null) count++;
      if (_hasNrcFilter != null) count++;
      if (_sexFilter != null) count++;
      if (_intOrNull(_minAgeCtrl) != null) count++;
      if (_intOrNull(_maxAgeCtrl) != null) count++;
    }
    return count;
  }

  void _toggleFilterOverlay() {
    if (_filtersOpen) {
      _closeFilterOverlay();
    } else {
      _openFilterOverlay();
    }
  }

  void _openFilterOverlay() {
    final renderBox = _filterButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || _filtersOpen) return;

    final anchorPos = renderBox.localToGlobal(Offset.zero);
    final anchorSize = renderBox.size;
    final screenSize = MediaQuery.of(context).size;

    const desiredWidth = 488.0;
    final popupWidth = screenSize.width < 520 ? screenSize.width - 24 : desiredWidth;
    final left = anchorPos.dx.clamp(12.0, (screenSize.width - popupWidth - 12.0).clamp(12.0, screenSize.width));
    final top = (anchorPos.dy + anchorSize.height + 8).clamp(12.0, screenSize.height - 160.0);
    final maxHeight = (screenSize.height - top - 16).clamp(180.0, 520.0);

    setState(() => _filtersOpen = true);

    showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'စစ်ထုတ်မှု အကွက်ပိတ်မည်',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (dialogCtx, _, __) {
        final palette = MyanPassPalette.of(dialogCtx);
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            void refreshBoth(VoidCallback mutate) {
              if (mounted) {
                setState(mutate);
              }
              setDialogState(() {});
            }

            return Focus(
              autofocus: true,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
                  Navigator.of(dialogCtx).maybePop();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Stack(
                children: [
                  Positioned(
                    left: left,
                    top: top,
                    width: popupWidth,
                    child: Material(
                      color: palette.surface,
                      elevation: 10,
                      shadowColor: palette.isDark ? const Color(0x88000000) : const Color(0x280F172A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: palette.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: maxHeight),
                        child: _buildFilterOverlayContent(palette, refreshBoth),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    ).whenComplete(() {
      if (mounted && _filtersOpen) {
        setState(() => _filtersOpen = false);
      } else {
        _filtersOpen = false;
      }
    });
  }

  void _closeFilterOverlay({bool updateState = true}) {
    if (_filtersOpen && mounted) {
      Navigator.of(context, rootNavigator: true).maybePop();
    }
    if (updateState && mounted && _filtersOpen) {
      setState(() => _filtersOpen = false);
    } else if (!updateState) {
      _filtersOpen = false;
    }
  }

  Future<void> _fetchCurrentPage({bool resetPage = false}) async {
    if (resetPage) _page = 0;
    final controller = context.read<WorkstationController>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_showCitizensTab) {
        final parts = _citizenSort.split(':');
        final res = await controller.fetchCitizenRecords(
          query: _blankToNull(_queryCtrl),
          householdSerial: _blankToNull(_hhSerialCtrl),
          region: _blankToNull(_regionCtrl),
          city: _blankToNull(_cityCtrl),
          township: _blankToNull(_townshipCtrl),
          maritalStatus: _maritalFilter,
          membershipStatus: _membershipFilter,
          recordStatus: _citizenStatusFilter,
          hasNrc: _hasNrcFilter,
          sex: _sexFilter,
          occupation: _blankToNull(_occupationCtrl),
          minAge: _intOrNull(_minAgeCtrl),
          maxAge: _intOrNull(_maxAgeCtrl),
          page: _page,
          size: _pageSize,
          sortBy: parts[0],
          sortDir: parts[1],
        );
        if (!mounted) return;
        setState(() => _citizenPage = res);
      } else {
        final parts = _hhSort.split(':');
        final res = await controller.fetchHouseholdRecords(
          query: _blankToNull(_queryCtrl),
          region: _blankToNull(_regionCtrl),
          city: _blankToNull(_cityCtrl),
          township: _blankToNull(_townshipCtrl),
          recordStatus: _hhStatusFilter,
          createdFrom: _blankToNull(_dateFromCtrl),
          createdTo: _blankToNull(_dateToCtrl),
          page: _page,
          size: _pageSize,
          sortBy: parts[0],
          sortDir: parts[1],
        );
        if (!mounted) return;
        setState(() => _householdPage = res);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _clearFilters() {
    for (final c in [
      _queryCtrl,
      _regionCtrl,
      _cityCtrl,
      _townshipCtrl,
      _hhSerialCtrl,
      _occupationCtrl,
      _dateFromCtrl,
      _dateToCtrl,
      _minAgeCtrl,
      _maxAgeCtrl,
    ]) {
      c.clear();
    }
    setState(() {
      _hhStatusFilter = null;
      _citizenStatusFilter = null;
      _maritalFilter = null;
      _membershipFilter = null;
      _hasNrcFilter = null;
      _sexFilter = null;
    });
    _fetchCurrentPage(resetPage: true);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    return ColoredBox(
      color: palette.canvasBg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top controls row: Search + View toggle + Sort + Filters + Create
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 270,
                      child: TextField(
                        controller: _queryCtrl,
                        onSubmitted: (_) => _fetchCurrentPage(resetPage: true),
                        style: TextStyle(fontSize: 13, color: palette.textPrimary),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: _showCitizensTab
                              ? 'အမည်၊ မှတ်ပုံတင်၊ UID ရှာဖွေရန်...'
                              : 'အမှတ်စဉ် သို့မဟုတ် လိပ်စာ ရှာဖွေရန်...',
                          prefixIcon: Icon(Icons.search_rounded, size: 18, color: palette.textMuted),
                          suffixIcon: IconButton(
                            tooltip: 'ရှာဖွေရန်',
                            icon: Icon(Icons.arrow_forward_rounded, size: 16, color: palette.accent),
                            onPressed: () => _fetchCurrentPage(resetPage: true),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: palette.border),
                          ),
                        ),
                      ),
                    ),
                    _RecordsTabToggle(
                      showCitizens: _showCitizensTab,
                      palette: palette,
                      onChanged: (next) {
                        if (next == _showCitizensTab) return;
                        _closeFilterOverlay();
                        setState(() => _showCitizensTab = next);
                        _fetchCurrentPage(resetPage: true);
                      },
                    ),
                    // Whitelisted sort dropdown
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _showCitizensTab ? _citizenSort : _hhSort,
                          dropdownColor: palette.surface,
                          style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                          items: [
                            for (final opt in (_showCitizensTab ? _citizenSortOptions : _householdSortOptions))
                              DropdownMenuItem<String>(value: opt.$1, child: Text(opt.$2)),
                          ],
                          onChanged: (next) {
                            if (next == null) return;
                            setState(() {
                              if (_showCitizensTab) {
                                _citizenSort = next;
                              } else {
                                _hhSort = next;
                              }
                            });
                            _fetchCurrentPage(resetPage: true);
                          },
                        ),
                      ),
                    ),
                    _buildFilterButton(palette),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await showPersonFormDialog(context, dropOntoCanvas: false);
                        if (mounted) _fetchCurrentPage();
                      },
                      icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                      label: const Text('နိုင်ငံသားအသစ်', style: TextStyle(fontSize: 12.5)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () async {
                        await showHouseholdFormDialog(context);
                        if (mounted) _fetchCurrentPage();
                      },
                      icon: const Icon(Icons.add_home_work_outlined, size: 16),
                      label: const Text('အိမ်ထောင်စုအသစ်', style: TextStyle(fontSize: 12.5)),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ],
                ),

                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(fontSize: 12.5, color: palette.errorFg)),
                ],

                const SizedBox(height: 14),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : (_showCitizensTab
                          ? _buildCitizensList(controller, palette)
                          : _buildHouseholdsGrid(controller, palette)),
                ),
                const SizedBox(height: 10),
                _buildPaginationBar(palette),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterButton(MyanPassPalette palette) {
    final activeCount = _activeFilterCount;
    final hasActive = activeCount > 0;
    final highlighted = _filtersOpen || hasActive;

    return OutlinedButton.icon(
      key: _filterButtonKey,
      onPressed: _toggleFilterOverlay,
      icon: Icon(
        _filtersOpen ? Icons.filter_alt_rounded : Icons.filter_alt_outlined,
        size: 16,
        color: highlighted ? palette.accent : palette.textSecondary,
      ),
      label: Text(
        hasActive ? 'စစ်ထုတ်ရန် ($activeCount)' : 'စစ်ထုတ်ရန်',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.3,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          color: highlighted ? palette.accent : palette.textPrimary,
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: _filtersOpen
            ? palette.sidebarActiveBg.withAlpha(palette.isDark ? 150 : 255)
            : (hasActive ? palette.viewPillBg : palette.surface),
        side: BorderSide(color: highlighted ? palette.accent : palette.border),
      ),
    );
  }

  Widget _buildFilterOverlayContent(
    MyanPassPalette palette,
    void Function(VoidCallback mutate) refreshBoth,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
          child: Row(
            children: [
              Icon(Icons.filter_list_rounded, size: 17, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _showCitizensTab ? 'နိုင်ငံသားများ စစ်ထုတ်ရန်' : 'အိမ်ထောင်စုများ စစ်ထုတ်ရန်',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'စစ်ထုတ်မှုအကွက် ပိတ်မည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 18, color: palette.textMuted),
                onPressed: _closeFilterOverlay,
              ),
            ],
          ),
        ),
        Divider(height: 1, color: palette.borderSubtle),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 10,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _filterField(_regionCtrl, 'တိုင်းဒေသကြီး / ပြည်နယ်', 220, palette),
                _filterField(_cityCtrl, 'မြို့', 220, palette),
                _filterField(_townshipCtrl, 'မြို့နယ်', 220, palette),
                if (!_showCitizensTab) ...[
                  _dropdownBox<HouseholdRecordStatus?>(
                    value: _hhStatusFilter,
                    width: 220,
                    palette: palette,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('အခြေအနေအားလုံး')),
                      for (final s in HouseholdRecordStatus.values.where((v) => v != HouseholdRecordStatus.active))
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => refreshBoth(() => _hhStatusFilter = v),
                  ),
                  _filterField(_dateFromCtrl, 'စတင်သည့်ရက်', 220, palette, hintText: 'YYYY-MM-DD'),
                  _filterField(_dateToCtrl, 'ပြီးဆုံးသည့်ရက်', 220, palette, hintText: 'YYYY-MM-DD'),
                ] else ...[
                  _filterField(_hhSerialCtrl, 'အိမ်ထောင်စုအမှတ်စဉ်', 220, palette),
                  _filterField(_occupationCtrl, 'အလုပ်အကိုင်', 220, palette),
                  _dropdownBox<RecordStatus?>(
                    value: _citizenStatusFilter,
                    width: 220,
                    palette: palette,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('အခြေအနေအားလုံး')),
                      for (final s in RecordStatus.values.where((v) => v != RecordStatus.active))
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => refreshBoth(() => _citizenStatusFilter = v),
                  ),
                  _dropdownBox<MaritalStatusFilter?>(
                    value: _maritalFilter,
                    width: 220,
                    palette: palette,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('အိမ်ထောင်ရေး အခြေအနေအားလုံး')),
                      for (final m in MaritalStatusFilter.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (v) => refreshBoth(() => _maritalFilter = v),
                  ),
                  _dropdownBox<MembershipStatusFilter?>(
                    value: _membershipFilter,
                    width: 220,
                    palette: palette,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('အိမ်ထောင်စုဝင် အခြေအနေအားလုံး')),
                      for (final m in MembershipStatusFilter.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (v) => refreshBoth(() => _membershipFilter = v),
                  ),
                  _dropdownBox<bool?>(
                    value: _hasNrcFilter,
                    width: 220,
                    palette: palette,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('မှတ်ပုံတင် - အားလုံး')),
                      DropdownMenuItem(value: true, child: Text('မှတ်ပုံတင်ရှိသူ')),
                      DropdownMenuItem(value: false, child: Text('မှတ်ပုံတင်မရှိသေး')),
                    ],
                    onChanged: (v) => refreshBoth(() => _hasNrcFilter = v),
                  ),
                  _dropdownBox<String?>(
                    value: _sexFilter,
                    width: 220,
                    palette: palette,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('ကျား/မ - အားလုံး')),
                      DropdownMenuItem(value: 'M', child: Text('ကျား (M)')),
                      DropdownMenuItem(value: 'F', child: Text('မ (F)')),
                    ],
                    onChanged: (v) => refreshBoth(() => _sexFilter = v),
                  ),
                  _filterField(_minAgeCtrl, 'အနည်းဆုံး အသက်', 105, palette),
                  _filterField(_maxAgeCtrl, 'အများဆုံး အသက်', 105, palette),
                ],
              ],
            ),
          ),
        ),
        Divider(height: 1, color: palette.borderSubtle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              TextButton(
                onPressed: () {
                  _clearFilters();
                  _closeFilterOverlay();
                },
                child: const Text('စစ်ထုတ်မှုများ ရှင်းလင်းမည်'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  _fetchCurrentPage(resetPage: true);
                  _closeFilterOverlay();
                },
                style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                child: const Text('အသုံးပြုမည်'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filterField(
    TextEditingController ctrl,
    String label,
    double width,
    MyanPassPalette palette, {
    String? hintText,
  }) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: ctrl,
        onSubmitted: (_) {
          _fetchCurrentPage(resetPage: true);
          _closeFilterOverlay();
        },
        style: TextStyle(fontSize: 12, color: palette.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          hintText: hintText,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Widget _dropdownBox<T>({
    required T value,
    required MyanPassPalette palette,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    double? width,
  }) {
    return Container(
      width: width,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: width != null,
          dropdownColor: palette.surface,
          style: TextStyle(fontSize: 12, color: palette.textPrimary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildHouseholdsGrid(WorkstationController controller, MyanPassPalette palette) {
    final items = _householdPage?.content ?? const [];
    if (items.isEmpty) {
      return Center(
        child: Text(
          'လက်ရှိ ရှာဖွေမှုနှင့် စစ်ထုတ်မှုများအရ မှတ်တမ်း မတွေ့ရှိပါ။',
          style: TextStyle(fontSize: 13, color: palette.textMuted),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 900
            ? 3
            : (constraints.maxWidth >= 600 ? 2 : 1);
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 180,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final hh = items[index];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.home_work_outlined, size: 18, color: palette.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hh.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      if (hh.recordStatus != HouseholdRecordStatus.active)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: palette.surfaceSubtle,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            hh.recordStatus.label,
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: palette.textSecondary),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hh.locationSubtitle.isEmpty ? 'ပုံစံ ၆၆/၆ အိမ်ထောင်စု' : hh.locationSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: palette.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'အိမ်ထောင်စုဝင် ${hh.memberCount} ဦး'
                    '${hh.totalMaleReported != null || hh.totalFemaleReported != null ? '  ·  ကျား: ${hh.totalMaleReported ?? '—'} မ: ${hh.totalFemaleReported ?? '—'}' : ''}',
                    style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                  ),
                  const Spacer(),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          controller.setActiveSection(AppSection.linkageGraph);
                          controller.selectHouseholdForGraph(hh.serialNumber, summary: hh);
                        },
                        icon: const Icon(Icons.account_tree_outlined, size: 14),
                        label: const Text('ဇယား', style: TextStyle(fontSize: 11.5)),
                        style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          controller.setActiveSection(AppSection.crossCheck);
                          controller.runCrossCheck(
                            openDrawer: false,
                            overrideSerialNumber: hh.serialNumber,
                          );
                        },
                        icon: const Icon(Icons.fact_check_outlined, size: 14),
                        label: const Text('စစ်ဆေးမည်', style: TextStyle(fontSize: 11.5)),
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCitizensList(WorkstationController controller, MyanPassPalette palette) {
    final items = _citizenPage?.content ?? const [];
    if (items.isEmpty) {
      return Center(
        child: Text(
          'လက်ရှိ ရှာဖွေမှုနှင့် စစ်ထုတ်မှုများအရ မှတ်တမ်း မတွေ့ရှိပါ။',
          style: TextStyle(fontSize: 13, color: palette.textMuted),
        ),
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final node = items[index];
        final isNoNrc = node.nrcNumber == null || node.nrcNumber!.trim().isEmpty;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: palette.surfaceSubtle,
                child: Icon(
                  node.sex == 'F' ? Icons.person_outline_rounded : Icons.person_rounded,
                  size: 18,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            node.fullNameEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (node.fullNameMm != null && node.fullNameMm!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              node.fullNameMm!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                            ),
                          ),
                        ],
                        if (isNoNrc) ...[
                          const SizedBox(width: 8),
                          _Tag('မှတ်ပုံတင်မရှိသေး', palette.surfaceSubtle, palette.textMuted),
                        ],
                        if (node.recordStatus != RecordStatus.active) ...[
                          const SizedBox(width: 6),
                          _Tag(
                            node.recordStatus.label,
                            node.recordStatus == RecordStatus.deceased
                                ? (palette.isDark ? const Color(0xFF4C1D24) : const Color(0xFFFEE2E2))
                                : palette.surfaceSubtle,
                            node.recordStatus == RecordStatus.deceased
                                ? (palette.isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                                : palette.textSecondary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (node.nrcNumber != null && node.nrcNumber!.isNotEmpty) node.nrcNumber!,
                        if (node.serialNumber != null && node.serialNumber!.isNotEmpty) node.serialNumber!,
                        if (node.occupation != null && node.occupation!.isNotEmpty) node.occupation!,
                        if (node.currentCity != null && node.currentCity!.isNotEmpty) node.currentCity!,
                        node.compactLifespanOrAge,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  await showPersonFormDialog(context, editing: node, dropOntoCanvas: false);
                  if (mounted) _fetchCurrentPage();
                },
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('ပြင်ဆင်မည်', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: () {
                  controller.setActiveSection(AppSection.linkageGraph);
                  if (node.nrcNumber != null && node.nrcNumber!.isNotEmpty) {
                    controller.setLookupType(LookupType.nrc);
                    controller.searchStructured(node.nrcNumber!);
                  } else if (node.serialNumber != null && node.serialNumber!.isNotEmpty) {
                    controller.selectHouseholdForGraph(node.serialNumber!);
                  }
                },
                icon: const Icon(Icons.account_tree_outlined, size: 15),
                label: const Text('ဇယား', style: TextStyle(fontSize: 12)),
                style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaginationBar(MyanPassPalette palette) {
    final totalElements = _showCitizensTab
        ? (_citizenPage?.totalElements ?? 0)
        : (_householdPage?.totalElements ?? 0);
    final totalPages = _showCitizensTab
        ? (_citizenPage?.totalPages ?? 0)
        : (_householdPage?.totalPages ?? 0);
    final hasPrev = _showCitizensTab
        ? (_citizenPage?.hasPrevPage ?? false)
        : (_householdPage?.hasPrevPage ?? false);
    final hasNext = _showCitizensTab
        ? (_citizenPage?.hasNextPage ?? false)
        : (_householdPage?.hasNextPage ?? false);
    final displayPage = totalPages == 0 ? 0 : _page + 1;

    return Row(
      children: [
        Text(
          'စုစုပေါင်း ${_showCitizensTab ? 'နိုင်ငံသား' : 'အိမ်ထောင်စု'} $totalElements ခု',
          style: TextStyle(fontSize: 12, color: palette.textMuted),
        ),
        const Spacer(),
        DropdownButton<int>(
          value: _pageSize,
          dropdownColor: palette.surface,
          underline: const SizedBox.shrink(),
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
          items: const [
            DropdownMenuItem(value: 10, child: Text('၁၀ / စာမျက်နှာ')),
            DropdownMenuItem(value: 20, child: Text('၂၀ / စာမျက်နှာ')),
            DropdownMenuItem(value: 50, child: Text('၅၀ / စာမျက်နှာ')),
            DropdownMenuItem(value: 100, child: Text('၁၀၀ / စာမျက်နှာ')),
          ],
          onChanged: (next) {
            if (next != null) {
              setState(() => _pageSize = next);
              _fetchCurrentPage(resetPage: true);
            }
          },
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: hasPrev && !_loading
              ? () {
                  setState(() => _page--);
                  _fetchCurrentPage();
                }
              : null,
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('ယခင်'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'စာမျက်နှာ $displayPage / $totalPages',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary),
          ),
        ),
        OutlinedButton(
          onPressed: hasNext && !_loading
              ? () {
                  setState(() => _page++);
                  _fetchCurrentPage();
                }
              : null,
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('နောက်တစ်မျက်နှာ'),
        ),
      ],
    );
  }
}

class _RecordsTabToggle extends StatelessWidget {
  const _RecordsTabToggle({
    required this.showCitizens,
    required this.palette,
    required this.onChanged,
  });

  final bool showCitizens;
  final MyanPassPalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(
            label: 'အိမ်ထောင်စုများ',
            icon: Icons.home_work_outlined,
            selected: !showCitizens,
            onTap: () => onChanged(false),
          ),
          Container(width: 1, height: 40, color: palette.border),
          _segment(
            label: 'နိုင်ငံသားများ',
            icon: Icons.people_outline_rounded,
            selected: showCitizens,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }

  Widget _segment({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final bg = selected ? palette.sidebarActiveBg : Colors.transparent;
    final fg = selected
        ? (palette.isDark ? palette.textPrimary : palette.sidebarActiveFg)
        : palette.textSecondary;
    final iconColor = selected ? palette.sidebarActiveFg : palette.textMuted;

    return Material(
      color: bg,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.bg, this.fg);

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
      child: Text(
        label,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: fg, height: 1.3),
      ),
    );
  }
}
