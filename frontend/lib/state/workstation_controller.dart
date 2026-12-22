import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';
import '../services/myanpass_api_client.dart';
import '../widgets/genogram_layout.dart';
import '../widgets/tree_layout.dart';

class ChatEntry {
  const ChatEntry({
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.aiStatus,
    this.nodeCount,
    this.edgeCount,
    this.viewMode,
    this.isError = false,
  });

  final bool isUser;
  final String text;
  final DateTime timestamp;
  final AiStatus? aiStatus;
  final int? nodeCount;
  final int? edgeCount;
  final ViewMode? viewMode;
  final bool isError;
}

class WorkstationController extends ChangeNotifier {
  WorkstationController(this._api);

  final MyanPassApiClient _api;

  bool isInitializing = false;
  bool isLoadingGraph = false;
  bool isRunningCrossCheck = false;
  bool isExporting = false;
  String? errorMessage;
  String? infoMessage;

  SystemStatus? systemStatus;

  LookupType lookupType = LookupType.nrc;
  int selectedDegree = 2;
  AiStatus aiStatus = AiStatus.localRuleEngine;
  ViewMode viewMode = ViewMode.standard;
  CanvasDisplayMode displayMode = CanvasDisplayMode.genogram;
  ThemeMode themeMode = ThemeMode.light;
  AppSection activeSection = AppSection.dashboard;
  bool isNavCollapsed = false;
  final List<ChatEntry> chatEntries = [];

  DashboardStats? dashboardStats;
  bool isLoadingDashboard = false;
  String? dashboardError;

  bool isDrawerOpen = false;
  int activeDrawerTab = 0;
  HouseholdSummary? selectedGraphHousehold;
  int historyRefreshToken = 0;
  int? requestedHistoryDetailId;

  void setActiveSection(AppSection section) {
    if (activeSection == section) return;
    activeSection = section;
    notifyListeners();
  }

  void toggleNavCollapsed() {
    isNavCollapsed = !isNavCollapsed;
    notifyListeners();
  }

  void openHistoryCase(int historyId) {
    requestedHistoryDetailId = historyId;
    activeSection = AppSection.history;
    notifyListeners();
  }

  void consumeRequestedHistoryDetailId() {
    requestedHistoryDetailId = null;
  }

  Future<void> fetchDashboardStats({bool force = false}) async {
    if (isLoadingDashboard) return;
    if (!force && dashboardStats != null) return;
    isLoadingDashboard = true;
    dashboardError = null;
    notifyListeners();
    try {
      dashboardStats = await _api.getDashboardStats();
    } catch (e) {
      dashboardError = e.toString();
    } finally {
      isLoadingDashboard = false;
      notifyListeners();
    }
  }

  Future<PageResponse<HouseholdSummary>> searchHouseholdsPage({
    String query = '',
    int page = 0,
    int size = 20,
  }) {
    return _api.searchHouseholds(query: query, page: page, size: size);
  }

  Future<PageResponse<HouseholdSummary>> fetchHouseholdRecords({
    String? query,
    String? region,
    String? city,
    String? township,
    HouseholdRecordStatus? recordStatus,
    String? createdFrom,
    String? createdTo,
    String? updatedFrom,
    String? updatedTo,
    int page = 0,
    int size = 20,
    String sortBy = 'serialNumber',
    String sortDir = 'asc',
  }) {
    return _api.listHouseholdRecords(
      query: query,
      region: region,
      city: city,
      township: township,
      recordStatus: recordStatus,
      createdFrom: createdFrom,
      createdTo: createdTo,
      updatedFrom: updatedFrom,
      updatedTo: updatedTo,
      page: page,
      size: size,
      sortBy: sortBy,
      sortDir: sortDir,
    );
  }

  Future<PageResponse<MemberNode>> fetchCitizenRecords({
    String? query,
    String? householdSerial,
    String? region,
    String? city,
    String? township,
    MaritalStatusFilter? maritalStatus,
    MembershipStatusFilter? membershipStatus,
    RecordStatus? recordStatus,
    bool? hasNrc,
    String? sex,
    String? occupation,
    String? dobFrom,
    String? dobTo,
    int? minAge,
    int? maxAge,
    int page = 0,
    int size = 20,
    String sortBy = 'fullNameEn',
    String sortDir = 'asc',
  }) {
    return _api.listCitizenRecords(
      query: query,
      householdSerial: householdSerial,
      region: region,
      city: city,
      township: township,
      maritalStatus: maritalStatus,
      membershipStatus: membershipStatus,
      recordStatus: recordStatus,
      hasNrc: hasNrc,
      sex: sex,
      occupation: occupation,
      dobFrom: dobFrom,
      dobTo: dobTo,
      minAge: minAge,
      maxAge: maxAge,
      page: page,
      size: size,
      sortBy: sortBy,
      sortDir: sortDir,
    );
  }

  Future<PageResponse<VerificationHistorySummary>> fetchVerificationHistory({
    Severity? severity,
    String? query,
    String? fromDate,
    String? toDate,
    int page = 0,
    int size = 20,
  }) {
    return _api.listVerificationHistory(
      severity: severity,
      query: query,
      fromDate: fromDate,
      toDate: toDate,
      page: page,
      size: size,
    );
  }

  Future<VerificationHistoryDetail> fetchVerificationHistoryDetail(int id) {
    return _api.getVerificationHistoryDetail(id);
  }

  String? get activeSerial => _activeSerial;

  void setSelectedDegree(int degree) {
    final bounded = degree.clamp(1, 3);
    if (selectedDegree == bounded) return;
    selectedDegree = bounded;
    notifyListeners();
  }

  /// Fetches a read-only single-household or single-citizen snapshot without
  /// modifying the Linkage Graph canvas state (used by the Dashboard inspector).
  Future<GraphResponse> fetchRegistrySnapshot({
    String? nrc,
    String? uid,
    String? serialNumber,
  }) {
    return _api.getHouseholdTree(
      nrc: nrc?.trim().isNotEmpty == true ? nrc!.trim() : null,
      uid: uid?.trim().isNotEmpty == true ? uid!.trim() : null,
      serialNumber: serialNumber?.trim().isNotEmpty == true ? serialNumber!.trim() : null,
      degree: 0,
      viewMode: ViewMode.standard,
      includeHistory: false,
    );
  }

