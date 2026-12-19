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
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'degree': degree,
        'viewMode': viewMode.wireValue,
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
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/citizens/$citizenId/relations',
        queryParameters: {
          'direction': direction.wireValue,
          'viewMode': viewMode.wireValue,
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
