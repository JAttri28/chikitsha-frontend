import 'whisper_model_contract.dart';

Future<String> transcribeConditionAudio(
  String audioPath, {
  bool translateToEnglish = false,
  String language = 'auto',
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onModelDownloadProgress,
}) =>
    Future.error(UnsupportedError(
        'Offline speech recognition requires Android or iOS.'));

Future<String> ensureConditionSpeechModel({
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onProgress,
}) =>
    Future.error(UnsupportedError(
        'Offline speech recognition requires Android or iOS.'));

Future<String> detectConditionLanguage(String text) => Future.error(
    UnsupportedError('Offline language detection requires Android or iOS.'));

bool supportsConditionTranslationSource(String language) => false;

Future<String> translateConditionText({
  required String text,
  required String sourceLanguage,
  required String targetLanguage,
  String? englishFallback,
}) =>
    Future.error(
        UnsupportedError('Offline translation requires Android or iOS.'));

Future<void> deleteConditionAudio(String audioPath) async {}