  /// Parallel debounced server-side autocomplete restricted to NRC & Household Serial.
  Future<UnifiedSearchResults> searchRegistry(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      return const UnifiedSearchResults(households: [], citizens: []);
    }
    final results = await Future.wait([
      _api.searchHouseholds(query: q, page: 0, size: 10),
      _api.lookupCitizens(q),
    ]);
    return UnifiedSearchResults(
      households: (results[0] as PageResponse<HouseholdSummary>).content,
      citizens: results[1] as List<MemberLookupItem>,
    );
  }

  /// Selects a household from the Linkage Graph toolbar picker.
  Future<void> selectHouseholdForGraph(
    String serialNumber, {
    HouseholdSummary? summary,
    int? degree,
  }) async {
    if (summary != null) {
      selectedGraphHousehold = summary;
    }
    lookupType = LookupType.serialNumber;
    await _loadGraphByTarget(
      serialNumber: serialNumber.trim(),
      degree: degree ?? selectedDegree,
    );
  }

  /// Selects a citizen autocomplete result onto the Linkage Graph.
  Future<void> selectCitizenForGraph(MemberLookupItem item, {int? degree}) async {
    final nrc = item.nrcNumber?.trim();
    if (nrc != null && nrc.isNotEmpty) {
      lookupType = LookupType.nrc;
      await _loadGraphByTarget(
        nrc: nrc.replaceAll(RegExp(r'\s+'), ''),
        degree: degree ?? selectedDegree,
      );
      return;
    }
    final serial = item.serialNumber?.trim();
    if (serial != null && serial.isNotEmpty) {
      lookupType = LookupType.serialNumber;
      await _loadGraphByTarget(
        serialNumber: serial,
        degree: degree ?? selectedDegree,
      );
      return;
    }
    errorMessage = 'ဤနိုင်ငံသားအတွက် မှတ်ပုံတင် သို့မဟုတ် အိမ်ထောင်စုအမှတ်စဉ် မရှိသေးပါ။';
    notifyListeners();
  }

  /// Unified search submission: strictly accepts NRC or Household Serial Number.
  Future<void> searchUnified(String rawInput, {int? degree}) async {
    final value = rawInput.trim();
    if (value.isEmpty) {
      errorMessage = 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ် ထည့်သွင်းရှာဖွေပါ။';
      notifyListeners();
      return;
    }
    final effectiveDegree = degree ?? selectedDegree;
    final kind = detectRegistryQueryKind(value);
    switch (kind) {
      case RegistryQueryKind.uid:
        errorMessage = 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ်ဖြင့်သာ ရှာဖွေနိုင်ပါသည်။';
        notifyListeners();
        return;
      case RegistryQueryKind.nrc:
        lookupType = LookupType.nrc;
        await _loadGraphByTarget(
          nrc: value.replaceAll(RegExp(r'\s+'), ''),
          degree: effectiveDegree,
        );
        return;
      case RegistryQueryKind.serialNumber:
        lookupType = LookupType.serialNumber;
        await _loadGraphByTarget(
          serialNumber: value,
          degree: effectiveDegree,
        );
        return;
      case RegistryQueryKind.text:
        isLoadingGraph = true;
        errorMessage = null;
        notifyListeners();
        try {
          final results = await searchRegistry(value);
          if (results.households.isNotEmpty) {
            final first = results.households.first;
            selectedGraphHousehold = first;
            isLoadingGraph = false;
            await selectHouseholdForGraph(first.serialNumber, summary: first, degree: effectiveDegree);
            return;
          }
          if (results.citizens.isNotEmpty) {
            isLoadingGraph = false;
            await selectCitizenForGraph(results.citizens.first, degree: effectiveDegree);
            return;
          }
          errorMessage = 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ်ဖြင့်သာ ရှာဖွေနိုင်ပါသည်။';
        } catch (e) {
          errorMessage = e.toString();
        } finally {
          isLoadingGraph = false;
          notifyListeners();
        }
    }
  }

  void clearSelectedGraphHousehold() {
    selectedGraphHousehold = null;
    notifyListeners();
  }

  /// Centers the canvas on the currently selected node (or re-centers the graph).
  void focusSelectedOrCenter() {
    final target = selectedNode;
    if (target != null && _nodePositions.containsKey(target.id)) {
      selectNodeById(target.id, center: true);
      return;
    }
    if (_nodesById.isNotEmpty) {
      lastCenterTarget = _computeCentroid();
      centerRequestId++;
      infoMessage = 'လက်ရှိ ဆက်စပ်မှုပြဇယား၏ အလယ်ဗဟိုသို့ ညှိပြီးပါပြီ။';
      notifyListeners();
    }
  }

  /// Returns a friendly display label for a household summary (e.g. `HH-102 · U Kyaw Zin`).
  String householdOptionLabel(HouseholdSummary hh) {
    for (final node in _nodesById.values) {
      if (node.householdId == hh.id &&
          (node.relationshipToHead.toLowerCase() == 'head' ||
                node.relationshipToHead == 'အိမ်ထောင်ဦးစီး') &&
          node.fullNameEn.trim().isNotEmpty) {
        return '${hh.serialNumber} · ${node.fullNameEn}';
      }
    }
    final loc = (hh.township != null && hh.township!.trim().isNotEmpty)
        ? hh.township!.trim()
        : (hh.stateDivision?.trim() ?? '');
    return loc.isNotEmpty ? '${hh.serialNumber} · $loc' : hh.serialNumber;
  }

  void toggleTheme() {
    themeMode = themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  double get currentNodeWidth =>
      displayMode == CanvasDisplayMode.genogram ? GenogramMetrics.boxWidth : TreeLayoutMetrics.nodeWidth;
  double get currentNodeHeight =>
      displayMode == CanvasDisplayMode.genogram ? GenogramMetrics.boxHeight : TreeLayoutMetrics.nodeHeight;

  // Draw.io canvas state (single source of truth)
  final Map<int, MemberNode> _nodesById = {};
  final Map<int, Offset> _nodePositions = {};
  final List<GraphEdge> _edges = [];
  final Set<String> _expandingKeys = {};
  final Map<int, Set<RelationDirection>> _exhaustedDirections = {};

  // Empty newly created household frames dropped on the canvas (act as drag-and-drop targets)
  final Map<int, HouseholdHeader> _emptyHouseholds = {};
  final Map<int, Offset> _emptyHouseholdPositions = {};

  MemberNode? selectedNode;
  HouseholdHeader? selectedHousehold;
  GraphEdge? selectedEdge;
  int? draggingNodeId;

  // Collapsed parent branches (subtle '−' toggle when many relatives are open)
  final Set<int> _collapsedParentIds = {};

  // Relationship & household history state (default OFF to keep canvas uncluttered)
  bool showHistory = false;
  bool isLoadingHistory = false;
  CitizenHistory? selectedNodeHistory;
  final List<GraphEdge> _historicalEdges = [];

  int centerRequestId = 0;
  Offset lastCenterTarget = const Offset(
    TreeLayoutMetrics.canvasWidth / 2,
    TreeLayoutMetrics.canvasHeight / 2,
  );

  CrossCheckResponse? crossCheckReport;
  ParsedIntent? lastParsedIntent;
  String? aiBannerText;
  bool isAiBannerVisible = false;
  Set<int> aiMatchedNodeIds = {};
  String? aiFilterSummary;

  void clearAiFilter() {
    if (aiMatchedNodeIds.isEmpty && aiFilterSummary == null) return;
    aiMatchedNodeIds = {};
    aiFilterSummary = null;
    notifyListeners();
  }

  String? _activeNrc;
  String? _activeUid;
  String? _activeSerial;
  bool _alwaysShowSingleHouseholdFrame = false;

  String get apiBaseUrl => _api.baseUrl;
  List<MemberNode> get nodes => _nodesById.values.toList(growable: false);
  List<MemberNode> get visibleNodes {
    final hidden = _computeHiddenDescendantIds();
    return _nodesById.values.where((n) => !hidden.contains(n.id)).toList(growable: false);
  }
  Map<int, Offset> get nodePositions => Map.unmodifiable(_nodePositions);
  List<GraphEdge> get edges {
    final hidden = _computeHiddenDescendantIds();
    final source = showHistory ? [..._edges, ..._historicalEdges] : _edges;
    return source
        .where((e) => !hidden.contains(e.sourceId) &&
            (e.edgeType == EdgeType.previousHouseholdLink
                ? displayMode == CanvasDisplayMode.cards
                : !hidden.contains(e.targetId)))
        .toList(growable: false);
  }
  Map<int, HouseholdHeader> get emptyHouseholds => Map.unmodifiable(_emptyHouseholds);
  Map<int, Offset> get emptyHouseholdPositions => Map.unmodifiable(_emptyHouseholdPositions);
  bool get hasNodes => _nodesById.isNotEmpty || _emptyHouseholds.isNotEmpty;
  bool get alwaysShowSingleHouseholdFrame => _alwaysShowSingleHouseholdFrame;

  List<HouseholdFrame> get activeFrames => computeDynamicHouseholdFrames(
        visibleNodes,
        _nodePositions,
        showSingleNodeFrames: _alwaysShowSingleHouseholdFrame,
        emptyHouseholds: _emptyHouseholds,
        emptyHouseholdPositions: _emptyHouseholdPositions,
        nodeWidth: currentNodeWidth,
        nodeHeight: currentNodeHeight,
      );

  bool isBranchCollapsed(int nodeId) => _collapsedParentIds.contains(nodeId);

  bool hasChildrenOnCanvas(int nodeId) =>
      _nodesById.values.any((m) => m.fatherId == nodeId || m.motherId == nodeId);

  int hiddenDescendantCount(int nodeId) {
    if (!_collapsedParentIds.contains(nodeId)) return 0;
    return _descendantsOf(nodeId).length;
  }

  void toggleCollapseBranch(int nodeId) {
    if (_collapsedParentIds.contains(nodeId)) {
      _collapsedParentIds.remove(nodeId);
    } else if (hasChildrenOnCanvas(nodeId)) {
      _collapsedParentIds.add(nodeId);
    }
    notifyListeners();
  }

  void clearSelection() {
    if (selectedNode == null &&
        selectedHousehold == null &&
        selectedEdge == null &&
        !isDrawerOpen &&
        aiMatchedNodeIds.isEmpty &&
        aiFilterSummary == null) {
      return;
    }
    selectedNode = null;
    selectedNodeHistory = null;
    selectedHousehold = null;
    selectedEdge = null;
    isDrawerOpen = false;
    aiMatchedNodeIds = {};
    aiFilterSummary = null;
    notifyListeners();
  }

  /// Strictly click-driven focus set: selected person + direct edges + 1-hop relatives.
  /// When no node is selected and an AI filter query matched nodes, highlights those
  /// matches while dimming non-matching connector relatives.
  Set<int>? get activeFocusRelatedIds {
    final focusId = selectedNode?.id;
    if (focusId == null || !_nodesById.containsKey(focusId)) {
      return aiMatchedNodeIds.isNotEmpty ? aiMatchedNodeIds : null;
    }
    final focus = _nodesById[focusId]!;
    final related = <int>{focusId};
    if (focus.fatherId != null) related.add(focus.fatherId!);
    if (focus.motherId != null) related.add(focus.motherId!);
    if (focus.spouseId != null) related.add(focus.spouseId!);

    for (final m in _nodesById.values) {
      if (m.fatherId == focusId || m.motherId == focusId) related.add(m.id);
      if (m.spouseId == focusId) related.add(m.id);
      final sharesFather = focus.fatherId != null && m.fatherId == focus.fatherId;
      final sharesMother = focus.motherId != null && m.motherId == focus.motherId;
      if (sharesFather || sharesMother) related.add(m.id);
    }
    if (showHistory) {
      for (final e in _historicalEdges) {
        if (e.edgeType == EdgeType.formerSpouseOf) {
          if (e.sourceId == focusId) related.add(e.targetId);
          if (e.targetId == focusId) related.add(e.sourceId);
        }
      }
    }
    return related;
  }

  void setDisplayMode(CanvasDisplayMode mode) {
    if (displayMode == mode) return;
    displayMode = mode;
    if (_nodesById.isNotEmpty) {
      resetLayout();
    } else {
      notifyListeners();
    }
  }

  GraphResponse get currentGraphSnapshot {
    final householdIds = _nodesById.values.map((m) => m.householdId).whereType<int>().toSet();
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

  (bool enabled, String tooltip) directionState(MemberNode node, RelationDirection direction) {
    if (direction == RelationDirection.up) {
      final parentIds = <int>[
        if (node.fatherId != null) node.fatherId!,
        if (node.motherId != null) node.motherId!,
      ];
      if (parentIds.isEmpty) {
        return (false, 'မိဘမှတ်တမ်း မရှိပါ');
      }
      if (parentIds.every(_nodesById.containsKey)) {
        return (false, 'မိဘများကို ဇယားပေါ်တွင် ပြသထားပြီးဖြစ်ပါသည်');
      }
      if (_exhaustedDirections[node.id]?.contains(RelationDirection.up) ?? false) {
        return (false, 'ထပ်တိုး မိဘမှတ်တမ်း မရှိပါ');
      }
      return (true, 'မိဘများကို တိုးချဲ့ကြည့်မည်');
    }

    if (_exhaustedDirections[node.id]?.contains(direction) ?? false) {
      return (false, 'ထပ်တိုး ${direction.tooltip} မရှိပါ');
    }
    return (true, '${direction.tooltip} ကို တိုးချဲ့ကြည့်မည်');
  }

  Future<void> initialize() async {
    isInitializing = true;
    errorMessage = null;
    notifyListeners();

    try {
      systemStatus = await _api.getHealth();
      aiStatus = systemStatus!.defaultAiStatus;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<List<MemberLookupItem>> lookupCitizens(String query) {
    return _api.lookupCitizens(query);
  }

  void setLookupType(LookupType type) {
    if (lookupType == type) return;
    lookupType = type;
    notifyListeners();
  }

  Future<void> _loadGraphByTarget({
    String? nrc,
    String? uid,
    String? serialNumber,
    required int degree,
  }) async {
    final boundedDegree = degree.clamp(0, 3);
    isLoadingGraph = true;
    errorMessage = null;
    infoMessage = null;
    isAiBannerVisible = false;
    aiBannerText = null;
    aiMatchedNodeIds = {};
    aiFilterSummary = null;
    lastParsedIntent = null;
    crossCheckReport = null;
    selectedEdge = null;
    selectedHousehold = null;
    notifyListeners();

    try {
      final fetched = await _api.getHouseholdTree(
        nrc: nrc,
        uid: uid,
        serialNumber: serialNumber,
        degree: boundedDegree,
        viewMode: viewMode,
        includeHistory: showHistory,
      );

      _activeNrc = nrc;
      _activeUid = uid;
      _activeSerial = serialNumber;
      _alwaysShowSingleHouseholdFrame = serialNumber != null || fetched.nodes.length > 1;

      _replaceCanvasWith(fetched.nodes, fetched.edges);
      isDrawerOpen = false;
      if (serialNumber != null && serialNumber.isNotEmpty) {
        infoMessage = '$serialNumber အတွက် ဆက်စပ်မှုအဆင့် $boundedDegree° — အိမ်ထောင်စုဝင် ${fetched.nodes.length} ဦး ပြသထားပါသည်။';
      } else {
        final label = nrc ?? uid ?? '';
        infoMessage = '$label အတွက် ဆက်စပ်မှုအဆင့် $boundedDegree° — နိုင်ငံသား ${fetched.nodes.length} ဦး ပြသထားပါသည်။';
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  /// Structured lookup kept for programmatic callers (delegates to unified loader).
  Future<void> searchStructured(String rawInput) async {
    final value = rawInput.trim();
    if (value.isEmpty) {
      errorMessage = lookupType == LookupType.nrc
          ? 'နိုင်ငံသား မှတ်ပုံတင်အမှတ် ထည့်သွင်းပါ (ဥပမာ - 12/TaMaNa(N)142856)။'
          : 'အိမ်ထောင်စု အမှတ်စဉ် ထည့်သွင်းပါ (ဥပမာ - တမန-၀၁၄၈၂၅)။';
      notifyListeners();
      return;
    }
    final isNrc = lookupType == LookupType.nrc;
    final normalized = isNrc ? value.replaceAll(' ', '') : value;
    await _loadGraphByTarget(
      nrc: isNrc ? normalized : null,
      serialNumber: isNrc ? null : normalized,
      degree: 0,
    );
  }

  /// Natural language lookup: strictly routed to POST /api/v1/query/nl (AiClientPort).
  Future<void> runNaturalLanguageQuery(String prompt) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      errorMessage = 'AI ဖြင့် ရှာဖွေရန် မြန်မာ သို့မဟုတ် အင်္ဂလိပ်ဘာသာဖြင့် မေးခွန်းရိုက်ထည့်ပါ။';
      notifyListeners();
      return;
    }

    isLoadingGraph = true;
    errorMessage = null;
    infoMessage = null;
    crossCheckReport = null;
    selectedEdge = null;
    selectedHousehold = null;
    chatEntries.add(ChatEntry(isUser: true, text: cleanPrompt, timestamp: DateTime.now()));
    notifyListeners();

    try {
      final result = await _api.queryNaturalLanguage(cleanPrompt);
      viewMode = result.viewMode;
      aiStatus = result.aiStatus;
      lastParsedIntent = result.parsedIntent;
      final plainFilterSummary = result.matchedNodeIds.isNotEmpty
          ? 'ကိုက်ညီသူ ${result.matchedNodeIds.length} ဦး တွေ့ရှိပြီး အထူးပြုဖော်ပြထားပါသည်'
          : null;
      final confirmation = _buildPlainSearchConfirmation(result);
      aiBannerText = confirmation;
      isAiBannerVisible = true;
      aiMatchedNodeIds = result.matchedNodeIds.toSet();
      aiFilterSummary = plainFilterSummary;
      _activeNrc = result.parsedIntent.nrcNumber;
      _activeUid = result.parsedIntent.uidNumber;
      _activeSerial = result.parsedIntent.serialNumber;
      _alwaysShowSingleHouseholdFrame = result.graph.nodes.length > 1;

      _replaceCanvasWith(result.graph.nodes, result.graph.edges);
      isDrawerOpen = false;
      final summaryLine = (plainFilterSummary != null && plainFilterSummary != confirmation)
          ? '$confirmation\n$plainFilterSummary'
          : confirmation;
      chatEntries.add(
        ChatEntry(
          isUser: false,
          text: summaryLine,
          aiStatus: result.aiStatus,
          nodeCount: result.graph.nodes.length,
          edgeCount: result.graph.edges.length,
          viewMode: result.viewMode,
          timestamp: DateTime.now(),
        ),
      );
    } catch (e) {
      errorMessage = e.toString();
      chatEntries.add(
        ChatEntry(
          isUser: false,
          text: e.toString(),
          isError: true,
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  // ==================== HISTORY (READ-ONLY) ====================

  Future<void> toggleShowHistory(bool enabled) async {
    if (showHistory == enabled) return;
    showHistory = enabled;
    selectedEdge = null;
    notifyListeners();

    if (!enabled) {
      _historicalEdges.clear();
      notifyListeners();
      return;
    }
    if (_nodesById.isNotEmpty) {
      await _fetchHistoryForCanvasNodes();
    }
  }

  Future<void> loadHistoryForNode(int memberId) async {
    isLoadingHistory = true;
    notifyListeners();
    try {
      final fetched = await _api.getCitizenHistory(memberId);
      if (selectedNode?.id == memberId) {
        selectedNodeHistory = fetched;
      }
    } catch (_) {
      // Non-blocking history load
    } finally {
      isLoadingHistory = false;
      notifyListeners();
    }
  }

  Future<void> showHouseholdOnCanvas(int householdId, String? serialNumber) async {
    if (serialNumber == null || serialNumber.trim().isEmpty) return;
    isLoadingGraph = true;
    errorMessage = null;
    notifyListeners();
    try {
      final fetched = await _api.getHouseholdTree(
        serialNumber: serialNumber,
        degree: 0,
        viewMode: viewMode,
        includeHistory: showHistory,
      );
      _alwaysShowSingleHouseholdFrame = true;
      _emptyHouseholds.remove(householdId);
      _emptyHouseholdPositions.remove(householdId);
      _dropNodesOntoCanvas(fetched.nodes);
      _mergeHistoricalEdges(fetched.edges);
      infoMessage = 'ယခင်အိမ်ထောင်စု $serialNumber ကို ဇယားပေါ် ဖွင့်ပြီးပါပြီ။';
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  Future<void> _fetchHistoryForCanvasNodes() async {
    final ids = _nodesById.keys.toList();
    if (ids.isEmpty) return;

    isLoadingGraph = true;
    notifyListeners();
    try {
      final seenHistKeys = <String>{};
      final nextHistEdges = <GraphEdge>[];
      final existingPositions = Map<int, Offset>.from(_nodePositions);
      final newlyAdded = <MemberNode>[];

      for (final id in ids) {
        final fetched = await _api.getCitizenRelations(
          citizenId: id,
          direction: RelationDirection.all,
          viewMode: viewMode,
          includeHistory: true,
        );

        for (final candidate in fetched.nodes) {
          final isNew = !_nodesById.containsKey(candidate.id);
          final isHistoricalPartner = fetched.edges.any(
            (e) => e.edgeType == EdgeType.formerSpouseOf &&
                (e.sourceId == candidate.id || e.targetId == candidate.id),
          );
          if (isNew && isHistoricalPartner) {
            _nodesById[candidate.id] = candidate;
            newlyAdded.add(candidate);
          }
        }

        for (final edge in fetched.edges) {
          if (!edge.edgeType.isHistorical) continue;
          final key = '${edge.sourceId}->${edge.targetId}:${edge.edgeType.wireValue}';
          if (seenHistKeys.add(key)) {
            nextHistEdges.add(edge);
          }
        }
      }

      if (newlyAdded.isNotEmpty) {
        final anchor = _nodePositions.values.isNotEmpty ? _computeCentroid() + const Offset(280, 0) : const Offset(1700, 1200);
        final occupied = existingPositions.values
            .map((p) => Rect.fromLTWH(p.dx, p.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight))
            .toList();
        final placements = placeDirectionalNeighbors(anchor, RelationDirection.right, newlyAdded, occupied);
        for (final m in newlyAdded) {
          _nodePositions[m.id] = placements[m.id] ?? anchor;
        }
      }

      if (displayMode == CanvasDisplayMode.cards) {
        for (final edge in nextHistEdges) {
          if (edge.edgeType != EdgeType.previousHouseholdLink) continue;
          final hhId = edge.targetId;
          final hasVisibleNode = _nodesById.values.any((n) => n.householdId == hhId);
          if (!hasVisibleNode && !_emptyHouseholds.containsKey(hhId)) {
            _emptyHouseholds[hhId] = HouseholdHeader(
              id: hhId,
              serialNumber: edge.label,
            );
            _emptyHouseholdPositions[hhId] = _findOpenHouseholdOrigin();
          }
        }
      }

      _historicalEdges
        ..clear()
        ..addAll(nextHistEdges);
      _rebuildEdges();
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoadingGraph = false;
      notifyListeners();
    }
  }

  void _mergeHistoricalEdges(List<GraphEdge> incoming) {
    final existing = _historicalEdges
        .map((e) => '${e.sourceId}->${e.targetId}:${e.edgeType.wireValue}')
        .toSet();
    for (final edge in incoming) {
      if (!edge.edgeType.isHistorical) continue;
      final key = '${edge.sourceId}->${edge.targetId}:${edge.edgeType.wireValue}';
      if (existing.add(key)) {
        _historicalEdges.add(edge);
      }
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
        includeHistory: showHistory,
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
        infoMessage = '${anchor.fullNameEn} အတွက် ထပ်တိုး ${direction.tooltip} မရှိပါ။';
      } else {
        final occupied = _nodePositions.values
            .map((pos) => Rect.fromLTWH(pos.dx, pos.dy, TreeLayoutMetrics.nodeWidth, TreeLayoutMetrics.nodeHeight))
            .toList();
        final placements = placeDirectionalNeighbors(anchorPos, direction, newNodes, occupied);

        for (final node in newNodes) {
          _nodesById[node.id] = node;
          _nodePositions[node.id] = placements[node.id] ?? anchorPos + const Offset(280, 0);
          if (node.householdId != null) {
            _emptyHouseholds.remove(node.householdId);
            _emptyHouseholdPositions.remove(node.householdId);
          }
        }
        _exhaustedDirections.putIfAbsent(nodeId, () => <RelationDirection>{}).add(direction);
        _rebuildEdges(extraEdges: fetched.edges);
        infoMessage = '${direction.tooltip} ${newNodes.length} ဦး ထပ်မံထည့်သွင်းပြီးပါပြီ။';
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      _expandingKeys.remove(key);
      notifyListeners();
    }
  }

  // ==================== DRAG & SELECTION ====================

  void startDraggingNode(int nodeId) {
    draggingNodeId = nodeId;
    notifyListeners();
  }

  void moveNodeBy(int nodeId, Offset delta) {
    final current = _nodePositions[nodeId];
    if (current == null) return;
    final nextX = (current.dx + delta.dx)
        .clamp(24.0, TreeLayoutMetrics.canvasWidth - currentNodeWidth - 24.0);
    final nextY = (current.dy + delta.dy)
        .clamp(24.0, TreeLayoutMetrics.canvasHeight - currentNodeHeight - 24.0);
    _nodePositions[nodeId] = Offset(nextX, nextY);
    notifyListeners();
  }

  /// Ends visual card rearrangement drag (read-only: never modifies registry data).
  void endDraggingNode() {
    draggingNodeId = null;
    notifyListeners();
  }

  void selectNode(MemberNode node, {bool openDrawer = true}) {
    selectedNode = node;
    selectedHousehold = null;
    selectedEdge = null;
    if (openDrawer) {
      isDrawerOpen = true;
    }
    selectedNodeHistory = null;
    notifyListeners();
    loadHistoryForNode(node.id);
  }

  void selectHouseholdFrame(HouseholdFrame frame) {
    HouseholdHeader? header = _emptyHouseholds[frame.householdId];
    if (header == null) {
      for (final node in _nodesById.values) {
        if (node.householdId == frame.householdId && node.household != null) {
          header = node.household;
          break;
        }
      }
    }
    if (header == null) return;
    selectedHousehold = header;
    selectedNode = null;
    selectedEdge = null;
    isDrawerOpen = true;
    activeDrawerTab = 0;
    notifyListeners();
  }

  void selectEdge(GraphEdge? edge) {
    selectedEdge = edge;
    notifyListeners();
  }

  void selectNodeById(int nodeId, {bool center = false}) {
    final found = _nodesById[nodeId];
    if (found == null) return;
    selectedNode = found;
    selectedHousehold = null;
    selectedEdge = null;
    isDrawerOpen = true;
    selectedNodeHistory = null;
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
    loadHistoryForNode(nodeId);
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

  void setViewMode(ViewMode nextMode) {
    if (viewMode == nextMode) return;
    viewMode = nextMode;
    notifyListeners();
  }

  void resetLayout() {
    if (_nodesById.isEmpty) return;
    const center = Offset(TreeLayoutMetrics.canvasWidth / 2, TreeLayoutMetrics.canvasHeight / 2);
    final recomputed = displayMode == CanvasDisplayMode.genogram
        ? computeTidyGenogramLayout(
            nodes,
            center,
            includeFormerSpouses: showHistory,
            edges: _historicalEdges,
          )
        : computeInitialPositions(nodes, center);
    _nodePositions
      ..clear()
      ..addAll(recomputed);
    lastCenterTarget = _computeCentroid();
    centerRequestId++;
    infoMessage = displayMode == CanvasDisplayMode.genogram
        ? 'မိသားစုဇယား အလိုအလျောက် စီစဉ်ပြီးပါပြီ။'
        : 'ဇယားအလိုအလျောက် စီစဉ်ပြီးပါပြီ။';
    notifyListeners();
  }

  String _degreeLabelMm(int degree) {
    return switch (degree) {
      1 => 'ဆက်စပ်မှုအဆင့် ၁ ဆင့်',
      2 => 'ဆက်စပ်မှုအဆင့် ၂ ဆင့်',
      3 => 'ဆက်စပ်မှုအဆင့် ၃ ဆင့်',
      _ => 'ဆက်စပ်မှုအဆင့် $degree',
    };
  }

  bool _isTechnicalExplanation(String text) {
    final lower = text.toLowerCase();
    return lower.contains('local ai parsed') ||
        lower.contains('local rule engine') ||
        lower.contains('fastapi') ||
        lower.contains('degraded') ||
        lower.contains('mock') ||
        lower.contains('ollama') ||
        lower.contains('fallback');
  }

  String _buildPlainSearchConfirmation(NlQueryResponse result) {
    final rawExplanation = result.explanation.trim();
    final hasTarget = (result.parsedIntent.serialNumber?.trim().isNotEmpty ?? false) ||
        (result.parsedIntent.nrcNumber?.trim().isNotEmpty ?? false) ||
        (result.parsedIntent.uidNumber?.trim().isNotEmpty ?? false);

    final needsClarification = result.parsedIntent.confidence <= 0.5 ||
        (!hasTarget && result.graph.nodes.isEmpty);
    if (needsClarification) {
      final lower = rawExplanation.toLowerCase();
      final isStandardMissingTarget = rawExplanation.isEmpty ||
          _isTechnicalExplanation(rawExplanation) ||
          lower.contains('household serial') ||
          lower.contains('nrc') ||
          lower.contains('include a') ||
          lower.contains('specify');
      if (isStandardMissingTarget) {
        return 'အိမ်ထောင်စုအမှတ် သို့မဟုတ် မှတ်ပုံတင်အမှတ် ထည့်သွင်းရှာဖွေပေးပါ။';
      }
      return rawExplanation;
    }

    if (result.matchedNodeIds.isNotEmpty) {
      return 'ကိုက်ညီသူ ${result.matchedNodeIds.length} ဦး တွေ့ရှိပြီး အထူးပြုဖော်ပြထားပါသည်';
    }
    final serial = result.parsedIntent.serialNumber?.trim();
    if (serial != null && serial.isNotEmpty) {
      return 'အိမ်ထောင်စု $serial ၏ ဆက်စပ်မှုပြဇယားကို ပြသထားပါသည် (${_degreeLabelMm(result.degree)})';
    }
    final nrc = result.parsedIntent.nrcNumber?.trim();
    if (nrc != null && nrc.isNotEmpty) {
      return 'မှတ်ပုံတင် $nrc ၏ ဆက်စပ်မှုပြဇယားကို ပြသထားပါသည် (${_degreeLabelMm(result.degree)})';
    }
    return 'ဆက်စပ်မှုပြဇယားကို ပြသထားပါသည် (လူဦးရေ ${result.graph.nodes.length} ဦး)';
  }

  void clearCanvas() {
    _nodesById.clear();
    _nodePositions.clear();
    _edges.clear();
    _historicalEdges.clear();
    _emptyHouseholds.clear();
    _emptyHouseholdPositions.clear();
    _exhaustedDirections.clear();
    _expandingKeys.clear();
    _collapsedParentIds.clear();
    selectedNode = null;
    selectedNodeHistory = null;
    selectedHousehold = null;
    selectedEdge = null;
    draggingNodeId = null;
    crossCheckReport = null;
    lastParsedIntent = null;
    aiBannerText = null;
    isAiBannerVisible = false;
    aiMatchedNodeIds = {};
    aiFilterSummary = null;
    isDrawerOpen = false;
    errorMessage = null;
    infoMessage = null;
    _activeNrc = null;
    _activeUid = null;
    _activeSerial = null;
    _alwaysShowSingleHouseholdFrame = false;
    notifyListeners();
  }

  Future<void> runCrossCheck({
    bool openDrawer = true,
    String? overrideSerialNumber,
    String? overrideNrc,
    String? overrideUid,
    int degree = 2,
  }) async {
    final hasOverride = (overrideNrc != null && overrideNrc.trim().isNotEmpty) ||
        (overrideUid != null && overrideUid.trim().isNotEmpty) ||
        (overrideSerialNumber != null && overrideSerialNumber.trim().isNotEmpty);
    final targetNrc = hasOverride ? overrideNrc?.trim() : (selectedNode?.nrcNumber ?? _activeNrc);
    final targetUid = hasOverride
        ? overrideUid?.trim()
        : (targetNrc != null ? null : (selectedNode?.uidNumber ?? _activeUid));
    final targetSerial = ((targetNrc == null || targetNrc.isEmpty) &&
            (targetUid == null || targetUid.isEmpty))
        ? (hasOverride
            ? overrideSerialNumber?.trim()
            : (selectedNode?.serialNumber ?? selectedHousehold?.serialNumber ?? _activeSerial))
        : null;

    if ((targetNrc == null || targetNrc.isEmpty) &&
        (targetUid == null || targetUid.isEmpty) &&
        (targetSerial == null || targetSerial.isEmpty)) {
      errorMessage = 'တိုက်ဆိုင်စစ်ဆေးခြင်း မစတင်မီ နိုင်ငံသား သို့မဟုတ် အိမ်ထောင်စုကို ဦးစွာရွေးချယ်ပါ။';
      notifyListeners();
      return;
    }

    isRunningCrossCheck = true;
    errorMessage = null;
    if (openDrawer) {
      isDrawerOpen = true;
      activeDrawerTab = 1;
    }
    notifyListeners();

    try {
      final report = await _api.runCrossCheck(
        nrc: (targetNrc != null && targetNrc.isNotEmpty) ? targetNrc : null,
        uid: (targetUid != null && targetUid.isNotEmpty) ? targetUid : null,
        serialNumber: (targetSerial != null && targetSerial.isNotEmpty) ? targetSerial : null,
        degree: degree.clamp(1, 2),
        viewMode: viewMode,
      );
      crossCheckReport = report;
      aiStatus = report.aiStatus;
      historyRefreshToken++;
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

  // ==================== INTERNAL HELPERS ====================

  Set<int> _descendantsOf(int rootId) {
    final descendants = <int>{};
    final queue = <int>[rootId];
    while (queue.isNotEmpty) {
      final cur = queue.removeLast();
      for (final m in _nodesById.values) {
        if ((m.fatherId == cur || m.motherId == cur) && descendants.add(m.id)) {
          queue.add(m.id);
        }
      }
    }
    return descendants;
  }

  Set<int> _computeHiddenDescendantIds() {
    if (_collapsedParentIds.isEmpty) return const {};
    final hidden = <int>{};
    for (final parentId in _collapsedParentIds) {
      hidden.addAll(_descendantsOf(parentId));
    }
    return hidden;
  }

  Offset _findOpenHouseholdOrigin() {
    const base = Offset(
      TreeLayoutMetrics.canvasWidth / 2 - TreeLayoutMetrics.nodeWidth / 2,
      TreeLayoutMetrics.canvasHeight / 2 - TreeLayoutMetrics.nodeHeight / 2,
    );
    if (!hasNodes) return base;
    double maxX = 0;
    for (final pos in _nodePositions.values) {
      if (pos.dx + TreeLayoutMetrics.nodeWidth > maxX) {
        maxX = pos.dx + TreeLayoutMetrics.nodeWidth;
      }
    }
    for (final pos in _emptyHouseholdPositions.values) {
      if (pos.dx + TreeLayoutMetrics.nodeWidth + 44 > maxX) {
        maxX = pos.dx + TreeLayoutMetrics.nodeWidth + 44;
      }
    }
    return Offset(
      (maxX + 90).clamp(64.0, TreeLayoutMetrics.canvasWidth - 360),
      base.dy,
    );
  }

  void _dropNodesOntoCanvas(List<MemberNode> incoming) {
    final added = <MemberNode>[];
    for (final node in incoming) {
      _nodesById[node.id] = node;
      if (!_nodePositions.containsKey(node.id)) {
        added.add(node);
      }
    }
    if (added.isNotEmpty) {
      final center = _nodePositions.isEmpty
          ? const Offset(TreeLayoutMetrics.canvasWidth / 2, TreeLayoutMetrics.canvasHeight / 2)
          : _computeCentroid() + const Offset(320, 0);
      final newPos = computeInitialPositions(added, center);
      _nodePositions.addAll(newPos);
      lastCenterTarget = Offset(
        _nodePositions[added.first.id]!.dx + TreeLayoutMetrics.nodeWidth / 2,
        _nodePositions[added.first.id]!.dy + TreeLayoutMetrics.nodeHeight / 2,
      );
      centerRequestId++;
    }
    _rebuildEdges();
  }

  void _replaceCanvasWith(List<MemberNode> incomingNodes, List<GraphEdge> incomingEdges) {
    _nodesById.clear();
    _nodePositions.clear();
    _edges.clear();
    _emptyHouseholds.clear();
    _emptyHouseholdPositions.clear();
    _exhaustedDirections.clear();
    _expandingKeys.clear();
    selectedNode = null;
    selectedHousehold = null;
    selectedEdge = null;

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
    final initial = displayMode == CanvasDisplayMode.genogram
        ? computeTidyGenogramLayout(
            deduped,
            center,
            includeFormerSpouses: showHistory,
            edges: incomingEdges,
          )
        : computeInitialPositions(deduped, center);
    _nodePositions.addAll(initial);
    _rebuildEdges(extraEdges: incomingEdges);

    if (deduped.length == 1) {
      selectedNode = deduped.first;
    }
    lastCenterTarget = _computeCentroid();
    centerRequestId++;
  }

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
        add(father.id, member.id, EdgeType.fatherOf, 'ဖခင်', cross);
        kinshipConnected..add(father.id)..add(member.id);
        if (cross) add(father.id, member.id, EdgeType.crossHouseholdLink, 'အိမ်ထောင်စုချင်းဆက်စပ်မှု', true);
      }

      final mother = member.motherId != null ? _nodesById[member.motherId!] : null;
      if (mother != null) {
        final cross = mother.householdId != member.householdId;
        add(mother.id, member.id, EdgeType.motherOf, 'မိခင်', cross);
        kinshipConnected..add(mother.id)..add(member.id);
        if (cross) add(mother.id, member.id, EdgeType.crossHouseholdLink, 'အိမ်ထောင်စုချင်းဆက်စပ်မှု', true);
      }

      final spouse = member.spouseId != null ? _nodesById[member.spouseId!] : null;
      if (spouse != null) {
        final a = member.id < spouse.id ? member.id : spouse.id;
        final b = member.id < spouse.id ? spouse.id : member.id;
        final cross = spouse.householdId != member.householdId;
        add(a, b, EdgeType.spouseOf, 'အိမ်ထောင်ဖက်', cross);
        kinshipConnected..add(a)..add(b);
        if (cross) add(a, b, EdgeType.crossHouseholdLink, 'အိမ်ထောင်စုချင်းဆက်စပ်မှု', true);
      }
    }

    final byHh = <int, List<MemberNode>>{};
    for (final m in _nodesById.values) {
      final hhId = m.householdId;
      if (hhId != null) {
        byHh.putIfAbsent(hhId, () => []).add(m);
      }
    }
    for (final hhMembers in byHh.values) {
      if (hhMembers.length < 2) continue;
      final anchor = hhMembers.firstWhere(
        (m) => m.relationshipToHead.toLowerCase() == 'head' || m.relationshipToHead == 'အိမ်ထောင်ဦးစီး',
        orElse: () => hhMembers.first,
      );
      for (final m in hhMembers) {
        if (m.id == anchor.id) continue;
        if (!kinshipConnected.contains(m.id)) {
          add(anchor.id, m.id, EdgeType.sameHousehold, 'တူညီအိမ်ထောင်စု', false);
        }
      }
    }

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
          add(minId, maxId, EdgeType.crossHouseholdLink, 'ပြောင်းရွှေ့မှု တူညီနိုင်ချေ?', true);
        }
      }
    }

    for (final edge in extraEdges) {
      if (edge.edgeType.isHistorical) continue;
      add(edge.sourceId, edge.targetId, edge.edgeType, edge.label ?? edge.edgeType.label, edge.crossHousehold);
    }

    _mergeHistoricalEdges(extraEdges);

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

  /// Resolves the active single household targeted for export (PNG / PDF / Form 66/6 Excel).
  /// Priority: explicitly selected household → selected citizen's household → active serial → sole household on canvas.
  HouseholdHeader? resolveExportHousehold() {
    if (selectedHousehold != null) return selectedHousehold;
    if (selectedNode?.household != null) return selectedNode!.household;
    if (_activeSerial != null && _activeSerial!.trim().isNotEmpty) {
      final target = _activeSerial!.trim().toLowerCase();
      for (final node in _nodesById.values) {
        final h = node.household;
        if (h != null && (h.serialNumber ?? '').trim().toLowerCase() == target) {
          return h;
        }
      }
      for (final h in _emptyHouseholds.values) {
        if ((h.serialNumber ?? '').trim().toLowerCase() == target) {
          return h;
        }
      }
    }
    final byId = <int, HouseholdHeader>{};
    for (final node in _nodesById.values) {
      if (node.household != null) byId[node.household!.id] = node.household!;
    }
    for (final h in _emptyHouseholds.values) {
      byId[h.id] = h;
    }
    if (byId.isNotEmpty) {
      return byId.values.first;
    }
    return null;
  }

  /// Returns all members currently loaded on canvas that belong to [householdId], sorted by srNo.
  List<MemberNode> membersForHousehold(int householdId) {
    final list = _nodesById.values
        .where((m) => m.householdId == householdId)
        .toList()
      ..sort((a, b) => a.srNo.compareTo(b.srNo));
    return list;
  }

  /// Downloads official 17-column Form 66/6 Excel bytes for one household.
  Future<Uint8List?> fetchHouseholdExcelBytes(int householdId) async {
    isExporting = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await _api.downloadHouseholdExcel(householdId);
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      isExporting = false;
      notifyListeners();
    }
  }

  void setExporting(bool value, {String? info, String? error}) {
    isExporting = value;
    if (info != null) {
      infoMessage = info;
      errorMessage = null;
    } else if (error != null) {
      errorMessage = error;
    }
    notifyListeners();
  }
}
