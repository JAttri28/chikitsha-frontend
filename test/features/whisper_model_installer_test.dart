import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/features/home/whisper_model_contract.dart';
import 'package:swasthya_setu/features/home/whisper_model_installer.dart';

class _CallbackClient extends http.BaseClient {
  _CallbackClient(this.callback);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      callback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      callback(request);
}

void main() {
  late Directory modelDirectory;

  setUp(() async {
    modelDirectory =
        await Directory.systemTemp.createTemp('whisper-model-installer-');
  });

  tearDown(() async {
    if (await modelDirectory.exists()) {
      await modelDirectory.delete(recursive: true);
    }
  });

  test('downloads, verifies and records the model version', () async {
    final modelBytes = List<int>.generate(4096, (index) => index % 251);
    final artifact = _artifact(modelBytes);
    final progress = <double?>[];
    final client = _CallbackClient((request) async {
      expect(request.url, Uri.parse(artifact.source));
      expect(request.headers['accept-encoding'], 'identity');
      return http.StreamedResponse(
        Stream.value(modelBytes),
        HttpStatus.ok,
        headers: {'content-length': '${modelBytes.length}'},
      );
    });

    final installer = WhisperModelInstaller(
      client: client,
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );
    final modelPath = await installer.ensureInstalled(
      onProgress: progress.add,
    );

    expect(await File(modelPath).readAsBytes(), modelBytes);
    expect(await File('$modelPath.part').exists(), isFalse);
    final status = jsonDecode(await File('$modelPath.json').readAsString())
        as Map<String, dynamic>;
    expect(status['model'], artifact.model);
    expect(status['revision'], artifact.revision);
    expect(status['sha256'], artifact.sha256);
    expect(progress, contains(1));
    expect(progress.last, isNull);

    var networkRequests = 0;
    final restartedInstaller = WhisperModelInstaller(
      client: _CallbackClient((_) async {
        networkRequests++;
        throw StateError('A verified model should not be downloaded again.');
      }),
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );
    expect(await restartedInstaller.ensureInstalled(), modelPath);
    expect(networkRequests, 0);
  });

  test('resumes a partial download using a verified byte range', () async {
    final modelBytes = List<int>.generate(512 * 1024, (index) => index % 241);
    final artifact = _artifact(modelBytes);
    final partialFile = File('${modelDirectory.path}${Platform.pathSeparator}'
        '${artifact.fileName}.part');
    await partialFile.writeAsBytes(modelBytes.take(128 * 1024).toList());
    final resumeAt = await partialFile.length();

    final client = _CallbackClient((request) async {
      expect(request.headers[HttpHeaders.rangeHeader], 'bytes=$resumeAt-');
      return http.StreamedResponse(
        Stream.value(modelBytes.skip(resumeAt).toList()),
        HttpStatus.partialContent,
        headers: {
          'content-range':
              'bytes $resumeAt-${modelBytes.length - 1}/${modelBytes.length}',
        },
      );
    });
    final installer = WhisperModelInstaller(
      client: client,
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );

    final modelPath = await installer.ensureInstalled();

    expect(await File(modelPath).readAsBytes(), modelBytes);
  });

  test('cancellation keeps partial data for a later retry', () async {
    final modelBytes = List<int>.generate(512 * 1024, (index) => index % 239);
    final artifact = _artifact(modelBytes);
    final token = WhisperModelDownloadCancellationToken();
    final client = _CallbackClient((request) async {
      return http.StreamedResponse(
        Stream<List<int>>.fromIterable([
          modelBytes.take(256 * 1024).toList(),
          modelBytes.skip(256 * 1024).toList(),
        ]),
        HttpStatus.ok,
      );
    });
    final installer = WhisperModelInstaller(
      client: client,
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );

    await expectLater(
      installer.ensureInstalled(
        cancellationToken: token,
        onProgress: (progress) {
          if (progress != null && progress > 0) token.cancel();
        },
      ),
      throwsA(isA<WhisperModelInstallCancelled>()),
    );
    final partialFile = File(
      '${modelDirectory.path}${Platform.pathSeparator}'
      '${artifact.fileName}.part',
    );
    expect(await partialFile.length(), 256 * 1024);

    final retryClient = _CallbackClient((request) async {
      const start = 256 * 1024;
      expect(request.headers[HttpHeaders.rangeHeader], 'bytes=$start-');
      return http.StreamedResponse(
        Stream.value(modelBytes.skip(start).toList()),
        HttpStatus.partialContent,
        headers: {
          'content-range':
              'bytes $start-${modelBytes.length - 1}/${modelBytes.length}',
        },
      );
    });
    final retryInstaller = WhisperModelInstaller(
      client: retryClient,
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );
    final modelPath = await retryInstaller.ensureInstalled();

    expect(await File(modelPath).readAsBytes(), modelBytes);
  });

  test('rejects and removes a complete model with a bad checksum', () async {
    final bytes = [1, 2, 3, 4, 5];
    final artifact = _artifact(bytes, sha256Override: '0' * 64);
    final client = _CallbackClient((_) async => http.StreamedResponse(
          Stream.value(bytes),
          HttpStatus.ok,
        ));
    final installer = WhisperModelInstaller(
      client: client,
      directoryProvider: () async => modelDirectory,
      artifact: artifact,
    );

    await expectLater(
      installer.ensureInstalled(),
      throwsA(isA<WhisperModelInstallException>()),
    );
    expect(
      await File('${modelDirectory.path}${Platform.pathSeparator}'
              '${artifact.fileName}.part')
          .exists(),
      isFalse,
    );
  });
}

WhisperModelArtifact _artifact(
  List<int> bytes, {
  String? sha256Override,
}) =>
    WhisperModelArtifact(
      model: 'test-whisper',
      fileName: 'ggml-test.bin',
      source: 'https://models.example.invalid/ggml-test.bin',
      revision: 'test-revision',
      sizeBytes: bytes.length,
      sha256: sha256Override ?? sha256.convert(bytes).toString(),
    );
