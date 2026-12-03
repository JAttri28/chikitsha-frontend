import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/core/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/core/api_config.dart';
import 'package:swasthya_setu/features/auth/auth_screens.dart';

class _NoNetworkClient extends http.BaseClient {
  int requests = 0;
  String? lastRequestBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests++;
    if (request is http.Request) lastRequestBody = request.body;
    throw StateError('Unexpected network request in form validation test');
  }
}

class _MemoryTokenStorage implements ApiTokenStorage {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

ApiClient _testApiClient(http.BaseClient httpClient) => ApiClient(
      httpClient: httpClient,
      storage: _MemoryTokenStorage(),
      configuration: ApiConfiguration.resolve(
        isWeb: true,
        platform: TargetPlatform.windows,
        override: 'http://127.0.0.1:8001/api/v1',
      ),
    );

void main() {
  testWidgets('staff mobile input filters digits and enforces ten digits',
      (tester) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              inputFormatters: tenDigitMobileInputFormatters(),
              validator: validateTenDigitMobileNumber,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '12a345678901');
    expect(controller.text, '1234567890');
    expect(formKey.currentState!.validate(), isTrue);

    await tester.enterText(find.byType(TextFormField), '123456789');
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(
      find.text('Enter a valid 10-digit mobile number.'),
      findsOneWidget,
    );
    expect(validateTenDigitMobileNumber('12345678901'),
        'Enter a valid 10-digit mobile number.');
  });

  testWidgets('login accepts only ten numeric mobile digits', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    final phoneField = find.byKey(const ValueKey('login-mobile-number'));
    final submit = find.byKey(const ValueKey('login-submit'));

    expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
    await tester.enterText(phoneField, '123456789');
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid 10-digit Indian mobile number.'),
      findsOneWidget,
    );
    expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
  });

  testWidgets('login validates phone and password locally', (tester) async {
    final client = _NoNetworkClient();
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(apiClient: _testApiClient(client))),
    );
    final phoneField = find.byKey(const ValueKey('login-mobile-number'));
    await tester.enterText(phoneField, '123456789');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(
        find.text('Enter a valid 10-digit Indian mobile number.'), findsOneWidget);
    await tester.enterText(phoneField, '9876543210');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(client.requests, 0);
  });

  testWidgets('password login does not expose the OTP option',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Sign in with phone OTP'), findsNothing);
    expect(find.text('Send OTP'), findsNothing);
    expect(find.text('Verification code'), findsNothing);
    expect(find.byKey(const ValueKey('login-mobile-number')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
  });

  testWidgets('password login rejects numbers outside Indian mobile format',
      (tester) async {
    final client = _NoNetworkClient();
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(apiClient: _testApiClient(client))),
    );
    final phoneField = find.byKey(const ValueKey('login-mobile-number'));
    await tester.enterText(phoneField, '1234567890');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid 10-digit Indian mobile number.'),
      findsOneWidget,
    );
    expect(client.requests, 0);
  });

  testWidgets('activation requires matching valid passwords', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: RegistrationScreen()),
    );
    await tester.tap(find.text('हिन्दी'));
    await tester.pump();
    expect(find.text('अपना पासवर्ड बनाएं'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'an-activation-token-long-enough');
    await tester.enterText(fields.at(1), 'AValidPassword123!');
    await tester.enterText(fields.at(2), 'A different password');
    expect(tester.widget<TextFormField>(fields.at(2)).controller!.text,
        'A different password');
    final activateButton =
        find.widgetWithText(ElevatedButton, 'Activate account');
    await tester.ensureVisible(activateButton);
    await tester.tap(activateButton);
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
  });

  testWidgets('activation and recovery screens remain responsive',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const viewports = [
      Size(390, 844),
      Size(768, 1024),
      Size(1280, 900),
    ];
    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        const MaterialApp(home: RegistrationScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Set your password'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        const MaterialApp(home: ForgotPasswordScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recover your account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
