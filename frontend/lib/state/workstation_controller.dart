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
  bool isSaving = false;
  String? errorMessage;
  String? infoMessage;

  SystemStatus? systemStatus;
  List<HouseholdSummary> households = const [];

  LookupType lookupType = LookupType.nrc;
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

  /// Selects a household from the Linkage Graph sub-toolbar picker
  /// using the existing structured search path.
  Future<void> selectHouseholdForGraph(String serialNumber, {HouseholdSummary? summary}) async {
    if (summary != null) {
      selectedGraphHousehold = summary;
    }
    lookupType = LookupType.serialNumber;
    await searchStructured(serialNumber);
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

  // Temporary live visual-link drag state (isolated for zero-stick rubber-band preview)
  int? activeLinkSourceId;
  Offset? activeLinkCursorPosition;
  int? linkingHoveredTargetNodeId;
  int? hoveredHouseholdFrameId;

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

  Future<bool> updateVitalStatus({
    required int memberId,
    required bool isDeceased,
    String? dateOfDeath,
    String? deathRemark,
    bool clearDateOfDeath = false,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _api.updateVitalStatus(
        memberId: memberId,
        isDeceased: isDeceased,
        dateOfDeath: dateOfDeath,
        deathRemark: deathRemark,
        clearDateOfDeath: clearDateOfDeath,
      );
      _nodesById[updated.id] = updated;
      if (selectedNode?.id == updated.id) {
        selectedNode = updated;
      }
      infoMessage = isDeceased
          ? '${updated.fullNameEn} အား ကွယ်လွန်သူအဖြစ် မှတ်သားပြီးပါပြီ။'
          : '${updated.fullNameEn} အား အသက်ရှင်လျက် အခြေအနေသို့ ပြန်လည်ပြောင်းလဲပြီးပါပြီ။';
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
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

  Future<void> refreshHouseholds() async {
    try {
      households = await _api.listHouseholds();
      systemStatus = await _api.getHealth();
      notifyListeners();
    } catch (_) {
      // Non-blocking background refresh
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

  /// Structured lookup: NRC drops 1 centered card; Household Serial drops all household members.
  Future<void> searchStructured(String rawInput) async {
    final value = rawInput.trim();
    if (value.isEmpty) {
      errorMessage = lookupType == LookupType.nrc
          ? 'နိုင်ငံသား မှတ်ပုံတင်အမှတ် ထည့်သွင်းပါ (ဥပမာ - 12/TaMaNa(N)142856)။'
          : 'အိမ်ထောင်စု အမှတ်စဉ် ထည့်သွင်းပါ (ဥပမာ - HH-101)။';
      notifyListeners();
      return;
    }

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
      final isNrc = lookupType == LookupType.nrc;
      final normalized = isNrc ? value.replaceAll(' ', '') : value.toUpperCase();
      final fetched = await _api.getHouseholdTree(
        nrc: isNrc ? normalized : null,
        serialNumber: isNrc ? null : normalized,
        degree: 0,
        viewMode: viewMode,
        includeHistory: showHistory,
      );

      _activeNrc = isNrc ? normalized : null;
      _activeUid = null;
      _activeSerial = isNrc ? null : normalized;
      _alwaysShowSingleHouseholdFrame = !isNrc;

      _replaceCanvasWith(fetched.nodes, fetched.edges);
      isDrawerOpen = false;
      infoMessage = isNrc
          ? 'နိုင်ငံသား ၁ ဦးကို ဇယားပေါ် ထည့်သွင်းပြီးပါပြီ။ အသေးစိတ်ကြည့်ရန်/ပြင်ဆင်ရန် နှိပ်ပါ သို့မဟုတ် အစက်လေးမှ ဆွဲ၍ ချိတ်ဆက်ပါ။'
          : '$normalized အတွက် အိမ်ထောင်စုဝင် ${fetched.nodes.length} ဦး ဖွင့်ပြီးပါပြီ။';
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

  // ==================== DATA ENTRY & EDITING ====================

  Future<MemberNode?> createMember(
    Map<String, dynamic> payload, {
    bool dropOntoCanvas = true,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _api.createMember(payload);
      if (dropOntoCanvas) {
        _dropNodesOntoCanvas([created]);
        selectedNode = created;
        selectedHousehold = null;
        selectedEdge = null;
        isDrawerOpen = true;
        activeDrawerTab = 0;
      }
      infoMessage = '${created.fullNameEn}${created.nrcNumber == null ? ' (မှတ်ပုံတင်မရှိသေး)' : ''} အား ဖန်တီးပြီးပါပြီ။';
      await refreshHouseholds();
      return created;
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<MemberNode?> updateMember(int memberId, Map<String, dynamic> payload) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _api.updateMember(memberId, payload);
      _nodesById[updated.id] = updated;
      if (selectedNode?.id == updated.id) {
        selectedNode = updated;
      }
      _rebuildEdges();
      infoMessage = '${updated.fullNameEn} အား ပြင်ဆင်ပြီးပါပြီ။';
      await refreshHouseholds();
      return updated;
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<HouseholdCreatedResponse?> createHousehold(
    Map<String, dynamic> payload, {
    bool dropOntoCanvas = true,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final created = await _api.createHousehold(payload);
      if (dropOntoCanvas) {
        _alwaysShowSingleHouseholdFrame = true;
        if (created.members.isEmpty) {
          final origin = _findOpenHouseholdOrigin();
          _emptyHouseholds[created.household.id] = created.household;
          _emptyHouseholdPositions[created.household.id] = origin;
          lastCenterTarget = Offset(
            origin.dx + (TreeLayoutMetrics.nodeWidth + 44) / 2,
            origin.dy + (TreeLayoutMetrics.nodeHeight + 64) / 2,
          );
          centerRequestId++;
        } else {
          _emptyHouseholds.remove(created.household.id);
          _emptyHouseholdPositions.remove(created.household.id);
          _dropNodesOntoCanvas(created.members);
        }
        selectedHousehold = created.household;
        selectedNode = null;
        selectedEdge = null;
        isDrawerOpen = true;
        activeDrawerTab = 0;
      }
      final label = created.household.serialNumber ?? 'HH#${created.household.id}';
      infoMessage = 'အိမ်ထောင်စု $label (အိမ်ထောင်စုဝင် ${created.members.length} ဦး) ဖန်တီးပြီးပါပြီ။';
      await refreshHouseholds();
      return created;
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<HouseholdHeader?> updateHousehold(int householdId, Map<String, dynamic> payload) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _api.updateHousehold(householdId, payload);
      // Reflect updated household header across all visible member nodes in that household.
      for (final entry in _nodesById.entries.toList()) {
        final node = entry.value;
        if (node.householdId == householdId) {
          _nodesById[entry.key] = _copyNodeWithHousehold(node, updated);
          if (selectedNode?.id == node.id) {
            selectedNode = _nodesById[entry.key];
          }
        }
      }
      if (_emptyHouseholds.containsKey(householdId)) {
        _emptyHouseholds[householdId] = updated;
      }
      selectedHousehold = updated;
      infoMessage = 'အိမ်ထောင်စု ${updated.serialNumber ?? 'HH#$householdId'} အား ပြင်ဆင်ပြီးပါပြီ။';
      await refreshHouseholds();
      return updated;
    } catch (e) {
      errorMessage = e.toString();
      return null;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  // ==================== VISUAL LINKING & MOVING ====================

  void startLinking(int sourceNodeId, Offset canvasCursorPos) {
    activeLinkSourceId = sourceNodeId;
    activeLinkCursorPosition = canvasCursorPos;
    linkingHoveredTargetNodeId = null;
    hoveredHouseholdFrameId = null;
    selectedEdge = null;
    notifyListeners();
  }

  void updateLinkingCursor(Offset canvasCursorPos) {
    if (activeLinkSourceId == null) return;
    activeLinkCursorPosition = canvasCursorPos;
    final srcNode = _nodesById[activeLinkSourceId!];
    linkingHoveredTargetNodeId = _hitTestNode(canvasCursorPos, excludeId: activeLinkSourceId);
    hoveredHouseholdFrameId = linkingHoveredTargetNodeId == null
        ? _hitTestHouseholdFrame(canvasCursorPos, excludeHouseholdId: srcNode?.householdId)
        : null;
    notifyListeners();
  }

  void cancelLinking() {
    if (activeLinkSourceId == null) return;
    activeLinkSourceId = null;
    activeLinkCursorPosition = null;
    linkingHoveredTargetNodeId = null;
    hoveredHouseholdFrameId = null;
    notifyListeners();
  }

  Future<bool> linkRelation({
    required int sourceMemberId,
    required int targetMemberId,
    required RelationType relationType,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updatedTarget = await _api.linkRelation(
        sourceMemberId: sourceMemberId,
        targetMemberId: targetMemberId,
        relationType: relationType,
      );
      _nodesById[updatedTarget.id] = updatedTarget;
      if (relationType == RelationType.spouse && _nodesById.containsKey(sourceMemberId)) {
        final src = _nodesById[sourceMemberId]!;
        _nodesById[sourceMemberId] = _copyNodeWithLinks(src, spouseId: updatedTarget.id);
      }
      if (selectedNode?.id == updatedTarget.id) {
        selectedNode = updatedTarget;
      }
      _exhaustedDirections.remove(sourceMemberId);
      _exhaustedDirections.remove(targetMemberId);
      _rebuildEdges();
      final srcName = _nodesById[sourceMemberId]?.fullNameEn ?? '#$sourceMemberId';
      infoMessage = '$srcName အား ${updatedTarget.fullNameEn} ၏ ${relationType.label} အဖြစ် ချိတ်ဆက်ပြီးပါပြီ။';
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> unlinkEdge(GraphEdge edge) async {
    final (memberId, relType) = switch (edge.edgeType) {
      EdgeType.fatherOf => (edge.targetId, RelationType.father),
      EdgeType.motherOf => (edge.targetId, RelationType.mother),
      EdgeType.spouseOf => (edge.targetId, RelationType.spouse),
      _ => (null, null),
    };
    if (memberId == null || relType == null) {
      errorMessage = 'ဖခင်၊ မိခင်နှင့် အိမ်ထောင်ဖက် ချိတ်ဆက်မှုများကိုသာ ဖြုတ်သိမ်းနိုင်ပါသည်။';
      notifyListeners();
      return false;
    }

    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _api.unlinkRelation(memberId: memberId, relationType: relType);
      _nodesById[updated.id] = updated;
      if (relType == RelationType.spouse && _nodesById.containsKey(edge.sourceId)) {
        final src = _nodesById[edge.sourceId]!;
        if (src.spouseId == memberId) {
          _nodesById[src.id] = _copyNodeWithLinks(src, clearSpouse: true);
        }
      }
      if (selectedNode?.id == updated.id) {
        selectedNode = updated;
      }
      selectedEdge = null;
      _exhaustedDirections.remove(edge.sourceId);
      _exhaustedDirections.remove(edge.targetId);
      _rebuildEdges();
      infoMessage = '${relType.label} ချိတ်ဆက်မှုကို ဖြုတ်သိမ်းပြီးပါပြီ။';
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> moveMemberToHousehold({
    required int memberId,
    required int targetHouseholdId,
    required String relationshipToHead,
    String? reason,
  }) async {
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final previousHh = _nodesById[memberId]?.household;
      final updated = await _api.moveHousehold(
        memberId: memberId,
        targetHouseholdId: targetHouseholdId,
        relationshipToHead: relationshipToHead,
        reason: reason,
      );
      _nodesById[updated.id] = updated;
      _emptyHouseholds.remove(targetHouseholdId);
      _emptyHouseholdPositions.remove(targetHouseholdId);
      _alwaysShowSingleHouseholdFrame = true;

      if (previousHh != null && previousHh.id != targetHouseholdId && displayMode == CanvasDisplayMode.cards) {
        final stillHasMember = _nodesById.values.any((n) => n.householdId == previousHh.id);
        if (!stillHasMember && showHistory) {
          final prevPos = _nodePositions[memberId] ?? _findOpenHouseholdOrigin();
          _emptyHouseholds[previousHh.id] = previousHh;
          _emptyHouseholdPositions[previousHh.id] = prevPos;
        }
      }

      final snapPos = _computeSnapPositionInsideHousehold(targetHouseholdId, excludeId: memberId);
      if (snapPos != null) {
        _nodePositions[memberId] = snapPos;
      }

      if (selectedNode?.id == memberId) {
        selectedNode = updated;
        await loadHistoryForNode(memberId);
      }
      _rebuildEdges();
      if (showHistory) {
        await _fetchHistoryForCanvasNodes();
      }
      infoMessage = '${updated.fullNameEn} အား ${updated.serialNumber ?? 'HH#$targetHouseholdId'} သို့ ${updated.relationshipToHead} အဖြစ် ပြောင်းရွှေ့ပြီးပါပြီ။';
      await refreshHouseholds();
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> divorceCurrentSpouse({
    required int memberId,
    String? endDate,
    String? reason,
  }) async {
    final formerSpouseId = _nodesById[memberId]?.spouseId;
    isSaving = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _api.divorceCitizen(
        memberId: memberId,
        endDate: endDate,
        reason: reason,
      );
      _nodesById[updated.id] = updated;
      if (formerSpouseId != null && _nodesById.containsKey(formerSpouseId)) {
        final ex = _nodesById[formerSpouseId]!;
        if (ex.spouseId == memberId) {
          _nodesById[formerSpouseId] = _copyNodeWithLinks(ex, clearSpouse: true);
        }
      }
      if (selectedNode?.id == memberId) {
        selectedNode = updated;
      }
      _exhaustedDirections.remove(memberId);
      if (formerSpouseId != null) _exhaustedDirections.remove(formerSpouseId);
      selectedEdge = null;
      _rebuildEdges();
      await loadHistoryForNode(memberId);
      if (showHistory) {
        await _fetchHistoryForCanvasNodes();
      }
      infoMessage = 'ကွာရှင်းပြီးအဖြစ် မှတ်သားပြီးပါပြီ။ သားသမီးများနှင့် မိဘချိတ်ဆက်မှုများ မပျက်စီးဘဲ ဆက်လက်တည်ရှိနေပါသည်။';
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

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
            final summary = households.where((h) => h.id == hhId).toList();
            final serial = summary.isNotEmpty ? summary.first.serialNumber : edge.label;
            final township = summary.isNotEmpty ? summary.first.township : null;
            final state = summary.isNotEmpty ? summary.first.stateDivision : null;
            _emptyHouseholds[hhId] = HouseholdHeader(
              id: hhId,
              serialNumber: serial,
              township: township,
              stateDivision: state,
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
    hoveredHouseholdFrameId = null;
    notifyListeners();
  }

  void moveNodeBy(int nodeId, Offset delta) {
    final current = _nodePositions[nodeId];
    if (current == null) return;
    final nextX = (current.dx + delta.dx)
        .clamp(24.0, TreeLayoutMetrics.canvasWidth - currentNodeWidth - 24.0);
    final nextY = (current.dy + delta.dy)
        .clamp(24.0, TreeLayoutMetrics.canvasHeight - currentNodeHeight - 24.0);
    final nextPos = Offset(nextX, nextY);
    _nodePositions[nodeId] = nextPos;

    final node = _nodesById[nodeId];
    final center = Offset(nextPos.dx + currentNodeWidth / 2, nextPos.dy + currentNodeHeight / 2);
    hoveredHouseholdFrameId = _hitTestHouseholdFrame(center, excludeHouseholdId: node?.householdId);
    notifyListeners();
  }

  /// Ends card drag and returns target household frame if dropped onto a different household.
  HouseholdFrame? endDraggingNode() {
    final id = draggingNodeId;
    final targetHhId = hoveredHouseholdFrameId;
    draggingNodeId = null;
    hoveredHouseholdFrameId = null;
    HouseholdFrame? dropTarget;
    if (id != null && targetHhId != null) {
      final node = _nodesById[id];
      if (node != null && node.householdId != targetHhId) {
        for (final f in activeFrames) {
          if (f.householdId == targetHhId) {
            dropTarget = f;
            break;
          }
        }
      }
    }
    notifyListeners();
    return dropTarget;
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
    activeLinkSourceId = null;
    activeLinkCursorPosition = null;
    linkingHoveredTargetNodeId = null;
    hoveredHouseholdFrameId = null;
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
  }) async {
    final hasOverride = (overrideNrc != null && overrideNrc.trim().isNotEmpty) ||
        (overrideSerialNumber != null && overrideSerialNumber.trim().isNotEmpty);
    final targetNrc = hasOverride ? overrideNrc?.trim() : (selectedNode?.nrcNumber ?? _activeNrc);
    final targetUid = (hasOverride || targetNrc != null)
        ? null
        : (selectedNode?.uidNumber ?? _activeUid);
    final targetSerial = (targetNrc == null && targetUid == null)
        ? (hasOverride
            ? overrideSerialNumber?.trim()
            : (selectedNode?.serialNumber ?? selectedHousehold?.serialNumber ?? _activeSerial))
        : null;

    if ((targetNrc == null || targetNrc.isEmpty) &&
        (targetUid == null || targetUid.isEmpty) &&
        (targetSerial == null || targetSerial.isEmpty)) {
      errorMessage = 'တိုက်ဆိုင်စစ်ဆေးမှု မစတင်မီ နိုင်ငံသား သို့မဟုတ် အိမ်ထောင်စုကို ဦးစွာရွေးချယ်ပါ။';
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
        degree: 2,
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

  int? hitTestNodeAt(Offset canvasPos, {int? excludeId}) => _hitTestNode(canvasPos, excludeId: excludeId);
  int? hitTestFrameAt(Offset canvasPos, {int? excludeHouseholdId}) =>
      _hitTestHouseholdFrame(canvasPos, excludeHouseholdId: excludeHouseholdId);

  // ==================== INTERNAL HELPERS ====================

  int? _hitTestNode(Offset point, {int? excludeId}) {
    final hidden = _computeHiddenDescendantIds();
    for (final node in _nodesById.values) {
      if (node.id == excludeId || hidden.contains(node.id)) continue;
      final pos = _nodePositions[node.id];
      if (pos == null) continue;
      final rect = Rect.fromLTWH(pos.dx, pos.dy, currentNodeWidth, currentNodeHeight);
      if (rect.inflate(8).contains(point)) {
        return node.id;
      }
    }
    return null;
  }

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

  int? _hitTestHouseholdFrame(Offset point, {int? excludeHouseholdId}) {
    for (final frame in activeFrames) {
      if (frame.householdId == excludeHouseholdId) continue;
      if (frame.rect.contains(point)) {
        return frame.householdId;
      }
    }
    return null;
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

  Offset? _computeSnapPositionInsideHousehold(int householdId, {required int excludeId}) {
    final emptyOrigin = _emptyHouseholdPositions[householdId];
    if (emptyOrigin != null) {
      return emptyOrigin + const Offset(22, 42);
    }
    final peers = _nodesById.values
        .where((n) => n.householdId == householdId && n.id != excludeId && _nodePositions.containsKey(n.id))
        .toList();
    if (peers.isEmpty) return null;

    double maxRight = 0;
    double avgY = 0;
    for (final p in peers) {
      final pos = _nodePositions[p.id]!;
      if (pos.dx + TreeLayoutMetrics.nodeWidth > maxRight) {
        maxRight = pos.dx + TreeLayoutMetrics.nodeWidth;
      }
      avgY += pos.dy;
    }
    return Offset(
      (maxRight + 32).clamp(48.0, TreeLayoutMetrics.canvasWidth - TreeLayoutMetrics.nodeWidth - 48),
      (avgY / peers.length).clamp(64.0, TreeLayoutMetrics.canvasHeight - TreeLayoutMetrics.nodeHeight - 48),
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

  MemberNode _copyNodeWithHousehold(MemberNode node, HouseholdHeader header) {
    return MemberNode(
      id: node.id,
      householdId: header.id,
      serialNumber: header.serialNumber,
      srNo: node.srNo,
      degree: node.degree,
      primaryLabel: node.primaryLabel,
      secondaryLabel: node.secondaryLabel,
      fullNameMm: node.fullNameMm,
      fullNameEn: node.fullNameEn,
      aliases: node.aliases,
      dobDay: node.dobDay,
      dobMonth: node.dobMonth,
      dobYear: node.dobYear,
      dateOfBirth: node.dateOfBirth,
      sex: node.sex,
      fatherNameRaw: node.fatherNameRaw,
      fatherId: node.fatherId,
      motherNameRaw: node.motherNameRaw,
      motherId: node.motherId,
      spouseId: node.spouseId,
      relationshipToHead: node.relationshipToHead,
      occupation: node.occupation,
      nrcTownshipCode: node.nrcTownshipCode,
      nrcSymbol: node.nrcSymbol,
      nrcSerial: node.nrcSerial,
      nrcNumber: node.nrcNumber,
      race: node.race,
      nationality: node.nationality,
      religion: node.religion,
      remark: node.remark,
      uidNumber: node.uidNumber,
      currentCity: node.currentCity,
      originCity: node.originCity,
      recordStatus: node.recordStatus,
      rawSourceJson: node.rawSourceJson,
      household: header,
      dateOfDeath: node.dateOfDeath,
      deathRemark: node.deathRemark,
      isDeceased: node.isDeceased,
      age: node.age,
      ageDisplay: node.ageDisplay,
    );
  }

  MemberNode _copyNodeWithLinks(MemberNode node, {int? spouseId, bool clearSpouse = false}) {
    return MemberNode(
      id: node.id,
      householdId: node.householdId,
      serialNumber: node.serialNumber,
      srNo: node.srNo,
      degree: node.degree,
      primaryLabel: node.primaryLabel,
      secondaryLabel: node.secondaryLabel,
      fullNameMm: node.fullNameMm,
      fullNameEn: node.fullNameEn,
      aliases: node.aliases,
      dobDay: node.dobDay,
      dobMonth: node.dobMonth,
      dobYear: node.dobYear,
      dateOfBirth: node.dateOfBirth,
      sex: node.sex,
      fatherNameRaw: node.fatherNameRaw,
      fatherId: node.fatherId,
      motherNameRaw: node.motherNameRaw,
      motherId: node.motherId,
      spouseId: clearSpouse ? null : (spouseId ?? node.spouseId),
      relationshipToHead: node.relationshipToHead,
      occupation: node.occupation,
      nrcTownshipCode: node.nrcTownshipCode,
      nrcSymbol: node.nrcSymbol,
      nrcSerial: node.nrcSerial,
      nrcNumber: node.nrcNumber,
      race: node.race,
      nationality: node.nationality,
      religion: node.religion,
      remark: node.remark,
      uidNumber: node.uidNumber,
      currentCity: node.currentCity,
      originCity: node.originCity,
      recordStatus: node.recordStatus,
      rawSourceJson: node.rawSourceJson,
      household: node.household,
      dateOfDeath: node.dateOfDeath,
      deathRemark: node.deathRemark,
      isDeceased: node.isDeceased,
      age: node.age,
      ageDisplay: node.ageDisplay,
    );
  }
}
