import 'dart:async';

const multilingualWhisperSmall = WhisperModelArtifact(
  model: 'whisper-small',
  fileName: 'ggml-small.bin',
  source: 'https://huggingface.co/ggerganov/whisper.cpp/resolve/'
      '5359861c739e955e79d9a303bcbc70fb988958b1/ggml-small.bin',
  revision: '5359861c739e955e79d9a303bcbc70fb988958b1',
  sizeBytes: 487601967,
  sha256: '1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b',
);

class WhisperModelArtifact {
  const WhisperModelArtifact({
    required this.model,
    required this.fileName,
    required this.source,
    required this.revision,
    required this.sizeBytes,
    required this.sha256,
  });

  final String model;
  final String fileName;
  final String source;
  final String revision;
  final int sizeBytes;
  final String sha256;
}

class WhisperModelDownloadCancellationToken {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  void throwIfCancelled() {
    if (isCancelled) throw const WhisperModelInstallCancelled();
  }
}

typedef WhisperModelProgressCallback = void Function(double? progress);

class WhisperModelInstallException implements Exception {
  const WhisperModelInstallException(this.message);

  final String message;

  @override
  String toString() => message;
}

class WhisperModelInstallCancelled implements Exception {
  const WhisperModelInstallCancelled();

  @override
  String toString() => 'Speech model download cancelled.';
}
