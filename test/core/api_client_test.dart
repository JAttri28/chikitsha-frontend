import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/core/api_config.dart';

class _FakeClient extends http.BaseClient {
  final requests = <http.BaseRequest>[];
  final responses = <http.StreamedResponse>[];
  int statusCode = 200;
  String responseBody = '{}';
  Object? sendError;
  Future<http.StreamedResponse>? pendingResponse;

  http.BaseRequest? get lastRequest =>
      requests.isEmpty ? null : requests.last;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (sendError != null) throw sendError!;
    if (pendingResponse != null) return await pendingResponse!;
    if (responses.isNotEmpty) return responses.removeAt(0);
    return _response(responseBody, statusCode);
  }
}

class _MemoryTokenStorage implements ApiTokenStorage {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

ApiConfiguration _configuration({
  String url = 'http://127.0.0.1:8001/api/v1',
}) =>
    ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.windows,
      override: url,
    );

http.StreamedResponse _response(String body, int statusCode) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: {'content-type': 'application/json'},
    );

Map<String, dynamic> _loginResponse({
  String accessToken = 'synthetic-access-token',
  String refreshToken = 'synthetic-refresh-token',
}) =>
    {
      'access_token': accessToken,
      'refresh_token': refreshToken,
      'token_type': 'bearer',
      'expires_in': 900,
      'user_id': 'synthetic-user',
      'full_name': 'Synthetic User',
      'role': 'PATIENT',
      'preferred_language': 'en',
    };

