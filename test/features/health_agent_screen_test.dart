import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/features/assistant/health_agent_screen.dart';

class _ConsentApiClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = switch (request.url.path) {
      '/api/v1/patients/me/dashboard' => '{"patient_id":"patient-1"}',
      '/api/v1/patients/me/consents' => '[]',
      _ => '{}',
    };
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      200,
      headers: const {'content-type': 'application/json'},
    );
  }
}

class _RetryApiClient extends http.BaseClient {
  int chatRequests = 0;
  bool _conversationSaved = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    var statusCode = 200;
    final body = switch (request.url.path) {
      '/api/v1/patients/me/dashboard' => '{"patient_id":"patient-1"}',
      '/api/v1/patients/me/consents' =>
        '[{"consent_type":"AI_HEALTH_DATA_PROCESSING","status":"GRANTED"}]',
      '/api/v1/ai-agent/conversations' => _conversationSaved
          ? '[{"id":"conversation-1","title":"What are some common causes of a headache?"}]'
          : '[]',
      '/api/v1/ai-agent/chat' => _chatResponse((code) => statusCode = code),
      _ => '[]',
    };
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: const {'content-type': 'application/json'},
    );
  }

  String _chatResponse(void Function(int) setStatusCode) {
    chatRequests++;
    if (chatRequests == 1) {
      setStatusCode(503);
      return '{"detail":"Health Agent is disabled"}';
    }
    _conversationSaved = true;
    return '{"conversation_id":"conversation-1","response":"A safe test response."}';
  }
}

class _ConversationLanguageApiClient extends http.BaseClient {
  Map<String, dynamic>? chatBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    var statusCode = 200;
    late final String body;
    switch (request.url.path) {
      case '/api/v1/patients/me/dashboard':
        body = '{"patient_id":"patient-1"}';
        break;
      case '/api/v1/patients/me/consents':
        body =
            '[{"consent_type":"AI_HEALTH_DATA_PROCESSING","status":"GRANTED"}]';
        break;
      case '/api/v1/ai-agent/conversations':
        body =
            '[{"id":"conversation-hi","title":"Hindi conversation","language":"hi"}]';
        break;
      case '/api/v1/ai-agent/conversations/conversation-hi/messages':
        body =
            '[{"sender":"user","content":"मुझे सिरदर्द है"},{"sender":"agent","content":"हिंदी में उत्तर"}]';
        break;
      case '/api/v1/ai-agent/chat':
        chatBody =
            jsonDecode((request as http.Request).body) as Map<String, dynamic>;
        body =
            '{"conversation_id":"conversation-hi","response":"हिंदी में उत्तर"}';
        break;
      default:
        body = '[]';
        break;
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: const {'content-type': 'application/json'},
    );
  }
}

void main() {
  const ttsChannel = MethodChannel('flutter_tts');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, (call) async {
      if (call.method == 'getLanguages') return ['en-US', 'hi-IN'];
      return 1;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, null);
  });

  testWidgets('consent card scrolls on a short phone viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 480);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          appBar: AppBar(title: const Text('SwasthyaSetu')),
          body: HealthAgentScreen(
            role: 'PATIENT',
            languageCode: 'en',
            apiClient: ApiClient(httpClient: _ConsentApiClient()),
          ),
          bottomNavigationBar: NavigationBar(
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Your relevant health information and AI chat messages will be sent to Groq to generate replies. SwasthyaSetu stores conversation history. Patient context is used only with your permission. You can withdraw this consent later; withdrawal does not erase previously stored conversations.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'The Health Agent does not diagnose, prescribe, or replace your care team. For emergencies, contact local emergency services immediately.',
      ),
      findsOneWidget,
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final viewport in [
      const Size(320, 480),
      const Size(360, 480),
      const Size(720, 640),
    ]) {
      tester.view.physicalSize = viewport;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Viewport: $viewport');

      await tester.ensureVisible(find.text('Review and agree'));
      expect(tester.takeException(), isNull, reason: 'Viewport: $viewport');
    }
  });

  testWidgets('retry resends a failed chat request', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final viewport in [
      const Size(620, 584),
      const Size(360, 480),
    ]) {
      tester.view.physicalSize = viewport;
      final httpClient = _RetryApiClient();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            appBar: AppBar(title: const Text('SwasthyaSetu')),
            body: HealthAgentScreen(
              role: 'PATIENT',
              languageCode: 'en',
              apiClient: ApiClient(httpClient: httpClient),
            ),
            bottomNavigationBar: NavigationBar(
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Overview',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_today_outlined),
                  label: 'Appointments',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  label: 'Prescriptions',
                ),
                NavigationDestination(
                  icon: Icon(Icons.more_horiz),
                  label: 'More',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'What are some common causes of a headache?',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(httpClient.chatRequests, 1);
      expect(find.text('Health Agent is disabled'), findsOneWidget);

      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(httpClient.chatRequests, 2);
      expect(find.text('A safe test response.'), findsOneWidget);
      expect(
        find.text('What are some common causes of a headache?'),
        findsWidgets,
      );
      expect(
        tester.takeException(),
        isNull,
        reason: 'Viewport: $viewport',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('reopening a conversation restores its response language',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final httpClient = _ConversationLanguageApiClient();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: HealthAgentScreen(
            role: 'PATIENT',
            languageCode: 'en',
            apiClient: ApiClient(httpClient: httpClient),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hindi conversation').last);
    await tester.pumpAndSettle();

    expect(find.text('हिंदी में उत्तर'), findsOneWidget);
    final languagePicker = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>).first,
    );
    expect(languagePicker.value, 'hi');

    await tester.enterText(
      find.byType(TextField),
      'मुझे सिरदर्द के सामान्य कारण बताइए।',
    );
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(httpClient.chatBody?['language'], 'hi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('voice recording reports a denied microphone permission',
      (tester) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    try {
      const recordChannel = MethodChannel('com.llfbandit.record/messages');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? recorderId;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(recordChannel, (call) async {
        if (call.method == 'create') {
          recorderId = (call.arguments as Map)['recorderId'] as String;
          messenger.setMockStreamHandler(
            EventChannel('com.llfbandit.record/events/$recorderId'),
            MockStreamHandler.inline(onListen: (_, __) {}),
          );
        }
        if (call.method == 'hasPermission') return false;
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(recordChannel, null);
        if (recorderId != null) {
          messenger.setMockStreamHandler(
            EventChannel('com.llfbandit.record/events/$recorderId'),
            null,
          );
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HealthAgentScreen(
              role: 'PATIENT',
              languageCode: 'en',
              apiClient: ApiClient(
                httpClient: _ConversationLanguageApiClient(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Record voice message'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Microphone permission is required to record a message.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatform;
    }
  });
}
