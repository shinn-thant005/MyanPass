import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../state/workstation_controller.dart';
import '../theme/myanpass_theme.dart';
import 'tree_layout.dart';

/// Opens a sleek right-side slide-over sheet matching the minimal workstation style.
Future<T?> _showSlideOverSheet<T>({
  required BuildContext context,
  required Widget child,
  double width = 460,
}) {
  final outerPalette = MyanPassPalette.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'ပိတ်မည်',
    barrierColor: outerPalette.isDark ? const Color(0x88000000) : const Color(0x330F172A),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) {
      final palette = MyanPassPalette.of(dialogContext);
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: palette.surface,
          elevation: 16,
          shape: Border(left: BorderSide(color: palette.borderSubtle)),
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: child,
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, __, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return SlideTransition(
        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(curved),
        child: child,
      );
    },
  );
}

Future<MemberNode?> showPersonFormDialog(
  BuildContext context, {
  MemberNode? editing,
  bool allowHouseholdAssign = true,
  bool dropOntoCanvas = true,
}) {
  return _showSlideOverSheet<MemberNode>(
    context: context,
    child: _PersonFormSheet(
      editing: editing,
      allowHouseholdAssign: allowHouseholdAssign,
      dropOntoCanvas: dropOntoCanvas,
    ),
  );
}

Future<HouseholdCreatedResponse?> showHouseholdFormDialog(
  BuildContext context, {
  HouseholdHeader? editing,
}) {
  return _showSlideOverSheet<HouseholdCreatedResponse>(
    context: context,
    width: 490,
    child: _HouseholdFormSheet(editing: editing),
  );
}

Future<bool> showLinkRelationDialog(
  BuildContext context, {
  required MemberNode source,
  required MemberNode target,
}) async {
  final controller = context.read<WorkstationController>();
  RelationType selectedType = RelationType.spouse;
  bool submitting = false;
  String? error;

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final palette = MyanPassPalette.of(ctx);
        return AlertDialog(
          title: const Text('ချိတ်ဆက်မှု အတည်ပြုရန်', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${source.fullNameEn}" အား "${target.fullNameEn}" ၏ အောက်ပါဆက်စပ်မှုအဖြစ် ချိတ်ဆက်မည် -',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary, height: 1.35),
                ),
                const SizedBox(height: 10),
                SegmentedButton<RelationType>(
                  segments: [
                    for (final t in RelationType.values)
                      ButtonSegment<RelationType>(value: t, label: Text(t.label)),
                  ],
                  selected: {selectedType},
                  showSelectedIcon: false,
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) setState(() => selectedType = sel.first);
                  },
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('မလုပ်တော့ပါ'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setState(() {
                        submitting = true;
                        error = null;
                      });
                      final ok = await controller.linkRelation(
                        sourceMemberId: source.id,
                        targetMemberId: target.id,
                        relationType: selectedType,
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setState(() {
                          submitting = false;
                          error = controller.errorMessage ?? 'ချိတ်ဆက်၍ မရပါ။';
                        });
                      }
                    },
              child: Text(submitting ? 'ချိတ်ဆက်နေပါသည်...' : 'အတည်ပြုမည်'),
            ),
          ],
        );
      },
    ),
  );
  return result ?? false;
}

Future<bool> showMoveHouseholdDialog(
  BuildContext context, {
  required MemberNode member,
  required HouseholdFrame targetFrame,
}) async {
  final controller = context.read<WorkstationController>();
  final relController = TextEditingController(
    text: (member.relationshipToHead.isEmpty || member.relationshipToHead == 'Unassigned')
        ? 'Member'
        : member.relationshipToHead,
  );
  final reasonController = TextEditingController();
  bool submitting = false;
  String? error;

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final palette = MyanPassPalette.of(ctx);
        return AlertDialog(
          title: const Text('အိမ်ထောင်စုသို့ ပြောင်းရွှေ့မည်', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${member.fullNameEn}" အား ${targetFrame.serialNumber} သို့ ပြောင်းရွှေ့မည် -',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary, height: 1.35),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: relController,
                  decoration: const InputDecoration(
                    labelText: 'အိမ်ဦးစီးနှင့် တော်စပ်ပုံ',
                    hintText: 'Head, Wife, Son, Daughter, Member...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'အကြောင်းရင်း (ရွေးချယ်ခွင့်)',
                    hintText: 'ဥပမာ - ကွာရှင်းပြီး၊ အိမ်ထောင်ကျပြောင်းရွှေ့၊ ပြောင်းရွှေ့',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('မလုပ်တော့ပါ'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setState(() {
                        submitting = true;
                        error = null;
                      });
                      final ok = await controller.moveMemberToHousehold(
                        memberId: member.id,
                        targetHouseholdId: targetFrame.householdId,
                        relationshipToHead: relController.text.trim(),
                        reason: reasonController.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setState(() {
                          submitting = false;
                          error = controller.errorMessage ?? 'ပြောင်းရွှေ့၍ မရပါ။';
                        });
                      }
                    },
              child: Text(submitting ? 'ပြောင်းရွှေ့နေပါသည်...' : 'အတည်ပြုမည်'),
            ),
          ],
        );
      },
    ),
  );
  relController.dispose();
  reasonController.dispose();
  return result ?? false;
}

