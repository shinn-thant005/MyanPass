import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../services/myanpass_api_client.dart';
import '../widgets/tree_layout.dart';

class WorkstationController extends ChangeNotifier {
  WorkstationController(this._api);

  final MyanPassApiClient _api;

  bool isInitializing = false;
  bool isLoadingGraph = false;
  bool isRunningCrossCheck = false;
  String? errorMessage;
  String? infoMessage;

  SystemStatus? systemStatus;
  List<HouseholdSummary> households = const [];

  LookupType lookupType = LookupType.nrc;
  AiStatus aiStatus = AiStatus.localRuleEngine;
  ViewMode viewMode = ViewMode.standard;

  bool isDrawerOpen = false;
  int activeDrawerTab = 0;

  // Draw.io canvas state (single source of truth)
  final Map<int, MemberNode> _nodesById = {};
  final Map<int, Offset> _nodePositions = {};
  final List<GraphEdge> _edges = [];
  final Set<String> _expandingKeys = {};
  final Map<int, Set<RelationDirection>> _exhaustedDirections = {};

  MemberNode? selectedNode;
  int? draggingNodeId;
  int centerRequestId = 0;
  Offset lastCenterTarget = const Offset(
    TreeLayoutMetrics.canvasWidth / 2,
    TreeLayoutMetrics.canvasHeight / 2,
  );

  CrossCheckResponse? crossCheckReport;
  ParsedIntent? lastParsedIntent;
  String? aiBannerText;
  bool isAiBannerVisible = false;

  String? _activeNrc;
  String? _activeUid;
  String? _activeSerial;
  bool _alwaysShowSingleHouseholdFrame = false;

  String get apiBaseUrl => _api.baseUrl;
  List<MemberNode> get nodes => _nodesById.values.toList(growable: false);
  Map<int, Offset> get nodePositions => Map.unmodifiable(_nodePositions);
  List<GraphEdge> get edges => List.unmodifiable(_edges);
  bool get hasNodes => _nodesById.isNotEmpty;
  bool get alwaysShowSingleHouseholdFrame => _alwaysShowSingleHouseholdFrame;

  GraphResponse get currentGraphSnapshot {
    final householdIds = _nodesById.values.map((m) => m.householdId).toSet();
    final rootRef = _activeSerial != null
        ? 'serial=$_activeSerial'
        : (_activeNrc != null
            ? 'nrc=$_activeNrc'
            : (_activeUid != null ? 'uid=$_activeUid' : 'canvas'));
    return GraphResponse(
      rootRef: rootRef,
      viewMode: viewMode,
      degree: 1,
      householdCount: householdIds.length,
      nodes: nodes,
      edges: edges,
    );
  }

  /// Highest severity anomaly touching each citizen node ID.
  Map<int, Severity> get flaggedSeverityByNodeId {
    final report = crossCheckReport;
    if (report == null) return const {};
    final map = <int, Severity>{};
    for (final finding in report.findings) {
      for (final id in finding.affectedNodeIds) {
        final existing = map[id];
        if (existing == null || finding.severity.rank > existing.rank) {
          map[id] = finding.severity;
        }
      }
    }
    return map;
  }

  int findingCountForNode(int nodeId) {
    final report = crossCheckReport;
    if (report == null) return 0;
    return report.findings.where((f) => f.affectedNodeIds.contains(nodeId)).length;
  }

  bool isDirectionExpanding(int nodeId, RelationDirection direction) {
    return _expandingKeys.contains('$nodeId:${direction.wireValue}');
  }

  /// Returns whether a directional expand button should appear muted/disabled,
  /// paired with a clear tooltip explaining why.
  (bool enabled, String tooltip) directionState(MemberNode node, RelationDirection direction) {
    if (direction == RelationDirection.up) {
      final parentIds = <int>[
        if (node.fatherId != null) node.fatherId!,
        if (node.motherId != null) node.motherId!,
      ];
      if (parentIds.isEmpty) {
        return (false, 'No recorded parents');
      }
      if (parentIds.every(_nodesById.containsKey)) {
        return (false, 'Parents already on canvas');
      }
      if (_exhaustedDirections[node.id]?.contains(RelationDirection.up) ?? false) {
        return (false, 'No additional parents');
      }
      return (true, 'Expand parents');
    }

    if (_exhaustedDirections[node.id]?.contains(direction) ?? false) {
      return (false, 'No additional ${direction.tooltip.toLowerCase()}');
    }
    return (true, 'Expand ${direction.tooltip.toLowerCase()}');
  }

