import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/enums.dart';
import '../../services/scan_service.dart';
import '../../state/workstation_controller.dart';
import '../../theme/myanpass_theme.dart';

/// Upload-and-review UI for scanning Form 66/6 documents into editable
/// household/member create DTOs. OCR logic is strictly decoupled behind
/// [ScanService] (currently backed by [MockScanService]).
class ScanAddView extends StatefulWidget {
  const ScanAddView({super.key});

  @override
  State<ScanAddView> createState() => _ScanAddViewState();
}

class _ScanAddViewState extends State<ScanAddView> {
  SelectedDocumentImage? _selectedImage;
  ScanDocType _docType = ScanDocType.auto;
  ScannedHouseholdDraft? _draft;
  bool _isScanning = false;
  bool _isSaving = false;
  String? _statusMessage;
  String? _errorMessage;
  String? _savedSerial;

  // Household form controllers populated when a draft is scanned
  final TextEditingController _serialCtrl = TextEditingController();
  final TextEditingController _thaKaSaCtrl = TextEditingController();
  final TextEditingController _laWaCtrl = TextEditingController();
  final TextEditingController _dateCtrl = TextEditingController();
  final TextEditingController _houseNoCtrl = TextEditingController();
  final TextEditingController _streetCtrl = TextEditingController();
  final TextEditingController _wardCtrl = TextEditingController();
  final TextEditingController _townCtrl = TextEditingController();
  final TextEditingController _townshipCtrl = TextEditingController();
  final TextEditingController _stateCtrl = TextEditingController();
  final TextEditingController _policeCtrl = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      _serialCtrl,
      _thaKaSaCtrl,
      _laWaCtrl,
      _dateCtrl,
      _houseNoCtrl,
      _streetCtrl,
      _wardCtrl,
      _townCtrl,
      _townshipCtrl,
      _stateCtrl,
      _policeCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Selects a sample Form 66/6 image placeholder without extra file-picker packages.
  ///
  /// // TODO: Replace with `file_picker` or `image_picker` when ready:
  /// //   final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
  /// //   if (picked != null && picked.files.single.bytes != null) { ... }
  void _pickSampleImage() {
    setState(() {
      _selectedImage = SelectedDocumentImage(
        fileName: 'form_66_6_sample_hh205.png',
        bytes: Uint8List(0),
        mimeType: 'image/png',
        isSample: true,
      );
      _errorMessage = null;
      _statusMessage = 'နမူနာ ပုံစံ ၆၆/၆ ပုံရိပ် အဆင်သင့်ဖြစ်ပါပြီ။ အချက်အလက်များ ထုတ်ယူရန် "စာရွက်စကင်ဖတ်မည်" ကို နှိပ်ပါ။';
      _savedSerial = null;
    });
  }

  void _clearImage() {
    setState(() {
      _selectedImage = null;
      _draft = null;
      _statusMessage = null;
      _errorMessage = null;
      _savedSerial = null;
    });
  }

  void _populateControllersFromDraft(ScannedHouseholdDraft draft) {
    _serialCtrl.text = draft.serialNumber;
    _thaKaSaCtrl.text = draft.thaKaSaBlock;
    _laWaCtrl.text = draft.laWaSheetNo;
    _dateCtrl.text = draft.dateOfEntry;
    _houseNoCtrl.text = draft.houseNo;
    _streetCtrl.text = draft.street;
    _wardCtrl.text = draft.ward;
    _townCtrl.text = draft.town;
    _townshipCtrl.text = draft.township;
    _stateCtrl.text = draft.stateDivision;
    _policeCtrl.text = draft.policeStation;
  }

  ScanService _resolveScanService(BuildContext context) {
    try {
      return Provider.of<ScanService>(context, listen: false);
    } on ProviderNotFoundException {
      return const MockScanService();
    }
  }

