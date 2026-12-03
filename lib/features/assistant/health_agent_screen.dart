import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/api_client.dart';
import '../../core/patient_localization.dart';
import '../home/offline_condition_speech.dart';
import 'voice_assistant_player.dart';

class HealthAgentScreen extends StatefulWidget {
  const HealthAgentScreen({
    super.key,
    required this.role,
    required this.languageCode,
    this.apiClient,
  });

  final String role;
  final String languageCode;
  final ApiClient? apiClient;

  @override
  State<HealthAgentScreen> createState() => _HealthAgentScreenState();
}

class _HealthAgentScreenState extends State<HealthAgentScreen> {
  final _input = TextEditingController();
  final _messagesScroll = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _conversations = [];
  AudioRecorder? _recorder;
  String _languageCode = 'en';
  String _recordingLanguage = 'en';
  String? _recordingPath;
  String? _patientId;
  String? _conversationId;
  String? _loadError;
  String? _historyError;
  String? _sendError;
  String? _retryMessage;
  String _retryMode = 'chat';
  bool _loading = true;
  bool _busy = false;
  bool _startingRecording = false;
  bool _recording = false;
  bool _transcribing = false;
  bool _hasAiConsent = false;
  WhisperModelDownloadCancellationToken? _speechModelCancellationToken;
  double? _speechModelProgress;
  String? _speechModelError;

  bool get _isPatient => widget.role == 'PATIENT';
  bool get _voiceInputSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  bool get _voiceWorking => _startingRecording || _recording || _transcribing;
  ApiClient get _api => widget.apiClient ?? ApiClient.instance;

  String _t(String text) => patientTranslation(text, _languageCode);

