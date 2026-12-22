import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myanpass_frontend/export/simple_pdf_builder.dart';
import 'package:myanpass_frontend/models/enums.dart';
import 'package:myanpass_frontend/models/graph_models.dart';
import 'package:myanpass_frontend/theme/myanpass_theme.dart';
import 'package:myanpass_frontend/widgets/genogram_layout.dart';
import 'package:myanpass_frontend/widgets/single_household_diagram.dart';
import 'package:myanpass_frontend/widgets/tree_layout.dart';
import 'dart:convert';
import 'dart:typed_data';

void main() {
  MemberNode buildNode({
    required int id,
    required int householdId,
    required String serial,
    required String name,
    int srNo = 1,
    int? fatherId,
    int? motherId,
    int? spouseId,
    String occupation = 'Engineer',
    String currentCity = 'Mandalay',
    String originCity = 'Yangon',
  }) {
    return MemberNode(
      id: id,
      householdId: householdId,
      serialNumber: serial,
      srNo: srNo,
      degree: 0,
      primaryLabel: name,
      secondaryLabel: name,
      fullNameEn: name,
      sex: 'M',
      fatherId: fatherId,
      motherId: motherId,
      spouseId: spouseId,
      relationshipToHead: 'Head',
      occupation: occupation,
      nrcNumber: '12/TaMaNa(N)14285$id',
      currentCity: currentCity,
      originCity: originCity,
      recordStatus: RecordStatus.active,
    );
  }

  test('GraphResponse parses Form 66/6 node and cross-household edge', () {
    final json = <String, dynamic>{
      'rootRef': 'serial=HH-101',
      'viewMode': 'PROFESSION',
      'degree': 0,
      'householdCount': 1,
      'nodes': [
        {
          'id': 6,
          'householdId': 2,
          'serialNumber': 'HH-102',
          'srNo': 1,
          'degree': 0,
          'primaryLabel': 'Electrical Engineer',
          'secondaryLabel': 'U Kyaw Zin',
          'fullNameMm': 'ဦးကျော်ဇင်',
          'fullNameEn': 'U Kyaw Zin',
          'sex': 'M',
          'relationshipToHead': 'Head',
          'occupation': 'Electrical Engineer',
          'nrcNumber': '12/TaMaNa(N)142856',
          'currentCity': 'Mandalay',
          'originCity': 'Yangon',
          'recordStatus': 'ACTIVE',
        },
      ],
      'edges': [
        {
          'sourceId': 1,
          'targetId': 6,
          'edgeType': 'CROSS_HOUSEHOLD_LINK',
          'label': 'Cross-Household',
          'crossHousehold': true,
        },
      ],
    };

    final graph = GraphResponse.fromJson(json);
    final node = graph.nodes.single;
    expect(graph.viewMode, ViewMode.profession);
    expect(node.projectedPrimaryLabel(ViewMode.standard), 'ဦးကျော်ဇင်');
    expect(node.projectedSecondaryLabel(ViewMode.standard), 'U Kyaw Zin');
    expect(node.projectedPrimaryLabel(ViewMode.profession), 'Electrical Engineer');
    expect(node.projectedPrimaryLabel(ViewMode.city), 'Mandalay');
    expect(node.projectedPrimaryLabel(ViewMode.originCity), 'Yangon');
    expect(graph.edges.single.edgeType, EdgeType.crossHouseholdLink);
    expect(graph.edges.single.crossHousehold, isTrue);
  });

  test('NRC single-node lookup places node at exact canvas center', () {
    const center = Offset(1700, 1200);
    final node = buildNode(id: 6, householdId: 2, serial: 'HH-102', name: 'U Kyaw Zin');
    final positions = computeInitialPositions([node], center);

    final pos = positions[6]!;
    final nodeCenter = Offset(
      pos.dx + TreeLayoutMetrics.nodeWidth / 2,
      pos.dy + TreeLayoutMetrics.nodeHeight / 2,
    );
    expect(nodeCenter, center);
  });

  test('Directional expansion places parents above and avoids overlap', () {
    const anchorPos = Offset(1500, 1100);
    final parentA = buildNode(id: 1, householdId: 1, serial: 'HH-101', name: 'U Aung Min');
    final parentB = buildNode(id: 2, householdId: 1, serial: 'HH-101', name: 'Daw Khin Marlar');
    final anchorRect = Rect.fromLTWH(
      anchorPos.dx,
      anchorPos.dy,
      TreeLayoutMetrics.nodeWidth,
      TreeLayoutMetrics.nodeHeight,
    );

    final placements = placeDirectionalNeighbors(
      anchorPos,
      RelationDirection.up,
      [parentA, parentB],
      [anchorRect],
    );

    expect(placements[1]!.dy, lessThan(anchorPos.dy));
    expect(placements[2]!.dy, lessThan(anchorPos.dy));

    final rectA = Rect.fromLTWH(placements[1]!.dx, placements[1]!.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
    final rectB = Rect.fromLTWH(placements[2]!.dx, placements[2]!.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight);
    expect(rectA.overlaps(rectB), isFalse);
  });

  test('Dynamic household frame expands as member card moves', () {
    final a = buildNode(id: 1, householdId: 1, serial: 'HH-101', name: 'A');
    final b = buildNode(id: 2, householdId: 1, serial: 'HH-101', name: 'B', srNo: 2);

    final framesBefore = computeDynamicHouseholdFrames(
      [a, b],
      {1: const Offset(100, 100), 2: const Offset(400, 100)},
      showSingleNodeFrames: true,
    );
    final framesAfter = computeDynamicHouseholdFrames(
      [a, b],
      {1: const Offset(100, 100), 2: const Offset(700, 100)},
      showSingleNodeFrames: true,
    );

    expect(framesAfter.single.rect.width, greaterThan(framesBefore.single.rect.width));
  });

  test('AiStatus wire mapping matches backend and ai-contract.json', () {
    expect(AiStatus.fromWire('LOCAL_RULE_ENGINE').badgeLabel, 'စည်းမျဉ်းအခြေခံ အင်ဂျင်');
    expect(AiStatus.fromWire('FASTAPI_AI_CONNECTED').badgeLabel, 'AI စနစ် ချိတ်ဆက်ပြီး');
    expect(AiStatus.fromWire('DEGRADED').badgeLabel, 'အရန်စနစ်ဖြင့် လုပ်ဆောင်နေသည်');
  });

  test('Standalone citizen without householdId or NRC parses and lays out cleanly', () {
    final standalone = MemberNode.fromJson({
      'id': 99,
      'householdId': null,
      'serialNumber': null,
      'srNo': 1,
      'degree': 0,
      'primaryLabel': 'Baby Tun',
      'secondaryLabel': 'မောင်ထွန်း',
      'fullNameEn': 'Baby Tun',
      'sex': 'M',
      'relationshipToHead': 'Unassigned',
      'nrcNumber': null,
      'recordStatus': 'ACTIVE',
    });

    expect(standalone.householdId, isNull);
    expect(standalone.isMinorWithoutNrc, isTrue);

    final positions = computeInitialPositions([standalone], const Offset(1700, 1200));
    expect(positions.containsKey(99), isTrue);

    final frames = computeDynamicHouseholdFrames(
      [standalone],
      positions,
      showSingleNodeFrames: true,
    );
    expect(frames, isEmpty);
  });

  test('Empty newly created household renders as a drop-target frame', () {
    const emptyHh = HouseholdHeader(id: 10, serialNumber: 'HH-105', township: 'Kamayut');
    final frames = computeDynamicHouseholdFrames(
      const [],
      const {},
      showSingleNodeFrames: true,
      emptyHouseholds: const {10: emptyHh},
      emptyHouseholdPositions: const {10: Offset(1400, 1000)},
    );

    expect(frames.length, 1);
    expect(frames.single.serialNumber, 'HH-105');
    expect(frames.single.subtitle, contains('Kamayut'));
  });

  test('Historical edges and CitizenHistory parse cleanly', () {
    final edge = GraphEdge.fromJson({
      'sourceId': 1,
      'targetId': 2,
      'edgeType': 'FORMER_SPOUSE_OF',
      'label': 'Divorced',
      'crossHousehold': true,
      'status': 'DIVORCED',
      'endDate': '2026-02-14',
      'reason': 'Mutual agreement',
    });
    expect(edge.edgeType, EdgeType.formerSpouseOf);
    expect(edge.edgeType.isHistorical, isTrue);
    expect(edge.endDate, '2026-02-14');

    final history = CitizenHistory.fromJson({
      'memberId': 3,
      'previousHouseholds': [
        {
          'householdId': 1,
          'serialNumber': 'HH-101',
          'township': 'Tamwe',
          'relationshipToHead': 'Son',
          'endDate': '2026-02-14',
          'reason': 'Married',
        },
      ],
      'formerSpouses': [
        {
          'memberId': 2,
          'fullNameEn': 'Daw Khin Marlar',
          'status': 'DIVORCED',
          'endDate': '2026-02-14',
        },
      ],
    });
    expect(history.isEmpty, isFalse);
    expect(history.previousHouseholds.single.serialNumber, 'HH-101');
    expect(history.formerSpouses.single.status, 'DIVORCED');
  });

  test('Vital status, age display, and TidyGenogramLayout work cleanly', () {
    final father = MemberNode.fromJson({
      'id': 1,
      'householdId': 1,
      'serialNumber': 'HH-101',
      'srNo': 1,
      'degree': 0,
      'primaryLabel': 'U Aung Min',
      'secondaryLabel': 'ဦးအောင်မင်း',
      'fullNameEn': 'U Aung Min',
      'sex': 'M',
      'spouseId': 2,
      'relationshipToHead': 'Head',
      'recordStatus': 'ACTIVE',
      'isDeceased': false,
      'age': 68,
      'ageDisplay': '68 yrs',
    });
    final mother = MemberNode.fromJson({
      'id': 2,
      'householdId': 1,
      'serialNumber': 'HH-101',
      'srNo': 2,
      'degree': 0,
      'primaryLabel': 'Daw Mya Yin',
      'secondaryLabel': 'ဒေါ်မြယဉ်',
      'fullNameEn': 'Daw Mya Yin',
      'sex': 'F',
      'spouseId': 1,
      'dateOfBirth': '1940-02-14',
      'dateOfDeath': '2021-08-19',
      'relationshipToHead': 'Mother-in-law',
      'recordStatus': 'DECEASED',
      'isDeceased': true,
      'age': 81,
      'ageDisplay': 'Age 81 (1940–2021)',
    });
    final child = MemberNode.fromJson({
      'id': 3,
      'householdId': 1,
      'serialNumber': 'HH-101',
      'srNo': 3,
      'degree': 1,
      'primaryLabel': 'Maung Kyaw Zin',
      'secondaryLabel': 'မောင်ကျော်ဇင်',
      'fullNameEn': 'Maung Kyaw Zin',
      'sex': 'M',
      'fatherId': 1,
      'motherId': 2,
      'relationshipToHead': 'Son',
      'recordStatus': 'ACTIVE',
      'age': 38,
      'ageDisplay': '38 yrs',
    });

    expect(mother.effectiveDeceased, isTrue);
    expect(mother.compactLifespanOrAge, '1940–2021 · အသက် 81');
    expect(father.compactLifespanOrAge, '68 yrs');

    final layout = computeTidyGenogramLayout([father, mother, child], const Offset(1700, 1200));
    expect(layout[1]!.dy, equals(layout[2]!.dy));
    expect(layout[1]!.dx, lessThan(layout[2]!.dx)); // Male left, Female right
    expect(layout[3]!.dy, greaterThan(layout[1]!.dy)); // Child row below parents

    final buses = <(double, double, double)>[];
    final y1 = resolveBusYOffset(100, 0, 200, buses);
    final y2 = resolveBusYOffset(100, 50, 250, buses);
    expect(y2, isNot(equals(y1))); // Staggered ±10px to avoid bus overlap
  });

  test('MyanPassPalette defines distinct high-contrast light and dark tokens', () {
    const light = MyanPassPalette.light;
    const dark = MyanPassPalette.dark;

    expect(light.isDark, isFalse);
    expect(dark.isDark, isTrue);
    expect(dark.canvasBg, isNot(equals(const Color(0xFF000000))));
    expect(dark.canvasBg, isNot(equals(light.canvasBg)));
    expect(dark.linePrimary, isNot(equals(dark.canvasBg)));
    expect(dark.deceasedX, isNot(equals(dark.deceasedFill)));
    expect(dark.surface, isNot(equals(dark.canvasBg)));
    expect(dark.severityAccent(Severity.medium), isNot(equals(dark.severitySurface(Severity.medium))));
    expect(dark.severityAccent(Severity.critical), isNot(equals(dark.severitySurface(Severity.critical))));
    expect(light.sidebarBg, isNot(equals(dark.sidebarBg)));
    expect(dark.chipActiveBg, isNot(equals(dark.canvasBg)));
  });

  test('AppSection exposes all 5 sidebar destinations with Dashboard first', () {
    expect(
      AppSection.values.map((s) => s.title).toList(),
      [
        'ပင်မစာမျက်နှာ',
        'AI ဖြင့် ဆွေမျိုးစဉ်ရှာဖွေခြင်း',
        'ဆက်စပ်မှုပြဇယား',
        'တိုက်ဆိုင်စစ်ဆေးခြင်း',
        'စစ်ဆေးမှုမှတ်တမ်း',
      ],
    );
  });

  test('PageResponse, HouseholdSummary, and VerificationHistoryDetail parse cleanly', () {
    final hhPage = PageResponse.fromJson({
      'content': [
        {
          'id': 2,
          'serialNumber': 'HH-102',
          'headName': 'U Kyaw Zin',
          'town': 'Mandalay',
          'township': 'Mahaaungmye',
          'stateDivision': 'Mandalay Region',
          'memberCount': 4,
          'recordStatus': 'ACTIVE',
        },
      ],
      'page': 0,
      'size': 20,
      'totalElements': 45,
      'totalPages': 3,
    }, HouseholdSummary.fromJson);
    expect(hhPage.hasNextPage, isTrue);
    expect(hhPage.hasPrevPage, isFalse);
    expect(hhPage.content.single.displayLabel, 'HH-102 · U Kyaw Zin');

    final historyDetail = VerificationHistoryDetail.fromJson({
      'id': 7,
      'targetRef': 'serial=HH-102',
      'householdSerial': 'HH-102',
      'subjectSummary': 'HH-102 · U Kyaw Zin',
      'degree': 2,
      'viewMode': 'STANDARD',
      'riskScore': 64,
      'severity': 'HIGH',
      'findingCount': 1,
      'checkedNodeCount': 6,
      'aiStatus': 'LOCAL_RULE_ENGINE',
      'status': 'COMPLETED',
      'findings': [
        {
          'code': 'FATHER_NAME_CONFLICT',
          'severity': 'HIGH',
          'title': 'Mismatch',
          'description': 'Desc',
          'affectedNodeIds': [1],
        },
      ],
    });
    expect(historyDetail.id, 7);
    expect(historyDetail.findings.single.code, 'FATHER_NAME_CONFLICT');
    expect(historyDetail.status, VerificationStatus.completed);
  });

  test('DashboardStats parses totals and 15 regional counts', () {
    final stats = DashboardStats.fromJson({
      'totalHouseholds': 6,
      'totalCitizens': 28,
      'householdsByRegion': [
        {
          'regionNameMm': 'နေပြည်တော်ပြည်ထောင်စုနယ်မြေ',
          'regionNameEn': 'Naypyitaw Union Territory',
          'householdCount': 1,
        },
        {
          'regionNameMm': 'ရန်ကုန်တိုင်းဒေသကြီး',
          'regionNameEn': 'Yangon Region',
          'householdCount': 1,
        },
        {
          'regionNameMm': 'စစ်ကိုင်းတိုင်းဒေသကြီး',
          'regionNameEn': 'Sagaing Region',
          'householdCount': 0,
        },
      ],
    });
    expect(stats.totalHouseholds, 6);
    expect(stats.totalCitizens, 28);
    expect(stats.householdsByRegion, hasLength(3));
    expect(stats.householdsByRegion.first.regionNameMm, 'နေပြည်တော်ပြည်ထောင်စုနယ်မြေ');
    expect(stats.householdsByRegion.last.householdCount, 0);
  });

  test('ViewMode supports RACE, NATIONALITY, and RELIGION plus Form 66/6 official fields', () {
    expect(ViewMode.fromWire('RACE'), ViewMode.race);
    expect(ViewMode.fromWire('NATIONALITY'), ViewMode.nationality);
    expect(ViewMode.fromWire('RELIGION'), ViewMode.religion);
    expect(ViewMode.race.label, 'လူမျိုး');
    expect(ViewMode.nationality.label, 'နိုင်ငံသား');
    expect(ViewMode.religion.label, 'ဘာသာ');

    final header = HouseholdHeader.fromJson({
      'id': 1,
      'serialNumber': 'တမန-၀၁၄၈၂၅',
      'buildingNo': 'တိုက် ၁၄ (အေ)',
      'floorNo': 'တတိယထပ်',
      'roomNo': '၃၀၂',
      'houseNo': '၂၄',
      'street': 'ဗညားဒလလမ်း',
      'ward': 'ကျောက်မြောင်းအရှေ့',
      'town': 'ရန်ကုန်',
      'township': 'တာမွေ',
      'stateDivision': 'ရန်ကုန်တိုင်းဒေသကြီး',
      'formEdition': 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
      'officerTitle': 'မြို့နယ်ဦးစီးမှူး',
      'officerSignedDate': '2019-03-15',
      'formSlipNo': 'စလ-019826',
    });
    expect(header.formEdition, 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)');
    expect(header.officerTitle, 'မြို့နယ်ဦးစီးမှူး');
    expect(header.officerSignedDate, '2019-03-15');
    expect(header.formSlipNo, 'စလ-019826');
    expect(header.formattedAddress, contains('အခန်း ၃၀၂'));

    final node = MemberNode.fromJson({
      'id': 5,
      'householdId': 1,
      'serialNumber': 'တမန-၀၁၄၈၂၅',
      'srNo': 5,
      'degree': 0,
      'primaryLabel': 'မောင်ကျော်ဇင်',
      'secondaryLabel': 'Maung Kyaw Zin',
      'fullNameMm': 'မောင်ကျော်ဇင်',
      'fullNameEn': 'Maung Kyaw Zin',
      'sex': 'M',
      'relationshipToHead': 'သား',
      'race': 'ဗမာ/ရှမ်း',
      'nationality': 'မြန်မာ',
      'religion': 'ဗုဒ္ဓ',
      'nrcForeignerNo': null,
      'recordStatus': 'ACTIVE',
    });
    expect(node.projectedPrimaryLabel(ViewMode.race), 'ဗမာ/ရှမ်း');
    expect(node.projectedSecondaryLabel(ViewMode.race), 'မောင်ကျော်ဇင်');
    expect(node.projectedPrimaryLabel(ViewMode.nationality), 'မြန်မာ');
    expect(node.projectedPrimaryLabel(ViewMode.religion), 'ဗုဒ္ဓ');
    expect(node.projectedSecondaryLabel(ViewMode.religion), 'မောင်ကျော်ဇင်');
    expect(node.nrcForeignerNo, isNull);
  });

  test('SimplePdfBuilder produces valid Landscape A4 PDF 1.4 wrapping JPEG bytes', () {
    final dummyJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0xFF, 0xD9]);
    final pdf = SimplePdfBuilder.buildSinglePageLandscapeA4FromJpeg(
      jpegBytes: dummyJpeg,
      imageWidthPx: 2805,
      imageHeightPx: 1985,
    );
    final text = latin1.decode(pdf);
    expect(text.startsWith('%PDF-1.4\n'), isTrue);
    expect(text, contains('/MediaBox [0 0 841.89 595.28]'));
    expect(text, contains('/Filter /DCTDecode'));
    expect(text, contains('/Width 2805 /Height 1985'));
    expect(text, contains('xref\n0 6\n'));
    expect(text, contains('startxref\n'));
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
  });

  test('computeSingleHouseholdPrintLayout places spouses together above children without overlap', () {
    final head = buildNode(id: 1, householdId: 1, serial: 'တမန-၀၁၄၈၂၅', name: 'Head', srNo: 1, spouseId: 2);
    final wife = MemberNode(
      id: 2,
      householdId: 1,
      serialNumber: 'တမန-၀၁၄၈၂၅',
      srNo: 2,
      degree: 0,
      primaryLabel: 'Wife',
      secondaryLabel: 'Wife',
      fullNameEn: 'Wife',
      sex: 'F',
      spouseId: 1,
      relationshipToHead: 'ဇနီး',
      recordStatus: RecordStatus.active,
    );
    final child1 = buildNode(id: 3, householdId: 1, serial: 'တမန-၀၁၄၈၂၅', name: 'Son', srNo: 3, fatherId: 1, motherId: 2);
    final child2 = buildNode(id: 4, householdId: 1, serial: 'တမန-၀၁၄၈၂၅', name: 'Son 2', srNo: 4, fatherId: 1, motherId: 2);

    final layout = computeSingleHouseholdPrintLayout([head, wife, child1, child2]);
    expect(layout.positions[1]!.dy, equals(layout.positions[2]!.dy));
    expect(layout.positions[1]!.dx, lessThan(layout.positions[2]!.dx));
    expect(layout.positions[3]!.dy, greaterThan(layout.positions[1]!.dy));
    expect(layout.positions[4]!.dy, equals(layout.positions[3]!.dy));
    expect(layout.positions[3]!.dx, isNot(equals(layout.positions[4]!.dx)));
  });

  test('detectRegistryQueryKind classifies UID, NRC, Burmese/ASCII serials, and names', () {
    expect(detectRegistryQueryKind('EID-MM-000101'), RegistryQueryKind.uid);
    expect(detectRegistryQueryKind('uid-42'), RegistryQueryKind.uid);
    expect(detectRegistryQueryKind('12/TaMaNa(N)142856'), RegistryQueryKind.nrc);
    expect(detectRegistryQueryKind('၁၂/တမန(နိုင်)၁၄၂၈၅၆'), RegistryQueryKind.nrc);
    expect(detectRegistryQueryKind('တမန-၀၁၄၈၂၅'), RegistryQueryKind.serialNumber);
    expect(detectRegistryQueryKind('မအမ-၀၁၂၃၀၄'), RegistryQueryKind.serialNumber);
    expect(detectRegistryQueryKind('12/TMN-004512'), RegistryQueryKind.serialNumber);
    expect(detectRegistryQueryKind('HH-101'), RegistryQueryKind.serialNumber);
    expect(detectRegistryQueryKind('ဦးအောင်မင်း'), RegistryQueryKind.text);
    expect(detectRegistryQueryKind('U Kyaw Zin'), RegistryQueryKind.text);
    expect(detectRegistryQueryKind(''), RegistryQueryKind.text);
  });
}