  Future<void> initialize() async {
    isInitializing = true;
    errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _api.getHealth(),
        _api.listHouseholds(),
      ]);
      systemStatus = results[0] as SystemStatus;
      households = results[1] as List<HouseholdSummary>;
      aiStatus = systemStatus!.defaultAiStatus;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  void setLookupType(LookupType type) {
    if (lookupType == type) return;
    lookupType = type;
    notifyListeners();
  }

  /// Structured lookup:
  /// - NRC              -> places ONLY that citizen card at center (degree=0).
  /// - Household Serial -> places ALL members of that household inside a frame (degree=0).
  Future<void> searchStructured(String rawInput) async {
    final value = rawInput.trim();
    if (value.isEmpty) {
      errorMessage = lookupType == LookupType.nrc
          ? 'Enter a citizen NRC (e.g. 12/TaMaNa(N)142856).'
          : 'Enter a household serial number (e.g. HH-101).';
      notifyListeners();
      return;
    }

    isLoadingGraph = true;
    errorMessage = null;
    infoMessage = null;
    isAiBannerVisible = false;
    aiBannerText = null;
    lastParsedIntent = null;
    crossCheckReport = null;
    notifyListeners();

    try {
      final isNrc = lookupType == LookupType.nrc;
      final normalized = isNrc ? value.replaceAll(' ', '') : value.toUpperCase();
      final fetched = await _api.getHouseholdTree(
        nrc: isNrc ? normalized : null,
        serialNumber: isNrc ? null : normalized,
        degree: 0,
        viewMode: viewMode,
      );

      _activeNrc = isNrc ? normalized : null;
      _activeUid = null;
      _activeSerial = isNrc ? null : normalized;
      _alwaysShowSingleHouseholdFrame = !isNrc;

      _replaceCanvasWith(fetched.nodes, fetched.edges);
      isDrawerOpen = false;
      infoMessage = isNrc
          ? 'Dropped 1 citizen node. Hover or click it to branch Up / Down / Left / Right.'
          : 'Loaded ${fetched.nodes.length} member(s) for $normalized.';
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  /// Natural language lookup: strictly routed to POST /api/v1/query/nl (AiClientPort).
  Future<void> runNaturalLanguageQuery(String prompt) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      errorMessage = 'Enter a plain English or Burmese prompt for AI search.';
      notifyListeners();
      return;
    }

    isLoadingGraph = true;
    errorMessage = null;
    infoMessage = null;
    crossCheckReport = null;
    notifyListeners();

    try {
      final result = await _api.queryNaturalLanguage(cleanPrompt);
      viewMode = result.viewMode;
      aiStatus = result.aiStatus;
      lastParsedIntent = result.parsedIntent;
      aiBannerText = result.explanation;
      isAiBannerVisible = true;
      _activeNrc = result.parsedIntent.nrcNumber;
      _activeUid = result.parsedIntent.uidNumber;
      _activeSerial = result.parsedIntent.serialNumber;
      _alwaysShowSingleHouseholdFrame = result.graph.nodes.length > 1;

      _replaceCanvasWith(result.graph.nodes, result.graph.edges);
      isDrawerOpen = false;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  /// Directional click-to-branch on any node card.
  Future<void> expandDirection(int nodeId, RelationDirection direction) async {
    final anchor = _nodesById[nodeId];
    final anchorPos = _nodePositions[nodeId];
    if (anchor == null || anchorPos == null) return;

    final key = '$nodeId:${direction.wireValue}';
    if (_expandingKeys.contains(key)) return;

    final (enabled, tooltip) = directionState(anchor, direction);
    if (!enabled) {
      infoMessage = tooltip;
      notifyListeners();
      return;
    }

    _expandingKeys.add(key);
    errorMessage = null;
    infoMessage = null;
    notifyListeners();

    try {
      final fetched = await _api.getCitizenRelations(
        citizenId: nodeId,
        direction: direction,
        viewMode: viewMode,
      );

      final existingNrcs = _nodesById.values
          .map((n) => n.nrcNumber?.trim().toLowerCase())
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .toSet();

      final newNodes = <MemberNode>[];
      for (final candidate in fetched.nodes) {
        if (_nodesById.containsKey(candidate.id)) continue;
        final nrcKey = candidate.nrcNumber?.trim().toLowerCase();
        if (nrcKey != null && nrcKey.isNotEmpty && existingNrcs.contains(nrcKey)) {
          continue;
        }
        newNodes.add(candidate);
        if (nrcKey != null && nrcKey.isNotEmpty) {
          existingNrcs.add(nrcKey);
        }
      }

      if (newNodes.isEmpty) {
        _exhaustedDirections.putIfAbsent(nodeId, () => <RelationDirection>{}).add(direction);
        infoMessage = 'No new ${direction.tooltip.toLowerCase()} to add for ${anchor.fullNameEn}.';
      } else {
        final occupied = _nodePositions.values
            .map((pos) => Rect.fromLTWH(pos.dx, pos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight))
            .toList();
        final placements = placeDirectionalNeighbors(anchorPos, direction, newNodes, occupied);

        for (final node in newNodes) {
          _nodesById[node.id] = node;
          _nodePositions[node.id] = placements[node.id] ?? anchorPos + const Offset(280, 0);
        }
        _exhaustedDirections.putIfAbsent(nodeId, () => <RelationDirection>{}).add(direction);
        _rebuildEdges(extraEdges: fetched.edges);
        infoMessage = 'Added ${newNodes.length} ${direction.tooltip.toLowerCase()} node(s).';
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      _expandingKeys.remove(key);
      notifyListeners();
    }
  }

  /// Moves a single node smoothly while keeping connected edges live.
  void startDraggingNode(int nodeId) {
    draggingNodeId = nodeId;
    notifyListeners();
  }

  void moveNodeBy(int nodeId, Offset delta) {
    final current = _nodePositions[nodeId];
    if (current == null) return;
    final nextX = (current.dx + delta.dx)
        .clamp(24.0, TreeLayoutMetrics.canvasWidth - TreeLayoutMetrics.nodeWidth - 24.0);
    final nextY = (current.dy + delta.dy)
        .clamp(24.0, TreeLayoutMetrics.canvasHeight - TreeLayoutMetrics.nodeHeight - 24.0);
    _nodePositions[nodeId] = Offset(nextX, nextY);
    notifyListeners();
  }

  void endDraggingNode() {
    if (draggingNodeId == null) return;
    draggingNodeId = null;
    notifyListeners();
  }

  /// Click without dragging selects the node and opens the collapsible right-hand drawer.
  void selectNode(MemberNode node, {bool openDrawer = true}) {
    selectedNode = node;
    if (openDrawer) {
      isDrawerOpen = true;
    }
    notifyListeners();
  }

  void selectNodeById(int nodeId, {bool center = false}) {
    final found = _nodesById[nodeId];
    if (found == null) return;
    selectedNode = found;
    isDrawerOpen = true;
    if (center) {
      final pos = _nodePositions[nodeId];
      if (pos != null) {
        lastCenterTarget = Offset(
          pos.dx + TreeLayoutMetrics.nodeWidth / 2,
          pos.dy + TreeLayoutMetrics.nodeHeight / 2,
        );
        centerRequestId++;
      }
    }
    notifyListeners();
  }

  void setDrawerOpen(bool open) {
    if (isDrawerOpen == open) return;
    isDrawerOpen = open;
    notifyListeners();
  }

  void setDrawerTab(int index) {
    if (activeDrawerTab == index) return;
    activeDrawerTab = index;
    notifyListeners();
  }

  /// Switches display projection cleanly without resetting custom dragged node positions.
  void setViewMode(ViewMode nextMode) {
    if (viewMode == nextMode) return;
    viewMode = nextMode;
    notifyListeners();
  }

  void resetLayout() {
    if (_nodesById.isEmpty) return;
    const center = Offset(TreeLayoutMetrics.canvasWidth / 2, TreeLayoutMetrics.canvasHeight / 2);
    final recomputed = computeInitialPositions(nodes, center);
    _nodePositions
      ..clear()
      ..addAll(recomputed);
    lastCenterTarget = _computeCentroid();
    centerRequestId++;
    infoMessage = 'Layout reset.';
    notifyListeners();
  }

  void clearCanvas() {
    _nodesById.clear();
    _nodePositions.clear();
    _edges.clear();
    _exhaustedDirections.clear();
    _expandingKeys.clear();
    selectedNode = null;
    draggingNodeId = null;
    crossCheckReport = null;
    lastParsedIntent = null;
    aiBannerText = null;
    isAiBannerVisible = false;
    isDrawerOpen = false;
    errorMessage = null;
    infoMessage = null;
    _activeNrc = null;
    _activeUid = null;
    _activeSerial = null;
    _alwaysShowSingleHouseholdFrame = false;
    notifyListeners();
  }

  Future<void> runCrossCheck() async {
    final targetNrc = selectedNode?.nrcNumber ?? _activeNrc;
    final targetUid = targetNrc == null ? (selectedNode?.uidNumber ?? _activeUid) : null;
    final targetSerial = (targetNrc == null && targetUid == null)
        ? (selectedNode?.serialNumber ?? _activeSerial)
        : null;

    if (targetNrc == null && targetUid == null && targetSerial == null) {
      errorMessage = 'Add or select a citizen / household first before running cross-check.';
      notifyListeners();
      return;
    }

    isRunningCrossCheck = true;
    errorMessage = null;
    isDrawerOpen = true;
    activeDrawerTab = 1;
    notifyListeners();

    try {
      final report = await _api.runCrossCheck(
        nrc: targetNrc,
        uid: targetUid,
        serialNumber: targetSerial,
        degree: 2,
        viewMode: viewMode,
      );
      crossCheckReport = report;
      aiStatus = report.aiStatus;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isRunningCrossCheck = false;
      notifyListeners();
    }
  }

  void dismissAiBanner() {
    isAiBannerVisible = false;
    notifyListeners();
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void clearInfo() {
    infoMessage = null;
    notifyListeners();
  }

  MemberNode? findNodeById(int? id) => id == null ? null : _nodesById[id];

  void _replaceCanvasWith(List<MemberNode> incomingNodes, List<GraphEdge> incomingEdges) {
    _nodesById.clear();
    _nodePositions.clear();
    _edges.clear();
    _exhaustedDirections.clear();
    _expandingKeys.clear();
    selectedNode = null;

    final seenNrcs = <String>{};
    final deduped = <MemberNode>[];
    for (final node in incomingNodes) {
      if (_nodesById.containsKey(node.id)) continue;
      final nrcKey = node.nrcNumber?.trim().toLowerCase();
      if (nrcKey != null && nrcKey.isNotEmpty && !seenNrcs.add(nrcKey)) {
        continue;
      }
      _nodesById[node.id] = node;
      deduped.add(node);
    }

    const center = Offset(TreeLayoutMetrics.canvasWidth / 2, TreeLayoutMetrics.canvasHeight / 2);
    _nodePositions.addAll(computeInitialPositions(deduped, center));
    _rebuildEdges(extraEdges: incomingEdges);

    if (deduped.length == 1) {
      selectedNode = deduped.first;
    }
    lastCenterTarget = _computeCentroid();
    centerRequestId++;
  }

  /// Dynamically reconciles edges across ALL nodes currently on the canvas
  /// so newly connected paths always draw cleanly regardless of expansion order.
  void _rebuildEdges({List<GraphEdge> extraEdges = const []}) {
    final emitted = <String>{};
    final nextEdges = <GraphEdge>[];
    final kinshipConnected = <int>{};

    void add(int src, int dst, EdgeType type, String label, bool crossHh) {
      if (!_nodesById.containsKey(src) || !_nodesById.containsKey(dst)) return;
      final key = '$src->$dst:${type.wireValue}';
      if (emitted.add(key)) {
        nextEdges.add(GraphEdge(
          sourceId: src,
          targetId: dst,
          edgeType: type,
          label: label,
          crossHousehold: crossHh,
        ));
      }
    }

    for (final member in _nodesById.values) {
      final father = member.fatherId != null ? _nodesById[member.fatherId!] : null;
      if (father != null) {
        final cross = father.householdId != member.householdId;
        add(father.id, member.id, EdgeType.fatherOf, 'Father', cross);
        kinshipConnected
          ..add(father.id)
          ..add(member.id);
        if (cross) {
          add(father.id, member.id, EdgeType.crossHouseholdLink, 'Cross-HH', true);
        }
      }

      final mother = member.motherId != null ? _nodesById[member.motherId!] : null;
      if (mother != null) {
        final cross = mother.householdId != member.householdId;
        add(mother.id, member.id, EdgeType.motherOf, 'Mother', cross);
        kinshipConnected
          ..add(mother.id)
          ..add(member.id);
        if (cross) {
          add(mother.id, member.id, EdgeType.crossHouseholdLink, 'Cross-HH', true);
        }
      }

      final spouse = member.spouseId != null ? _nodesById[member.spouseId!] : null;
      if (spouse != null) {
        final a = member.id < spouse.id ? member.id : spouse.id;
        final b = member.id < spouse.id ? spouse.id : member.id;
        final cross = spouse.householdId != member.householdId;
        add(a, b, EdgeType.spouseOf, 'Spouse', cross);
        kinshipConnected
          ..add(a)
          ..add(b);
        if (cross) {
          add(a, b, EdgeType.crossHouseholdLink, 'Cross-HH', true);
        }
      }
    }

    // Keep same-household members visually connected if lacking a direct kinship link.
    final byHh = <int, List<MemberNode>>{};
    for (final m in _nodesById.values) {
      byHh.putIfAbsent(m.householdId, () => []).add(m);
    }
    for (final hhMembers in byHh.values) {
      if (hhMembers.length < 2) continue;
      final anchor = hhMembers.firstWhere(
        (m) => m.relationshipToHead.toLowerCase() == 'head',
        orElse: () => hhMembers.first,
      );
      for (final m in hhMembers) {
        if (m.id == anchor.id) continue;
        if (!kinshipConnected.contains(m.id)) {
          add(anchor.id, m.id, EdgeType.sameHousehold, 'Same HH', false);
        }
      }
    }

    // Transfer candidate cross-household matches (same sex, DOB, shared parent across households).
    final nodeList = _nodesById.values.toList();
    for (var i = 0; i < nodeList.length; i++) {
      final a = nodeList[i];
      for (var j = i + 1; j < nodeList.length; j++) {
        final b = nodeList[j];
        if (a.householdId == b.householdId || a.sex != b.sex) continue;
        if (a.dateOfBirth == null || a.dateOfBirth != b.dateOfBirth) continue;
        final sharesParent = (a.fatherId != null && a.fatherId == b.fatherId) ||
            (a.motherId != null && a.motherId == b.motherId);
        if (sharesParent) {
          final minId = a.id < b.id ? a.id : b.id;
          final maxId = a.id < b.id ? b.id : a.id;
          add(minId, maxId, EdgeType.crossHouseholdLink, 'Transfer Match?', true);
        }
      }
    }

    // Preserve any additional backend-emitted edges between currently visible nodes.
    for (final edge in extraEdges) {
      add(edge.sourceId, edge.targetId, edge.edgeType, edge.label ?? edge.edgeType.label, edge.crossHousehold);
    }

    _edges
      ..clear()
      ..addAll(nextEdges);
  }

  Offset _computeCentroid() {
    if (_nodePositions.isEmpty) {
      return const Offset(TreeLayoutMetrics.canvasWidth / 2, TreeLayoutMetrics.canvasHeight / 2);
    }
    double sumX = 0;
    double sumY = 0;
    for (final pos in _nodePositions.values) {
      sumX += pos.dx + TreeLayoutMetrics.nodeWidth / 2;
      sumY += pos.dy + TreeLayoutMetrics.nodeHeight / 2;
    }
    return Offset(sumX / _nodePositions.length, sumY / _nodePositions.length);
  }
}
