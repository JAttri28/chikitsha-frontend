import 'dart:js_interop';

import 'whisper_model_contract.dart';

@JS('transcribeConditionAudio')
external JSPromise<JSString> _transcribeConditionAudio(
  JSString audioUrl,
  JSBoolean translateToEnglish,
  JSString language,
);

@JS('detectConditionLanguage')
external JSString _detectConditionLanguage(JSString text);

@JS('translateConditionStatement')
external JSPromise<JSString> _translateConditionStatement(
  JSString text,
  JSString sourceLanguage,
  JSString targetLanguage,
  JSString englishFallback,
);

Future<String> transcribeConditionAudio(
  String audioPath, {
  bool translateToEnglish = false,
  String language = 'auto',
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onModelDownloadProgress,
}) async =>
    (await _transcribeConditionAudio(
      audioPath.toJS,
      translateToEnglish.toJS,
      language.toJS,
    ).toDart)
        .toDart;

Future<String> ensureConditionSpeechModel({
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onProgress,
}) =>
    Future.error(UnsupportedError(
        'The browser manages its cached Whisper model automatically.'));

Future<String> detectConditionLanguage(String text) async =>
    _detectConditionLanguage(text.toJS).toDart;

bool supportsConditionTranslationSource(String language) => const {
      'en',
      'hi',
      'ta',
      'bn',
      'gu',
      'kn',
      'ml',
      'mr',
      'ne',
      'or',
      'pa',
      'te',
      'ur',
    }.contains(language);

Future<String> translateConditionText({
  required String text,
  required String sourceLanguage,
  required String targetLanguage,
  String? englishFallback,
}) async =>
    (await _translateConditionStatement(
      text.toJS,
      sourceLanguage.toJS,
      targetLanguage.toJS,
      (englishFallback ?? '').toJS,
    ).toDart)
        .toDart;

Future<void> deleteConditionAudio(String audioPath) async =>
    _deleteConditionAudio(audioPath.toJS);

@JS('deleteConditionAudio')
external void _deleteConditionAudio(JSString audioUrl);
