import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http_parser/http_parser.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

enum ApiFailureCategory {
  success,
  invalidConfiguration,
  timeout,
  unreachable,
  invalidResponse,
  authenticationUnavailable,
  authenticationRejected,
  permissionDenied,
  rateLimited,
  serverUnavailable,
  httpStatus,
  unexpectedError,
}

enum ApiDiagnosticCategory {
  ready,
  invalidConfiguration,
  timeout,
  unreachable,
  unhealthy,
}

class ApiDiagnosticResult {
  const ApiDiagnosticResult({
    required this.category,
    required this.message,
    this.httpStatus,
  });

  final ApiDiagnosticCategory category;
  final String message;
  final int? httpStatus;

  bool get isReady => category == ApiDiagnosticCategory.ready;
}

abstract interface class ApiTokenStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureApiTokenStorage implements ApiTokenStorage {
  SecureApiTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class ApiClient {
  ApiClient({
    http.Client? httpClient,
    ApiTokenStorage? storage,
    ApiConfiguration? configuration,
    Duration requestTimeout = const Duration(seconds: 12),
  })  : _httpClient = httpClient ?? http.Client(),
        _storage = storage ?? SecureApiTokenStorage(),
        configuration = configuration ?? ApiConfiguration.current,
        _requestTimeout = requestTimeout;

  ApiClient._() : this();
  static final ApiClient instance = ApiClient._();

  final http.Client _httpClient;
  final ApiTokenStorage _storage;
  final Duration _requestTimeout;
  final ApiConfiguration configuration;
  String? _accessToken;
  String? _refreshToken;

  bool validateConfiguration() {
    if (!configuration.isValid) {
      _logRequest(
        endpoint: '/ready',
        category: ApiFailureCategory.invalidConfiguration,
        duration: Duration.zero,
      );
    }
    return configuration.isValid;
  }

  Future<void> restoreSession() async {
    final accessToken = await _storage.read('access_token');
    final refreshToken = await _storage.read('refresh_token');
    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      _accessToken = null;
      _refreshToken = null;
      if (accessToken != null || refreshToken != null) {
        await _deleteStoredSession();
      }
      return;
    }
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  bool get hasStoredSession =>
      (_accessToken?.isNotEmpty ?? false) &&
      (_refreshToken?.isNotEmpty ?? false);

  Future<void> saveTokens(Map<String, dynamic> response) async {
    final accessToken = response['access_token'];
    final refreshToken = response['refresh_token'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty) {
      throw const ApiException(
        'The server returned an invalid sign-in response.',
        category: ApiFailureCategory.invalidResponse,
      );
    }
    await _storage.write('access_token', accessToken);
    await _storage.write('refresh_token', refreshToken);
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  Future<void> clearSession() async {
    final refresh = _refreshToken;
    if (refresh != null) {
      try {
        await _send('POST', '/auth/logout',
            body: {'token': refresh}, retry: false);
      } catch (_) {
        // Local credentials are cleared even if the server is unreachable.
      }
    }
    await _deleteStoredSession();
  }

  Future<void> _deleteStoredSession() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.delete('access_token');
    await _storage.delete('refresh_token');
  }

  Future<Map<String, dynamic>> login(String phone, String password) async {
    final response = await _send('POST', '/auth/login',
        body: {'phone': phone, 'password': password}, authenticated: false);
    final data = _validatedLoginResponse(response, '/auth/login');
    await saveTokens(data);
    return data;
  }

  Future<Map<String, dynamic>> requestOtp(String phone) async {
    final response = await _send(
      'POST',
      '/auth/otp/request',
      body: {'phone': phone},
      authenticated: false,
    );
    return _asMap(response);
  }

  Future<Map<String, dynamic>> verifyOtp(String phone, String otp) async {
    final response = await _send(
      'POST',
      '/auth/otp/verify',
      body: {'phone': phone, 'otp': otp},
      authenticated: false,
    );
    final data = _validatedLoginResponse(response, '/auth/otp/verify');
    await saveTokens(data);
    return data;
  }

  Future<ApiDiagnosticResult> checkBackendReadiness() async {
    if (!configuration.isValid) {
      return ApiDiagnosticResult(
        category: ApiDiagnosticCategory.invalidConfiguration,
        message: configuration.errorMessage!,
      );
    }

    try {
      final response = await _performRequest(
        http.Request('GET', configuration.readinessUri)
          ..headers['Accept'] = 'application/json',
        '/ready',
      );
      final decoded = response.body.isEmpty ? null : _decode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map &&
          decoded['status'] == 'ready') {
        return const ApiDiagnosticResult(
          category: ApiDiagnosticCategory.ready,
          message: 'Backend and required services are ready.',
          httpStatus: 200,
        );
      }
      return ApiDiagnosticResult(
        category: ApiDiagnosticCategory.unhealthy,
        message:
            'Backend is responding but not ready (HTTP ${response.statusCode}).',
        httpStatus: response.statusCode,
      );
    } on ApiException catch (error) {
      final category = switch (error.category) {
        ApiFailureCategory.timeout => ApiDiagnosticCategory.timeout,
        ApiFailureCategory.unreachable => ApiDiagnosticCategory.unreachable,
        _ => ApiDiagnosticCategory.unhealthy,
      };
      return ApiDiagnosticResult(
        category: category,
        message: error.message,
        httpStatus: error.statusCode,
      );
    }
  }

