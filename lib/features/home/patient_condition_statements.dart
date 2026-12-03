import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/api_client.dart';
import '../../core/patient_localization.dart';
import 'offline_condition_speech.dart';

class PatientConditionStatementsSection extends StatefulWidget {
  const PatientConditionStatementsSection({
    super.key,
    required this.patientId,
    required this.statements,
    required this.isPatient,
    this.uiLanguageCode = 'en',
  });

  final String patientId;
  final List<dynamic> statements;
  final bool isPatient;
  final String uiLanguageCode;

  @override
  State<PatientConditionStatementsSection> createState() =>
      _PatientConditionStatementsSectionState();
}

class _PatientConditionStatementsSectionState
    extends State<PatientConditionStatementsSection> {
  late List<Map<String, dynamic>> _statements;
  AudioRecorder? _recorder;
  bool _recording = false;
  bool _working = false;
  String _recordingLanguage = 'auto';
  String? _workingMessage;
  WhisperModelDownloadCancellationToken? _modelDownloadCancellationToken;
  double? _modelDownloadProgress;
  String? _modelDownloadError;
  bool _webTranslationReady = false;
  final Set<String> _translating = {};

  String _t(String text) =>
      widget.isPatient ? patientTranslation(text, widget.uiLanguageCode) : text;

  bool get _nativeSpeechSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _statements = _asStatementMaps(widget.statements);
  }

  @override
  void didUpdateWidget(covariant PatientConditionStatementsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.statements != widget.statements) {
      _statements = _asStatementMaps(widget.statements);
    }
  }

  List<Map<String, dynamic>> _asStatementMaps(List<dynamic> values) => values
      .whereType<Map>()
      .map((value) => Map<String, dynamic>.from(value))
      .toList();

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _startRecording() async {
    if (!kIsWeb &&
        defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      _showMessage('Voice recording is available in the Android and iOS apps.');
      return;
    }

    final recorder = AudioRecorder();
    try {
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        _showMessage(
            'Microphone permission is required to record your condition.');
        return;
      }
      final path = kIsWeb
          ? 'patient-condition.wav'
          : '${(await getTemporaryDirectory()).path}/patient-condition-${DateTime.now().microsecondsSinceEpoch}.wav';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted) {
        await recorder.cancel();
        await recorder.dispose();
        return;
      }
      setState(() {
        _recorder = recorder;
        _recording = true;
      });
    } catch (error) {
      await recorder.dispose();
      _showMessage('Unable to start recording: $error');
    }
  }

  Future<void> _stopAndTranscribe() async {
    final recorder = _recorder;
    if (recorder == null) return;
    String? audioPath;
    try {
      audioPath = await recorder.stop();
    } catch (error) {
      _showMessage('Unable to stop recording: $error');
    } finally {
      await recorder.dispose();
      if (mounted) {
        setState(() {
          _recorder = null;
          _recording = false;
          _working = true;
          _modelDownloadError = null;
          _modelDownloadProgress = null;
          _workingMessage = kIsWeb && _recordingLanguage == 'hi'
              ? 'Preparing Hindi transcription on this device. First use downloads the 30 MB Hindi model.'
              : kIsWeb
                  ? 'Transcribing on this device. First use downloads the multilingual Whisper model.'
                  : 'Preparing the multilingual Whisper model on this device.';
        });
      }
    }
    if (audioPath == null) {
      if (mounted) {
        setState(() {
          _working = false;
          _workingMessage = null;
        });
      }
      return;
    }

    final cancellationToken = WhisperModelDownloadCancellationToken();
    _modelDownloadCancellationToken = cancellationToken;
    try {
      final transcript = await transcribeConditionAudio(
        audioPath,
        language: _recordingLanguage,
        cancellationToken: _nativeSpeechSupported ? cancellationToken : null,
        onModelDownloadProgress: _nativeSpeechSupported
            ? (progress) =>
                _updateModelDownloadProgress(cancellationToken, progress)
            : null,
      );
      if (transcript.isEmpty) {
        throw StateError(
            'No speech was recognized. Please try recording again.');
      }
      var sourceLanguage = _recordingLanguage == 'auto'
          ? await detectConditionLanguage(transcript)
          : _recordingLanguage;
      if (sourceLanguage == 'und') sourceLanguage = 'auto';
      String? englishFallback;
      if (!supportsConditionTranslationSource(sourceLanguage)) {
        if (mounted) {
          setState(() => _workingMessage =
              'Preparing an offline English translation for this language.');
        }
        englishFallback = await transcribeConditionAudio(
          audioPath,
          translateToEnglish: true,
          language: _recordingLanguage,
          cancellationToken: _nativeSpeechSupported ? cancellationToken : null,
          onModelDownloadProgress: _nativeSpeechSupported
              ? (progress) =>
                  _updateModelDownloadProgress(cancellationToken, progress)
              : null,
        );
        if (englishFallback.trim().isEmpty) {
          throw StateError(
              'Unable to prepare an English translation on this device.');
        }
      }
      await deleteConditionAudio(audioPath);
      audioPath = null;

      await _saveTranscript(
        transcript,
        sourceLanguage,
        englishFallback: englishFallback,
      );
    } on WhisperModelInstallException catch (error) {
      if (mounted) setState(() => _modelDownloadError = error.message);
      _showMessage(_t(error.message));
    } on WhisperModelInstallCancelled {
      const message =
          'Speech model download cancelled. Retry to resume the download.';
      if (mounted) setState(() => _modelDownloadError = message);
      _showMessage(_t(message));
    } catch (error) {
      _showMessage('Unable to save the condition description: $error');
    } finally {
      if (audioPath != null) await deleteConditionAudio(audioPath);
      if (mounted) {
        setState(() {
          _working = false;
          _workingMessage = null;
          _modelDownloadCancellationToken = null;
          _modelDownloadProgress = null;
        });
      }
    }
  }

  void _updateModelDownloadProgress(
    WhisperModelDownloadCancellationToken token,
    double? progress,
  ) {
    if (!mounted || !identical(_modelDownloadCancellationToken, token)) return;
    setState(() => _modelDownloadProgress = progress);
  }

  Future<void> _retryModelDownload() async {
    if (_working || !_nativeSpeechSupported) return;
    final cancellationToken = WhisperModelDownloadCancellationToken();
    _modelDownloadCancellationToken = cancellationToken;
    setState(() {
      _working = true;
      _modelDownloadError = null;
      _modelDownloadProgress = null;
      _workingMessage =
          'Preparing the multilingual Whisper model on this device.';
    });
    try {
      await ensureConditionSpeechModel(
        cancellationToken: cancellationToken,
        onProgress: (progress) =>
            _updateModelDownloadProgress(cancellationToken, progress),
      );
      if (mounted) {
        _showMessage(
          _t('Speech model ready. Record a voice message to continue.'),
        );
      }
    } on WhisperModelInstallException catch (error) {
      if (mounted) setState(() => _modelDownloadError = error.message);
      _showMessage(_t(error.message));
    } on WhisperModelInstallCancelled {
      const message =
          'Speech model download cancelled. Retry to resume the download.';
      if (mounted) setState(() => _modelDownloadError = message);
      _showMessage(_t(message));
    } catch (error) {
      final message = 'Speech model download failed: $error';
      if (mounted) setState(() => _modelDownloadError = message);
      _showMessage(_t(message));
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          _workingMessage = null;
          _modelDownloadCancellationToken = null;
          _modelDownloadProgress = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _modelDownloadCancellationToken?.cancel();
    super.dispose();
  }

  Future<void> _saveTranscript(
    String transcript,
    String sourceLanguage, {
    String? englishFallback,
  }) async {
    final editedText = await _reviewTranscript(transcript);
    if (editedText == null || editedText.trim().isEmpty) return;

    final saved = await ApiClient.instance.post(
      '/patients/me/condition-statements',
      body: {
        'text': editedText.trim(),
        'source_language': sourceLanguage,
        if (englishFallback != null) 'english_fallback': englishFallback,
      },
    );
    if (!mounted) return;
    setState(() {
      _statements.insert(0, saved);
    });
    _showMessage('Your description was saved for your care team.');
  }

  Future<String?> _reviewTranscript(String transcript) async {
    final controller = TextEditingController(text: transcript);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t('Review your description')),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: _t('Recognized speech'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_t('Discard')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(_t('Save description')),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _translate(
    Map<String, dynamic> statement,
    String targetLanguage,
  ) async {
    final id = statement['id']?.toString();
    if (id == null) return;
    if (kIsWeb && !_webTranslationReady) {
      _showMessage(
        'Preparing offline translation. First use downloads the language model and needs internet.',
      );
    }
    setState(() => _translating.add(id));
    try {
      final translations = Map<String, dynamic>.from(
        statement['translations'] as Map? ?? const {},
      );
      final translated = await translateConditionText(
        text: statement['text'].toString(),
        sourceLanguage: statement['source_language']?.toString() ?? 'auto',
        targetLanguage: targetLanguage,
        englishFallback: translations['en']?.toString(),
      );
      if (kIsWeb) _webTranslationReady = true;
      final updated = await ApiClient.instance.patch(
        '/patients/${widget.patientId}/condition-statements/$id/translations',
        body: {
          'translations': {targetLanguage: translated},
        },
      );
      if (!mounted) return;
      setState(() {
        final index = _statements.indexWhere((item) => item['id'] == id);
        if (index >= 0) _statements[index] = updated;
      });
    } catch (error) {
      _showMessage('Unable to translate this description offline: $error');
    } finally {
      if (mounted) setState(() => _translating.remove(id));
    }
  }

  String _languageName(String? code) => switch (code) {
        'en' => _t('English'),
        'hi' => _t('Hindi'),
        'ta' => _t('Tamil'),
        null || '' || 'auto' || 'und' => 'Detected automatically',
        _ => code,
      };

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _t('Patient-described condition'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (widget.isPatient && (_nativeSpeechSupported || kIsWeb))
                    FilledButton.tonalIcon(
                      onPressed: _working
                          ? null
                          : _recording
                              ? _stopAndTranscribe
                              : _startRecording,
                      icon: Icon(_recording ? Icons.stop : Icons.mic),
                      label: Text(_t(_recording
                          ? 'Stop and transcribe'
                          : 'Describe by voice')),
                    ),
                ],
              ),
              if (widget.isPatient && (_nativeSpeechSupported || kIsWeb))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: DropdownButtonFormField<String>(
                    value: _recordingLanguage,
                    decoration: InputDecoration(
                      labelText: _t('Spoken language'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'auto',
                        child: Text(_t('Auto-detect')),
                      ),
                      DropdownMenuItem(value: 'hi', child: Text(_t('Hindi'))),
                      DropdownMenuItem(value: 'en', child: Text(_t('English'))),
                      DropdownMenuItem(value: 'ta', child: Text(_t('Tamil'))),
                    ],
                    onChanged: _recording || _working
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _recordingLanguage = value);
                            }
                          },
                  ),
                ),
              if (widget.isPatient && _nativeSpeechSupported)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(_t(
                      'Audio is processed on this device and deleted after transcription. '
                      'The first use downloads a multilingual speech model of about 466 MiB; '
                      'an internet connection is required. '
                      'speech recognition and translations then work offline. '
                      'Saving and sharing the text requires an API connection.')),
                ),
              if (widget.isPatient && kIsWeb)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(_t(
                      'Audio is transcribed on this device. Hindi uses an offline Hindi/Hinglish model '
                      'that writes Hindi in Devanagari and keeps English words in Latin script. '
                      'English and Tamil use Whisper. First use downloads the selected model; '
                      'transcription then works offline. '
                      'Audio is not uploaded. Saving the text requires the local API.')),
                ),
              if (widget.isPatient && !_nativeSpeechSupported && !kIsWeb)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(_t(
                      'Voice descriptions are available in the Android and iOS apps. '
                      'Saving a statement requires an API connection.')),
                ),
              if (widget.isPatient && !_nativeSpeechSupported && !kIsWeb)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _showMessage(
                      'Offline voice descriptions require the Android or iOS app.',
                    ),
                    icon: const Icon(Icons.mic_off_outlined),
                    label: Text(_t('Describe by voice (Android/iOS app)')),
                  ),
                ),
              if (_recording)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mic, color: Colors.red),
                  title: Text(_t('Recording…')),
                ),
              if (_working)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  title: Text(
                    _modelDownloadProgress == null
                        ? _t(_workingMessage ?? 'Working offline…')
                        : '${_t('Downloading multilingual Whisper model')} '
                            '${(_modelDownloadProgress! * 100).round()}%',
                  ),
                  trailing: _modelDownloadProgress == null
                      ? null
                      : IconButton(
                          tooltip: _t('Cancel speech model download'),
                          onPressed: () =>
                              _modelDownloadCancellationToken?.cancel(),
                          icon: const Icon(Icons.close),
                        ),
                ),
              if (_working && _modelDownloadProgress != null)
                LinearProgressIndicator(value: _modelDownloadProgress),
              if (_modelDownloadError != null && _nativeSpeechSupported)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t(_modelDownloadError!),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _working
                            ? null
                            : () => unawaited(_retryModelDownload()),
                        icon: const Icon(Icons.refresh),
                        label: Text(_t('Retry download')),
                      ),
                    ],
                  ),
                ),
              if (_statements.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                      _t('No patient-described condition has been saved.')),
                ),
              ..._statements.map(_statementTile),
            ],
          ),
        ),
      );

  Widget _statementTile(Map<String, dynamic> statement) {
    final translations = Map<String, dynamic>.from(
      statement['translations'] as Map? ?? const {},
    );
    final id = statement['id']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_t('Original')} (${_languageName(statement['source_language']?.toString())})',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          SelectableText(statement['text']?.toString() ?? ''),
          if (translations.isNotEmpty)
            ...translations.entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    '${_languageName(entry.key.toString())}: ${entry.value}'),
              ),
            ),
          if (!widget.isPatient && (_nativeSpeechSupported || kIsWeb))
            Row(
              children: [
                const Spacer(),
                if (_translating.contains(id))
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  PopupMenuButton<String>(
                    tooltip: 'Translate offline',
                    onSelected: (language) => _translate(statement, language),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                          value: 'en', child: Text('Translate to English')),
                      PopupMenuItem(
                          value: 'hi', child: Text('Translate to Hindi')),
                      PopupMenuItem(
                          value: 'ta', child: Text('Translate to Tamil')),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Translate'),
                    ),
                  ),
              ],
            ),
          if (!widget.isPatient && kIsWeb)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Translation runs on this device. First use downloads and caches the model; saving the translation requires the local API.',
              ),
            ),
          const Divider(height: 20),
        ],
      ),
    );
  }
}
