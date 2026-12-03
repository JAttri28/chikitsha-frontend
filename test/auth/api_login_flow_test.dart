import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/core/api_config.dart';
import 'package:swasthya_setu/features/auth/auth_screens.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient({required this.statusCode, required this.body});

  final int statusCode;
  final String body;
  Object? error;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (error != null) throw error!;
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: {'content-type': 'application/json'},
    );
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

ApiClient _apiClient(
  _FakeClient client, {
  ApiConfiguration? configuration,
}) =>
    ApiClient(
      httpClient: client,
      storage: _MemoryTokenStorage(),
      configuration: configuration ??
          ApiConfiguration.resolve(
            isWeb: true,
            platform: TargetPlatform.windows,
            override: 'http://127.0.0.1:8001/api/v1',
          ),
    );

Widget _app(ApiClient apiClient) => MaterialApp(
      home: LoginScreen(apiClient: apiClient),
      routes: {
        '/home': (_) => const Scaffold(body: Text('Authenticated workspace')),
      },
    );

void main() {
  testWidgets('successful login reaches the authenticated route',
      (tester) async {
    final client = _FakeClient(
      statusCode: 200,
      body: jsonEncode({
        'access_token': 'synthetic-access-token',
        'refresh_token': 'synthetic-refresh-token',
        'token_type': 'bearer',
        'expires_in': 900,
        'user_id': 'synthetic-user',
        'full_name': 'Synthetic User',
        'role': 'PATIENT',
        'preferred_language': 'en',
      }),
    );
    await tester.pumpWidget(_app(_apiClient(client)));

    await tester.enterText(find.byType(TextFormField).at(0), '9000000001');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'SyntheticPassword123!',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Authenticated workspace'), findsOneWidget);
  });

  testWidgets('backend outage shows a connection error and never navigates',
      (tester) async {
    final client = _FakeClient(statusCode: 200, body: '{}')
      ..error = http.ClientException('connection refused');
    await tester.pumpWidget(_app(_apiClient(client)));

    await tester.enterText(find.byType(TextFormField).at(0), '9000000001');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'SyntheticPassword123!',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not reach the API'), findsOneWidget);
    expect(find.text('Authenticated workspace'), findsNothing);
  });

  testWidgets('invalid credentials show an authentication error',
      (tester) async {
    final client = _FakeClient(
      statusCode: 401,
      body: '{"detail":"Invalid phone number or password"}',
    );
    await tester.pumpWidget(_app(_apiClient(client)));

    await tester.enterText(find.byType(TextFormField).at(0), '9000000001');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'WrongSyntheticPassword!',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid phone number or password.'), findsOneWidget);
    expect(find.text('Authenticated workspace'), findsNothing);
  });

  testWidgets('invalid API URL is reported safely at startup', (tester) async {
    final client = _FakeClient(statusCode: 200, body: '{}');
    final configuration = ApiConfiguration.resolve(
      isWeb: true,
      platform: TargetPlatform.windows,
      override: 'http://user:secret@example.test/wrong?token=hidden',
    );
    await tester.pumpWidget(
      _app(_apiClient(client, configuration: configuration)),
    );

    expect(find.textContaining('API_BASE_URL is invalid'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
    expect(find.textContaining('hidden'), findsNothing);
  });
}
