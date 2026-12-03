import 'whisper_model_contract.dart';

import 'offline_condition_speech_stub.dart'
    if (dart.library.io) 'offline_condition_speech_native.dart'
    if (dart.library.js_interop) 'offline_condition_speech_web.dart'
    as implementation;

export 'whisper_model_contract.dart'
    show
        WhisperModelDownloadCancellationToken,
        WhisperModelInstallCancelled,
        WhisperModelInstallException,
        WhisperModelProgressCallback;

Future<String> transcribeConditionAudio(
  String audioPath, {
  bool translateToEnglish = false,
  String language = 'auto',
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onModelDownloadProgress,
}) =>
    implementation.transcribeConditionAudio(
      audioPath,
      translateToEnglish: translateToEnglish,
      language: language,
      cancellationToken: cancellationToken,
      onModelDownloadProgress: onModelDownloadProgress,
    );

Future<String> ensureConditionSpeechModel({
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onProgress,
}) =>
    implementation.ensureConditionSpeechModel(
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

Future<String> detectConditionLanguage(String text) =>
    implementation.detectConditionLanguage(text);

bool supportsConditionTranslationSource(String language) =>
    implementation.supportsConditionTranslationSource(language);

Future<String> translateConditionText({
  required String text,
  required String sourceLanguage,
  required String targetLanguage,
  String? englishFallback,
}) =>
    implementation.translateConditionText(
      text: text,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      englishFallback: englishFallback,
    );

Future<void> deleteConditionAudio(String audioPath) =>
    implementation.deleteConditionAudio(audioPath);
