import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/features/assistant/voice_assistant_player.dart';

void main() {
  testWidgets('speaks new responses with the selected English or Hindi voice',
      (tester) async {
    const channel = MethodChannel('flutter_tts');
    final selectedLanguages = <String>[];
    final spokenResponses = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLanguages') return ['en-US', 'hi-IN'];
      if (call.method == 'setLanguage') {
        selectedLanguages.add(call.arguments as String);
      }
      if (call.method == 'speak') {
        spokenResponses.add(call.arguments.toString());
      }
      return 1;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    Future<void> showPlayer(String languageCode) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceAssistantPlayer(
              script: 'A spoken AI response.',
              languageCode: languageCode,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await showPlayer('en');
    expect(selectedLanguages.last, 'en-US');
    expect(spokenResponses.last, 'A spoken AI response.');
    expect(find.text('Speaking'), findsOneWidget);

    await showPlayer('hi');
    expect(selectedLanguages.last, 'hi-IN');
    expect(spokenResponses.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resume continues paused speech while replay restarts it',
      (tester) async {
    const channel = MethodChannel('flutter_tts');
    var speechRequests = 0;
    var pauseRequests = 0;
    var stopRequests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLanguages') return ['en-US'];
      if (call.method == 'speak') speechRequests++;
      if (call.method == 'pause') pauseRequests++;
      if (call.method == 'stop') stopRequests++;
      return 1;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: VoiceAssistantPlayer(
          script: 'A spoken AI response.',
          languageCode: 'en',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(speechRequests, 1);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    expect(pauseRequests, 1);

    await tester.tap(find.byTooltip('Resume'));
    await tester.pumpAndSettle();
    expect(speechRequests, 2);
    expect(stopRequests, 0);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Replay'));
    await tester.pumpAndSettle();
    expect(speechRequests, 3);
    expect(stopRequests, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history playback is manual and unsupported languages are clear',
      (tester) async {
    const channel = MethodChannel('flutter_tts');
    var speechRequests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLanguages') return ['en-US', 'hi-IN'];
      if (call.method == 'speak') speechRequests++;
      return 1;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: VoiceAssistantPlayer(
          script: 'A previous response.',
          languageCode: 'en',
          autoPlay: false,
        ),
      ),
    ));
    expect(find.text('Ready to play'), findsOneWidget);
    expect(speechRequests, 0);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(speechRequests, 1);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: VoiceAssistantPlayer(
          script: 'Una respuesta.',
          languageCode: 'ta',
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('குரல் ஆங்கிலம் மற்றும் இந்தியில் கிடைக்கும்.'),
        findsOneWidget);
    expect(speechRequests, 1);
    expect(tester.takeException(), isNull);
  });
}
