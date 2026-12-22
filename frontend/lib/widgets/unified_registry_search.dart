import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';

/// Enterprise-standard unified server-side search widget for read-only e-ID
/// / Form 66/6 registry lookup. Supports Household Serial, NRC, e-ID UID,
/// and Burmese/English citizen names in a single debounced input with grouped
/// autocomplete results (NO full-table dropdown loading).
class UnifiedRegistrySearch extends StatefulWidget {
  const UnifiedRegistrySearch({
    super.key,
    this.width,
    this.height = 38,
    this.initialText,
    this.hintText = 'အိမ်ထောင်စုအမှတ်၊ မှတ်ပုံတင်၊ UID သို့မဟုတ် အမည်...',
    this.degreeOptions,
    this.selectedDegree,
    this.onDegreeChanged,
    this.onHouseholdSelected,
    this.onCitizenSelected,
    this.onSubmitRaw,
    this.onCleared,
    this.autoLoadHint = false,
  });

  final double? width;
  final double height;
  final String? initialText;
  final String hintText;
  final List<int>? degreeOptions;
  final int? selectedDegree;
  final ValueChanged<int>? onDegreeChanged;
  final ValueChanged<HouseholdSummary>? onHouseholdSelected;
  final ValueChanged<MemberLookupItem>? onCitizenSelected;
  final ValueChanged<String>? onSubmitRaw;
  final VoidCallback? onCleared;
  final bool autoLoadHint;

  @override
  State<UnifiedRegistrySearch> createState() => _UnifiedRegistrySearchState();
}

