import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../models/graph_models.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';

/// Dedicated paginated Verification History page displaying immutable past
/// cross-check snapshots (severity, finding count, timestamp, full detail).
class HistoryView extends StatefulWidget {
  const HistoryView({super.key});

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  final TextEditingController _queryCtrl = TextEditingController();
  final TextEditingController _fromCtrl = TextEditingController();
  final TextEditingController _toCtrl = TextEditingController();

  Severity? _severityFilter;
  int _page = 0;
  int _size = 20;
  PageResponse<VerificationHistorySummary>? _pageData;
  VerificationHistoryDetail? _selectedDetail;
  bool _loadingList = false;
  bool _loadingDetail = false;
  String? _error;
  int _lastSeenRefreshToken = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadHistory(resetPage: true);
    });
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory({bool resetPage = false}) async {
    if (resetPage) _page = 0;
    final controller = context.read<WorkstationController>();
    setState(() {
      _loadingList = true;
      _error = null;
    });
    try {
      final result = await controller.fetchVerificationHistory(
        severity: _severityFilter,
        query: _queryCtrl.text,
        fromDate: _fromCtrl.text.trim().isEmpty ? null : _fromCtrl.text.trim(),
        toDate: _toCtrl.text.trim().isEmpty ? null : _toCtrl.text.trim(),
        page: _page,
        size: _size,
      );
      if (!mounted) return;
      setState(() => _pageData = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingList = false);
    }
  }

  Future<void> _openDetail(int id) async {
    final controller = context.read<WorkstationController>();
    setState(() => _loadingDetail = true);
    try {
      final detail = await controller.fetchVerificationHistoryDetail(id);
      if (!mounted) return;
      setState(() => _selectedDetail = detail);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  void _clearFilters() {
    _queryCtrl.clear();
    _fromCtrl.clear();
    _toCtrl.clear();
    setState(() => _severityFilter = null);
    _loadHistory(resetPage: true);
  }

  String _formatTimestamp(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _degreeLabel(int degree) {
    return switch (degree) {
      1 => '၁ ဆင့်',
      2 => '၂ ဆင့်',
      3 => '၃ ဆင့်',
      _ => 'ဆက်စပ်မှုအဆင့် $degree',
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorkstationController>();
    final palette = MyanPassPalette.of(context);

    // Refresh automatically when a new Cross-Check run completes or History case is requested.
    if (_lastSeenRefreshToken != controller.historyRefreshToken) {
      _lastSeenRefreshToken = controller.historyRefreshToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadHistory(resetPage: true);
      });
    }
    final requestedId = controller.requestedHistoryDetailId;
    if (requestedId != null) {
      controller.consumeRequestedHistoryDetailId();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openDetail(requestedId);
      });
    }

    return ColoredBox(
      color: palette.canvasBg,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filter bar
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: TextField(
                      controller: _queryCtrl,
                      onSubmitted: (_) => _loadHistory(resetPage: true),
                      style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'အိမ်ထောင်စုအမှတ် / မှတ်ပုံတင် ရှာဖွေရန်',
                        hintText: 'ဥပမာ - တမန-၀၁၄၈၂၅',
                        prefixIcon: Icon(Icons.search_rounded, size: 17, color: palette.textMuted),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Severity?>(
                        value: _severityFilter,
                        dropdownColor: palette.surface,
                        style: TextStyle(fontSize: 12.5, color: palette.textPrimary),
                        items: [
                          const DropdownMenuItem<Severity?>(value: null, child: Text('ပြင်းထန်မှုအဆင့် အားလုံး')),
                          for (final s in Severity.values)
                            DropdownMenuItem<Severity?>(value: s, child: Text(s.label)),
                        ],
                        onChanged: (next) {
                          setState(() => _severityFilter = next);
                          _loadHistory(resetPage: true);
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 145,
                    child: TextField(
                      controller: _fromCtrl,
                      style: TextStyle(fontSize: 12, color: palette.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'စတင်သည့်ရက်',
                        hintText: 'YYYY-MM-DD',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 145,
                    child: TextField(
                      controller: _toCtrl,
                      style: TextStyle(fontSize: 12, color: palette.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'ပြီးဆုံးသည့်ရက်',
                        hintText: 'YYYY-MM-DD',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: _loadingList ? null : () => _loadHistory(resetPage: true),
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('အသုံးပြုမည်'),
                  ),
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text('စစ်ထုတ်မှုများ ရှင်းလင်းမည်'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_error!, style: TextStyle(fontSize: 12.5, color: palette.errorFg)),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 900;
                  final listPane = _buildListPane(palette);
                  final detailPane = _selectedDetail != null || _loadingDetail
                      ? _buildDetailPane(controller, palette)
                      : null;

                  if (isWide && detailPane != null) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: listPane),
                        const SizedBox(width: 14),
                        SizedBox(width: 410, child: detailPane),
                      ],
                    );
                  }
                  if (detailPane != null) {
                    return Column(
                      children: [
                        Expanded(child: listPane),
                        const SizedBox(height: 12),
                        SizedBox(height: 290, child: detailPane),
                      ],
                    );
                  }
                  return listPane;
                },
              ),
            ),
            const SizedBox(height: 10),
            _buildPaginationBar(palette),
          ],
        ),
      ),
    );
  }

  Widget _buildListPane(MyanPassPalette palette) {
    final data = _pageData;
    if (_loadingList && data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (data == null || data.content.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_rounded, size: 40, color: palette.textMuted),
            const SizedBox(height: 8),
            Text(
              'ယခင် တိုက်ဆိုင်စစ်ဆေးခြင်း မှတ်တမ်း မတွေ့ရှိပါ။',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              'မှတ်တမ်းသိမ်းဆည်းရန် တိုက်ဆိုင်စစ်ဆေးခြင်း သို့မဟုတ် ဆက်စပ်မှုပြဇယားမှ စစ်ဆေးမှုတစ်ခု ပြုလုပ်ပါ။',
              style: TextStyle(fontSize: 12, color: palette.textMuted),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        itemCount: data.content.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: palette.borderSubtle),
        itemBuilder: (context, index) {
          final item = data.content[index];
          final selected = _selectedDetail?.id == item.id;
          final accent = palette.severityAccent(item.severity);
          return InkWell(
            onTap: () => _openDetail(item.id),
            child: Container(
              color: selected ? palette.sidebarActiveBg.withAlpha(110) : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 128,
                    child: Text(
                      _formatTimestamp(item.createdAt),
                      style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.subjectSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_degreeLabel(item.degree)} · ${item.viewMode.label} · ရမှတ် ${item.riskScore}/100'
                          '${item.status == VerificationStatus.failed ? ' · ${item.status.label}' : ''}',
                          style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: palette.severitySurface(item.severity),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: accent.withAlpha(120)),
                    ),
                    child: Text(
                      item.severity.label,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: accent),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 112,
                    child: Text(
                      'တွေ့ရှိချက် ${item.findingCount} ခု',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailPane(WorkstationController controller, MyanPassPalette palette) {
    if (_loadingDetail) {
      return Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final d = _selectedDetail!;
    final accent = palette.severityAccent(d.severity);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'အမှုတွဲ #${d.id} · ${d.subjectSummary}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: palette.textPrimary),
                ),
              ),
              IconButton(
                tooltip: 'အသေးစိတ် ပိတ်မည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 18, color: palette.textMuted),
                onPressed: () => setState(() => _selectedDetail = null),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  '${d.severity.label} · ${d.riskScore}/100',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'သိမ်းဆည်းချိန် ${_formatTimestamp(d.createdAt)} · စစ်ဆေးပြီးသူ ${d.checkedNodeCount} ဦး · ${d.aiStatus.badgeLabel}',
            style: TextStyle(fontSize: 11.5, height: 1.4, color: palette.textMuted),
          ),
          const SizedBox(height: 8),
          Text(
            (d.summary != null &&
                    d.summary!.trim().isNotEmpty &&
                    RegExp(r'[\u1000-\u109F]').hasMatch(d.summary!))
                ? d.summary!.trim()
                : (d.findings.isEmpty
                    ? 'ကွဲလွဲချက် မတွေ့ရှိပါ'
                    : 'တိုက်ဆိုင်စစ်ဆေးခြင်း ပြီးဆုံးပါပြီ — စစ်ဆေးချက် ${d.findings.length} ခု တွေ့ရှိပါသည်'),
            style: TextStyle(fontSize: 12.5, height: 1.45, color: palette.textPrimary),
          ),
          if (d.householdSerial != null && d.householdSerial!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  controller.setActiveSection(AppSection.linkageGraph);
                  controller.selectHouseholdForGraph(d.householdSerial!);
                },
                icon: const Icon(Icons.account_tree_outlined, size: 14),
                label: Text('${d.householdSerial} ဖွင့်မည်', style: const TextStyle(fontSize: 11.5)),
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.borderSubtle),
          const SizedBox(height: 10),
          Expanded(
            child: d.findings.isEmpty
                ? Center(
                    child: Text(
                      'ဤစစ်ဆေးမှုမှတ်တမ်းတွင် ကွဲလွဲချက် မတွေ့ရှိပါ။',
                      style: TextStyle(fontSize: 12.5, color: palette.textMuted),
                    ),
                  )
                : ListView.builder(
                    itemCount: d.findings.length,
                    itemBuilder: (context, idx) {
                      final f = d.findings[idx];
                      final fAccent = palette.severityAccent(f.severity);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: palette.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: fAccent.withAlpha(110)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${f.severity.label} · ${f.title}',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              f.description,
                              style: TextStyle(fontSize: 12, color: palette.textSecondary, height: 1.4),
                            ),
                            if (f.expectedValue != null || f.actualValue != null) ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (f.expectedValue != null)
                                    Text(
                                      'မျှော်မှန်းတန်ဖိုး: ${f.expectedValue}',
                                      style: TextStyle(
                                        fontSize: 10.8,
                                        height: 1.35,
                                        fontWeight: FontWeight.w700,
                                        color: palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                                      ),
                                    ),
                                  if (f.actualValue != null)
                                    Text(
                                      'တွေ့ရှိတန်ဖိုး: ${f.actualValue}',
                                      style: TextStyle(
                                        fontSize: 10.8,
                                        height: 1.35,
                                        fontWeight: FontWeight.w700,
                                        color: fAccent,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (f.recommendation != null && f.recommendation!.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                'အကြံပြုချက်: ${f.recommendation}',
                                style: TextStyle(
                                  fontSize: 11.2,
                                  height: 1.4,
                                  fontStyle: FontStyle.italic,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(MyanPassPalette palette) {
    final total = _pageData?.totalElements ?? 0;
    final totalPages = _pageData?.totalPages ?? 0;
    final currentDisplay = totalPages == 0 ? 0 : _page + 1;

    return Row(
      children: [
        Text(
          'စုစုပေါင်း စစ်ဆေးမှု $total ကြိမ်',
          style: TextStyle(fontSize: 12, color: palette.textMuted),
        ),
        const Spacer(),
        DropdownButton<int>(
          value: _size,
          dropdownColor: palette.surface,
          underline: const SizedBox.shrink(),
          style: TextStyle(fontSize: 12, color: palette.textSecondary),
          items: const [
            DropdownMenuItem(value: 10, child: Text('၁၀ / စာမျက်နှာ')),
            DropdownMenuItem(value: 20, child: Text('၂၀ / စာမျက်နှာ')),
            DropdownMenuItem(value: 50, child: Text('၅၀ / စာမျက်နှာ')),
          ],
          onChanged: (next) {
            if (next != null) {
              setState(() => _size = next);
              _loadHistory(resetPage: true);
            }
          },
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: (_pageData?.hasPrevPage ?? false) && !_loadingList
              ? () {
                  setState(() => _page--);
                  _loadHistory();
                }
              : null,
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('ယခင်'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'စာမျက်နှာ $currentDisplay / $totalPages',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.textPrimary),
          ),
        ),
        OutlinedButton(
          onPressed: (_pageData?.hasNextPage ?? false) && !_loadingList
              ? () {
                  setState(() => _page++);
                  _loadHistory();
                }
              : null,
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('နောက်တစ်မျက်နှာ'),
        ),
      ],
    );
  }
}
