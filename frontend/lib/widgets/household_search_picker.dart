import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';

/// Reusable, debounced (~300ms) searchable household picker backed by
/// `GET /api/v1/households/search?q=<query>&page=<page>&size=<size>`.
/// Scales cleanly to thousands of households without static dropdown lists.
class HouseholdSearchPicker extends StatefulWidget {
  const HouseholdSearchPicker({
    super.key,
    this.selectedLabel,
    this.hintText = 'အိမ်ထောင်စု ရှာဖွေရန် (အမှတ်စဉ်၊ အိမ်ဦးစီး၊ မှတ်ပုံတင်)...',
    this.width = 270,
    this.pageSize = 20,
    required this.onSelected,
    this.onCleared,
  });

  final String? selectedLabel;
  final String hintText;
  final double width;
  final int pageSize;
  final ValueChanged<HouseholdSummary> onSelected;
  final VoidCallback? onCleared;

  @override
  State<HouseholdSearchPicker> createState() => _HouseholdSearchPickerState();
}

class _HouseholdSearchPickerState extends State<HouseholdSearchPicker> {
  final LayerLink _layerLink = LayerLink();
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();

  OverlayEntry? _overlayEntry;
  Timer? _debounce;

  List<HouseholdSummary> _items = const [];
  int _page = 0;
  int _totalPages = 0;
  int _totalElements = 0;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  bool _isOpen = false;
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _textCtrl.text = widget.selectedLabel ?? '';
    _focusNode.addListener(_handleFocusChange);
    _scrollCtrl.addListener(_handleScroll);
  }

  @override
  void didUpdateWidget(covariant HouseholdSearchPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && widget.selectedLabel != oldWidget.selectedLabel) {
      _textCtrl.text = widget.selectedLabel ?? '';
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _removeOverlay();
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    _scrollCtrl.removeListener(_handleScroll);
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus) {
      _openOverlay();
      _triggerSearch(query: _textCtrl.text, reset: true);
    } else {
      // Short delay so tap on overlay item completes before closing.
      Future<void>.delayed(const Duration(milliseconds: 160), () {
        if (mounted && !_focusNode.hasFocus) {
          _removeOverlay();
          if (widget.selectedLabel != null && _textCtrl.text != widget.selectedLabel) {
            _textCtrl.text = widget.selectedLabel!;
          }
        }
      });
    }
  }

  void _handleScroll() {
    if (!_scrollCtrl.hasClients || _loadingMore || _loading) return;
    if (_page + 1 >= _totalPages) return;
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 48) {
      _triggerSearch(query: _textCtrl.text, reset: false);
    }
  }

  void _onChanged(String value) {
    setState(() {});
    _openOverlay();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _triggerSearch(query: value, reset: true);
      }
    });
  }

  Future<void> _triggerSearch({required String query, required bool reset}) async {
    final controller = context.read<WorkstationController>();
    final nextPage = reset ? 0 : _page + 1;
    final seq = ++_requestSeq;

    if (reset) {
      _loading = true;
      _error = null;
    } else {
      _loadingMore = true;
    }
    _refreshOverlay();

    try {
      final result = await controller.searchHouseholdsPage(
        query: query,
        page: nextPage,
        size: widget.pageSize,
      );
      if (!mounted || seq != _requestSeq) return;
      _page = result.page;
      _totalPages = result.totalPages;
      _totalElements = result.totalElements;
      _items = reset ? result.content : [..._items, ...result.content];
      _error = null;
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      _error = e.toString();
    } finally {
      if (mounted && seq == _requestSeq) {
        _loading = false;
        _loadingMore = false;
        _refreshOverlay();
        setState(() {});
      }
    }
  }

  void _openOverlay() {
    if (_isOpen) {
      _refreshOverlay();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _isOpen = true;
    _overlayEntry = OverlayEntry(builder: _buildOverlay);
    overlay.insert(_overlayEntry!);
  }

  void _refreshOverlay() {
    _overlayEntry?.markNeedsBuild();
  }

  void _removeOverlay() {
    _isOpen = false;
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _selectItem(HouseholdSummary item) {
    _debounce?.cancel();
    _textCtrl.text = item.displayLabel;
    _removeOverlay();
    _focusNode.unfocus();
    widget.onSelected(item);
    setState(() {});
  }

  void _clearSelection() {
    _debounce?.cancel();
    _textCtrl.clear();
    _items = const [];
    _page = 0;
    _totalPages = 0;
    _totalElements = 0;
    widget.onCleared?.call();
    if (_focusNode.hasFocus) {
      _triggerSearch(query: '', reset: true);
    } else {
      _removeOverlay();
    }
    setState(() {});
  }

  Widget _buildOverlay(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final popupWidth = widget.width < 300 ? 300.0 : widget.width;

    return Positioned(
      width: popupWidth,
      child: CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,
        offset: const Offset(0, 42),
        child: Material(
          elevation: 6,
          color: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: _buildDropdownBody(palette),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownBody(MyanPassPalette palette) {
    if (_loading && _items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    }
    if (_error != null && _items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text(_error!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
      );
    }
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'ကိုက်ညီသော အိမ်ထောင်စု မတွေ့ရှိပါ။',
          style: TextStyle(fontSize: 12, color: palette.textMuted),
        ),
      );
    }

    final hasMore = _page + 1 < _totalPages;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ListView.separated(
            controller: _scrollCtrl,
            padding: const EdgeInsets.symmetric(vertical: 4),
            shrinkWrap: true,
            itemCount: _items.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: palette.borderSubtle),
            itemBuilder: (context, index) {
              final hh = _items[index];
              final loc = hh.locationSubtitle;
              return InkWell(
                onTap: () => _selectItem(hh),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            hh.serialNumber,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                            ),
                          ),
                          if (hh.headName != null && hh.headName!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                hh.headName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (loc.isNotEmpty || hh.memberCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            [
                              if (loc.isNotEmpty) loc,
                              '${hh.memberCount} ဦး',
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: palette.textMuted),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (hasMore || _loadingMore)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              border: Border(top: BorderSide(color: palette.borderSubtle)),
            ),
            child: _loadingMore
                ? const Center(
                    child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : TextButton(
                    onPressed: () => _triggerSearch(query: _textCtrl.text, reset: false),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: Text(
                      'ထပ်မံပြသမည် (${_items.length} / $_totalElements)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final showClear = _textCtrl.text.isNotEmpty || widget.selectedLabel != null;

    return CompositedTransformTarget(
      link: _layerLink,
      child: SizedBox(
        width: widget.width,
        height: 36,
        child: TextField(
          controller: _textCtrl,
          focusNode: _focusNode,
          onChanged: _onChanged,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: palette.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: palette.surface,
            hintText: widget.hintText,
            hintStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: palette.textMuted),
            prefixIcon: Icon(Icons.search_rounded, size: 16, color: palette.textMuted),
            prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.8)),
                  )
                : (showClear
                    ? IconButton(
                        tooltip: 'ရွေးချယ်မှု ရှင်းလင်းမည်',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close_rounded, size: 15, color: palette.textMuted),
                        onPressed: _clearSelection,
                      )
                    : Icon(Icons.unfold_more_rounded, size: 16, color: palette.textMuted)),
            suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: palette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: palette.border),
            ),
          ),
        ),
      ),
    );
  }
}