class _UnifiedRegistrySearchState extends State<UnifiedRegistrySearch> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();

  OverlayEntry? _overlayEntry;
  Timer? _debounce;
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _searchError;
  List<HouseholdSummary> _households = const [];
  List<MemberLookupItem> _citizens = const [];
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _textController.text = widget.initialText!;
    }
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant UnifiedRegistrySearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != oldWidget.initialText &&
        !_focusNode.hasFocus &&
        widget.initialText != null) {
      _textController.text = widget.initialText!;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _removeOverlay();
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      if (_textController.text.trim().isNotEmpty && (_hasSearched || _isSearching)) {
        _showOverlay();
      } else if (widget.autoLoadHint) {
        _scheduleSearch(_textController.text);
      }
    } else {
      Future<void>.delayed(const Duration(milliseconds: 160), () {
        if (mounted && !_focusNode.hasFocus) {
          _removeOverlay();
        }
      });
    }
  }

  void _scheduleSearch(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _requestSeq++;
      setState(() {
        _isSearching = false;
        _hasSearched = false;
        _searchError = null;
        _households = const [];
        _citizens = const [];
      });
      if (!widget.autoLoadHint) {
        _removeOverlay();
        return;
      }
    }

    _showOverlay();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _runSearch(trimmed);
    });
  }

  Future<void> _runSearch(String query) async {
    final seq = ++_requestSeq;
    if (!mounted) return;
    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    _rebuildOverlay();

    try {
      final controller = context.read<WorkstationController>();
      final results = await controller.searchRegistry(query);
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _households = results.households;
        _citizens = results.citizens;
        _hasSearched = true;
        _isSearching = false;
      });
      _rebuildOverlay();
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _searchError = e.toString();
        _hasSearched = true;
        _isSearching = false;
      });
      _rebuildOverlay();
    }
  }

  void _submitRaw() {
    final raw = _textController.text.trim();
    if (raw.isEmpty) return;
    _debounce?.cancel();
    _removeOverlay();
    _focusNode.unfocus();
    widget.onSubmitRaw?.call(raw);
  }

  void _selectHousehold(HouseholdSummary hh) {
    _debounce?.cancel();
    _textController.text = hh.serialNumber;
    _removeOverlay();
    _focusNode.unfocus();
    setState(() {});
    widget.onHouseholdSelected?.call(hh);
  }

  void _selectCitizen(MemberLookupItem item) {
    _debounce?.cancel();
    final label = (item.nrcNumber != null && item.nrcNumber!.trim().isNotEmpty)
        ? item.nrcNumber!.trim()
        : (item.fullNameMm?.trim().isNotEmpty == true ? item.fullNameMm!.trim() : item.fullNameEn);
    _textController.text = label;
    _removeOverlay();
    _focusNode.unfocus();
    setState(() {});
    widget.onCitizenSelected?.call(item);
  }

  void _clear() {
    _debounce?.cancel();
    _requestSeq++;
    _textController.clear();
    setState(() {
      _isSearching = false;
      _hasSearched = false;
      _searchError = null;
      _households = const [];
      _citizens = const [];
    });
    _removeOverlay();
    widget.onCleared?.call();
  }

  void _showOverlay() {
    if (_overlayEntry != null) {
      _rebuildOverlay();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _overlayEntry = OverlayEntry(builder: _buildPopover);
    overlay.insert(_overlayEntry!);
  }

  void _rebuildOverlay() {
    _overlayEntry?.markNeedsBuild();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Widget _buildPopover(BuildContext overlayContext) {
    final palette = MyanPassPalette.of(context);
    final renderBox = context.findRenderObject() as RenderBox?;
    final popoverWidth = renderBox != null ? renderBox.size.width.clamp(300.0, 520.0) : 360.0;

    return Positioned(
      width: popoverWidth,
      child: CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,
        offset: Offset(0, widget.height + 6),
        child: Material(
          elevation: 10,
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(maxHeight: 360),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildPopoverContent(palette),
          ),
        ),
      ),
    );
  }

  Widget _buildPopoverContent(MyanPassPalette palette) {
    if (_isSearching) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          children: [
            const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              'e-ID မှတ်တမ်းများ ရှာဖွေနေပါသည်...',
              style: TextStyle(fontSize: 12.2, color: palette.textMuted),
            ),
          ],
        ),
      );
    }

    if (_searchError != null) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          _searchError!,
          style: TextStyle(fontSize: 12, color: palette.errorFg),
        ),
      );
    }

    if (_hasSearched && _households.isEmpty && _citizens.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'ကိုက်ညီသော အိမ်ထောင်စု သို့မဟုတ် နိုင်ငံသား မှတ်တမ်း မတွေ့ရှိပါ။',
          style: TextStyle(fontSize: 12.2, color: palette.textMuted),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 6),
      shrinkWrap: true,
      children: [
        if (_households.isNotEmpty) ...[
          _GroupHeader(
            label: 'အိမ်ထောင်စုများ (${_households.length})',
            icon: Icons.home_work_outlined,
            palette: palette,
          ),
          for (final hh in _households)
            InkWell(
              onTap: () => _selectHousehold(hh),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: palette.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.home_outlined, size: 16, color: palette.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hh.displayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (hh.locationSubtitle.isNotEmpty)
                            Text(
                              hh.locationSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: palette.textMuted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${hh.memberCount} ဦး',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (_households.isNotEmpty && _citizens.isNotEmpty)
          Divider(height: 10, color: palette.borderSubtle),
        if (_citizens.isNotEmpty) ...[
          _GroupHeader(
            label: 'နိုင်ငံသားများ (${_citizens.length})',
            icon: Icons.badge_outlined,
            palette: palette,
          ),
          for (final person in _citizens)
            InkWell(
              onTap: () => _selectCitizen(person),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: palette.viewPillBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.person_outline_rounded, size: 16, color: palette.accentTeal),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (person.fullNameMm != null && person.fullNameMm!.trim().isNotEmpty)
                                ? '${person.fullNameMm} (${person.fullNameEn})'
                                : person.fullNameEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (person.subtitle.isNotEmpty)
                            Text(
                              person.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: palette.textMuted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final degrees = widget.degreeOptions;
    final activeDegree = widget.selectedDegree ?? (degrees != null && degrees.isNotEmpty ? degrees.first : null);

    final searchBox = CompositedTransformTarget(
      link: _layerLink,
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
            _removeOverlay();
            _focusNode.unfocus();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _focusNode.hasFocus ? palette.accent : palette.border,
              width: _focusNode.hasFocus ? 1.4 : 1.0,
            ),
          ),
          padding: const EdgeInsets.only(left: 10, right: 4),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 17, color: palette.textMuted),
              const SizedBox(width: 7),
              Expanded(
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  style: TextStyle(fontSize: 12.6, color: palette.textPrimary),
                  textInputAction: TextInputAction.search,
                  onChanged: (value) {
                    setState(() {});
                    _scheduleSearch(value);
                  },
                  onSubmitted: (_) => _submitRaw(),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: widget.hintText,
                    hintStyle: TextStyle(fontSize: 11.8, color: palette.textMuted),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              if (_isSearching)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 1.8),
                  ),
                )
              else if (_textController.text.isNotEmpty)
                IconButton(
                  tooltip: 'ရှင်းလင်းမည်',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(width: 26, height: 26),
                  icon: Icon(Icons.close_rounded, size: 15, color: palette.textMuted),
                  onPressed: _clear,
                ),
              if (degrees != null && degrees.isNotEmpty && activeDegree != null) ...[
                Container(
                  width: 1,
                  height: 20,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: palette.borderSubtle,
                ),
                PopupMenuButton<int>(
                  tooltip: 'ဆက်စပ်မှုအဆင့်',
                  color: palette.surface,
                  elevation: 4,
                  offset: Offset(0, widget.height),
                  onSelected: widget.onDegreeChanged,
                  itemBuilder: (_) => [
                    for (final d in degrees)
                      PopupMenuItem<int>(
                        value: d,
                        height: 34,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$d° အဆင့်',
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: d == activeDegree ? FontWeight.w700 : FontWeight.w500,
                                color: d == activeDegree ? palette.accent : palette.textPrimary,
                              ),
                            ),
                            if (d == activeDegree) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.check_rounded, size: 14, color: palette.accent),
                            ],
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$activeDegree°',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: palette.accent,
                          ),
                        ),
                        Icon(Icons.arrow_drop_down_rounded, size: 15, color: palette.textMuted),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.width != null) {
      return SizedBox(width: widget.width, child: searchBox);
    }
    return searchBox;
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.label,
    required this.icon,
    required this.palette,
  });

  final String label;
  final IconData icon;
  final MyanPassPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Row(
        children: [
          Icon(icon, size: 13.5, color: palette.textMuted),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.6,
              fontWeight: FontWeight.w800,
              color: palette.textMuted,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
