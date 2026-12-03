import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/app.dart';
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/core/api_config.dart';
import 'package:swasthya_setu/features/auth/auth_screens.dart';

class _NoNetworkClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw StateError('Unexpected network request in welcome-screen test');
  }
}

class _EmptyTokenStorage implements ApiTokenStorage {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

void main() {
  testWidgets('shows the SwasthyaSetu welcome screen', (tester) async {
    final apiClient = ApiClient(
      httpClient: _NoNetworkClient(),
      storage: _EmptyTokenStorage(),
      configuration: ApiConfiguration.resolve(
        isWeb: true,
        platform: TargetPlatform.windows,
        override: 'http://127.0.0.1:8001/api/v1',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(apiClient: apiClient)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byKey(const ValueKey('chikitshaa-logo')), findsOneWidget);
    expect(
      find.text(
        'Sign in with the account created for you by the platform administrator or ASHA worker.',
      ),
      findsOneWidget,
    );
    expect(find.text('Welcome to Chikitshaa'), findsOneWidget);
    expect(find.text('Bridging Gaps, Building Healthier Communities.'),
        findsNothing);
    expect(find.text('People Centred Care'), findsNothing);
    expect(find.text('Timely Follow-ups'), findsNothing);
    expect(find.text('Continuity of Care'), findsNothing);
  });

  testWidgets('welcome sign-in opens the existing login route', (tester) async {
    await tester.pumpWidget(const SwasthyaSetuApp());
    await tester.pumpAndSettle();

    final signIn = find.widgetWithText(ElevatedButton, 'Sign in');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-mobile-number')), findsOneWidget);
    expect(find.text('Have an activation token? Activate account'),
        findsOneWidget);
  });
}
