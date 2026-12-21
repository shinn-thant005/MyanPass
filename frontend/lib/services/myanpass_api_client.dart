import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/enums.dart';
import '../models/graph_models.dart';

class ApiClientException implements Exception {
  ApiClientException(this.message, {this.errorCode, this.statusCode});

  final String message;
  final String? errorCode;
  final int? statusCode;

  @override
  String toString() => message;
}

/// REST client talking exclusively to the Spring Boot 3 backend.
/// FastAPI is completely hidden behind Spring Boot's AiClientPort adapter.
class MyanPassApiClient {
  MyanPassApiClient({String? baseUrl, Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ??
                    const String.fromEnvironment(
                      'API_BASE_URL',
                      defaultValue: 'http://localhost:8080',
                    ),
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 12),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                  'X-Actor-Id': 'flutter-workstation',
                },
              ),
            );

  final Dio _dio;

  String get baseUrl => _dio.options.baseUrl;

  Future<SystemStatus> getHealth() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/api/v1/health');
      final data = response.data;
      if (data == null) throw ApiClientException('ကျန်းမာရေးစစ်ဆေးမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return SystemStatus.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<List<HouseholdSummary>> listHouseholds() async {
    try {
      final response = await _dio.get<List<dynamic>>('/api/v1/households');
      final list = response.data ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(HouseholdSummary.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<GraphResponse> getHouseholdTree({
    String? nrc,
    String? uid,
    String? serialNumber,
    int degree = 0,
    ViewMode viewMode = ViewMode.standard,
    bool includeHistory = false,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'degree': degree,
        'viewMode': viewMode.wireValue,
        'includeHistory': includeHistory,
        if (nrc != null && nrc.trim().isNotEmpty) 'nrc': nrc.trim(),
        if (uid != null && uid.trim().isNotEmpty) 'uid': uid.trim(),
        if (serialNumber != null && serialNumber.trim().isNotEmpty)
          'serialNumber': serialNumber.trim(),
      };
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/households/tree',
        queryParameters: queryParams,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('ဇယားဒေတာ တုံ့ပြန်ချက် မရရှိပါ။');
      return GraphResponse.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  /// Lightweight directional 1-hop relation endpoint for interactive branching.
  Future<GraphResponse> getCitizenRelations({
    required int citizenId,
    required RelationDirection direction,
    ViewMode viewMode = ViewMode.standard,
    bool includeHistory = false,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/citizens/$citizenId/relations',
        queryParameters: {
          'direction': direction.wireValue,
          'viewMode': viewMode.wireValue,
          'includeHistory': includeHistory,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('ဆက်စပ်မှုဒေတာ တုံ့ပြန်ချက် မရရှိပါ။');
      return GraphResponse.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<NlQueryResponse> queryNaturalLanguage(String prompt) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/query/nl',
        data: {'prompt': prompt.trim()},
        // Allow extra time for local LLM (e.g., qwen3:8b) cold starts and cross-checks.
        options: Options(receiveTimeout: const Duration(seconds: 90)),
      );
      final data = response.data;
      if (data == null) throw ApiClientException('AI မေးမြန်းမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return NlQueryResponse.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<CrossCheckResponse> runCrossCheck({
    String? nrc,
    String? uid,
    String? serialNumber,
    int degree = 2,
    ViewMode viewMode = ViewMode.standard,
  }) async {
    try {
      final boundedDegree = degree > 2 ? 2 : (degree < 1 ? 1 : degree);
      final body = <String, dynamic>{
        'degree': boundedDegree,
        'viewMode': viewMode.wireValue,
        if (nrc != null && nrc.trim().isNotEmpty) 'nrc': nrc.trim(),
        if (uid != null && uid.trim().isNotEmpty) 'uid': uid.trim(),
        if (serialNumber != null && serialNumber.trim().isNotEmpty)
          'serialNumber': serialNumber.trim(),
      };
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/verify/cross-check',
        data: body,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('တိုက်ဆိုင်စစ်ဆေးမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return CrossCheckResponse.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<List<MemberLookupItem>> lookupCitizens(String query) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/citizens/lookup',
        queryParameters: {'q': query.trim()},
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MemberLookupItem.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<HouseholdCreatedResponse> createHousehold(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/households',
        data: payload,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အိမ်ထောင်စု အသစ်ဖန်တီးမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return HouseholdCreatedResponse.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<HouseholdHeader> updateHousehold(int householdId, Map<String, dynamic> payload) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/households/$householdId',
        data: payload,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အိမ်ထောင်စု ပြင်ဆင်မှု တုံ့ပြန်ချက် မရရှိပါ။');
      return HouseholdHeader.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> createMember(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/citizens',
        data: payload,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('နိုင်ငံသား အသစ်ဖန်တီးမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> updateMember(int memberId, Map<String, dynamic> payload) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId',
        data: payload,
      );
      final data = response.data;
      if (data == null) throw ApiClientException('နိုင်ငံသား ပြင်ဆင်မှု တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> linkRelation({
    required int sourceMemberId,
    required int targetMemberId,
    required RelationType relationType,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/citizens/link',
        data: {
          'sourceMemberId': sourceMemberId,
          'targetMemberId': targetMemberId,
          'relationType': relationType.wireValue,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('ဆက်စပ်မှု ချိတ်ဆက်မှု တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> unlinkRelation({
    required int memberId,
    required RelationType relationType,
  }) async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId/link',
        queryParameters: {'relationType': relationType.wireValue},
      );
      final data = response.data;
      if (data == null) throw ApiClientException('ချိတ်ဆက်မှု ဖြုတ်သိမ်းမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> moveHousehold({
    required int memberId,
    required int targetHouseholdId,
    String? relationshipToHead,
    String? reason,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId/move-household',
        data: {
          'memberId': memberId,
          'targetHouseholdId': targetHouseholdId,
          if (relationshipToHead != null && relationshipToHead.trim().isNotEmpty)
            'relationshipToHead': relationshipToHead.trim(),
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အိမ်ထောင်စု ပြောင်းရွှေ့မှု တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> divorceCitizen({
    required int memberId,
    String? endDate,
    String? reason,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId/divorce',
        data: {
          if (endDate != null && endDate.trim().isNotEmpty) 'endDate': endDate.trim(),
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('ကွာရှင်းမှတ်တမ်း တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<CitizenHistory> getCitizenHistory(int memberId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId/history',
      );
      final data = response.data;
      if (data == null) throw ApiClientException('မှတ်တမ်းဟောင်း တုံ့ပြန်ချက် မရရှိပါ။');
      return CitizenHistory.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<MemberNode> updateVitalStatus({
    required int memberId,
    required bool isDeceased,
    String? dateOfDeath,
    String? deathRemark,
    bool clearDateOfDeath = false,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/v1/citizens/$memberId/vital-status',
        data: {
          'isDeceased': isDeceased,
          if (dateOfDeath != null && dateOfDeath.trim().isNotEmpty) 'dateOfDeath': dateOfDeath.trim(),
          if (deathRemark != null && deathRemark.trim().isNotEmpty) 'deathRemark': deathRemark.trim(),
          'clearDateOfDeath': clearDateOfDeath,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အသက်ရှင်မှု အခြေအနေ တုံ့ပြန်ချက် မရရှိပါ။');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<PageResponse<HouseholdSummary>> searchHouseholds({
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/households/search',
        queryParameters: {
          'q': query.trim(),
          'page': page,
          'size': size,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အိမ်ထောင်စု ရှာဖွေမှု တုံ့ပြန်ချက် မရရှိပါ။');
      return PageResponse.fromJson(data, HouseholdSummary.fromJson);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<PageResponse<HouseholdSummary>> listHouseholdRecords({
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
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/households/records',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          if (township != null && township.trim().isNotEmpty) 'township': township.trim(),
          if (recordStatus != null) 'recordStatus': recordStatus.wireValue,
          if (createdFrom != null && createdFrom.trim().isNotEmpty) 'createdFrom': createdFrom.trim(),
          if (createdTo != null && createdTo.trim().isNotEmpty) 'createdTo': createdTo.trim(),
          if (updatedFrom != null && updatedFrom.trim().isNotEmpty) 'updatedFrom': updatedFrom.trim(),
          if (updatedTo != null && updatedTo.trim().isNotEmpty) 'updatedTo': updatedTo.trim(),
          'page': page,
          'size': size,
          'sortBy': sortBy,
          'sortDir': sortDir,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('အိမ်ထောင်စုမှတ်တမ်း တုံ့ပြန်ချက် မရရှိပါ။');
      return PageResponse.fromJson(data, HouseholdSummary.fromJson);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<PageResponse<MemberNode>> listCitizenRecords({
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
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/citizens/records',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (householdSerial != null && householdSerial.trim().isNotEmpty)
            'householdSerial': householdSerial.trim(),
          if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          if (township != null && township.trim().isNotEmpty) 'township': township.trim(),
          if (maritalStatus != null) 'maritalStatus': maritalStatus.wireValue,
          if (membershipStatus != null) 'membershipStatus': membershipStatus.wireValue,
          if (recordStatus != null) 'recordStatus': recordStatus.wireValue,
          if (hasNrc != null) 'hasNrc': hasNrc,
          if (sex != null && sex.trim().isNotEmpty) 'sex': sex.trim(),
          if (occupation != null && occupation.trim().isNotEmpty) 'occupation': occupation.trim(),
          if (dobFrom != null && dobFrom.trim().isNotEmpty) 'dobFrom': dobFrom.trim(),
          if (dobTo != null && dobTo.trim().isNotEmpty) 'dobTo': dobTo.trim(),
          if (minAge != null) 'minAge': minAge,
          if (maxAge != null) 'maxAge': maxAge,
          'page': page,
          'size': size,
          'sortBy': sortBy,
          'sortDir': sortDir,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('နိုင်ငံသားမှတ်တမ်း တုံ့ပြန်ချက် မရရှိပါ။');
      return PageResponse.fromJson(data, MemberNode.fromJson);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<PageResponse<VerificationHistorySummary>> listVerificationHistory({
    Severity? severity,
    String? query,
    String? fromDate,
    String? toDate,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/verify/history',
        queryParameters: {
          if (severity != null) 'severity': severity.wireValue,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (fromDate != null && fromDate.trim().isNotEmpty) 'fromDate': fromDate.trim(),
          if (toDate != null && toDate.trim().isNotEmpty) 'toDate': toDate.trim(),
          'page': page,
          'size': size,
        },
      );
      final data = response.data;
      if (data == null) throw ApiClientException('စစ်ဆေးမှုမှတ်တမ်း တုံ့ပြန်ချက် မရရှိပါ။');
      return PageResponse.fromJson(data, VerificationHistorySummary.fromJson);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  Future<VerificationHistoryDetail> getVerificationHistoryDetail(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/api/v1/verify/history/$id');
      final data = response.data;
      if (data == null) throw ApiClientException('စစ်ဆေးမှုမှတ်တမ်း အသေးစိတ် တုံ့ပြန်ချက် မရရှိပါ။');
      return VerificationHistoryDetail.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  ApiClientException _translateError(DioException error) {
    if (error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return ApiClientException(
        'AI သို့မဟုတ် နောက်ခံဆာဗာထံမှ တုံ့ပြန်မှု စောင့်ဆိုင်းချိန် ကျော်လွန်သွားပါသည်။ '
        'Ollama မော်ဒယ် (qwen3:8b) ပထမဆုံးအကြိမ် စတင်နေချိန်တွင် ကြာမြင့်နိုင်ပါသဖြင့် ခဏစောင့်ပြီး ပြန်လည်စမ်းသပ်ပါ။',
        errorCode: 'TIMEOUT',
        statusCode: error.response?.statusCode,
      );
    }

    final response = error.response;
    if (response != null) {
      final statusCode = response.statusCode;
      final responseData = response.data;
      Map<String, dynamic>? parsedMap;
      if (responseData is Map<String, dynamic>) {
        parsedMap = responseData;
      } else if (responseData is Map) {
        parsedMap = responseData.map((k, v) => MapEntry(k.toString(), v));
      } else if (responseData is String && responseData.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(responseData);
          if (decoded is Map) {
            parsedMap = decoded.map((k, v) => MapEntry(k.toString(), v));
          }
        } catch (_) {
          // Non-JSON response body; fall back to HTTP status message below.
        }
      }

      final rawMsg = parsedMap?['message']?.toString().trim();
      final code = parsedMap?['errorCode']?.toString().trim();

      if (code == 'INVALID_QUERY') {
        const hint =
            'အကြံပြုချက် - အိမ်ထောင်စုအမှတ်စဉ် (ဥပမာ- တမန-၀၁၄၈၂၅) သို့မဟုတ် '
            'မှတ်ပုံတင်အမှတ် (ဥပမာ- 12/TaMaNa(N)142856) ထည့်သွင်း၍ မေးမြန်းပါ။';
        final message = (rawMsg != null && rawMsg.isNotEmpty)
            ? '$rawMsg\n$hint'
            : 'မေးမြန်းချက်တွင် ရှာဖွေရန် အချက်အလက် မပြည့်စုံပါ။\n$hint';
        return ApiClientException(
          message,
          errorCode: code,
          statusCode: statusCode,
        );
      }

      if (rawMsg != null && rawMsg.isNotEmpty) {
        return ApiClientException(
          rawMsg,
          errorCode: code,
          statusCode: statusCode,
        );
      }

      return ApiClientException(
        statusCode != null
            ? 'ဆာဗာတုံ့ပြန်မှု အမှားအယွင်း ဖြစ်ပေါ်နေပါသည် (HTTP $statusCode)။'
            : 'ဆာဗာတုံ့ပြန်မှု အမှားအယွင်း ဖြစ်ပေါ်နေပါသည်။',
        errorCode: code,
        statusCode: statusCode,
      );
    }

    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        (error.type != DioExceptionType.cancel &&
            error.type != DioExceptionType.badCertificate)) {
      return ApiClientException(
        'နောက်ခံ API (${_dio.options.baseUrl}) သို့ ချိတ်ဆက်၍ မရပါ။ PostgreSQL နှင့် Backend ဆာဗာကို ဦးစွာ စတင်ပါ။',
        errorCode: 'BACKEND_UNREACHABLE',
      );
    }

    return ApiClientException(
      error.message ?? 'မမျှော်လင့်ထားသော ကွန်ရက်အမှားအယွင်း ဖြစ်ပေါ်နေပါသည်။',
    );
  }
}