Future<bool> showDivorceConfirmDialog(
  BuildContext context, {
  required MemberNode member,
  MemberNode? spouse,
}) async {
  final controller = context.read<WorkstationController>();
  final endDateController = TextEditingController();
  final reasonController = TextEditingController();
  bool submitting = false;
  String? error;

  final spouseName = spouse?.fullNameEn ?? 'လက်ရှိ အိမ်ထောင်ဖက်';
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final palette = MyanPassPalette.of(ctx);
        return AlertDialog(
          title: const Text('ကွာရှင်းပြီးအဖြစ် မှတ်သားမည်', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${member.fullNameEn}" နှင့် "$spouseName" အား ကွာရှင်းပြီးအဖြစ် မှတ်သားမည်လား?\n'
                  'လက်ရှိ အိမ်ထောင်ဖက် ချိတ်ဆက်မှုကို မှတ်တမ်းဟောင်းတွင် သိမ်းဆည်းထားမည်ဖြစ်ပြီး သားသမီးများနှင့် မိဘချိတ်ဆက်မှုများကို မပြောင်းလဲပါ။',
                  style: TextStyle(fontSize: 12.5, color: palette.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: endDateController,
                  decoration: const InputDecoration(
                    labelText: 'ပြီးဆုံးသည့်ရက် (ရွေးချယ်ခွင့်)',
                    hintText: 'YYYY-MM-DD (မထည့်ပါက ယနေ့ရက်စွဲ)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'အကြောင်းရင်း / မှတ်ချက် (ရွေးချယ်ခွင့်)',
                    hintText: 'ဥပမာ - တရားရုံးအမိန့်၊ နှစ်ဦးသဘောတူ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(false), child: const Text('မလုပ်တော့ပါ')),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.isDark ? const Color(0xFFD97706) : const Color(0xFFB45309),
                foregroundColor: palette.isDark ? const Color(0xFF0F172A) : Colors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      final rawDate = endDateController.text.trim();
                      if (rawDate.isNotEmpty && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
                        setState(() => error = 'ရက်စွဲကို YYYY-MM-DD ပုံစံဖြင့် ထည့်သွင်းပါ။');
                        return;
                      }
                      setState(() {
                        submitting = true;
                        error = null;
                      });
                      final ok = await controller.divorceCurrentSpouse(
                        memberId: member.id,
                        endDate: rawDate.isEmpty ? null : rawDate,
                        reason: reasonController.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setState(() {
                          submitting = false;
                          error = controller.errorMessage ?? 'ကွာရှင်းမှတ်တမ်း သိမ်းဆည်း၍ မရပါ။';
                        });
                      }
                    },
              child: Text(submitting ? 'သိမ်းဆည်းနေပါသည်...' : 'ကွာရှင်းပြီး အတည်ပြုမည်'),
            ),
          ],
        );
      },
    ),
  );
  endDateController.dispose();
  reasonController.dispose();
  return result ?? false;
}