  @override
  void initState() {
    super.initState();
    _languageCode = widget.languageCode;
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant HealthAgentScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.languageCode != widget.languageCode &&
        widget.role == 'PATIENT') {
      setState(() => _languageCode = widget.languageCode);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      if (_isPatient) {
        final results = await Future.wait<dynamic>([
          _api.get('/patients/me/dashboard'),
          _api.getList('/patients/me/consents'),
        ]);
        _patientId = results[0]['patient_id']?.toString();
        final consents = results[1].whereType<Map>();
        final aiConsent = consents.firstWhere(
          (consent) => consent['consent_type'] == 'AI_HEALTH_DATA_PROCESSING',
          orElse: () => const <String, dynamic>{},
        );
        _hasAiConsent = aiConsent['status'] == 'GRANTED';
      } else {
        final patientsFuture = widget.role == 'ASHA'
            ? _api.get(
                '/asha/patients',
                query: const {'page': '1', 'page_size': '100'},
              )
            : _api.getList('/doctors/patients');
        final results = await Future.wait<dynamic>([
          patientsFuture,
          _api.getList('/ai-agent/conversations'),
        ]);
        final patientRows = widget.role == 'ASHA'
            ? (results[0]['items'] as List? ?? const <dynamic>[])
            : results[0] as List;
        _patients = patientRows
            .whereType<Map>()
            .where((patient) => patient['id'] != null)
            .map((patient) => <String, dynamic>{
                  'id': patient['id'].toString(),
                  'full_name': patient['full_name']?.toString(),
                  'patient_code': patient['patient_code']?.toString(),
                })
            .toList();
        _setConversations(results[1] as List);
      }

      if (_isPatient && _hasAiConsent) {
        await _refreshConversations();
      }
    } catch (error) {
      _loadError = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setConversations(List<dynamic> conversations) {
    _conversations = conversations.whereType<Map>().map((item) {
      return Map<String, dynamic>.from(item);
    }).toList();
    if (_conversationId != null &&
        !_conversations.any((item) => item['id'] == _conversationId)) {
      _conversationId = null;
    }
  }

  Future<void> _refreshConversations() async {
    final conversations = await _api.getList('/ai-agent/conversations');
    if (!mounted) return;
    setState(() {
      _setConversations(conversations);
      _historyError = null;
    });
  }

  Future<void> _openConversation(String conversationId) async {
    setState(() {
      _busy = true;
      _sendError = null;
      _conversationId = conversationId;
      _messages.clear();
      final conversation = _conversations.firstWhere(
        (item) => item['id']?.toString() == conversationId,
      );
      final conversationLanguage = conversation['language']?.toString();
      if (conversationLanguage != null &&
          const {'en', 'hi', 'ta'}.contains(conversationLanguage)) {
        _languageCode = conversationLanguage;
      }
      if (!_isPatient) {
        _patientId = conversation['patient_id']?.toString();
        if (_patientId != null &&
            !_patients.any((patient) => patient['id'] == _patientId)) {
          _patients.add({
            'id': _patientId,
            'patient_code': _patientId,
          });
        }
      }
    });
    try {
      final messages = await _api.getList(
        '/ai-agent/conversations/$conversationId/messages',
      );
      if (!mounted) return;
      setState(() {
        _messages.addAll(messages.whereType<Map>().map((message) {
          return <String, dynamic>{
            'sender': message['sender']?.toString(),
            'text': message['content']?.toString() ?? '',
            'language': _languageCode,
            'autoPlay': false,
          };
        }));
      });
      _scrollToEnd();
    } catch (error) {
      if (mounted) setState(() => _sendError = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _newConversation() {
    setState(() {
      _conversationId = null;
      _messages.clear();
      _sendError = null;
      _retryMessage = null;
    });
  }

  void _selectPatient(String? patientId) {
    if (patientId == _patientId) return;
    setState(() {
      _patientId = patientId;
      _conversationId = null;
      _messages.clear();
      _sendError = null;
      _retryMessage = null;
    });
  }

  Future<void> _send({String? message, String mode = 'chat'}) async {
    final text = (message ?? _input.text).trim();
    if (text.length > 4000) {
      setState(
          () => _sendError = _t('Messages must be 4000 characters or fewer.'));
      return;
    }
    if (text.isEmpty ||
        _busy ||
        _voiceWorking ||
        (_isPatient && !_hasAiConsent)) {
      return;
    }
    final language = _languageCode;
    if (message == null) {
      _input.clear();
      setState(() => _messages.add({'sender': 'user', 'text': text}));
    }
    setState(() {
      _busy = true;
      _sendError = null;
      _historyError = null;
    });
    try {
      final response = await _api.post(
        '/ai-agent/chat',
        body: {
          'message': text,
          if (_patientId != null) 'patient_id': _patientId,
          if (_conversationId != null) 'conversation_id': _conversationId,
          'language': language,
          'mode': mode,
        },
      );
      if (!mounted) return;
      setState(() {
        _conversationId = response['conversation_id']?.toString();
        _messages.add({
          'sender': 'agent',
          'text': response['response']?.toString() ?? '',
          'language': response['language']?.toString() ?? language,
          'autoPlay': false,
        });
        _retryMessage = null;
      });
      _scrollToEnd();
      try {
        await _refreshConversations();
      } catch (error) {
        if (mounted) setState(() => _historyError = error.toString());
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _sendError = error.toString();
          _retryMessage = text;
          _retryMode = mode;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startVoiceRecording() async {
    if (!_voiceInputSupported ||
        _busy ||
        _voiceWorking ||
        (_isPatient && !_hasAiConsent)) {
      return;
    }
    setState(() => _startingRecording = true);
    AudioRecorder? recorder = AudioRecorder();
    String? pathToDelete;
    try {
      if (!await recorder.hasPermission()) {
        _showVoiceMessage(
          _t('Microphone permission is required to record a message.'),
        );
        return;
      }
      if (!mounted) return;
      await stopActiveVoicePlayback();
      final filename =
          'health-agent-${DateTime.now().microsecondsSinceEpoch}.wav';
      final path = kIsWeb
          ? filename
          : '${(await getTemporaryDirectory()).path}/$filename';
      pathToDelete = path;
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted) {
        await _cancelRecorder(recorder);
        recorder = null;
        await _deleteRecordedAudio(path);
        return;
      }
      setState(() {
        _recorder = recorder;
        _recordingPath = path;
        _recordingLanguage = _languageCode;
        _recording = true;
      });
      recorder = null;
    } catch (error) {
      if (recorder != null && pathToDelete != null) {
        await _cancelRecorder(recorder);
        recorder = null;
      }
      await _deleteRecordedAudio(pathToDelete);
      _showVoiceMessage('${_t('Unable to start recording')}: $error');
    } finally {
      if (recorder != null) await _disposeRecorder(recorder);
      if (mounted) setState(() => _startingRecording = false);
    }
  }

  Future<void> _stopVoiceRecording() async {
    final recorder = _recorder;
    if (recorder == null || !_recording) return;
    setState(() {
      _recording = false;
      _transcribing = true;
      _speechModelError = null;
      _speechModelProgress = null;
    });
    final cancellationToken = WhisperModelDownloadCancellationToken();
    _speechModelCancellationToken = cancellationToken;

    String? audioPath;
    Object? stopError;
    try {
      audioPath = await recorder.stop();
    } catch (error) {
      stopError = error;
    } finally {
      await _disposeRecorder(recorder);
      if (mounted) setState(() => _recorder = null);
    }

    final pathToDelete = audioPath ?? _recordingPath;
    _recordingPath = null;
    try {
      if (stopError != null) {
        _showVoiceMessage('${_t('Unable to stop recording')}: $stopError');
        return;
      }
      if (audioPath == null) {
        _showVoiceMessage(_t('Unable to stop recording'));
        return;
      }
      final transcript = await transcribeConditionAudio(
        audioPath,
        language: _recordingLanguage,
        cancellationToken: kIsWeb ? null : cancellationToken,
        onModelDownloadProgress: kIsWeb
            ? null
            : (progress) => _updateSpeechModelProgress(
                  cancellationToken,
                  progress,
                ),
      );
      if (transcript.isEmpty) {
        throw StateError(_t('No speech was recognized. Please try again.'));
      }
      if (!mounted) return;
      final currentText = _input.text.trimRight();
      final updatedText =
          currentText.isEmpty ? transcript : '$currentText\n$transcript';
      _input.value = TextEditingValue(
        text: updatedText,
        selection: TextSelection.collapsed(offset: updatedText.length),
      );
      _showVoiceMessage(
        updatedText.length > 4000
            ? _t('Messages must be 4000 characters or fewer.')
            : _t('Transcript ready. Review it before sending.'),
      );
    } on WhisperModelInstallException catch (error) {
      if (mounted) setState(() => _speechModelError = error.message);
      _showVoiceMessage(_t(error.message));
    } on WhisperModelInstallCancelled {
      const message =
          'Speech model download cancelled. Retry to resume the download.';
      if (mounted) setState(() => _speechModelError = message);
      _showVoiceMessage(_t(message));
    } catch (error) {
      _showVoiceMessage('${_t('Unable to transcribe audio')}: $error');
    } finally {
      await _deleteRecordedAudio(pathToDelete);
      if (mounted) {
        setState(() {
          _transcribing = false;
          _speechModelCancellationToken = null;
          _speechModelProgress = null;
          _recordingPath = null;
        });
      }
    }
  }

  void _updateSpeechModelProgress(
    WhisperModelDownloadCancellationToken token,
    double? progress,
  ) {
    if (!mounted || !identical(_speechModelCancellationToken, token)) return;
    setState(() => _speechModelProgress = progress);
  }

  void _cancelSpeechModelDownload() {
    _speechModelCancellationToken?.cancel();
  }

  Future<void> _retrySpeechModelDownload() async {
    if (_busy || _voiceWorking) return;
    final cancellationToken = WhisperModelDownloadCancellationToken();
    _speechModelCancellationToken = cancellationToken;
    setState(() {
      _transcribing = true;
      _speechModelError = null;
      _speechModelProgress = null;
    });
    try {
      await ensureConditionSpeechModel(
        cancellationToken: cancellationToken,
        onProgress: (progress) =>
            _updateSpeechModelProgress(cancellationToken, progress),
      );
      if (mounted) {
        _showVoiceMessage(
          _t('Speech model ready. Record a voice message to continue.'),
        );
      }
    } on WhisperModelInstallException catch (error) {
      if (mounted) setState(() => _speechModelError = error.message);
      _showVoiceMessage(_t(error.message));
    } on WhisperModelInstallCancelled {
      const message =
          'Speech model download cancelled. Retry to resume the download.';
      if (mounted) setState(() => _speechModelError = message);
      _showVoiceMessage(_t(message));
    } catch (error) {
      final message = '${_t('Speech model download failed')}: $error';
      if (mounted) setState(() => _speechModelError = message);
      _showVoiceMessage(message);
    } finally {
      if (mounted) {
        setState(() {
          _transcribing = false;
          _speechModelCancellationToken = null;
          _speechModelProgress = null;
        });
      }
    }
  }

  Future<void> _deleteRecordedAudio(String? path) async {
    if (path == null) return;
    try {
      await deleteConditionAudio(path);
    } catch (error) {
      if (mounted) {
        _showVoiceMessage('${_t('Unable to delete recorded audio')}: $error');
      } else {
        debugPrint('Unable to delete recorded audio: $error');
      }
    }
  }

  Future<void> _cancelRecorder(AudioRecorder recorder) async {
    try {
      await recorder.cancel();
    } catch (error) {
      _showVoiceMessage('${_t('Unable to stop recording')}: $error');
    }
    await _disposeRecorder(recorder);
  }

  Future<void> _disposeRecorder(AudioRecorder recorder) async {
    try {
      await recorder.dispose();
    } catch (error) {
      if (mounted) {
        _showVoiceMessage(
            '${_t('Unable to release microphone recorder')}: $error');
      } else {
        debugPrint('Unable to release microphone recorder: $error');
      }
    }
  }

  Future<void> _cleanupVoiceInputOnDispose(
    AudioRecorder? recorder,
    String? path,
  ) async {
    if (recorder != null) await _cancelRecorder(recorder);
    await _deleteRecordedAudio(path);
  }

  void _showVoiceMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeConsent(bool grant) async {
    if (grant) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_t('AI health-data consent')),
          content: Text(_t(
            'Your relevant health information and AI chat messages will be sent to Groq to generate replies. SwasthyaSetu stores conversation history. Patient context is used only with your permission. You can withdraw this consent later; withdrawal does not erase previously stored conversations.',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('I agree')),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_t('Withdraw AI consent?')),
          content: Text(_t(
            'SwasthyaSetu will stop using your health context for new AI conversations. Previously stored conversation data is not deleted.',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('Withdraw consent')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      if (grant) {
        await _api.post(
          '/patients/me/consents',
          body: {
            'consent_type': 'AI_HEALTH_DATA_PROCESSING',
            'evidence_reference': 'AI_HEALTH_DATA_DISCLOSURE_V1',
          },
        );
        if (!mounted) return;
        setState(() {
          _hasAiConsent = true;
          _loadError = null;
        });
        await _refreshConversations();
      } else {
        await _api.post(
          '/patients/me/consents/AI_HEALTH_DATA_PROCESSING/withdraw',
        );
        if (!mounted) return;
        setState(() {
          _hasAiConsent = false;
          _conversations.clear();
          _messages.clear();
          _conversationId = null;
          _sendError = null;
          _historyError = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messagesScroll.hasClients) {
        _messagesScroll.animateTo(
          _messagesScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(_t('Loading Health Agent...')),
          ],
        ),
      );
    }
    if (_loadError != null) return _loadFailure();

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _header(),
                const SizedBox(height: 12),
                if (_isPatient && !_hasAiConsent)
                  _consentGate()
                else
                  Expanded(child: _chatCard()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadFailure() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_t('Unable to load the Health Agent.')),
              const SizedBox(height: 8),
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed:
                    _loading || _voiceWorking ? null : () => unawaited(_load()),
                icon: const Icon(Icons.refresh),
                label: Text(_t('Try again')),
              ),
            ],
          ),
        ),
      );

  Widget _header() => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('Health Agent'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    _t(
                      'General health information, not a diagnosis or prescription.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
              final languagePicker = Tooltip(
                message: _t('Response language'),
                child: DropdownButton<String>(
                  value: _languageCode,
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                    DropdownMenuItem(value: 'ta', child: Text('தமிழ்')),
                  ],
                  onChanged: _voiceWorking
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _languageCode = value);
                          }
                        },
                ),
              );
              final refreshButton = IconButton(
                tooltip: _t('Refresh'),
                onPressed: _loading ? null : () => unawaited(_load()),
                icon: const Icon(Icons.refresh),
              );

              if (constraints.maxWidth < 480) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome, color: Colors.teal),
                        const SizedBox(width: 10),
                        Expanded(child: title),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [languagePicker, refreshButton],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.teal),
                  const SizedBox(width: 10),
                  Expanded(child: title),
                  languagePicker,
                  refreshButton,
                ],
              );
            },
          ),
        ),
      );

  Widget _consentGate() => Expanded(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minHeight =
                constraints.maxHeight > 32 ? constraints.maxHeight - 32 : 0.0;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _t('AI health-data consent'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            Text(_t(
                              'Your relevant health information and AI chat messages will be sent to Groq to generate replies. SwasthyaSetu stores conversation history. Patient context is used only with your permission. You can withdraw this consent later; withdrawal does not erase previously stored conversations.',
                            )),
                            const SizedBox(height: 12),
                            Text(_t(
                              'The Health Agent does not diagnose, prescribe, or replace your care team. For emergencies, contact local emergency services immediately.',
                            )),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: () => unawaited(_changeConsent(true)),
                              icon: const Icon(Icons.verified_user_outlined),
                              label: Text(_t('Review and agree')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

  Widget _chatCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxHeight < 240) {
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _chatToolbar(),
                      const SizedBox(height: 12),
                      SizedBox(height: 180, child: _messageList()),
                      _chatComposer(),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    flex: 2,
                    fit: FlexFit.loose,
                    child: SingleChildScrollView(child: _chatToolbar()),
                  ),
                  Expanded(flex: 3, child: _messageList()),
                  _chatComposer(),
                ],
              );
            },
          ),
        ),
      );

  Widget _chatToolbar() {
    final selectedConversationIsListed = _conversations.any(
      (item) => item['id']?.toString() == _conversationId,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!_isPatient)
              SizedBox(
                width: 280,
                child: DropdownButtonFormField<String>(
                  value: _patientId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _t('Patient context (optional)'),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(_t('No patient context')),
                    ),
                    ..._patients.map((patient) {
                      final name = patient['full_name']?.toString();
                      final code = patient['patient_code']?.toString();
                      return DropdownMenuItem(
                        value: patient['id']?.toString(),
                        child: Text(
                          [name, code]
                              .whereType<String>()
                              .where((value) => value.isNotEmpty)
                              .join(' · '),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: _busy || _voiceWorking ? null : _selectPatient,
                ),
              ),
            SizedBox(
              width: 280,
              child: DropdownButtonFormField<String>(
                value: _conversationId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _t('Conversation history'),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final item in _conversations)
                    DropdownMenuItem(
                      value: item['id']?.toString(),
                      child: Text(
                        (item['title']?.toString().trim().isNotEmpty ?? false)
                            ? item['title'].toString()
                            : _t('Conversation'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (_conversationId != null && !selectedConversationIsListed)
                    DropdownMenuItem(
                      value: _conversationId,
                      child: Text(_t('Conversation')),
                    ),
                ],
                onChanged: _busy || _voiceWorking
                    ? null
                    : (id) {
                        if (id != null) unawaited(_openConversation(id));
                      },
              ),
            ),
            OutlinedButton.icon(
              onPressed: _busy || _voiceWorking ? null : _newConversation,
              icon: const Icon(Icons.add_comment_outlined),
              label: Text(_t('New chat')),
            ),
            if (_isPatient)
              TextButton(
                onPressed: _busy || _voiceWorking
                    ? null
                    : () => unawaited(_changeConsent(false)),
                child: Text(_t('Withdraw AI consent')),
              ),
          ],
        ),
        if (_isPatient) ...[
          const SizedBox(height: 8),
          Text(
            _t('Your relevant health context and messages are processed by Groq. Conversations are stored by SwasthyaSetu.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (!_isPatient && _patientId == null) ...[
          const SizedBox(height: 8),
          Text(
            _t('Without a selected patient, no patient record is used. Patient context requires current authorization and AI consent.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (_historyError != null)
          _inlineError(_historyError!, onRetry: _refreshConversations),
        const Divider(height: 20),
      ],
    );
  }

  Widget _chatComposer() {
    final downloadingSpeechModel =
        _transcribing && _speechModelProgress != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_sendError != null)
            _inlineError(
              _sendError!,
              onRetry: _retryMessage == null
                  ? null
                  : () => _send(message: _retryMessage, mode: _retryMode),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  readOnly: _voiceWorking,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 4000,
                  onSubmitted: (_) => unawaited(_send()),
                  decoration: InputDecoration(
                    labelText: _t('Ask a health question'),
                    filled: true,
                    fillColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    counterText: '',
                  ),
                ),
              ),
              if (_voiceInputSupported) ...[
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: _t(
                    downloadingSpeechModel
                        ? 'Cancel speech model download'
                        : _recording
                            ? 'Stop and transcribe'
                            : 'Record voice message',
                  ),
                  onPressed: downloadingSpeechModel
                      ? _cancelSpeechModelDownload
                      : _busy || _startingRecording || _transcribing
                          ? null
                          : _recording
                              ? () => unawaited(_stopVoiceRecording())
                              : () => unawaited(_startVoiceRecording()),
                  icon: downloadingSpeechModel
                      ? const Icon(Icons.close)
                      : _startingRecording || _transcribing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _recording ? Icons.stop : Icons.mic,
                              color: _recording ? Colors.red : null,
                            ),
                ),
              ],
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: _t('Send'),
                onPressed:
                    _busy || _voiceWorking ? null : () => unawaited(_send()),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send),
              ),
            ],
          ),
          if (downloadingSpeechModel)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${_t('Downloading multilingual Whisper model')} '
                    '${(_speechModelProgress! * 100).round()}%',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(value: _speechModelProgress),
                ],
              ),
            ),
          if (_speechModelError != null && !kIsWeb)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _t(_speechModelError!),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _voiceWorking
                        ? null
                        : () => unawaited(_retrySpeechModelDownload()),
                    child: Text(_t('Retry download')),
                  ),
                ],
              ),
            ),
          if (_voiceInputSupported)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _t(
                  'Audio is transcribed on this device and is not uploaded. Review the transcript before sending. First use may download a speech model.',
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _busy || _voiceWorking
                  ? null
                  : () => _send(
                        message: _t(
                          'Please summarize the latest condition statement in my authorized record.',
                        ),
                        mode: 'analyze',
                      ),
              icon: const Icon(Icons.health_and_safety_outlined, size: 18),
              label: Text(_t('Analyze latest condition statement')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageList() {
    if (_messages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.health_and_safety_rounded,
                  size: 32,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _t('Your Health Companion'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                _t('Ask a question, or analyze the latest condition statement.'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    final itemCount = _messages.length + (_busy ? 1 : 0);
    return ListView.builder(
      controller: _messagesScroll,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (_busy && index == _messages.length) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _t('Thinking...'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          );
        }
        final message = _messages[index];
        final isUser = message['sender'] == 'user';
        final scheme = Theme.of(context).colorScheme;
        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 760),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: isUser
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(isUser ? 18 : 4),
                topRight: Radius.circular(isUser ? 4 : 18),
                bottomLeft: const Radius.circular(18),
                bottomRight: const Radius.circular(18),
              ),
              border: isUser
                  ? null
                  : Border.all(color: scheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isUser) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.health_and_safety_outlined,
                        size: 16,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _t('Health Companion'),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                SelectableText(
                  message['text']?.toString() ?? '',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.45,
                      ),
                ),
                if (!isUser &&
                    (message['text']?.toString().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 8),
                  VoiceAssistantPlayer(
                    script: message['text'].toString(),
                    languageCode:
                        message['language']?.toString() ?? _languageCode,
                    autoPlay: false,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _inlineError(String message, {Future<void> Function()? onRetry}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
            if (onRetry != null)
              TextButton.icon(
                onPressed:
                    _busy || _voiceWorking ? null : () => unawaited(onRetry()),
                icon: const Icon(Icons.refresh),
                label: Text(_t('Retry')),
              ),
          ],
        ),
      );

  @override
  void dispose() {
    _speechModelCancellationToken?.cancel();
    final recorder = _recording ? _recorder : null;
    final path = _recording ? _recordingPath : null;
    unawaited(_cleanupVoiceInputOnDispose(recorder, path));
    _input.dispose();
    _messagesScroll.dispose();
    super.dispose();
  }
}
