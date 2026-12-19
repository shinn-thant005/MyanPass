import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myanpass_frontend/models/enums.dart';
import 'package:myanpass_frontend/models/graph_models.dart';
import 'package:myanpass_frontend/widgets/tree_layout.dart';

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
    expect(node.projectedPrimaryLabel(ViewMode.standard), 'U Kyaw Zin');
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
    expect(AiStatus.fromWire('LOCAL_RULE_ENGINE').badgeLabel, 'LOCAL RULE ENGINE');
    expect(AiStatus.fromWire('FASTAPI_AI_CONNECTED').badgeLabel, 'FASTAPI AI CONNECTED');
    expect(AiStatus.fromWire('DEGRADED').badgeLabel, 'DEGRADED');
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
}