Future<bool> showManualLinkPickerDialog(BuildContext context, {required MemberNode source}) async {
  final controller = context.read<WorkstationController>();
  final searchController = TextEditingController();
  List<MemberLookupItem> results = const [];
  MemberLookupItem? selectedTarget;
  RelationType relationType = RelationType.spouse;
  bool searching = false;
  bool submitting = false;
  String? error;

  final done = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Future<void> runLookup() async {
          setState(() => searching = true);
          try {
            final fetched = await controller.lookupCitizens(searchController.text);
            if (!ctx.mounted) return;
            setState(() {
              results = fetched.where((m) => m.id != source.id).toList();
              searching = false;
            });
          } catch (_) {
            if (ctx.mounted) setState(() => searching = false);
          }
        }

        return AlertDialog(
          title: Text('${source.fullNameEn} နှင့် ချိတ်ဆက်မည်', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<RelationType>(
                  segments: [
                    for (final t in RelationType.values)
                      ButtonSegment<RelationType>(value: t, label: Text(t.label)),
                  ],
                  selected: {relationType},
                  showSelectedIcon: false,
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) setState(() => relationType = sel.first);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: searchController,
                  onSubmitted: (_) => runLookup(),
                  decoration: InputDecoration(
                    hintText: 'ချိတ်ဆက်မည့် နိုင်ငံသား ရှာဖွေရန် (အမည်၊ မှတ်ပုံတင်၊ HH-101)...',
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: searching
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.search_rounded),
                      onPressed: searching ? null : runLookup,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (results.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 190),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (_, idx) {
                        final item = results[idx];
                        final selected = selectedTarget?.id == item.id;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          title: Text(item.fullNameEn, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 11)),
                          trailing: selected
                              ? Icon(Icons.check_circle, size: 18, color: MyanPassPalette.of(ctx).accent)
                              : null,
                          onTap: () => setState(() => selectedTarget = item),
                        );
                      },
                    ),
                  ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(fontSize: 12, color: MyanPassPalette.of(ctx).errorFg)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(false), child: const Text('မလုပ်တော့ပါ')),
            FilledButton(
              onPressed: (selectedTarget == null || submitting)
                  ? null
                  : () async {
                      setState(() {
                        submitting = true;
                        error = null;
                      });
                      final ok = await controller.linkRelation(
                        sourceMemberId: source.id,
                        targetMemberId: selectedTarget!.id,
                        relationType: relationType,
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setState(() {
                          submitting = false;
                          error = controller.errorMessage ?? 'ချိတ်ဆက်မှု မအောင်မြင်ပါ။';
                        });
                      }
                    },
              child: Text(submitting ? 'ချိတ်ဆက်နေပါသည်...' : 'ချိတ်ဆက်မှု အတည်ပြုမည်'),
            ),
          ],
        );
      },
    ),
  );
  searchController.dispose();
  return done ?? false;
}

class _PersonFormSheet extends StatefulWidget {
  const _PersonFormSheet({
    this.editing,
    required this.allowHouseholdAssign,
    required this.dropOntoCanvas,
  });

  final MemberNode? editing;
  final bool allowHouseholdAssign;
  final bool dropOntoCanvas;

  @override
  State<_PersonFormSheet> createState() => _PersonFormSheetState();
}

