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
      if (data == null) throw ApiClientException('Empty health response from backend.');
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
      if (data == null) throw ApiClientException('Empty graph response from backend.');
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
      if (data == null) throw ApiClientException('Empty relations response from backend.');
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
      );
      final data = response.data;
      if (data == null) throw ApiClientException('Empty natural-language response.');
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
      if (data == null) throw ApiClientException('Empty cross-check response.');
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
      if (data == null) throw ApiClientException('Empty create-household response.');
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
      if (data == null) throw ApiClientException('Empty update-household response.');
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
      if (data == null) throw ApiClientException('Empty create-citizen response.');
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
      if (data == null) throw ApiClientException('Empty update-citizen response.');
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
      if (data == null) throw ApiClientException('Empty link-relation response.');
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
      if (data == null) throw ApiClientException('Empty unlink-relation response.');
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
      if (data == null) throw ApiClientException('Empty move-household response.');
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
      if (data == null) throw ApiClientException('Empty divorce response.');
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
      if (data == null) throw ApiClientException('Empty history response.');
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
      if (data == null) throw ApiClientException('Empty vital-status response.');
      return MemberNode.fromJson(data);
    } on DioException catch (e) {
      throw _translateError(e);
    }
  }

  ApiClientException _translateError(DioException error) {
    final responseData = error.response?.data;
    if (responseData is Map<String, dynamic>) {
      final msg = responseData['message'] as String?;
      final code = responseData['errorCode'] as String?;
      if (msg != null && msg.isNotEmpty) {
        return ApiClientException(
          msg,
          errorCode: code,
          statusCode: error.response?.statusCode,
        );
      }
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout) {
      return ApiClientException(
        'Cannot reach Spring Boot API at ${_dio.options.baseUrl}. Start PostgreSQL and the backend first.',
        errorCode: 'BACKEND_UNREACHABLE',
      );
    }
    if (error.type == DioExceptionType.receiveTimeout) {
      return ApiClientException(
        'Request timed out waiting for the verification API.',
        errorCode: 'TIMEOUT',
      );
    }
    return ApiClientException(
      error.message ?? 'Unexpected network error.',
      statusCode: error.response?.statusCode,
    );
  }
}