void main() {
  test('decodes JSON and preserves query parameters', () async {
    final client = _FakeClient()..responseBody = '{"role":"PATIENT"}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    final result = await api.get('/users/me', query: {'include': 'profile'});

    expect(result['role'], 'PATIENT');
    expect(client.lastRequest?.url.path, '/api/v1/users/me');
    expect(client.lastRequest?.url.queryParameters['include'], 'profile');
    expect(client.lastRequest?.url.port, 8001);
  });

  test('checks the public service health endpoint without credentials',
      () async {
    final client = _FakeClient()..responseBody = '{"status":"healthy"}';
    final api = ApiClient(httpClient: client);

    final result = await api.getServiceHealth();

    expect(result['status'], 'healthy');
    expect(client.lastRequest?.url.path, '/health');
    expect(client.lastRequest?.headers.containsKey('Authorization'), isFalse);
    expect(client.requests, hasLength(1));
    expect(client.requests.single.url.path, '/health');
  });

  test('does not expose server error details to the user', () async {
    final client = _FakeClient()
      ..statusCode = 403
      ..responseBody = '{"detail":"private internal database information"}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    await expectLater(
      api.get('/users/me'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 403)
            .having(
              (error) => error.message,
              'message',
              'You do not have permission to complete this request.',
            ),
      ),
    );
  });

  test('constructs password login and persists a valid session', () async {
    final client = _FakeClient()..responseBody = jsonEncode(_loginResponse());
    final storage = _MemoryTokenStorage();
    final api = ApiClient(
      httpClient: client,
      storage: storage,
      configuration: _configuration(),
    );

    final result = await api.login('9000000001', 'SyntheticPassword123!');
    final request = client.requests.single as http.Request;

    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/auth/login');
    expect(jsonDecode(request.body), {
      'phone': '9000000001',
      'password': 'SyntheticPassword123!',
    });
    expect(result['role'], 'PATIENT');
    expect(api.hasStoredSession, isTrue);
    expect(storage.values['access_token'], 'synthetic-access-token');
    expect(storage.values['refresh_token'], 'synthetic-refresh-token');
  });

  test('restores a saved session after creating a new API client', () async {
    final storage = _MemoryTokenStorage();
    final firstClient = ApiClient(
      httpClient: _FakeClient()..responseBody = jsonEncode(_loginResponse()),
      storage: storage,
      configuration: _configuration(),
    );
    await firstClient.login('9000000001', 'SyntheticPassword123!');

    final restoredClient = ApiClient(
      httpClient: _FakeClient(),
      storage: storage,
      configuration: _configuration(),
    );
    await restoredClient.restoreSession();

    expect(restoredClient.hasStoredSession, isTrue);
  });

  test('invalid login response never creates a session', () async {
    final storage = _MemoryTokenStorage();
    final client = _FakeClient()..responseBody = '{"access_token":"partial"}';
    final api = ApiClient(
      httpClient: client,
      storage: storage,
      configuration: _configuration(),
    );

    await expectLater(
      api.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.category,
          'category',
          ApiFailureCategory.invalidResponse,
        ),
      ),
    );
    expect(api.hasStoredSession, isFalse);
    expect(storage.values, isEmpty);
  });

  test('maps invalid credentials and inactive accounts safely', () async {
    final invalidCredentials = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 401
        ..responseBody = '{"detail":"Invalid phone number or password"}',
      configuration: _configuration(),
    );
    await expectLater(
      invalidCredentials.login('9000000001', 'wrong-password'),
      throwsA(
        isA<ApiException>()
            .having(
              (error) => error.category,
              'category',
              ApiFailureCategory.authenticationRejected,
            )
            .having(
              (error) => error.message,
              'message',
              'Invalid phone number or password.',
            ),
      ),
    );

    final inactiveAccount = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 403
        ..responseBody = '{"detail":"Your account is inactive"}',
      configuration: _configuration(),
    );
    await expectLater(
      inactiveAccount.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Your account is inactive. Contact an administrator.',
        ),
      ),
    );
  });

  test('classifies connection refusal without exposing transport details',
      () async {
    final api = ApiClient(
      httpClient: _FakeClient()
        ..sendError = http.ClientException('connection refused'),
      configuration: _configuration(),
    );

    await expectLater(
      api.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>()
            .having(
              (error) => error.category,
              'category',
              ApiFailureCategory.unreachable,
            )
            .having(
              (error) => error.message,
              'message',
              contains('Could not reach the API'),
            )
            .having(
              (error) => error.message,
              'message',
              isNot(contains('connection refused')),
            ),
      ),
    );
  });

  test('classifies request timeouts', () async {
    final client = _FakeClient()
      ..pendingResponse = Completer<http.StreamedResponse>().future;
    final api = ApiClient(
      httpClient: client,
      configuration: _configuration(),
      requestTimeout: const Duration(milliseconds: 5),
    );

    await expectLater(
      api.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.category,
          'category',
          ApiFailureCategory.timeout,
        ),
      ),
    );
  });

  test('maps server failures to a safe unavailable message', () async {
    final client = _FakeClient()
      ..statusCode = 500
      ..responseBody = '{"detail":"private SQL query"}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    await expectLater(
      api.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>()
            .having(
              (error) => error.category,
              'category',
              ApiFailureCategory.serverUnavailable,
            )
            .having(
              (error) => error.message,
              'message',
              'The authentication service is temporarily unavailable. Try again shortly.',
            ),
      ),
    );
  });

  test('preserves safe OTP cooldown time from the backend', () async {
    final api = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 429
        ..responseBody =
            '{"detail":"Please wait 37 seconds before requesting another code."}',
      configuration: _configuration(),
    );

    await expectLater(
      api.requestOtp('+919876543210'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Please wait 37 seconds before requesting another code.',
        ),
      ),
    );
  });

  test('maps OTP request limits and password login blocks distinctly',
      () async {
    final otpApi = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 429
        ..responseBody =
            '{"detail":"Too many OTP requests; try again in 894 seconds."}',
      configuration: _configuration(),
    );
    await expectLater(
      otpApi.requestOtp('+919876543210'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Too many OTP requests; try again in 894 seconds.',
        ),
      ),
    );

    final loginApi = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 429
        ..responseBody =
            '{"detail":"Too many login attempts; try again later"}',
      configuration: _configuration(),
    );
    await expectLater(
      loginApi.login('9876543210', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Too many sign-in attempts. Wait a few minutes before trying again.',
        ),
      ),
    );
  });

  test('preserves the OTP verification lockout cooldown', () async {
    final api = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 429
        ..responseBody = '{"detail":"Too many verification attempts; '
            'request a new code in 42 seconds."}',
      configuration: _configuration(),
    );

    await expectLater(
      api.verifyOtp('+919876543210', '123456'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Too many verification attempts; request a new code in 42 seconds.',
        ),
      ),
    );
  });

  test('maps OpenSMS authentication rejection to a safe actionable error',
      () async {
    final api = ApiClient(
      httpClient: _FakeClient()
        ..statusCode = 502
        ..responseBody = '{"detail":"The SMS provider rejected authentication. '
            'Contact support before trying again."}',
      configuration: _configuration(),
    );

    await expectLater(
      api.requestOtp('+919876543210'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'The SMS provider rejected authentication. No code was sent. '
              'Contact support before trying again.',
        ),
      ),
    );
  });

  test('reports an unavailable authentication endpoint distinctly', () async {
    final client = _FakeClient()
      ..statusCode = 404
      ..responseBody = '{"detail":"Not Found"}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    await expectLater(
      api.login('9000000001', 'SyntheticPassword123!'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.category,
          'category',
          ApiFailureCategory.authenticationUnavailable,
        ),
      ),
    );
  });

  test('readiness diagnostic checks the unprefixed endpoint', () async {
    final client = _FakeClient()..responseBody = '{"status":"ready"}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    final result = await api.checkBackendReadiness();

    expect(result.isReady, isTrue);
    expect(client.requests.single.url.path, '/ready');
  });

  test('readiness diagnostic identifies an unhealthy backend', () async {
    final client = _FakeClient()
      ..statusCode = 503
      ..responseBody =
          '{"detail":{"status":"unavailable","dependencies":{"database":"unavailable"}}}';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    final result = await api.checkBackendReadiness();

    expect(result.category, ApiDiagnosticCategory.unhealthy);
    expect(result.httpStatus, 503);
    expect(result.message, contains('not ready'));
    expect(result.message, isNot(contains('database')));
  });

  test('invalid API configuration blocks requests without fallback', () async {
    final client = _FakeClient();
    final api = ApiClient(
      httpClient: client,
      configuration: _configuration(url: 'http://localhost:8001/wrong'),
    );

    await expectLater(
      api.get('/users/me'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.category,
          'category',
          ApiFailureCategory.invalidConfiguration,
        ),
      ),
    );
    expect(client.requests, isEmpty);
  });

  test('retains the saved session when the backend is unreachable', () async {
    final storage = _MemoryTokenStorage()
      ..values['access_token'] = 'synthetic-access-token'
      ..values['refresh_token'] = 'synthetic-refresh-token';
    final api = ApiClient(
      httpClient: _FakeClient()
        ..sendError = http.ClientException('connection refused'),
      storage: storage,
      configuration: _configuration(),
    );
    await api.restoreSession();

    await expectLater(api.get('/users/me'), throwsA(isA<ApiException>()));

    expect(api.hasStoredSession, isTrue);
    expect(storage.values['access_token'], 'synthetic-access-token');
    expect(storage.values['refresh_token'], 'synthetic-refresh-token');
  });

  test('retains session tokens when refresh fails during an outage', () async {
    final storage = _MemoryTokenStorage()
      ..values['access_token'] = 'synthetic-access-token'
      ..values['refresh_token'] = 'synthetic-refresh-token';
    final client = _FakeClient()
      ..responses.addAll([
        _response('{"detail":"expired"}', 401),
        _response('{"detail":"temporarily unavailable"}', 503),
      ]);
    final api = ApiClient(
      httpClient: client,
      storage: storage,
      configuration: _configuration(),
    );
    await api.restoreSession();

    await expectLater(
      api.get('/users/me'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.category,
          'category',
          ApiFailureCategory.serverUnavailable,
        ),
      ),
    );

    expect(api.hasStoredSession, isTrue);
    expect(storage.values['access_token'], 'synthetic-access-token');
    expect(storage.values['refresh_token'], 'synthetic-refresh-token');
  });

  test('retrieves authenticated report bytes without exposing a public URL',
      () async {
    final client = _FakeClient()..responseBody = 'synthetic report bytes';
    final api = ApiClient(httpClient: client, configuration: _configuration());

    final bytes = await api.getBytes('/patients/patient-1/reports/report-1');

    expect(bytes, utf8.encode('synthetic report bytes'));
    expect(client.requests.single.url.path,
        '/api/v1/patients/patient-1/reports/report-1');
  });
}
