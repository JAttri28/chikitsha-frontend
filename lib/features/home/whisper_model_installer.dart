import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'whisper_model_contract.dart';

class WhisperModelInstaller {
  static const _storageChannel = MethodChannel('swasthyasetu/storage');

  WhisperModelInstaller({
    http.Client? client,
    Future<Directory> Function()? directoryProvider,
    this.artifact = multilingualWhisperSmall,
  })  : _client = client ?? http.Client(),
        _directoryProvider =
            directoryProvider ?? getApplicationSupportDirectory;

  final http.Client _client;
  final Future<Directory> Function() _directoryProvider;
  final WhisperModelArtifact artifact;
  Future<String>? _installation;
  String? _verifiedFilePath;
  int? _verifiedFileLength;
  DateTime? _verifiedFileModified;

  Future<String> ensureInstalled({
    WhisperModelDownloadCancellationToken? cancellationToken,
    WhisperModelProgressCallback? onProgress,
  }) {
    final activeInstallation = _installation;
    if (activeInstallation != null) return activeInstallation;

    final installation = _ensureInstalled(
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
    _installation = installation;
    return installation.whenComplete(() {
      if (identical(_installation, installation)) _installation = null;
    });
  }

  Future<String> _ensureInstalled({
    required WhisperModelDownloadCancellationToken? cancellationToken,
    required WhisperModelProgressCallback? onProgress,
  }) async {
    cancellationToken?.throwIfCancelled();
    final directory = await _directoryProvider();
    await directory.create(recursive: true);
    final modelFile = File('${directory.path}${Platform.pathSeparator}'
        '${artifact.fileName}');
    final partialFile = File('${modelFile.path}.part');
    final statusFile = File('${modelFile.path}.json');

    if (await _isVerified(modelFile)) {
      await _writeStatus(statusFile);
      onProgress?.call(null);
      return modelFile.path;
    }

    if (await modelFile.exists()) await modelFile.delete();
    if (await statusFile.exists()) await statusFile.delete();
    final existingPartialBytes =
        await partialFile.exists() ? await partialFile.length() : 0;
    await _checkAvailableStorage(directory, existingPartialBytes);
    if (await partialFile.exists()) {
      final partialLength = await partialFile.length();
      if (partialLength > artifact.sizeBytes) await partialFile.delete();
    }

    try {
      await _download(
        partialFile,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
      cancellationToken?.throwIfCancelled();

      if (!await _isVerified(partialFile)) {
        await partialFile.delete();
        throw const WhisperModelInstallException(
          'The downloaded speech model did not pass its integrity check. '
          'Retry the download.',
        );
      }

      if (await modelFile.exists()) await modelFile.delete();
      await partialFile.rename(modelFile.path);
      await _rememberVerified(modelFile);
      await _writeStatus(statusFile);
      onProgress?.call(1);
      onProgress?.call(null);
      return modelFile.path;
    } on WhisperModelInstallCancelled {
      rethrow;
    } on WhisperModelInstallException {
      rethrow;
    } on FileSystemException catch (error) {
      if (_isInsufficientStorage(error)) {
        throw const WhisperModelInstallException(
          'There is not enough device storage to install the 466 MiB '
          'multilingual speech model. Free at least 600 MiB and retry.',
        );
      }
      throw const WhisperModelInstallException(
        'The speech model could not be saved on this device. '
        'Check available storage and retry.',
      );
    } on TimeoutException {
      throw const WhisperModelInstallException(
        'The speech model download timed out. Check your connection and retry.',
      );
    } catch (error) {
      if (cancellationToken?.isCancelled ?? false) {
        throw const WhisperModelInstallCancelled();
      }
      if (error is http.ClientException || error is SocketException) {
        throw const WhisperModelInstallException(
          'The speech model could not be downloaded. Check your internet '
          'connection and retry.',
        );
      }
      rethrow;
    }
  }

  Future<void> _download(
    File partialFile, {
    required WhisperModelDownloadCancellationToken? cancellationToken,
    required WhisperModelProgressCallback? onProgress,
  }) async {
    var start = await partialFile.exists() ? await partialFile.length() : 0;
    if (start == artifact.sizeBytes) {
      if (await _isVerified(partialFile)) return;
      await partialFile.delete();
      start = 0;
    }

    cancellationToken?.throwIfCancelled();
    final uri = Uri.parse(artifact.source);
    final http.BaseRequest request = cancellationToken == null
        ? http.Request('GET', uri)
        : http.AbortableRequest(
            'GET',
            uri,
            abortTrigger: cancellationToken.whenCancelled,
          );
    request.headers[HttpHeaders.acceptEncodingHeader] = 'identity';
    if (start > 0) request.headers[HttpHeaders.rangeHeader] = 'bytes=$start-';

    final response = await _client.send(request).timeout(
          const Duration(minutes: 5),
        );
    if (response.statusCode != HttpStatus.ok &&
        response.statusCode != HttpStatus.partialContent) {
      throw WhisperModelInstallException(
        response.statusCode >= 500
            ? 'The speech model server is temporarily unavailable. Retry '
                'the download.'
            : 'The speech model download failed (HTTP '
                '${response.statusCode}).',
      );
    }

    var append = false;
    if (response.statusCode == HttpStatus.partialContent) {
      final range = response.headers['content-range'];
      final match = range == null
          ? null
          : RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(range);
      if (match == null ||
          int.parse(match.group(1)!) != start ||
          int.parse(match.group(3)!) != artifact.sizeBytes) {
        if (await partialFile.exists()) await partialFile.delete();
        throw const WhisperModelInstallException(
          'The speech model server returned an invalid download range. '
          'Retry the download.',
        );
      }
      append = start > 0;
    }

    final initialBytes = append ? start : 0;
    var downloadedBytes = initialBytes;
    var lastReportedAt = DateTime.fromMillisecondsSinceEpoch(0);
    onProgress?.call(downloadedBytes / artifact.sizeBytes);
    final sink = partialFile.openWrite(
      mode: append ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk
          in response.stream.timeout(const Duration(minutes: 2))) {
        cancellationToken?.throwIfCancelled();
        if (downloadedBytes + chunk.length > artifact.sizeBytes) {
          throw const WhisperModelInstallException(
            'The speech model download exceeded its expected size. '
            'Retry the download.',
          );
        }
        sink.add(chunk);
        downloadedBytes += chunk.length;
        final now = DateTime.now();
        if (now.difference(lastReportedAt) >=
                const Duration(milliseconds: 150) ||
            downloadedBytes == artifact.sizeBytes) {
          lastReportedAt = now;
          onProgress?.call(downloadedBytes / artifact.sizeBytes);
        }
      }
      cancellationToken?.throwIfCancelled();
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  Future<bool> _isVerified(File file) async {
    if (!await file.exists()) return false;
    final stat = await file.stat();
    if (stat.size != artifact.sizeBytes) return false;
    if (_verifiedFilePath == file.path &&
        _verifiedFileLength == stat.size &&
        _verifiedFileModified == stat.modified) {
      return true;
    }
    final digest = await sha256.bind(file.openRead()).first;
    if (digest.toString() != artifact.sha256) return false;
    _verifiedFilePath = file.path;
    _verifiedFileLength = stat.size;
    _verifiedFileModified = stat.modified;
    return true;
  }

  Future<void> _rememberVerified(File file) async {
    final stat = await file.stat();
    _verifiedFilePath = file.path;
    _verifiedFileLength = stat.size;
    _verifiedFileModified = stat.modified;
  }

  Future<void> _writeStatus(File statusFile) async {
    final temporaryFile = File('${statusFile.path}.tmp');
    await temporaryFile.writeAsString(
      jsonEncode({
        'status': 'verified',
        'model': artifact.model,
        'revision': artifact.revision,
        'sizeBytes': artifact.sizeBytes,
        'sha256': artifact.sha256,
        'verifiedAt': DateTime.now().toUtc().toIso8601String(),
      }),
      flush: true,
    );
    if (await statusFile.exists()) await statusFile.delete();
    await temporaryFile.rename(statusFile.path);
  }

  bool _isInsufficientStorage(FileSystemException error) {
    final code = error.osError?.errorCode;
    return code == 28 || code == 112 || code == 122;
  }

  Future<void> _checkAvailableStorage(
    Directory directory,
    int existingPartialBytes,
  ) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final availableBytes = await _storageChannel.invokeMethod<int>(
        'availableBytes',
        {'path': directory.path},
      );
      if (availableBytes == null) {
        throw const WhisperModelInstallException(
          'Unable to check available device storage before downloading the '
          'speech model.',
        );
      }
      const requiredBytes = 600 * 1024 * 1024;
      final remainingBytes =
          (requiredBytes - existingPartialBytes).clamp(0, requiredBytes);
      if (availableBytes < remainingBytes) {
        throw const WhisperModelInstallException(
          'There is not enough device storage to install the 466 MiB '
          'multilingual speech model. Free at least 600 MiB and retry.',
        );
      }
    } on PlatformException {
      throw const WhisperModelInstallException(
        'Unable to check available device storage before downloading the '
        'speech model.',
      );
    } on MissingPluginException {
      throw const WhisperModelInstallException(
        'Unable to check available device storage before downloading the '
        'speech model.',
      );
    }
  }
}