class _PersonFormSheetState extends State<_PersonFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameEn;
  late final TextEditingController _nameMm;
  late final TextEditingController _dob;
  late final TextEditingController _nrc;
  late final TextEditingController _occupation;
  late final TextEditingController _currentCity;
  late final TextEditingController _originCity;
  late final TextEditingController _relationship;
  late final TextEditingController _race;
  late final TextEditingController _religion;
  late final TextEditingController _nationality;
  late final TextEditingController _aliases;
  late final TextEditingController _remark;
  late final TextEditingController _uid;
  late final TextEditingController _fatherRaw;
  late final TextEditingController _motherRaw;
  late final TextEditingController _dod;
  late final TextEditingController _deathRemark;

  String _sex = 'M';
  RecordStatus _recordStatus = RecordStatus.active;
  int? _selectedHouseholdId;
  bool _dropOnCanvas = true;
  bool _submitting = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameEn = TextEditingController(text: e?.fullNameEn ?? '');
    _nameMm = TextEditingController(text: e?.fullNameMm ?? '');
    _dob = TextEditingController(text: e?.dateOfBirth ?? '');
    _nrc = TextEditingController(text: e?.nrcNumber ?? '');
    _occupation = TextEditingController(text: e?.occupation ?? '');
    _currentCity = TextEditingController(text: e?.currentCity ?? '');
    _originCity = TextEditingController(text: e?.originCity ?? '');
    _relationship = TextEditingController(text: e?.relationshipToHead ?? 'Member');
    _race = TextEditingController(text: e?.race ?? '');
    _religion = TextEditingController(text: e?.religion ?? '');
    _nationality = TextEditingController(text: e?.nationality ?? 'Myanmar');
    _aliases = TextEditingController(text: e?.aliases ?? '');
    _remark = TextEditingController(text: e?.remark ?? '');
    _uid = TextEditingController(text: e?.uidNumber ?? '');
    _fatherRaw = TextEditingController(text: e?.fatherNameRaw ?? '');
    _motherRaw = TextEditingController(text: e?.motherNameRaw ?? '');
    _dod = TextEditingController(text: e?.dateOfDeath ?? '');
    _deathRemark = TextEditingController(text: e?.deathRemark ?? '');
    _sex = e?.sex ?? 'M';
    _recordStatus = e?.recordStatus ?? RecordStatus.active;
    _selectedHouseholdId = e?.householdId;
    _dropOnCanvas = widget.dropOntoCanvas;
  }

  @override
  void dispose() {
    for (final c in [
      _nameEn, _nameMm, _dob, _nrc, _occupation, _currentCity, _originCity,
      _relationship, _race, _religion, _nationality, _aliases, _remark,
      _uid, _fatherRaw, _motherRaw, _dod, _deathRemark,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final dobText = _emptyToNull(_dob.text);
    final payload = <String, dynamic>{
      'fullNameEn': _nameEn.text.trim(),
      'fullNameMm': _emptyToNull(_nameMm.text),
      'sex': _sex,
      'dateOfBirth': dobText,
      'nrcNumber': _emptyToNull(_nrc.text),
      'occupation': _emptyToNull(_occupation.text),
      'currentCity': _emptyToNull(_currentCity.text),
      'originCity': _emptyToNull(_originCity.text),
      'relationshipToHead': _emptyToNull(_relationship.text),
      'race': _emptyToNull(_race.text),
      'religion': _emptyToNull(_religion.text),
      'nationality': _emptyToNull(_nationality.text),
      'aliases': _emptyToNull(_aliases.text),
      'remark': _emptyToNull(_remark.text),
      'uidNumber': _emptyToNull(_uid.text),
      'fatherNameRaw': _emptyToNull(_fatherRaw.text),
      'motherNameRaw': _emptyToNull(_motherRaw.text),
      'recordStatus': _recordStatus.wireValue,
      'dateOfDeath': _recordStatus == RecordStatus.deceased ? _emptyToNull(_dod.text) : null,
      'deathRemark': _recordStatus == RecordStatus.deceased ? _emptyToNull(_deathRemark.text) : null,
      if (widget.editing == null && widget.allowHouseholdAssign && _selectedHouseholdId != null)
        'householdId': _selectedHouseholdId,
    };

    final controller = context.read<WorkstationController>();
    final result = widget.editing == null
        ? await controller.createMember(payload, dropOntoCanvas: _dropOnCanvas)
        : await controller.updateMember(widget.editing!.id, payload);

    if (!mounted) return;
    if (result != null) {
      Navigator.of(context).pop(result);
    } else {
      setState(() {
        _submitting = false;
        _serverError = controller.errorMessage ?? 'သိမ်းဆည်းမှု မအောင်မြင်ပါ။';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final households = context.watch<WorkstationController>().households;
    final isEdit = widget.editing != null;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Text(
                  isEdit ? 'နိုင်ငံသားမှတ်တမ်း ပြင်ဆင်မည်' : 'နိုင်ငံသားအသစ် (ပုံစံ ၆၆/၆)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: palette.textPrimary),
                ),
                const Spacer(),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: palette.textMuted)),
              ],
            ),
          ),
          Divider(height: 1, color: palette.borderSubtle),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const _FormSectionTitle('အခြေခံ အချက်အလက်များ'),
                  TextFormField(
                    controller: _nameEn,
                    decoration: const InputDecoration(labelText: 'အမည်အပြည့်အစုံ (အင်္ဂလိပ်) *', isDense: true, border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'အင်္ဂလိပ်အမည် ဖြည့်သွင်းရန် လိုအပ်ပါသည်' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameMm,
                    decoration: const InputDecoration(labelText: 'အမည်အပြည့်အစုံ (မြန်မာ)', isDense: true, border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _sex,
                          dropdownColor: palette.surface,
                          decoration: const InputDecoration(labelText: 'ကျား/မ *', isDense: true, border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'M', child: Text('ကျား (M)')),
                            DropdownMenuItem(value: 'F', child: Text('မ (F)')),
                          ],
                          onChanged: (v) => setState(() => _sex = v ?? 'M'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _dob,
                          decoration: const InputDecoration(
                            labelText: 'မွေးသက္ကရာဇ်',
                            hintText: 'YYYY-MM-DD',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v.trim()) ? null : 'YYYY-MM-DD ပုံစံသုံးပါ';
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nrc,
                    decoration: const InputDecoration(
                      labelText: 'မှတ်ပုံတင်အမှတ် (ရွေးချယ်ခွင့်)',
                      hintText: 'မှတ်ပုံတင်မရှိသေးသော ကလေးများအတွက် အလွတ်ထားပါ',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _occupation,
                    decoration: const InputDecoration(labelText: 'အလုပ်အကိုင်', isDense: true, border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _currentCity,
                          decoration: const InputDecoration(labelText: 'လက်ရှိနေထိုင်ရာမြို့', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _originCity,
                          decoration: const InputDecoration(labelText: 'ဇာတိမြို့', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),

                  if (!isEdit && widget.allowHouseholdAssign) ...[
                    const SizedBox(height: 18),
                    const _FormSectionTitle('အိမ်ထောင်စု သတ်မှတ်ခြင်း (ရွေးချယ်ခွင့်)'),
                    DropdownButtonFormField<int?>(
                      value: _selectedHouseholdId,
                      dropdownColor: palette.surface,
                      decoration: const InputDecoration(
                        labelText: 'ရှိပြီးသား အိမ်ထောင်စုသို့ ထည့်သွင်းမည်',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('မသတ်မှတ်ပါ / သီးခြား')),
                        for (final hh in households)
                          DropdownMenuItem<int?>(
                            value: hh.id,
                            child: Text('${hh.serialNumber} (${hh.township ?? ''})'),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedHouseholdId = v),
                    ),
                    const SizedBox(height: 12),
                  ],

                  TextFormField(
                    controller: _relationship,
                    decoration: const InputDecoration(
                      labelText: 'အိမ်ဦးစီးနှင့် တော်စပ်ပုံ',
                      hintText: 'Head, Wife, Son, Daughter, Member...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 14),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    iconColor: palette.accent,
                    collapsedIconColor: palette.textMuted,
                    title: Text(
                      'ပုံစံ ၆၆/၆ နှင့် e-ID ထပ်တိုး အချက်အလက်များ',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.accent, height: 1.3),
                    ),
                    children: [
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _race,
                              decoration: const InputDecoration(labelText: 'လူမျိုး', isDense: true, border: OutlineInputBorder()),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _religion,
                              decoration: const InputDecoration(labelText: 'ကိုးကွယ်သည့်ဘာသာ', isDense: true, border: OutlineInputBorder()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nationality,
                        decoration: const InputDecoration(labelText: 'နိုင်ငံသား', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _aliases,
                        decoration: const InputDecoration(labelText: 'အခြားအမည်များ (@)', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _fatherRaw,
                        decoration: const InputDecoration(labelText: 'ဖခင်အမည် (ပုံစံ ၆၆/၆ မူရင်း)', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _motherRaw,
                        decoration: const InputDecoration(labelText: 'မိခင်အမည် (e-ID ထပ်တိုး)', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _uid,
                        decoration: const InputDecoration(labelText: 'e-ID UID (ရွေးချယ်ခွင့်)', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<RecordStatus>(
                        value: _recordStatus,
                        dropdownColor: palette.surface,
                        decoration: const InputDecoration(labelText: 'အသက်ရှင်မှု / မှတ်တမ်းအခြေအနေ', isDense: true, border: OutlineInputBorder()),
                        items: [
                          for (final s in RecordStatus.values)
                            DropdownMenuItem(value: s, child: Text(s == RecordStatus.active ? 'ပုံမှန် (အသက်ရှင်လျက်)' : s.label)),
                        ],
                        onChanged: (v) => setState(() => _recordStatus = v ?? RecordStatus.active),
                      ),
                      if (_recordStatus == RecordStatus.deceased) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _dod,
                          decoration: const InputDecoration(
                            labelText: 'ကွယ်လွန်သည့်ရက် (ရွေးချယ်ခွင့်)',
                            hintText: 'YYYY-MM-DD',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v.trim()) ? null : 'YYYY-MM-DD ပုံစံသုံးပါ';
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _deathRemark,
                          decoration: const InputDecoration(
                            labelText: 'ကွယ်လွန်မှု မှတ်ချက် (ရွေးချယ်ခွင့်)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _remark,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'မှတ်ချက်', isDense: true, border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),

                  if (!isEdit)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: _dropOnCanvas,
                      title: const Text('ဇယားပေါ် တိုက်ရိုက်ထည့်သွင်းမည်', style: TextStyle(fontSize: 12.5)),
                      onChanged: (v) => setState(() => _dropOnCanvas = v ?? true),
                    ),

                  if (_serverError != null) ...[
                    const SizedBox(height: 10),
                    Text(_serverError!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, color: palette.borderSubtle),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('မလုပ်တော့ပါ')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'သိမ်းဆည်းနေပါသည်...' : (isEdit ? 'ပြင်ဆင်မှု သိမ်းဆည်းမည်' : 'နိုင်ငံသား ဖန်တီးမည်')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HouseholdFormSheet extends StatefulWidget {
  const _HouseholdFormSheet({this.editing});

  final HouseholdHeader? editing;

  @override
  State<_HouseholdFormSheet> createState() => _HouseholdFormSheetState();
}

class _HouseholdFormSheetState extends State<_HouseholdFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _serial;
  late final TextEditingController _thaKaSa;
  late final TextEditingController _laWa;
  late final TextEditingController _dateOfEntry;
  late final TextEditingController _houseNo;
  late final TextEditingController _street;
  late final TextEditingController _ward;
  late final TextEditingController _town;
  late final TextEditingController _township;
  late final TextEditingController _state;
  late final TextEditingController _policeStation;

  final List<MemberLookupItem> _attachedMembers = [];
  bool _dropOnCanvas = true;
  bool _submitting = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _serial = TextEditingController(text: e?.serialNumber ?? '');
    _thaKaSa = TextEditingController(text: e?.thaKaSaBlock ?? '');
    _laWa = TextEditingController(text: e?.laWaSheetNo ?? '');
    _dateOfEntry = TextEditingController(text: e?.dateOfEntry ?? '');
    _houseNo = TextEditingController(text: e?.houseNo ?? '');
    _street = TextEditingController(text: e?.street ?? '');
    _ward = TextEditingController(text: e?.ward ?? '');
    _town = TextEditingController(text: e?.town ?? '');
    _township = TextEditingController(text: e?.township ?? '');
    _state = TextEditingController(text: e?.stateDivision ?? '');
    _policeStation = TextEditingController(text: e?.policeStation ?? '');
  }

  @override
  void dispose() {
    for (final c in [_serial, _thaKaSa, _laWa, _dateOfEntry, _houseNo, _street, _ward, _town, _township, _state, _policeStation]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _emptyToNull(String text) => text.trim().isEmpty ? null : text.trim();

  Future<void> _pickExistingMember() async {
    final controller = context.read<WorkstationController>();
    final queryCtrl = TextEditingController();
    List<MemberLookupItem> matches = const [];
    bool loading = false;

    final picked = await showDialog<MemberLookupItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> doSearch() async {
            setState(() => loading = true);
            try {
              final list = await controller.lookupCitizens(queryCtrl.text);
              if (ctx.mounted) {
                setState(() {
                  matches = list;
                  loading = false;
                });
              }
            } catch (_) {
              if (ctx.mounted) setState(() => loading = false);
            }
          }

          return AlertDialog(
            title: const Text('ရှိပြီးသား နိုင်ငံသား ထည့်မည်', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: queryCtrl,
                    onSubmitted: (_) => doSearch(),
                    decoration: InputDecoration(
                      hintText: 'အမည်၊ မှတ်ပုံတင် သို့မဟုတ် HH-101 ရှာဖွေရန်...',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: loading
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.search_rounded),
                        onPressed: loading ? null : doSearch,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (matches.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: matches.length,
                        itemBuilder: (_, i) {
                          final item = matches[i];
                          return ListTile(
                            dense: true,
                            title: Text(item.fullNameEn, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 11)),
                            onTap: () => Navigator.of(ctx).pop(item),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('ပိတ်မည်')),
            ],
          );
        },
      ),
    );
    queryCtrl.dispose();
    if (picked != null && !_attachedMembers.any((m) => m.id == picked.id)) {
      setState(() => _attachedMembers.add(picked));
    }
  }

  Future<void> _createInlineNewMember() async {
    final created = await showPersonFormDialog(
      context,
      allowHouseholdAssign: false,
      dropOntoCanvas: false,
    );
    if (created != null && mounted && !_attachedMembers.any((m) => m.id == created.id)) {
      setState(() {
        _attachedMembers.add(
          MemberLookupItem(
            id: created.id,
            fullNameEn: created.fullNameEn,
            fullNameMm: created.fullNameMm,
            nrcNumber: created.nrcNumber,
            sex: created.sex,
          ),
        );
      });
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final payload = <String, dynamic>{
      'serialNumber': _emptyToNull(_serial.text),
      'thaKaSaBlock': _emptyToNull(_thaKaSa.text),
      'laWaSheetNo': _emptyToNull(_laWa.text),
      'dateOfEntry': _emptyToNull(_dateOfEntry.text),
      'houseNo': _emptyToNull(_houseNo.text),
      'street': _emptyToNull(_street.text),
      'ward': _emptyToNull(_ward.text),
      'town': _emptyToNull(_town.text),
      'township': _emptyToNull(_township.text),
      'stateDivision': _emptyToNull(_state.text),
      'policeStation': _emptyToNull(_policeStation.text),
      if (widget.editing == null && _attachedMembers.isNotEmpty)
        'existingMemberIds': _attachedMembers.map((m) => m.id).toList(),
    };

    final controller = context.read<WorkstationController>();
    if (widget.editing == null) {
      final created = await controller.createHousehold(payload, dropOntoCanvas: _dropOnCanvas);
      if (!mounted) return;
      if (created != null) {
        Navigator.of(context).pop(created);
      } else {
        setState(() {
          _submitting = false;
          _serverError = controller.errorMessage ?? 'သိမ်းဆည်းမှု မအောင်မြင်ပါ။';
        });
      }
    } else {
      final updated = await controller.updateHousehold(widget.editing!.id, payload);
      if (!mounted) return;
      if (updated != null) {
        Navigator.of(context).pop(HouseholdCreatedResponse(household: updated, members: const []));
      } else {
        setState(() {
          _submitting = false;
          _serverError = controller.errorMessage ?? 'ပြင်ဆင်မှု မအောင်မြင်ပါ။';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final isEdit = widget.editing != null;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Text(
                  isEdit ? 'အိမ်ထောင်စု ခေါင်းစဉ် ပြင်ဆင်မည်' : 'အိမ်ထောင်စုအသစ် (ပုံစံ ၆၆/၆)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: palette.textPrimary),
                ),
                const Spacer(),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: palette.textMuted)),
              ],
            ),
          ),
          Divider(height: 1, color: palette.borderSubtle),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const _FormSectionTitle('ခေါင်းစဉ်နှင့် လိပ်စာ'),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _serial,
                          decoration: const InputDecoration(labelText: 'အမှတ်စဉ်', hintText: 'HH-105', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _dateOfEntry,
                          decoration: const InputDecoration(labelText: 'စာရင်းသွင်းရက်', hintText: 'YYYY-MM-DD', isDense: true, border: OutlineInputBorder()),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v.trim()) ? null : 'YYYY-MM-DD ပုံစံသုံးပါ';
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _houseNo,
                          decoration: const InputDecoration(labelText: 'အိမ်အမှတ်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _street,
                          decoration: const InputDecoration(labelText: 'လမ်း', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _ward,
                          decoration: const InputDecoration(labelText: 'ရပ်ကွက်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _town,
                          decoration: const InputDecoration(labelText: 'မြို့', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _township,
                          decoration: const InputDecoration(labelText: 'မြို့နယ်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _state,
                          decoration: const InputDecoration(labelText: 'တိုင်းဒေသကြီး / ပြည်နယ်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _thaKaSa,
                          decoration: const InputDecoration(labelText: 'သကဆ အကွက်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _laWa,
                          decoration: const InputDecoration(labelText: 'လဝ စာရွက်အမှတ်', isDense: true, border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _policeStation,
                    decoration: const InputDecoration(labelText: 'ရဲစခန်း', isDense: true, border: OutlineInputBorder()),
                  ),

                  if (!isEdit) ...[
                    const SizedBox(height: 20),
                    const _FormSectionTitle('အိမ်ထောင်စုဝင်များ ထည့်သွင်းရန်'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickExistingMember,
                          icon: const Icon(Icons.person_search_outlined, size: 16),
                          label: const Text('ရှိပြီးသား နိုင်ငံသား ထည့်မည်', style: TextStyle(fontSize: 12)),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _createInlineNewMember,
                          icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                          label: const Text('+ နိုင်ငံသားအသစ် ဖန်တီးမည်', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_attachedMembers.isEmpty)
                      Text(
                        'ရွေးချယ်ခွင့် - အလွတ်ထားပါက အိမ်ထောင်စုဘောင်အလွတ်ကို ဇယားပေါ် ထည့်သွင်းပေးပါမည်။',
                        style: TextStyle(fontSize: 11.5, color: palette.textMuted, height: 1.35),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final m in _attachedMembers)
                            Chip(
                              label: Text(
                                '${m.fullNameEn}${m.nrcNumber != null ? ' (${m.nrcNumber})' : ''}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onDeleted: () => setState(() => _attachedMembers.removeWhere((x) => x.id == m.id)),
                            ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: _dropOnCanvas,
                      title: const Text('အိမ်ထောင်စုကို ဇယားပေါ် တိုက်ရိုက်ထည့်သွင်းမည်', style: TextStyle(fontSize: 12.5)),
                      onChanged: (v) => setState(() => _dropOnCanvas = v ?? true),
                    ),
                  ],

                  if (_serverError != null) ...[
                    const SizedBox(height: 10),
                    Text(_serverError!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, color: palette.borderSubtle),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('မလုပ်တော့ပါ')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'သိမ်းဆည်းနေပါသည်...' : (isEdit ? 'ပြင်ဆင်မှု သိမ်းဆည်းမည်' : 'အိမ်ထောင်စု ဖန်တီးမည်')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> showVitalStatusDialog(
  BuildContext context, {
  required MemberNode member,
  required bool targetDeceased,
}) async {
  final controller = context.read<WorkstationController>();
  final dodController = TextEditingController(text: member.dateOfDeath ?? '');
  final remarkController = TextEditingController(text: member.deathRemark ?? '');
  bool clearDod = !targetDeceased;
  bool submitting = false;
  String? error;

  final done = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final palette = MyanPassPalette.of(ctx);
        return AlertDialog(
          title: Text(
            targetDeceased ? 'ကွယ်လွန်သူအဖြစ် မှတ်သားမည်' : 'အသက်ရှင်လျက် အခြေအနေ ပြန်ပြောင်းမည်',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  targetDeceased
                      ? '"${member.fullNameEn}" အား မျိုးဆက်ပြပုံတွင် ကွယ်လွန်သူ အမှတ်အသား (X) နှင့် ကွယ်လွန်ချိန် အသက်ဖြင့် ဆက်လက်ပြသထားမည်ဖြစ်သည်။'
                      : '"${member.fullNameEn}" အား အသက်ရှင်လျက် အခြေအနေသို့ ပြန်လည်ပြောင်းလဲမည်လား?',
                  style: TextStyle(fontSize: 12.5, color: palette.textSecondary, height: 1.4),
                ),
                if (targetDeceased) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: dodController,
                    decoration: InputDecoration(
                      labelText: 'ကွယ်လွန်သည့်ရက် (ရွေးချယ်ခွင့်)',
                      hintText: 'YYYY-MM-DD',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: 'ရက်စွဲ ရွေးမည်',
                        icon: const Icon(Icons.calendar_today_outlined, size: 17),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            final y = picked.year.toString().padLeft(4, '0');
                            final m = picked.month.toString().padLeft(2, '0');
                            final d = picked.day.toString().padLeft(2, '0');
                            dodController.text = '$y-$m-$d';
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: remarkController,
                    decoration: const InputDecoration(
                      labelText: 'မှတ်ချက် (ရွေးချယ်ခွင့်)',
                      hintText: 'ဥပမာ - သဘာဝအလျောက် ကွယ်လွန်',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: clearDod,
                    title: const Text('မှတ်တမ်းတင်ထားသော ကွယ်လွန်သည့်ရက်ကို ဖယ်ရှားမည်', style: TextStyle(fontSize: 12)),
                    onChanged: (v) => setState(() => clearDod = v ?? true),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(fontSize: 12, color: palette.errorFg)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(false), child: const Text('မလုပ်တော့ပါ')),
            FilledButton(
              style: targetDeceased
                  ? FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF475569),
                      foregroundColor: Colors.white,
                    )
                  : null,
              onPressed: submitting
                  ? null
                  : () async {
                      final rawDod = dodController.text.trim();
                      if (targetDeceased && rawDod.isNotEmpty && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDod)) {
                        setState(() => error = 'ကွယ်လွန်သည့်ရက်ကို YYYY-MM-DD ပုံစံဖြင့် ထည့်သွင်းပါ။');
                        return;
                      }
                      setState(() {
                        submitting = true;
                        error = null;
                      });
                      final ok = await controller.updateVitalStatus(
                        memberId: member.id,
                        isDeceased: targetDeceased,
                        dateOfDeath: targetDeceased && rawDod.isNotEmpty ? rawDod : null,
                        deathRemark: targetDeceased ? remarkController.text.trim() : null,
                        clearDateOfDeath: !targetDeceased && clearDod,
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setState(() {
                          submitting = false;
                          error = controller.errorMessage ?? 'အသက်ရှင်မှု အခြေအနေ ပြောင်းလဲ၍ မရပါ။';
                        });
                      }
                    },
              child: Text(submitting ? 'ပြောင်းလဲနေပါသည်...' : (targetDeceased ? 'ကွယ်လွန်အဖြစ် မှတ်သားမည်' : 'အသက်ရှင်လျက် ပြန်ပြောင်းမည်')),
            ),
          ],
        );
      },
    ),
  );
  dodController.dispose();
  remarkController.dispose();
  return done ?? false;
}

class _FormSectionTitle extends StatelessWidget {
  const _FormSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          height: 1.3,
          fontWeight: FontWeight.w800,
          color: MyanPassPalette.of(context).accent,
        ),
      ),
    );
  }
}
