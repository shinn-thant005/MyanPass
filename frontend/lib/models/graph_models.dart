import 'enums.dart';

class HouseholdSummary {
  const HouseholdSummary({
    required this.id,
    required this.serialNumber,
    this.headName,
    this.ward,
    this.town,
    this.township,
    this.stateDivision,
    this.totalMaleReported,
    this.totalFemaleReported,
    required this.memberCount,
    this.recordStatus = HouseholdRecordStatus.active,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String serialNumber;
  final String? headName;
  final String? ward;
  final String? town;
  final String? township;
  final String? stateDivision;
  final int? totalMaleReported;
  final int? totalFemaleReported;
  final int memberCount;
  final HouseholdRecordStatus recordStatus;
  final String? createdAt;
  final String? updatedAt;

  String get displayLabel {
    final parts = <String>[
      serialNumber,
      if (headName != null && headName!.trim().isNotEmpty) headName!.trim(),
    ];
    if (parts.length == 1) {
      final loc = (township != null && township!.trim().isNotEmpty)
          ? township!.trim()
          : (town != null && town!.trim().isNotEmpty ? town!.trim() : (stateDivision?.trim() ?? ''));
      if (loc.isNotEmpty) parts.add(loc);
    }
    return parts.join(' · ');
  }

  String get locationSubtitle {
    return [
      if (township != null && township!.trim().isNotEmpty) township!.trim(),
      if (town != null && town!.trim().isNotEmpty && town!.trim() != township?.trim()) town!.trim(),
      if (stateDivision != null && stateDivision!.trim().isNotEmpty) stateDivision!.trim(),
    ].join(' · ');
  }

  factory HouseholdSummary.fromJson(Map<String, dynamic> json) {
    return HouseholdSummary(
      id: (json['id'] as num).toInt(),
      serialNumber: (json['serialNumber'] as String?) ?? 'HH-${json['id']}',
      headName: json['headName'] as String?,
      ward: json['ward'] as String?,
      town: json['town'] as String?,
      township: json['township'] as String?,
      stateDivision: json['stateDivision'] as String?,
      totalMaleReported: (json['totalMaleReported'] as num?)?.toInt(),
      totalFemaleReported: (json['totalFemaleReported'] as num?)?.toInt(),
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      recordStatus: HouseholdRecordStatus.fromWire(json['recordStatus'] as String?),
      createdAt: json['createdAt'] as String?,
      updatedAt: json['updatedAt'] as String?,
    );
  }
}

class HouseholdHeader {
  const HouseholdHeader({
    required this.id,
    this.serialNumber,
    this.thaKaSaBlock,
    this.laWaSheetNo,
    this.dateOfEntry,
    this.houseNo,
    this.floorNo,
    this.roomNo,
    this.buildingNo,
    this.street,
    this.ward,
    this.villageTract,
    this.village,
    this.town,
    this.township,
    this.policeStation,
    this.stateDivision,
    this.totalMaleReported,
    this.totalFemaleReported,
    this.lastInspectedDate,
    this.formEdition,
    this.officerTitle,
    this.officerSignedDate,
    this.formSlipNo,
  });

  final int id;
  final String? serialNumber;
  final String? thaKaSaBlock;
  final String? laWaSheetNo;
  final String? dateOfEntry;
  final String? houseNo;
  final String? floorNo;
  final String? roomNo;
  final String? buildingNo;
  final String? street;
  final String? ward;
  final String? villageTract;
  final String? village;
  final String? town;
  final String? township;
  final String? policeStation;
  final String? stateDivision;
  final int? totalMaleReported;
  final int? totalFemaleReported;
  final String? lastInspectedDate;
  final String? formEdition;
  final String? officerTitle;
  final String? officerSignedDate;
  final String? formSlipNo;

  String get formattedAddress {
    final parts = <String>[
      if (buildingNo != null && buildingNo!.isNotEmpty) buildingNo!,
      if (floorNo != null && floorNo!.isNotEmpty) floorNo!,
      if (roomNo != null && roomNo!.isNotEmpty) 'အခန်း $roomNo',
      if (houseNo != null && houseNo!.isNotEmpty) 'အိမ်အမှတ် $houseNo',
      if (street != null && street!.isNotEmpty) street!,
      if (ward != null && ward!.isNotEmpty) '$ward ရပ်ကွက်',
      if (village != null && village!.isNotEmpty) village!,
      if (villageTract != null && villageTract!.isNotEmpty) villageTract!,
      if (town != null && town!.isNotEmpty && town != township) town!,
      if (township != null && township!.isNotEmpty) '$township မြို့နယ်',
      if (stateDivision != null && stateDivision!.isNotEmpty) stateDivision!,
    ];
    return parts.isEmpty ? '—' : parts.join(', ');
  }

  factory HouseholdHeader.fromJson(Map<String, dynamic> json) {
    return HouseholdHeader(
      id: (json['id'] as num).toInt(),
      serialNumber: json['serialNumber'] as String?,
      thaKaSaBlock: json['thaKaSaBlock'] as String?,
      laWaSheetNo: json['laWaSheetNo'] as String?,
      dateOfEntry: json['dateOfEntry'] as String?,
      houseNo: json['houseNo'] as String?,
      floorNo: json['floorNo'] as String?,
      roomNo: json['roomNo'] as String?,
      buildingNo: json['buildingNo'] as String?,
      street: json['street'] as String?,
      ward: json['ward'] as String?,
      villageTract: json['villageTract'] as String?,
      village: json['village'] as String?,
      town: json['town'] as String?,
      township: json['township'] as String?,
      policeStation: json['policeStation'] as String?,
      stateDivision: json['stateDivision'] as String?,
      totalMaleReported: (json['totalMaleReported'] as num?)?.toInt(),
      totalFemaleReported: (json['totalFemaleReported'] as num?)?.toInt(),
      lastInspectedDate: json['lastInspectedDate'] as String?,
      formEdition: json['formEdition'] as String?,
      officerTitle: json['officerTitle'] as String?,
      officerSignedDate: json['officerSignedDate'] as String?,
      formSlipNo: json['formSlipNo'] as String?,
    );
  }
}

class MemberNode {
  const MemberNode({
    required this.id,
    required this.householdId,
    this.serialNumber,
    required this.srNo,
    required this.degree,
    required this.primaryLabel,
    required this.secondaryLabel,
    this.fullNameMm,
    required this.fullNameEn,
    this.aliases,
    this.dobDay,
    this.dobMonth,
    this.dobYear,
    this.dateOfBirth,
    required this.sex,
    this.fatherNameRaw,
    this.fatherId,
    this.motherNameRaw,
    this.motherId,
    this.spouseId,
    required this.relationshipToHead,
    this.occupation,
    this.nrcTownshipCode,
    this.nrcSymbol,
    this.nrcSerial,
    this.nrcNumber,
    this.race,
    this.nationality,
    this.religion,
    this.remark,
    this.uidNumber,
    this.currentCity,
    this.originCity,
    this.recordStatus = RecordStatus.active,
    this.rawSourceJson,
    this.household,
    this.dateOfDeath,
    this.deathRemark,
    this.isDeceased = false,
    this.age,
    this.ageDisplay,
    this.nrcForeignerNo,
  });

  final int id;
  final int? householdId;
  final String? serialNumber;
  final int srNo;
  final int degree;
  final String primaryLabel;
  final String secondaryLabel;
  final String? fullNameMm;
  final String fullNameEn;
  final String? aliases;
  final int? dobDay;
  final int? dobMonth;
  final int? dobYear;
  final String? dateOfBirth;
  final String sex;
  final String? fatherNameRaw;
  final int? fatherId;
  final String? motherNameRaw;
  final int? motherId;
  final int? spouseId;
  final String relationshipToHead;
  final String? occupation;
  final String? nrcTownshipCode;
  final String? nrcSymbol;
  final String? nrcSerial;
  final String? nrcNumber;
  final String? race;
  final String? nationality;
  final String? religion;
  final String? remark;
  final String? uidNumber;
  final String? currentCity;
  final String? originCity;
  final RecordStatus recordStatus;
  final String? rawSourceJson;
  final HouseholdHeader? household;
  final String? dateOfDeath;
  final String? deathRemark;
  final bool isDeceased;
  final int? age;
  final String? ageDisplay;
  final String? nrcForeignerNo;

  bool get effectiveDeceased => isDeceased || recordStatus == RecordStatus.deceased;

  String get compactAgeText {
    if (ageDisplay != null && ageDisplay!.trim().isNotEmpty) return ageDisplay!.trim();
    return effectiveDeceased ? 'ကွယ်လွန်' : 'အသက် —';
  }

  String get compactLifespanOrAge {
    final birthYear = dateOfBirth != null && dateOfBirth!.length >= 4
        ? dateOfBirth!.substring(0, 4)
        : dobYear?.toString();
    final deathYear = dateOfDeath != null && dateOfDeath!.length >= 4
        ? dateOfDeath!.substring(0, 4)
        : null;
    if (effectiveDeceased) {
      if (birthYear != null && deathYear != null) {
        return age != null ? '$birthYear–$deathYear · အသက် $age' : '$birthYear–$deathYear';
      }
      if (birthYear != null) return 'ကွယ်လွန် · မွေးနှစ် $birthYear';
      return 'ကွယ်လွန်';
    }
    return compactAgeText;
  }

  bool get isMinorWithoutNrc => (nrcNumber == null || nrcNumber!.isEmpty) && recordStatus == RecordStatus.active;

  String get formattedDobParts {
    final d = dobDay?.toString().padLeft(2, '0') ?? '??';
    final m = dobMonth?.toString().padLeft(2, '0') ?? '??';
    final y = dobYear?.toString() ?? '????';
    return '$d / $m / $y';
  }

  /// Client-side projection matching Spring Boot's HouseholdGraphMapper so toggling
  /// viewMode preserves custom dragged node positions with zero flicker.
  String projectedPrimaryLabel(ViewMode mode) {
    switch (mode) {
      case ViewMode.standard:
        if (fullNameMm != null && fullNameMm!.trim().isNotEmpty) {
          return fullNameMm!.trim();
        }
        return fullNameEn.trim().isNotEmpty ? fullNameEn.trim() : 'အမည်မသိ နိုင်ငံသား';
      case ViewMode.profession:
        return (occupation != null && occupation!.trim().isNotEmpty)
            ? occupation!.trim()
            : 'အလုပ်အကိုင်မဖော်ပြထား';
      case ViewMode.city:
        return (currentCity != null && currentCity!.trim().isNotEmpty)
            ? currentCity!.trim()
            : 'မြို့မဖော်ပြထား';
      case ViewMode.originCity:
        return (originCity != null && originCity!.trim().isNotEmpty)
            ? originCity!.trim()
            : 'ဇာတိမြို့မဖော်ပြထား';
      case ViewMode.race:
        return (race != null && race!.trim().isNotEmpty)
            ? race!.trim()
            : 'လူမျိုးမဖော်ပြထား';
      case ViewMode.nationality:
        return (nationality != null && nationality!.trim().isNotEmpty)
            ? nationality!.trim()
            : 'နိုင်ငံသားမဖော်ပြထား';
      case ViewMode.religion:
        return (religion != null && religion!.trim().isNotEmpty)
            ? religion!.trim()
            : 'ဘာသာမဖော်ပြထား';
    }
  }

  String projectedSecondaryLabel(ViewMode mode) {
    switch (mode) {
      case ViewMode.standard:
        return fullNameEn.trim().isNotEmpty
            ? fullNameEn.trim()
            : relationshipToHead;
      case ViewMode.profession:
      case ViewMode.city:
      case ViewMode.originCity:
      case ViewMode.race:
      case ViewMode.nationality:
      case ViewMode.religion:
        return (fullNameMm != null && fullNameMm!.trim().isNotEmpty)
            ? fullNameMm!.trim()
            : (fullNameEn.trim().isNotEmpty ? fullNameEn.trim() : relationshipToHead);
    }
  }

  factory MemberNode.fromJson(Map<String, dynamic> json) {
    return MemberNode(
      id: (json['id'] as num).toInt(),
      householdId: (json['householdId'] as num?)?.toInt(),
      serialNumber: json['serialNumber'] as String?,
      srNo: (json['srNo'] as num?)?.toInt() ?? 0,
      degree: (json['degree'] as num?)?.toInt() ?? 0,
      primaryLabel: (json['primaryLabel'] as String?) ?? (json['fullNameEn'] as String? ?? 'Unknown'),
      secondaryLabel: (json['secondaryLabel'] as String?) ?? '',
      fullNameMm: json['fullNameMm'] as String?,
      fullNameEn: (json['fullNameEn'] as String?) ?? 'Unknown',
      aliases: json['aliases'] as String?,
      dobDay: (json['dobDay'] as num?)?.toInt(),
      dobMonth: (json['dobMonth'] as num?)?.toInt(),
      dobYear: (json['dobYear'] as num?)?.toInt(),
      dateOfBirth: json['dateOfBirth'] as String?,
      sex: (json['sex'] as String?) ?? 'M',
      fatherNameRaw: json['fatherNameRaw'] as String?,
      fatherId: (json['fatherId'] as num?)?.toInt(),
      motherNameRaw: json['motherNameRaw'] as String?,
      motherId: (json['motherId'] as num?)?.toInt(),
      spouseId: (json['spouseId'] as num?)?.toInt(),
      relationshipToHead: (json['relationshipToHead'] as String?) ?? 'Member',
      occupation: json['occupation'] as String?,
      nrcTownshipCode: json['nrcTownshipCode'] as String?,
      nrcSymbol: json['nrcSymbol'] as String?,
      nrcSerial: json['nrcSerial'] as String?,
      nrcNumber: json['nrcNumber'] as String?,
      race: json['race'] as String?,
      nationality: json['nationality'] as String?,
      religion: json['religion'] as String?,
      remark: json['remark'] as String?,
      uidNumber: json['uidNumber'] as String?,
      currentCity: json['currentCity'] as String?,
      originCity: json['originCity'] as String?,
      recordStatus: RecordStatus.fromWire(json['recordStatus'] as String?),
      rawSourceJson: json['rawSourceJson'] as String?,
      household: json['household'] is Map<String, dynamic>
          ? HouseholdHeader.fromJson(json['household'] as Map<String, dynamic>)
          : null,
      dateOfDeath: json['dateOfDeath'] as String?,
      deathRemark: json['deathRemark'] as String?,
      isDeceased: (json['isDeceased'] as bool?) ??
          (RecordStatus.fromWire(json['recordStatus'] as String?) == RecordStatus.deceased),
      age: (json['age'] as num?)?.toInt(),
      ageDisplay: json['ageDisplay'] as String?,
      nrcForeignerNo: json['nrcForeignerNo'] as String?,
    );
  }
}

class GraphEdge {
  const GraphEdge({
    required this.sourceId,
    required this.targetId,
    required this.edgeType,
    this.label,
    required this.crossHousehold,
    this.status,
    this.endDate,
    this.reason,
  });

  final int sourceId;
  final int targetId;
  final EdgeType edgeType;
  final String? label;
  final bool crossHousehold;
  final String? status;
  final String? endDate;
  final String? reason;

  factory GraphEdge.fromJson(Map<String, dynamic> json) {
    return GraphEdge(
      sourceId: (json['sourceId'] as num).toInt(),
      targetId: (json['targetId'] as num).toInt(),
      edgeType: EdgeType.fromWire(json['edgeType'] as String?),
      label: json['label'] as String?,
      crossHousehold: (json['crossHousehold'] as bool?) ?? false,
      status: json['status'] as String?,
      endDate: json['endDate'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

class GraphResponse {
  const GraphResponse({
    required this.rootRef,
    required this.viewMode,
    required this.degree,
    required this.householdCount,
    required this.nodes,
    required this.edges,
  });

  final String rootRef;
  final ViewMode viewMode;
  final int degree;
  final int householdCount;
  final List<MemberNode> nodes;
  final List<GraphEdge> edges;

  MemberNode? findNodeById(int? id) {
    if (id == null) return null;
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
  }

  factory GraphResponse.fromJson(Map<String, dynamic> json) {
    return GraphResponse(
      rootRef: (json['rootRef'] as String?) ?? '',
      viewMode: ViewMode.fromWire(json['viewMode'] as String?),
      degree: (json['degree'] as num?)?.toInt() ?? 2,
      householdCount: (json['householdCount'] as num?)?.toInt() ?? 0,
      nodes: (json['nodes'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MemberNode.fromJson)
          .toList(),
      edges: (json['edges'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(GraphEdge.fromJson)
          .toList(),
    );
  }
}

class QueryFilter {
  const QueryFilter({
    this.profession,
    this.currentCity,
    this.originCity,
    this.sex,
    this.recordStatus,
  });

  final String? profession;
  final String? currentCity;
  final String? originCity;
  final String? sex;
  final String? recordStatus;

  factory QueryFilter.fromJson(Map<String, dynamic> json) {
    return QueryFilter(
      profession: json['profession'] as String?,
      currentCity: json['currentCity'] as String?,
      originCity: json['originCity'] as String?,
      sex: json['sex'] as String?,
      recordStatus: json['recordStatus'] as String?,
    );
  }
}

class ParsedIntent {
  const ParsedIntent({
    this.nrcNumber,
    this.uidNumber,
    this.serialNumber,
    required this.degree,
    required this.viewMode,
    required this.explanation,
    required this.confidence,
    required this.aiStatus,
    this.filters,
  });

  final String? nrcNumber;
  final String? uidNumber;
  final String? serialNumber;
  final int degree;
  final ViewMode viewMode;
  final String explanation;
  final double confidence;
  final AiStatus aiStatus;
  final QueryFilter? filters;

  factory ParsedIntent.fromJson(Map<String, dynamic> json) {
    return ParsedIntent(
      nrcNumber: json['nrcNumber'] as String?,
      uidNumber: json['uidNumber'] as String?,
      serialNumber: json['serialNumber'] as String?,
      degree: (json['degree'] as num?)?.toInt() ?? 2,
      viewMode: ViewMode.fromWire(json['viewMode'] as String?),
      explanation: (json['explanation'] as String?) ?? '',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      aiStatus: AiStatus.fromWire(json['aiStatus'] as String?),
      filters: json['filters'] is Map<String, dynamic>
          ? QueryFilter.fromJson(json['filters'] as Map<String, dynamic>)
          : null,
    );
  }
}

class NlQueryResponse {
  const NlQueryResponse({
    required this.graph,
    required this.viewMode,
    required this.degree,
    required this.explanation,
    required this.aiStatus,
    required this.parsedIntent,
    this.matchedNodeIds = const [],
    this.filterSummary,
  });

  final GraphResponse graph;
  final ViewMode viewMode;
  final int degree;
  final String explanation;
  final AiStatus aiStatus;
  final ParsedIntent parsedIntent;
  final List<int> matchedNodeIds;
  final String? filterSummary;

  factory NlQueryResponse.fromJson(Map<String, dynamic> json) {
    return NlQueryResponse(
      graph: GraphResponse.fromJson(json['graph'] as Map<String, dynamic>),
      viewMode: ViewMode.fromWire(json['viewMode'] as String?),
      degree: (json['degree'] as num?)?.toInt() ?? 2,
      explanation: (json['explanation'] as String?) ?? '',
      aiStatus: AiStatus.fromWire(json['aiStatus'] as String?),
      parsedIntent: ParsedIntent.fromJson(json['parsedIntent'] as Map<String, dynamic>),
      matchedNodeIds: (json['matchedNodeIds'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      filterSummary: json['filterSummary'] as String?,
    );
  }
}

class CrossCheckFinding {
  const CrossCheckFinding({
    required this.code,
    required this.severity,
    required this.title,
    required this.description,
    required this.affectedNodeIds,
    this.fieldName,
    this.expectedValue,
    this.actualValue,
    this.recommendation,
  });

  final String code;
  final Severity severity;
  final String title;
  final String description;
  final List<int> affectedNodeIds;
  final String? fieldName;
  final String? expectedValue;
  final String? actualValue;
  final String? recommendation;

  factory CrossCheckFinding.fromJson(Map<String, dynamic> json) {
    return CrossCheckFinding(
      code: (json['code'] as String?) ?? 'UNKNOWN',
      severity: Severity.fromWire(json['severity'] as String?),
      title: (json['title'] as String?) ?? 'Finding',
      description: (json['description'] as String?) ?? '',
      affectedNodeIds: (json['affectedNodeIds'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      fieldName: json['fieldName'] as String?,
      expectedValue: json['expectedValue'] as String?,
      actualValue: json['actualValue'] as String?,
      recommendation: json['recommendation'] as String?,
    );
  }
}

class CrossCheckResponse {
  const CrossCheckResponse({
    required this.targetRef,
    required this.riskScore,
    required this.severity,
    this.summary,
    required this.findings,
    required this.aiStatus,
    required this.checkedNodeCount,
    this.checkedAt,
    this.historyId,
  });

  final String targetRef;
  final int riskScore;
  final Severity severity;
  final String? summary;
  final List<CrossCheckFinding> findings;
  final AiStatus aiStatus;
  final int checkedNodeCount;
  final String? checkedAt;
  final int? historyId;

  factory CrossCheckResponse.fromJson(Map<String, dynamic> json) {
    return CrossCheckResponse(
      targetRef: (json['targetRef'] as String?) ?? '',
      riskScore: (json['riskScore'] as num?)?.toInt() ?? 0,
      severity: Severity.fromWire(json['severity'] as String?),
      summary: json['summary'] as String?,
      findings: (json['findings'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CrossCheckFinding.fromJson)
          .toList(),
      aiStatus: AiStatus.fromWire(json['aiStatus'] as String?),
      checkedNodeCount: (json['checkedNodeCount'] as num?)?.toInt() ?? 0,
      checkedAt: json['checkedAt'] as String?,
      historyId: (json['historyId'] as num?)?.toInt(),
    );
  }
}

class SystemStatus {
  const SystemStatus({
    required this.status,
    required this.aiModeConfigured,
    required this.defaultAiStatus,
    required this.fastApiBaseUrl,
    required this.householdCount,
    required this.memberCount,
  });

  final String status;
  final String aiModeConfigured;
  final AiStatus defaultAiStatus;
  final String fastApiBaseUrl;
  final int householdCount;
  final int memberCount;

  factory SystemStatus.fromJson(Map<String, dynamic> json) {
    return SystemStatus(
      status: (json['status'] as String?) ?? 'UNKNOWN',
      aiModeConfigured: (json['aiModeConfigured'] as String?) ?? 'mock',
      defaultAiStatus: AiStatus.fromWire(json['defaultAiStatus'] as String?),
      fastApiBaseUrl: (json['fastApiBaseUrl'] as String?) ?? '',
      householdCount: (json['householdCount'] as num?)?.toInt() ?? 0,
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class MemberLookupItem {
  const MemberLookupItem({
    required this.id,
    required this.fullNameEn,
    this.fullNameMm,
    this.nrcNumber,
    this.householdId,
    this.serialNumber,
    this.township,
    this.relationshipToHead,
    this.sex,
  });

  final int id;
  final String fullNameEn;
  final String? fullNameMm;
  final String? nrcNumber;
  final int? householdId;
  final String? serialNumber;
  final String? township;
  final String? relationshipToHead;
  final String? sex;

  String get subtitle {
    final parts = <String>[
      if (nrcNumber != null && nrcNumber!.isNotEmpty) nrcNumber!,
      if (serialNumber != null && serialNumber!.isNotEmpty) serialNumber!,
      if (township != null && township!.isNotEmpty) township!,
      if (householdId == null) 'အိမ်ထောင်စု မသတ်မှတ်ရသေး',
    ];
    return parts.join(' · ');
  }

  factory MemberLookupItem.fromJson(Map<String, dynamic> json) {
    return MemberLookupItem(
      id: (json['id'] as num).toInt(),
      fullNameEn: (json['fullNameEn'] as String?) ?? 'Unknown',
      fullNameMm: json['fullNameMm'] as String?,
      nrcNumber: json['nrcNumber'] as String?,
      householdId: (json['householdId'] as num?)?.toInt(),
      serialNumber: json['serialNumber'] as String?,
      township: json['township'] as String?,
      relationshipToHead: json['relationshipToHead'] as String?,
      sex: json['sex'] as String?,
    );
  }
}

enum RegistryQueryKind { nrc, uid, serialNumber, text }

RegistryQueryKind detectRegistryQueryKind(String rawInput) {
  final value = rawInput.trim();
  if (value.isEmpty) return RegistryQueryKind.text;
  final compact = value.replaceAll(RegExp(r'\s+'), '');
  final upper = compact.toUpperCase();
  if (upper.startsWith('EID-') || upper.startsWith('UID-')) {
    return RegistryQueryKind.uid;
  }
  if (compact.contains('/') && (compact.contains('(') || compact.contains(')'))) {
    return RegistryQueryKind.nrc;
  }
  if (RegExp(r'^[0-9၀-၉]{1,2}/.+').hasMatch(compact)) {
    return compact.contains('-') ? RegistryQueryKind.serialNumber : RegistryQueryKind.nrc;
  }
  if (compact.contains('-') && RegExp(r'[0-9၀-၉]').hasMatch(compact)) {
    return RegistryQueryKind.serialNumber;
  }
  return RegistryQueryKind.text;
}

class UnifiedSearchResults {
  const UnifiedSearchResults({
    required this.households,
    required this.citizens,
  });

  final List<HouseholdSummary> households;
  final List<MemberLookupItem> citizens;

  bool get isEmpty => households.isEmpty && citizens.isEmpty;
}

class PreviousHouseholdItem {
  const PreviousHouseholdItem({
    required this.householdId,
    this.serialNumber,
    this.township,
    this.stateDivision,
    required this.relationshipToHead,
    this.startDate,
    this.endDate,
    this.reason,
  });

  final int householdId;
  final String? serialNumber;
  final String? township;
  final String? stateDivision;
  final String relationshipToHead;
  final String? startDate;
  final String? endDate;
  final String? reason;

  factory PreviousHouseholdItem.fromJson(Map<String, dynamic> json) {
    return PreviousHouseholdItem(
      householdId: (json['householdId'] as num).toInt(),
      serialNumber: json['serialNumber'] as String?,
      township: json['township'] as String?,
      stateDivision: json['stateDivision'] as String?,
      relationshipToHead: (json['relationshipToHead'] as String?) ?? 'Member',
      startDate: json['startDate'] as String?,
      endDate: json['endDate'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

class FormerSpouseItem {
  const FormerSpouseItem({
    required this.memberId,
    required this.fullNameEn,
    this.fullNameMm,
    this.nrcNumber,
    required this.status,
    this.startDate,
    this.endDate,
    this.note,
  });

  final int memberId;
  final String fullNameEn;
  final String? fullNameMm;
  final String? nrcNumber;
  final String status;
  final String? startDate;
  final String? endDate;
  final String? note;

  factory FormerSpouseItem.fromJson(Map<String, dynamic> json) {
    return FormerSpouseItem(
      memberId: (json['memberId'] as num).toInt(),
      fullNameEn: (json['fullNameEn'] as String?) ?? 'Citizen',
      fullNameMm: json['fullNameMm'] as String?,
      nrcNumber: json['nrcNumber'] as String?,
      status: (json['status'] as String?) ?? 'DIVORCED',
      startDate: json['startDate'] as String?,
      endDate: json['endDate'] as String?,
      note: json['note'] as String?,
    );
  }
}

class CitizenHistory {
  const CitizenHistory({
    required this.memberId,
    required this.previousHouseholds,
    required this.formerSpouses,
  });

  final int memberId;
  final List<PreviousHouseholdItem> previousHouseholds;
  final List<FormerSpouseItem> formerSpouses;

  bool get isEmpty => previousHouseholds.isEmpty && formerSpouses.isEmpty;

  factory CitizenHistory.fromJson(Map<String, dynamic> json) {
    return CitizenHistory(
      memberId: (json['memberId'] as num).toInt(),
      previousHouseholds: (json['previousHouseholds'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PreviousHouseholdItem.fromJson)
          .toList(),
      formerSpouses: (json['formerSpouses'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FormerSpouseItem.fromJson)
          .toList(),
    );
  }
}

class PageResponse<T> {
  const PageResponse({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get hasNextPage => page + 1 < totalPages;
  bool get hasPrevPage => page > 0;

  factory PageResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    return PageResponse<T>(
      content: (json['content'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(itemParser)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? 20,
      totalElements: (json['totalElements'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
}

class VerificationHistorySummary {
  const VerificationHistorySummary({
    required this.id,
    required this.targetRef,
    this.householdSerial,
    this.nrcMasked,
    required this.subjectSummary,
    required this.degree,
    required this.viewMode,
    required this.riskScore,
    required this.severity,
    required this.findingCount,
    required this.checkedNodeCount,
    required this.aiStatus,
    required this.status,
    this.summary,
    this.createdAt,
  });

  final int id;
  final String targetRef;
  final String? householdSerial;
  final String? nrcMasked;
  final String subjectSummary;
  final int degree;
  final ViewMode viewMode;
  final int riskScore;
  final Severity severity;
  final int findingCount;
  final int checkedNodeCount;
  final AiStatus aiStatus;
  final VerificationStatus status;
  final String? summary;
  final String? createdAt;

  factory VerificationHistorySummary.fromJson(Map<String, dynamic> json) {
    return VerificationHistorySummary(
      id: (json['id'] as num).toInt(),
      targetRef: (json['targetRef'] as String?) ?? '',
      householdSerial: json['householdSerial'] as String?,
      nrcMasked: json['nrcMasked'] as String?,
      subjectSummary: (json['subjectSummary'] as String?) ?? '',
      degree: (json['degree'] as num?)?.toInt() ?? 2,
      viewMode: ViewMode.fromWire(json['viewMode'] as String?),
      riskScore: (json['riskScore'] as num?)?.toInt() ?? 0,
      severity: Severity.fromWire(json['severity'] as String?),
      findingCount: (json['findingCount'] as num?)?.toInt() ?? 0,
      checkedNodeCount: (json['checkedNodeCount'] as num?)?.toInt() ?? 0,
      aiStatus: AiStatus.fromWire(json['aiStatus'] as String?),
      status: VerificationStatus.fromWire(json['status'] as String?),
      summary: json['summary'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }
}

class VerificationHistoryDetail extends VerificationHistorySummary {
  const VerificationHistoryDetail({
    required super.id,
    required super.targetRef,
    super.householdSerial,
    super.nrcMasked,
    required super.subjectSummary,
    required super.degree,
    required super.viewMode,
    required super.riskScore,
    required super.severity,
    required super.findingCount,
    required super.checkedNodeCount,
    required super.aiStatus,
    required super.status,
    super.summary,
    super.createdAt,
    this.actor,
    required this.findings,
  });

  final String? actor;
  final List<CrossCheckFinding> findings;

  factory VerificationHistoryDetail.fromJson(Map<String, dynamic> json) {
    return VerificationHistoryDetail(
      id: (json['id'] as num).toInt(),
      targetRef: (json['targetRef'] as String?) ?? '',
      householdSerial: json['householdSerial'] as String?,
      nrcMasked: json['nrcMasked'] as String?,
      subjectSummary: (json['subjectSummary'] as String?) ?? '',
      degree: (json['degree'] as num?)?.toInt() ?? 2,
      viewMode: ViewMode.fromWire(json['viewMode'] as String?),
      riskScore: (json['riskScore'] as num?)?.toInt() ?? 0,
      severity: Severity.fromWire(json['severity'] as String?),
      findingCount: (json['findingCount'] as num?)?.toInt() ?? 0,
      checkedNodeCount: (json['checkedNodeCount'] as num?)?.toInt() ?? 0,
      aiStatus: AiStatus.fromWire(json['aiStatus'] as String?),
      status: VerificationStatus.fromWire(json['status'] as String?),
      summary: json['summary'] as String?,
      createdAt: json['createdAt'] as String?,
      actor: json['actor'] as String?,
      findings: (json['findings'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CrossCheckFinding.fromJson)
          .toList(),
    );
  }
}

class RegionHouseholdCount {
  const RegionHouseholdCount({
    required this.regionNameMm,
    required this.regionNameEn,
    required this.householdCount,
  });

  final String regionNameMm;
  final String regionNameEn;
  final int householdCount;

  factory RegionHouseholdCount.fromJson(Map<String, dynamic> json) {
    return RegionHouseholdCount(
      regionNameMm: (json['regionNameMm'] as String?) ?? '',
      regionNameEn: (json['regionNameEn'] as String?) ?? '',
      householdCount: (json['householdCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class DashboardStats {
  const DashboardStats({
    required this.totalHouseholds,
    required this.totalCitizens,
    required this.householdsByRegion,
  });

  final int totalHouseholds;
  final int totalCitizens;
  final List<RegionHouseholdCount> householdsByRegion;

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      totalHouseholds: (json['totalHouseholds'] as num?)?.toInt() ?? 0,
      totalCitizens: (json['totalCitizens'] as num?)?.toInt() ?? 0,
      householdsByRegion: (json['householdsByRegion'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RegionHouseholdCount.fromJson)
          .toList(),
    );
  }
}
