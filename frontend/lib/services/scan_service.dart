import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/enums.dart';

enum ScanDocType {
  auto('AUTO', 'အလိုအလျောက်'),
  form666('FORM_66_6', 'ပုံစံ ၆၆/၆'),
  nrc('NRC', 'မှတ်ပုံတင်ကတ်');

  const ScanDocType(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static ScanDocType fromWire(String? value) {
    return ScanDocType.values.firstWhere(
      (t) => t.wireValue.toUpperCase() == (value ?? '').toUpperCase(),
      orElse: () => ScanDocType.form666,
    );
  }
}

/// Represents a document image selected for OCR / vision extraction.
/// Uses standard [Uint8List] so no external file/image picker package is required.
///
/// // TODO: When plugging in `file_picker` or `image_picker` later, convert the
/// // picked `XFile` / `PlatformFile` into a [SelectedDocumentImage] via `readAsBytes()`.
class SelectedDocumentImage {
  const SelectedDocumentImage({
    required this.fileName,
    required this.bytes,
    this.mimeType = 'image/png',
    this.isSample = false,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
  final bool isSample;
}

/// Editable member draft mapped directly to `POST /api/v1/citizens` DTO fields.
class ScannedMemberDraft {
  ScannedMemberDraft({
    this.fullNameEn = '',
    this.fullNameMm = '',
    this.sex = 'M',
    this.dateOfBirth = '',
    this.nrcNumber = '',
    this.occupation = '',
    this.currentCity = '',
    this.originCity = '',
    this.relationshipToHead = 'Member',
    this.race = '',
    this.religion = '',
    this.nationality = 'Myanmar',
    this.fatherNameRaw = '',
    this.motherNameRaw = '',
    this.uidNumber = '',
    this.remark = '',
    this.recordStatus = RecordStatus.active,
  });

  String fullNameEn;
  String fullNameMm;
  String sex;
  String dateOfBirth;
  String nrcNumber;
  String occupation;
  String currentCity;
  String originCity;
  String relationshipToHead;
  String race;
  String religion;
  String nationality;
  String fatherNameRaw;
  String motherNameRaw;
  String uidNumber;
  String remark;
  RecordStatus recordStatus;

  Map<String, dynamic> toCreatePayload({int? householdId}) {
    String? nullIfBlank(String s) => s.trim().isEmpty ? null : s.trim();
    return <String, dynamic>{
      'fullNameEn': fullNameEn.trim(),
      'fullNameMm': nullIfBlank(fullNameMm),
      'sex': sex,
      'dateOfBirth': nullIfBlank(dateOfBirth),
      'nrcNumber': nullIfBlank(nrcNumber),
      'occupation': nullIfBlank(occupation),
      'currentCity': nullIfBlank(currentCity),
      'originCity': nullIfBlank(originCity),
      'relationshipToHead': nullIfBlank(relationshipToHead) ?? 'Member',
      'race': nullIfBlank(race),
      'religion': nullIfBlank(religion),
      'nationality': nullIfBlank(nationality),
      'fatherNameRaw': nullIfBlank(fatherNameRaw),
      'motherNameRaw': nullIfBlank(motherNameRaw),
      'uidNumber': nullIfBlank(uidNumber),
      'remark': nullIfBlank(remark),
      'recordStatus': recordStatus.wireValue,
      if (householdId != null) 'householdId': householdId,
    };
  }

  factory ScannedMemberDraft.fromJson(Map<String, dynamic> json) {
    return ScannedMemberDraft(
      fullNameEn: (json['fullNameEn'] as String?) ?? '',
      fullNameMm: (json['fullNameMm'] as String?) ?? '',
      sex: (json['sex'] as String?) ?? 'M',
      dateOfBirth: (json['dateOfBirth'] as String?) ?? '',
      nrcNumber: (json['nrcNumber'] as String?) ?? '',
      occupation: (json['occupation'] as String?) ?? '',
      currentCity: (json['currentCity'] as String?) ?? '',
      originCity: (json['originCity'] as String?) ?? '',
      relationshipToHead: (json['relationshipToHead'] as String?) ?? 'Member',
      race: (json['race'] as String?) ?? '',
      religion: (json['religion'] as String?) ?? '',
      nationality: (json['nationality'] as String?) ?? 'Myanmar',
      fatherNameRaw: (json['fatherNameRaw'] as String?) ?? '',
      motherNameRaw: (json['motherNameRaw'] as String?) ?? '',
      uidNumber: (json['uidNumber'] as String?) ?? '',
      remark: (json['remark'] as String?) ?? '',
      recordStatus: RecordStatus.fromWire(json['recordStatus'] as String?),
    );
  }
}

/// Editable household + members draft mapped to `POST /api/v1/households`
/// followed by `POST /api/v1/citizens` for each extracted member.
class ScannedHouseholdDraft {
  ScannedHouseholdDraft({
    this.docType = ScanDocType.form666,
    this.serialNumber = '',
    this.thaKaSaBlock = '',
    this.laWaSheetNo = '',
    this.dateOfEntry = '',
    this.houseNo = '',
    this.street = '',
    this.ward = '',
    this.town = '',
    this.township = '',
    this.stateDivision = '',
    this.policeStation = '',
    this.rawSummary = '',
    List<String>? warnings,
    this.aiStatus = 'DEGRADED_MOCK',
    this.confidence = 0.0,
    this.isMock = false,
    List<ScannedMemberDraft>? members,
  })  : warnings = warnings ?? <String>[],
        members = members ?? <ScannedMemberDraft>[];

  ScanDocType docType;
  String serialNumber;
  String thaKaSaBlock;
  String laWaSheetNo;
  String dateOfEntry;
  String houseNo;
  String street;
  String ward;
  String town;
  String township;
  String stateDivision;
  String policeStation;
  String rawSummary;
  final List<String> warnings;
  String aiStatus;
  double confidence;
  bool isMock;
  final List<ScannedMemberDraft> members;

  Map<String, dynamic> toCreateHouseholdPayload() {
    String? nullIfBlank(String s) => s.trim().isEmpty ? null : s.trim();
    return <String, dynamic>{
      'serialNumber': nullIfBlank(serialNumber),
      'thaKaSaBlock': nullIfBlank(thaKaSaBlock),
      'laWaSheetNo': nullIfBlank(laWaSheetNo),
      'dateOfEntry': nullIfBlank(dateOfEntry),
      'houseNo': nullIfBlank(houseNo),
      'street': nullIfBlank(street),
      'ward': nullIfBlank(ward),
      'town': nullIfBlank(town),
      'township': nullIfBlank(township),
      'stateDivision': nullIfBlank(stateDivision),
      'policeStation': nullIfBlank(policeStation),
    };
  }

  factory ScannedHouseholdDraft.fromJson(Map<String, dynamic> json) {
    final hh = (json['household'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final rawMembers = (json['members'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(ScannedMemberDraft.fromJson)
        .toList();
    final rawWarnings = (json['warnings'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList();
    final status = (json['aiStatus'] as String?) ?? 'DEGRADED_MOCK';
    final mockFlag = (json['isMock'] as bool?) ?? status.toUpperCase().contains('MOCK');
    return ScannedHouseholdDraft(
      docType: ScanDocType.fromWire(json['docType'] as String?),
      serialNumber: (hh['serialNumber'] as String?) ?? '',
      thaKaSaBlock: (hh['thaKaSaBlock'] as String?) ?? '',
      laWaSheetNo: (hh['laWaSheetNo'] as String?) ?? '',
      dateOfEntry: (hh['dateOfEntry'] as String?) ?? '',
      houseNo: (hh['houseNo'] as String?) ?? '',
      street: (hh['street'] as String?) ?? '',
      ward: (hh['ward'] as String?) ?? '',
      town: (hh['town'] as String?) ?? '',
      township: (hh['township'] as String?) ?? '',
      stateDivision: (hh['stateDivision'] as String?) ?? '',
      policeStation: (hh['policeStation'] as String?) ?? '',
      rawSummary: (json['rawSummary'] as String?) ?? '',
      warnings: rawWarnings,
      aiStatus: status,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      isMock: mockFlag,
      members: rawMembers,
    );
  }
}

/// Abstract document-scanning port backed by Spring Boot's
/// `POST /api/v1/documents/extract` proxy (with safe offline fallback).
abstract class ScanService {
  bool get isMock;
  String get engineLabel;

  Future<ScannedHouseholdDraft> scanDocumentImage(
    SelectedDocumentImage image, {
    ScanDocType docType = ScanDocType.auto,
  });
}

/// Live HTTP client calling Spring Boot `POST /api/v1/documents/extract`
/// (`multipart/form-data`). Automatically falls back to [MockScanService]
/// when offline or if the backend endpoint cannot be reached.
class HttpScanService implements ScanService {
  HttpScanService({
    String? baseUrl,
    Dio? dio,
    MockScanService? fallback,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ??
                    const String.fromEnvironment(
                      'API_BASE_URL',
                      defaultValue: 'http://localhost:8080',
                    ),
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 125),
                headers: const {
                  'Accept': 'application/json',
                  'X-Actor-Id': 'flutter-workstation',
                },
              ),
            ),
        _fallback = fallback ?? const MockScanService();

  final Dio _dio;
  final MockScanService _fallback;

  @override
  bool get isMock => false;

  @override
  String get engineLabel => 'BACKEND စကင် API';

  @override
  Future<ScannedHouseholdDraft> scanDocumentImage(
    SelectedDocumentImage image, {
    ScanDocType docType = ScanDocType.auto,
  }) async {
    // If user clicked the built-in synthetic sample with 0 bytes, use local stub cleanly.
    if (image.isSample && image.bytes.isEmpty) {
      return _fallback.scanDocumentImage(image, docType: docType);
    }

    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          image.bytes,
          filename: image.fileName,
        ),
        'docType': docType.wireValue,
      });

      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/documents/extract',
        data: formData,
        queryParameters: {'docType': docType.wireValue},
      );
      final data = response.data;
      if (data == null) {
        throw DioException(
          requestOptions: response.requestOptions,
          message: 'Empty response from /api/v1/documents/extract',
        );
      }
      return ScannedHouseholdDraft.fromJson(data);
    } on DioException catch (e) {
      final draft = await _fallback.scanDocumentImage(image, docType: docType);
      draft.warnings.insert(
        0,
        'နောက်ခံ စကင်စနစ်သို့ ချိတ်ဆက်၍ မရပါ (${e.type.name}) — အော့ဖ်လိုင်း အစမ်းဒေတာမူကြမ်းကို ပြသထားပါသည်။',
      );
      return draft;
    }
  }
}

/// Deterministic local stub returning sample Form 66/6 or NRC extracted fields.
class MockScanService implements ScanService {
  const MockScanService();

  @override
  bool get isMock => true;

  @override
  String get engineLabel => 'အစမ်းဒေတာ (အော့ဖ်လိုင်း)';

  @override
  Future<ScannedHouseholdDraft> scanDocumentImage(
    SelectedDocumentImage image, {
    ScanDocType docType = ScanDocType.auto,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 550));
    final effectiveType = docType == ScanDocType.auto ? ScanDocType.form666 : docType;

    if (effectiveType == ScanDocType.nrc) {
      return ScannedHouseholdDraft(
        docType: ScanDocType.nrc,
        rawSummary: '${image.fileName} မှ မှတ်ပုံတင်ကတ် အစမ်းမူကြမ်း (DEGRADED_MOCK)',
        warnings: const ['အော့ဖ်လိုင်း/အစမ်းမူကြမ်းသာ ဖြစ်ပါသည် — သိမ်းဆည်းမီ အချက်အလက်အားလုံးကို ပြန်လည်စစ်ဆေးပါ။'],
        aiStatus: 'DEGRADED_MOCK',
        confidence: 0.50,
        isMock: true,
        members: [
          ScannedMemberDraft(
            fullNameEn: 'U Zaw Min Htike',
            fullNameMm: 'ဦးဇော်မင်းထိုက်',
            sex: 'M',
            dateOfBirth: '1984-06-11',
            nrcNumber: '9/MaYaMa(N)098412',
            occupation: 'Civil Engineer',
            currentCity: 'Mandalay',
            originCity: 'Sagaing',
            relationshipToHead: 'Member',
            race: 'Bamar',
            religion: 'Buddhist',
            nationality: 'Myanmar',
            fatherNameRaw: 'U Tun Lin',
            remark: 'Scanned from ${image.fileName}',
          ),
        ],
      );
    }

    return ScannedHouseholdDraft(
      docType: ScanDocType.form666,
      serialNumber: 'HH-205',
      thaKaSaBlock: 'TKS-4B',
      laWaSheetNo: 'LW-019',
      dateOfEntry: '2026-12-20',
      houseNo: '42',
      street: '62nd Street',
      ward: 'Chanayethazan',
      town: 'Mandalay',
      township: 'Chanayethazan',
      stateDivision: 'Mandalay Region',
      policeStation: 'No. 8 Police Station',
      rawSummary: '${image.fileName} မှ ပုံစံ ၆၆/၆ အစမ်းမူကြမ်း (DEGRADED_MOCK)',
      warnings: const ['အော့ဖ်လိုင်း/အစမ်းမူကြမ်းသာ ဖြစ်ပါသည် — သိမ်းဆည်းမီ အချက်အလက်အားလုံးကို ပြန်လည်စစ်ဆေးပါ။'],
      aiStatus: 'DEGRADED_MOCK',
      confidence: 0.91,
      isMock: true,
      members: [
        ScannedMemberDraft(
          fullNameEn: 'U Zaw Min Htike',
          fullNameMm: 'ဦးဇော်မင်းထိုက်',
          sex: 'M',
          dateOfBirth: '1984-06-11',
          nrcNumber: '9/MaYaMa(N)098412',
          occupation: 'Civil Engineer',
          currentCity: 'Mandalay',
          originCity: 'Sagaing',
          relationshipToHead: 'Head',
          race: 'Bamar',
          religion: 'Buddhist',
          nationality: 'Myanmar',
          fatherNameRaw: 'U Tun Lin',
          motherNameRaw: 'Daw Hlaing',
          remark: 'Scanned from ${image.fileName}',
        ),
        ScannedMemberDraft(
          fullNameEn: 'Daw Su Mon',
          fullNameMm: 'ဒေါ်စုမွန်',
          sex: 'F',
          dateOfBirth: '1987-09-24',
          nrcNumber: '9/MaYaMa(N)104218',
          occupation: 'School Teacher',
          currentCity: 'Mandalay',
          originCity: 'Mandalay',
          relationshipToHead: 'Wife',
          race: 'Bamar',
          religion: 'Buddhist',
          nationality: 'Myanmar',
          fatherNameRaw: 'U Myint Swe',
          motherNameRaw: 'Daw Aye',
        ),
        ScannedMemberDraft(
          fullNameEn: 'Maung Khant Nyi',
          fullNameMm: 'မောင်ခန့်ညီ',
          sex: 'M',
          dateOfBirth: '2016-03-08',
          nrcNumber: '',
          occupation: 'Student',
          currentCity: 'Mandalay',
          originCity: 'Mandalay',
          relationshipToHead: 'Son',
          race: 'Bamar',
          religion: 'Buddhist',
          nationality: 'Myanmar',
          fatherNameRaw: 'U Zaw Min Htike',
          motherNameRaw: 'Daw Su Mon',
          remark: 'Minor without NRC',
        ),
      ],
    );
  }
}