  Future<void> _scanDocument() async {
    final image = _selectedImage;
    if (image == null) {
      setState(() => _errorMessage = 'ပုံစံ ၆၆/၆ ပုံရိပ်ကို ဦးစွာရွေးချယ်ပါ။');
      return;
    }

    final scanService = _resolveScanService(context);
    setState(() {
      _isScanning = true;
      _errorMessage = null;
      _statusMessage = null;
      _savedSerial = null;
    });

    try {
      final result = await scanService.scanDocumentImage(image, docType: _docType);
      if (!mounted) return;
      _populateControllersFromDraft(result);
      final summaryText = result.rawSummary.isNotEmpty
          ? result.rawSummary
          : 'အိမ်ထောင်စုဝင် ${result.members.length} ဦး ထုတ်ယူပြီးပါပြီ (ယုံကြည်ရမှု ${(result.confidence * 100).round()}%)။';
      setState(() {
        _draft = result;
        _statusMessage = '[${result.aiStatus}] $summaryText သိမ်းဆည်းမီ အချက်အလက်များကို ပြန်လည်စစ်ဆေး ပြင်ဆင်ပါ။';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'စကင်ဖတ်ခြင်း မအောင်မြင်ပါ: $e');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _saveToRecords() async {
    final draft = _draft;
    if (draft == null) return;

    draft.serialNumber = _serialCtrl.text;
    draft.thaKaSaBlock = _thaKaSaCtrl.text;
    draft.laWaSheetNo = _laWaCtrl.text;
    draft.dateOfEntry = _dateCtrl.text;
    draft.houseNo = _houseNoCtrl.text;
    draft.street = _streetCtrl.text;
    draft.ward = _wardCtrl.text;
    draft.town = _townCtrl.text;
    draft.township = _townshipCtrl.text;
    draft.stateDivision = _stateCtrl.text;
    draft.policeStation = _policeCtrl.text;

    for (final m in draft.members) {
      if (m.fullNameEn.trim().isEmpty) {
        setState(() => _errorMessage = 'သိမ်းဆည်းမီ အိမ်ထောင်စုဝင်တိုင်းအတွက် အင်္ဂလိပ်အမည် အပြည့်အစုံ ဖြည့်သွင်းရန် လိုအပ်ပါသည်။');
        return;
      }
    }

    final controller = context.read<WorkstationController>();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final createdHh = await controller.createHousehold(
        draft.toCreateHouseholdPayload(),
        dropOntoCanvas: false,
      );
      if (createdHh == null) {
        if (!mounted) return;
        setState(() => _errorMessage = controller.errorMessage ?? 'အိမ်ထောင်စု ဖန်တီး၍ မရပါ။');
        return;
      }

      int savedMembers = 0;
      for (final member in draft.members) {
        final createdMember = await controller.createMember(
          member.toCreatePayload(householdId: createdHh.household.id),
          dropOntoCanvas: false,
        );
        if (createdMember != null) savedMembers++;
      }

      if (!mounted) return;
      final serial = createdHh.household.serialNumber ?? 'HH#${createdHh.household.id}';
      setState(() {
        _savedSerial = serial;
        _statusMessage = 'အိမ်ထောင်စု $serial (အိမ်ထောင်စုဝင် $savedMembers ဦး) အား မှတ်တမ်းတွင် သိမ်းဆည်းပြီးပါပြီ။';
      });
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _addBlankMember() {
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      draft.members.add(
        ScannedMemberDraft(
          currentCity: _townCtrl.text.trim(),
          originCity: _townCtrl.text.trim(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = MyanPassPalette.of(context);
    final scanService = _resolveScanService(context);
    final controller = context.read<WorkstationController>();

    return ColoredBox(
      color: palette.canvasBg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Stub / adapter header note
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(Icons.document_scanner_outlined, size: 18, color: palette.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ပုံစံ ၆၆/၆ ဓာတ်ပုံကို တင်သွင်း၍ အိမ်ထောင်စုနှင့် အိမ်ထောင်စုဝင် အချက်အလက်များကို ထုတ်ယူပြီး သိမ်းဆည်းမီ ပြန်လည်စစ်ဆေး ပြင်ဆင်နိုင်ပါသည်။',
                        style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: scanService.isMock
                            ? palette.historyChipSelectedBg
                            : palette.viewPillBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        scanService.engineLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: scanService.isMock
                              ? palette.historyChipSelectedFg
                              : palette.viewPillFg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.errorBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.errorBorder),
                  ),
                  child: Text(_errorMessage!, style: TextStyle(fontSize: 12.5, color: palette.errorFg)),
                ),
                const SizedBox(height: 12),
              ],

              if (_statusMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _savedSerial != null
                        ? (palette.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5))
                        : palette.aiBannerBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _savedSerial != null
                          ? (palette.isDark ? const Color(0xFF059669) : const Color(0xFFA7F3D0))
                          : palette.aiBannerBorder,
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _savedSerial != null
                              ? (palette.isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46))
                              : palette.aiBannerFg,
                        ),
                      ),
                      if (_savedSerial != null)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            controller.setActiveSection(AppSection.linkageGraph);
                            controller.selectHouseholdForGraph(_savedSerial!);
                          },
                          icon: const Icon(Icons.account_tree_outlined, size: 15),
                          label: const Text('ဆက်စပ်မှုပြဇယားတွင် ဖွင့်မည်', style: TextStyle(fontSize: 12)),
                          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Step 1: Upload Drop Zone & Preview
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 820;
                  final uploadCard = _buildUploadCard(palette);
                  final reviewPanel = _buildReviewCard(palette);
                  if (isWide && _draft != null) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 340, child: uploadCard),
                        const SizedBox(width: 16),
                        Expanded(child: reviewPanel),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      uploadCard,
                      if (_draft != null) ...[
                        const SizedBox(height: 16),
                        reviewPanel,
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUploadCard(MyanPassPalette palette) {
    final image = _selectedImage;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '၁။ စာရွက်စာတမ်း ပုံရိပ်',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 12),
          CustomPaint(
            painter: _DashedBorderPainter(color: palette.border, radius: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickSampleImage,
              child: Container(
                height: 220,
                padding: const EdgeInsets.all(16),
                alignment: Alignment.center,
                child: image == null
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_upload_outlined, size: 36, color: palette.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            'ပုံစံ ၆၆/၆ ပုံရိပ်ကို ဤနေရာတွင် ထည့်သွင်းပါ\nသို့မဟုတ် နမူနာစာရွက် ရွေးချယ်ရန် နှိပ်ပါ',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: palette.textSecondary, height: 1.4),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'PNG / JPG · သီးခြားခွဲထားသော ScanService အဆက်',
                            style: TextStyle(fontSize: 11, color: palette.textMuted),
                          ),
                        ],
                      )
                    : _buildImagePreview(image, palette),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _isScanning ? null : _pickSampleImage,
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: Text(image == null ? 'နမူနာပုံစံ ဖွင့်မည်' : 'ပုံရိပ် ပြောင်းမည်', style: const TextStyle(fontSize: 12)),
              ),
              if (image != null)
                TextButton(
                  onPressed: _isScanning ? null : _clearImage,
                  child: const Text('ရှင်းလင်းမည်', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<ScanDocType>(
            value: _docType,
            dropdownColor: palette.surface,
            decoration: const InputDecoration(
              labelText: 'စာရွက်စာတမ်း အမျိုးအစား',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final t in ScanDocType.values)
                DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: _isScanning
                ? null
                : (v) {
                    if (v != null) setState(() => _docType = v);
                  },
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: (image == null || _isScanning) ? null : _scanDocument,
            icon: _isScanning
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.document_scanner_rounded, size: 17),
            label: Text(_isScanning ? 'စကင်ဖတ်နေပါသည်...' : 'စာရွက်စကင်ဖတ်မည်'),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePreview(SelectedDocumentImage image, MyanPassPalette palette) {
    if (!image.isSample && image.bytes.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(image.bytes, fit: BoxFit.contain),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(Icons.description_outlined, size: 18, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  image.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'ပုံစံ ၆၆/၆ အစမ်းမြင်ကွင်း (နမူနာ)',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: palette.accent),
          ),
          const SizedBox(height: 8),
          for (final w in const [0.95, 0.78, 0.88, 0.62, 0.84])
            FractionallySizedBox(
              widthFactor: w,
              child: Container(
                height: 7,
                margin: const EdgeInsets.only(bottom: 7),
                decoration: BoxDecoration(
                  color: palette.surfaceSubtle,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(MyanPassPalette palette) {
    final draft = _draft!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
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
              Text(
                '၂။ ထုတ်ယူရရှိသော အချက်အလက်များ စစ်ဆေးရန်',
                style: TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveToRecords,
                icon: _isSaving
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.save_outlined, size: 17),
                label: Text(_isSaving ? 'သိမ်းဆည်းနေပါသည်...' : 'မှတ်တမ်းတွင် သိမ်းဆည်းမည်'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (draft.warnings.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.historyChipSelectedBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.pillDivorcedBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final w in draft.warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• $w',
                        style: TextStyle(fontSize: 11.5, color: palette.historyChipSelectedFg),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            'အိမ်ထောင်စု ခေါင်းစဉ်အချက်အလက် (ပုံစံ ၆၆/၆)',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: palette.accent, height: 1.3),
          ),
          const SizedBox(height: 8),
          _TwoColFields(
            left: _LabeledInput(controller: _serialCtrl, label: 'အမှတ်စဉ်'),
            right: _LabeledInput(controller: _dateCtrl, label: 'စာရင်းသွင်းရက် (YYYY-MM-DD)'),
          ),
          _TwoColFields(
            left: _LabeledInput(controller: _thaKaSaCtrl, label: 'သကဆ အကွက်'),
            right: _LabeledInput(controller: _laWaCtrl, label: 'လဝ စာရွက်အမှတ်'),
          ),
          _TwoColFields(
            left: _LabeledInput(controller: _houseNoCtrl, label: 'အိမ်အမှတ်'),
            right: _LabeledInput(controller: _streetCtrl, label: 'လမ်း'),
          ),
          _TwoColFields(
            left: _LabeledInput(controller: _wardCtrl, label: 'ရပ်ကွက်'),
            right: _LabeledInput(controller: _townCtrl, label: 'မြို့'),
          ),
          _TwoColFields(
            left: _LabeledInput(controller: _townshipCtrl, label: 'မြို့နယ်'),
            right: _LabeledInput(controller: _stateCtrl, label: 'တိုင်းဒေသကြီး / ပြည်နယ်'),
          ),
          _LabeledInput(controller: _policeCtrl, label: 'ရဲစခန်း'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'ထုတ်ယူရရှိသော အိမ်ထောင်စုဝင်များ (${draft.members.length})',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: palette.accent, height: 1.3),
              ),
              TextButton.icon(
                onPressed: _addBlankMember,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('အိမ်ထောင်စုဝင် ထပ်ထည့်မည်', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < draft.members.length; i++)
            _MemberDraftEditor(
              key: ObjectKey(draft.members[i]),
              index: i,
              member: draft.members[i],
              palette: palette,
              onRemove: () => setState(() => draft.members.removeAt(i)),
            ),
        ],
      ),
    );
  }
}

class _MemberDraftEditor extends StatelessWidget {
  const _MemberDraftEditor({
    super.key,
    required this.index,
    required this.member,
    required this.palette,
    required this.onRemove,
  });

  final int index;
  final ScannedMemberDraft member;
  final MyanPassPalette palette;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'အိမ်ထောင်စုဝင် #${index + 1}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'အိမ်ထောင်စုဝင် ဖယ်ရှားမည်',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.delete_outline_rounded, size: 17, color: palette.textMuted),
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _TwoColFields(
            left: _DraftTextField(
              label: 'အမည်အပြည့်အစုံ (အင်္ဂလိပ်) *',
              initialValue: member.fullNameEn,
              onChanged: (v) => member.fullNameEn = v,
            ),
            right: _DraftTextField(
              label: 'အမည်အပြည့်အစုံ (မြန်မာ)',
              initialValue: member.fullNameMm,
              onChanged: (v) => member.fullNameMm = v,
            ),
          ),
          _TwoColFields(
            left: _DraftTextField(
              label: 'မှတ်ပုံတင် (ကလေးဖြစ်ပါက အလွတ်ထားပါ)',
              initialValue: member.nrcNumber,
              onChanged: (v) => member.nrcNumber = v,
            ),
            right: _DraftTextField(
              label: 'အိမ်ဦးစီးနှင့် တော်စပ်ပုံ',
              initialValue: member.relationshipToHead,
              onChanged: (v) => member.relationshipToHead = v,
            ),
          ),
          _TwoColFields(
            left: _DraftTextField(
              label: 'မွေးသက္ကရာဇ် (YYYY-MM-DD)',
              initialValue: member.dateOfBirth,
              onChanged: (v) => member.dateOfBirth = v,
            ),
            right: DropdownButtonFormField<String>(
              value: member.sex == 'F' ? 'F' : 'M',
              dropdownColor: palette.surface,
              decoration: const InputDecoration(
                labelText: 'ကျား/မ',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'M', child: Text('ကျား (M)')),
                DropdownMenuItem(value: 'F', child: Text('မ (F)')),
              ],
              onChanged: (v) => member.sex = v ?? 'M',
            ),
          ),
          _TwoColFields(
            left: _DraftTextField(
              label: 'အလုပ်အကိုင်',
              initialValue: member.occupation,
              onChanged: (v) => member.occupation = v,
            ),
            right: _DraftTextField(
              label: 'လက်ရှိနေထိုင်ရာမြို့',
              initialValue: member.currentCity,
              onChanged: (v) => member.currentCity = v,
            ),
          ),
          _TwoColFields(
            left: _DraftTextField(
              label: 'ဖခင်အမည် (မူရင်း)',
              initialValue: member.fatherNameRaw,
              onChanged: (v) => member.fatherNameRaw = v,
            ),
            right: _DraftTextField(
              label: 'မိခင်အမည် (မူရင်း)',
              initialValue: member.motherNameRaw,
              onChanged: (v) => member.motherNameRaw = v,
            ),
          ),
        ],
      ),
    );
  }
}

class _TwoColFields extends StatelessWidget {
  const _TwoColFields({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: 10),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _LabeledInput extends StatelessWidget {
  const _LabeledInput({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _DraftTextField extends StatelessWidget {
  const _DraftTextField({
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });

  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: initialValue,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      const dash = 6.0;
      const gap = 5.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