  Future<Map<String, dynamic>> get(String path,
          {Map<String, String>? query}) async =>
      _asMap(await _send('GET', path, query: query));

  Future<List<dynamic>> getList(String path,
          {Map<String, String>? query}) async =>
      _asList(await _send('GET', path, query: query));

  Future<Map<String, dynamic>> getServiceHealth() async {
    final response = await _performRequest(
      http.Request(
        'GET',
        configuration.baseUri.replace(path: '/health', query: null, fragment: null),
      )..headers['Accept'] = 'application/json',
      '/health',
    );
    final decoded = response.body.isEmpty ? null : _decode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(
        detail?.toString() ?? 'Health check failed (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (decoded is Map) return _asMap(decoded);
    throw const ApiException(
      'Health endpoint returned an unexpected response.',
      category: ApiFailureCategory.invalidResponse,
    );
  }

  Future<Map<String, dynamic>> post(String path,
          {Map<String, dynamic>? body}) async =>
      _asMap(await _send('POST', path, body: body));

  Future<Map<String, dynamic>> patch(String path,
          {Map<String, dynamic>? body, Map<String, String>? query}) async =>
      _asMap(await _send('PATCH', path, body: body, query: query));

  Future<Map<String, dynamic>> put(String path,
          {Map<String, dynamic>? body}) async =>
      _asMap(await _send('PUT', path, body: body));

  Future<Map<String, dynamic>> delete(String path,
          {Map<String, String>? query}) async =>
      _asMap(await _send('DELETE', path, query: query));

  Future<List<int>> getBytes(String path, {Map<String, String>? query}) async {
    http.Request createRequest() {
      final request = http.Request(
        'GET',
        _endpointUri(path, query),
      )..headers['Accept'] = '*/*';
      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      return request;
    }

    var response = await _performRequest(createRequest(), path);
    if (response.statusCode == 401 && await _refresh()) {
      response = await _performRequest(createRequest(), path);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseException(path, response);
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> uploadBytes(String path,
      {required String fileName,
      required List<int> bytes,
      required String mimeType}) async {
    final parts = mimeType.split('/');
    http.MultipartRequest request() {
      final request = http.MultipartRequest(
        'POST',
        _endpointUri(path),
      );
      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      request.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: fileName,
        contentType: parts.length == 2 ? MediaType(parts[0], parts[1]) : null,
      ));
      return request;
    }

    var response = await _performRequest(request(), path);
    if (response.statusCode == 401 && await _refresh()) {
      response = await _performRequest(request(), path);
    }
    final dynamic decoded =
        response.body.isEmpty ? <String, dynamic>{} : _decode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseException(path, response, decoded: decoded);
    }
    return _asMap(decoded);
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, dynamic>? body,
      Map<String, String>? query,
      bool authenticated = true,
      bool retry = true}) async {
    http.Request request() {
      final request = http.Request(
        method,
        _endpointUri(path, query),
      )..headers['Accept'] = 'application/json';
      if (body != null) {
        request
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode(body);
      }
      if (authenticated && _accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      return request;
    }

    var response = await _performRequest(request(), path);
    if (response.statusCode == 401 &&
        authenticated &&
        retry &&
        await _refresh()) {
      response = await _performRequest(request(), path);
    }
    final dynamic decoded =
        response.body.isEmpty ? <String, dynamic>{} : _decode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _responseException(path, response, decoded: decoded);
    }
    return decoded;
  }

  Uri _endpointUri(String path, [Map<String, String>? query]) {
    if (!configuration.isValid) {
      _logRequest(
        endpoint: path,
        category: ApiFailureCategory.invalidConfiguration,
        duration: Duration.zero,
      );
      throw ApiException(
        configuration.errorMessage!,
        category: ApiFailureCategory.invalidConfiguration,
        endpoint: path,
      );
    }
    return configuration.endpoint(path, query: query);
  }

  Future<http.Response> _performRequest(
    http.BaseRequest request,
    String endpoint,
  ) async {
    final stopwatch = Stopwatch()..start();
    _logRequestStart(method: request.method, endpoint: endpoint);
    try {
      final streamed = await _httpClient.send(request).timeout(_requestTimeout);
      final response =
          await http.Response.fromStream(streamed).timeout(_requestTimeout);
      stopwatch.stop();
      _logRequest(
        endpoint: endpoint,
        statusCode: response.statusCode,
        category: _categoryForStatus(response.statusCode, endpoint),
        duration: stopwatch.elapsed,
      );
      return response;
    } on TimeoutException {
      stopwatch.stop();
      _logRequest(
        endpoint: endpoint,
        category: ApiFailureCategory.timeout,
        duration: stopwatch.elapsed,
      );
      throw ApiException(
        'The request timed out. Check the backend and try again.',
        category: ApiFailureCategory.timeout,
        endpoint: endpoint,
        duration: stopwatch.elapsed,
      );
    } on http.ClientException {
      stopwatch.stop();
      _logRequest(
        endpoint: endpoint,
        category: ApiFailureCategory.unreachable,
        duration: stopwatch.elapsed,
      );
      throw ApiException(
        kIsWeb
            ? 'Could not reach the API. Check the backend URL, server status, and browser CORS configuration.'
            : 'Could not reach the API. Check the backend URL and server status.',
        category: ApiFailureCategory.unreachable,
        endpoint: endpoint,
        duration: stopwatch.elapsed,
      );
    } catch (_) {
      stopwatch.stop();
      _logRequest(
        endpoint: endpoint,
        category: ApiFailureCategory.unexpectedError,
        duration: stopwatch.elapsed,
      );
      rethrow;
    }
  }

  Future<bool> _refresh() async {
    final token = _refreshToken;
    if (token == null) return false;
    try {
      final response = await _send('POST', '/auth/refresh',
          body: {'token': token}, authenticated: false, retry: false);
      await saveTokens(_asMap(response));
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _deleteStoredSession();
        return false;
      }
      rethrow;
    }
  }

  Map<String, dynamic> _validatedLoginResponse(
    dynamic response,
    String endpoint,
  ) {
    final data = _asMap(response);
    final stringFields = [
      'access_token',
      'refresh_token',
      'user_id',
      'full_name',
      'role',
    ];
    final hasValidStrings = stringFields.every((field) {
      final value = data[field];
      return value is String && value.isNotEmpty;
    });
    final expiresIn = data['expires_in'];
    if (!hasValidStrings ||
        expiresIn is! int ||
        expiresIn <= 0 ||
        data['token_type'] != 'bearer' ||
        data['preferred_language'] is! String) {
      throw ApiException(
        'The server returned an invalid sign-in response.',
        category: ApiFailureCategory.invalidResponse,
        endpoint: endpoint,
      );
    }
    return data;
  }

  ApiException _responseException(
    String endpoint,
    http.Response response, {
    dynamic decoded,
  }) {
    decoded ??= response.body.isEmpty ? null : _decode(response.body);
    final statusCode = response.statusCode;
    final loginEndpoint = endpoint == '/auth/login';
    final otpRequestEndpoint = endpoint == '/auth/otp/request';
    final otpVerifyEndpoint = endpoint == '/auth/otp/verify';
    final category = _categoryForStatus(statusCode, endpoint);
    final detail = decoded is Map ? decoded['detail'] : null;
    String message;

    if (loginEndpoint && statusCode == 401) {
      message = 'Invalid phone number or password.';
    } else if (loginEndpoint && statusCode == 403) {
      message = switch (detail) {
        'Your account is inactive' =>
          'Your account is inactive. Contact an administrator.',
        'Complete account activation before signing in' =>
          'Complete account activation before signing in.',
        _ => 'This account cannot sign in. Contact an administrator.',
      };
    } else if (loginEndpoint && statusCode == 429) {
      message =
          'Too many sign-in attempts. Wait a few minutes before trying again.';
    } else if (otpRequestEndpoint && statusCode == 429) {
      message = detail is String &&
              (RegExp(
                    r'^Please wait \d+ seconds before requesting another code\.$',
                  ).hasMatch(detail) ||
                  RegExp(
                    r'^Too many OTP requests; try again in \d+ seconds\.$',
                  ).hasMatch(detail))
          ? detail
          : 'Too many OTP requests. Try again later.';
    } else if (otpVerifyEndpoint &&
        statusCode == 429 &&
        detail is String &&
        (detail == 'Too many verification attempts. Request a new code.' ||
            RegExp(
              r'^Too many verification attempts; request a new code in \d+ seconds\.$',
            ).hasMatch(detail))) {
      message = detail;
    } else if (otpRequestEndpoint &&
        statusCode == 502 &&
        detail ==
            'The SMS provider rejected authentication. Contact support before trying again.') {
      message = 'The SMS provider rejected authentication. No code was sent. '
          'Contact support before trying again.';
    } else if (statusCode == 503 &&
        endpoint.startsWith('/ai-agent/') &&
        decoded is Map &&
        decoded['detail'] == 'Health Agent is disabled') {
      message = 'Health Agent is disabled';
    } else if (statusCode == 503 && endpoint.startsWith('/locations/')) {
      message = 'Directory unavailable. Please retry.';
    } else if (endpoint.startsWith('/auth/') && statusCode == 404) {
      message =
          'The authentication service is unavailable. Check the API version and retry.';
    } else if (endpoint.startsWith('/auth/') && statusCode >= 500) {
      message =
          'The authentication service is temporarily unavailable. Try again shortly.';
    } else if (statusCode == 401) {
      message = 'Your session is no longer valid. Sign in again.';
    } else if (statusCode == 403) {
      message = 'You do not have permission to complete this request.';
    } else if (statusCode == 404) {
      message = 'The requested service or resource was not found.';
    } else if (statusCode == 409) {
      message = 'This request conflicts with the current account data.';
    } else if (statusCode == 422) {
      message =
          'Some submitted information is invalid. Check the form and retry.';
    } else if (statusCode == 429) {
      message = 'Too many requests. Wait a little and try again.';
    } else if (statusCode >= 500) {
      message = 'The server is temporarily unavailable. Try again shortly.';
    } else {
      message = 'The request was rejected by the server (HTTP $statusCode).';
    }

    return ApiException(
      message,
      statusCode: statusCode,
      category: category,
      endpoint: endpoint,
    );
  }

  ApiFailureCategory _categoryForStatus(int statusCode, String endpoint) {
    if (statusCode >= 200 && statusCode < 300) {
      return ApiFailureCategory.success;
    }
    if (endpoint.startsWith('/auth/') && statusCode == 404) {
      return ApiFailureCategory.authenticationUnavailable;
    }
    if (endpoint == '/auth/login' && statusCode == 401) {
      return ApiFailureCategory.authenticationRejected;
    }
    if (statusCode == 403) return ApiFailureCategory.permissionDenied;
    if (statusCode == 429) return ApiFailureCategory.rateLimited;
    if (statusCode >= 500) return ApiFailureCategory.serverUnavailable;
    return ApiFailureCategory.httpStatus;
  }

  void _logRequest({
    required String endpoint,
    required ApiFailureCategory category,
    required Duration duration,
    int? statusCode,
  }) {
    if (!kDebugMode) return;
    final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    debugPrint(
      '[api] platform=$platform base=${configuration.safeBaseUrl} '
      'endpoint=${_safeEndpoint(endpoint)} status=${statusCode ?? '-'} '
      'category=${category.name} duration_ms=${duration.inMilliseconds}',
    );
  }

  void _logRequestStart({
    required String method,
    required String endpoint,
  }) {
    if (!kDebugMode) return;
    final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    debugPrint(
      '[api] event=request_start method=$method platform=$platform '
      'base=${configuration.safeBaseUrl} endpoint=${_safeEndpoint(endpoint)}',
    );
  }

  String _safeEndpoint(String endpoint) {
    final uri = Uri.tryParse(endpoint);
    final segments = uri?.pathSegments ?? const <String>[];
    final safeSegments = segments.map((segment) {
      if (RegExp(r'^[0-9a-fA-F-]{16,}$').hasMatch(segment) ||
          RegExp(r'^\d{6,}$').hasMatch(segment)) {
        return ':id';
      }
      return segment.replaceAll(RegExp(r'[^A-Za-z0-9._~-]'), '?');
    });
    return '/${safeSegments.join('/')}';
  }

  dynamic _decode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return body;
    }
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List<dynamic> _asList(dynamic value) => value is List ? value : <dynamic>[];
}

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.category = ApiFailureCategory.httpStatus,
    this.endpoint,
    this.duration,
  });

  final String message;
  final int? statusCode;
  final ApiFailureCategory category;
  final String? endpoint;
  final Duration? duration;

  @override
  String toString() => message;
}
