import 'dart:io';

import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:whisper_flutter_new/whisper_flutter_new.dart';

import 'whisper_model_contract.dart';
import 'whisper_model_installer.dart';

final _whisperModelInstaller = WhisperModelInstaller();

Future<String> transcribeConditionAudio(
  String audioPath, {
  bool translateToEnglish = false,
  String language = 'auto',
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onModelDownloadProgress,
}) async {
  final modelDirectory = await getApplicationSupportDirectory();
  await _whisperModelInstaller.ensureInstalled(
    cancellationToken: cancellationToken,
    onProgress: onModelDownloadProgress,
  );
  final result = await Whisper(
    model: WhisperModel.small,
    modelDir: modelDirectory.path,
  ).transcribe(
    transcribeRequest: TranscribeRequest(
      audio: audioPath,
      isTranslate: translateToEnglish,
      language: language,
      isNoTimestamps: true,
    ),
  );
  return result.text.trim();
}

Future<String> ensureConditionSpeechModel({
  WhisperModelDownloadCancellationToken? cancellationToken,
  WhisperModelProgressCallback? onProgress,
}) =>
    _whisperModelInstaller.ensureInstalled(
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

Future<String> detectConditionLanguage(String text) async {
  final identifier = LanguageIdentifier(confidenceThreshold: 0.5);
  try {
    return await identifier.identifyLanguage(text);
  } finally {
    await identifier.close();
  }
}

bool supportsConditionTranslationSource(String language) =>
    BCP47Code.fromRawValue(language) != null;

Future<String> translateConditionText({
  required String text,
  required String sourceLanguage,
  required String targetLanguage,
  String? englishFallback,
}) async {
  final target = BCP47Code.fromRawValue(targetLanguage);
  if (target == null) {
    throw ArgumentError.value(
        targetLanguage, 'targetLanguage', 'Unsupported language');
  }

  var source = BCP47Code.fromRawValue(sourceLanguage);
  var sourceText = text;
  if (source == null) {
    if (englishFallback == null || englishFallback.trim().isEmpty) {
      throw StateError(
        'This spoken language cannot be translated on this device. '
        'An English offline translation is not available.',
      );
    }
    source = TranslateLanguage.english;
    sourceText = englishFallback;
  }
  if (source == target) return sourceText;

  final modelManager = OnDeviceTranslatorModelManager();
  for (final language in {source.bcpCode, target.bcpCode}) {
    if (!await modelManager.isModelDownloaded(language)) {
      await modelManager.downloadModel(language, isWifiRequired: true);
    }
  }

  final translator = OnDeviceTranslator(
    sourceLanguage: source,
    targetLanguage: target,
  );
  try {
    return await translator.translateText(sourceText);
  } finally {
    await translator.close();
  }
}

Future<void> deleteConditionAudio(String audioPath) async {
  final audioFile = File(audioPath);
  if (await audioFile.exists()) {
    await audioFile.delete();
  }
}
