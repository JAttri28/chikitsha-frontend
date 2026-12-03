import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/patient_localization.dart';

enum _PlaybackStatus { ready, loading, speaking, paused, unavailable }

Future<void> stopActiveVoicePlayback() async {
  await _VoiceAssistantPlayerState._activePlayer?._stop();
}

class VoiceAssistantPlayer extends StatefulWidget {
  const VoiceAssistantPlayer({
    super.key,
    required this.script,
    required this.languageCode,
    this.autoPlay = true,
  });

  final String script;
  final String languageCode;
  final bool autoPlay;

  @override
  State<VoiceAssistantPlayer> createState() => _VoiceAssistantPlayerState();
}

class _VoiceAssistantPlayerState extends State<VoiceAssistantPlayer> {
  static _VoiceAssistantPlayerState? _activePlayer;

  final FlutterTts _tts = FlutterTts();
  _PlaybackStatus _status = _PlaybackStatus.ready;
  String? _voiceLocale;
  String? _errorMessage;
  String? _voiceLookupError;
  int _operation = 0;

  String _t(String text) => patientTranslation(text, widget.languageCode);

  @override
  void initState() {
    super.initState();
    _tts.setStartHandler(() {
      if (mounted && identical(_activePlayer, this)) {
        setState(() => _status = _PlaybackStatus.speaking);
      }
    });
    _tts.setCompletionHandler(() {
      if (mounted && identical(_activePlayer, this)) {
        setState(() => _status = _PlaybackStatus.ready);
        _activePlayer = null;
      }
    });
    _tts.setCancelHandler(() {
      if (mounted && identical(_activePlayer, this)) {
        setState(() => _status = _PlaybackStatus.ready);
        _activePlayer = null;
      }
    });
    _tts.setErrorHandler(_onTtsError);
    _tts.setPauseHandler(() {
      if (mounted && identical(_activePlayer, this)) {
        setState(() => _status = _PlaybackStatus.paused);
      }
    });
    if (widget.autoPlay) {
      _status = _PlaybackStatus.loading;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_speak());
      });
    }
  }

  @override
  void didUpdateWidget(covariant VoiceAssistantPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.script == widget.script &&
        oldWidget.languageCode == widget.languageCode) {
      return;
    }
    ++_operation;
    if (identical(_activePlayer, this)) {
      _activePlayer = null;
      unawaited(_stopEngine());
    }
    _voiceLocale = null;
    _errorMessage = null;
    _voiceLookupError = null;
    _status = widget.autoPlay ? _PlaybackStatus.loading : _PlaybackStatus.ready;
    if (widget.autoPlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_speak());
      });
    }
  }

  Future<String?> _findVoice() async {
    if (widget.languageCode != 'en' && widget.languageCode != 'hi') return null;
    final preferred = widget.languageCode == 'hi' ? 'hi-IN' : 'en-US';
    try {
      final result = await _tts.getLanguages;
      if (result is! List) return null;
      final languages = result.map((value) => value.toString()).toList();
      for (final candidate in [preferred, widget.languageCode]) {
        for (final locale in languages) {
          if (locale.toLowerCase() == candidate.toLowerCase()) return locale;
        }
      }
      for (final locale in languages) {
        if (locale.toLowerCase().startsWith('${widget.languageCode}-')) {
          return locale;
        }
      }
      return null;
    } catch (error) {
      _voiceLookupError = error.toString();
      return null;
    }
  }

  Future<void> _speak({bool resumePaused = false}) async {
    final operation = ++_operation;
    try {
      final previous = _activePlayer;
      if (previous != null && !identical(previous, this)) {
        await previous._stop();
      }
      if (!mounted || operation != _operation) return;
      if (identical(_activePlayer, this) &&
          !(_status == _PlaybackStatus.paused && resumePaused)) {
        await _tts.stop();
      }

      if (widget.script.trim().isEmpty) {
        _setUnavailable(
            _t('Voice playback is unavailable. Read the response instead.'));
        return;
      }

      setState(() {
        _status = _PlaybackStatus.loading;
        _errorMessage = null;
      });
      _voiceLocale ??= await _findVoice();
      if (!mounted || operation != _operation) return;
      if (_voiceLocale == null) {
        final message = _voiceLookupError != null
            ? '${_t('Text-to-speech is not available on this device or browser.')}: $_voiceLookupError'
            : widget.languageCode == 'en' || widget.languageCode == 'hi'
                ? _t(
                    'A voice for this language is not available on this device.')
                : _t('Voice playback is available in English and Hindi.');
        _setUnavailable(message);
        return;
      }

      _activePlayer = this;
      await _tts.setLanguage(_voiceLocale!);
      await _tts.setSpeechRate(0.46);
      await _tts.setVolume(0.9);
      if (!mounted || operation != _operation) return;
      await _tts.speak(widget.script);
      if (mounted &&
          operation == _operation &&
          _status == _PlaybackStatus.loading) {
        setState(() => _status = _PlaybackStatus.speaking);
      }
    } catch (error) {
      if (mounted && operation == _operation) {
        _setUnavailable('${_t('Voice playback failed')}: $error');
      }
    }
  }

  void _onTtsError(dynamic error) {
    if (mounted && identical(_activePlayer, this)) {
      _setUnavailable('${_t('Voice playback failed')}: $error');
      _activePlayer = null;
    }
  }

  void _setUnavailable(String message) {
    if (!mounted) return;
    setState(() {
      _status = _PlaybackStatus.unavailable;
      _errorMessage = message;
    });
  }

  Future<void> _stop() async {
    ++_operation;
    Object? failure;
    try {
      await _tts.stop();
    } catch (error) {
      failure = error;
    }
    if (identical(_activePlayer, this)) _activePlayer = null;
    if (!mounted) return;
    setState(() {
      if (failure == null) {
        _status = _PlaybackStatus.ready;
      } else {
        _status = _PlaybackStatus.unavailable;
        _errorMessage = '${_t('Voice playback failed')}: $failure';
      }
    });
  }

  Future<void> _stopEngine() async {
    try {
      await _tts.stop();
    } catch (error) {
      debugPrint('Unable to stop speech playback: $error');
    }
  }

  Future<void> _pause() async {
    try {
      await _tts.pause();
      if (mounted) setState(() => _status = _PlaybackStatus.paused);
    } catch (error) {
      _setUnavailable('${_t('Voice playback failed')}: $error');
    }
  }

  String get _statusText => switch (_status) {
        _PlaybackStatus.ready => _t('Ready to play'),
        _PlaybackStatus.loading => _t('Preparing voice…'),
        _PlaybackStatus.speaking => _t('Speaking'),
        _PlaybackStatus.paused => _t('Paused'),
        _PlaybackStatus.unavailable => _errorMessage ??
            _t('Voice playback is unavailable. Read the response instead.'),
      };

  @override
  Widget build(BuildContext context) {
    final isSpeaking = _status == _PlaybackStatus.speaking;
    return Semantics(
      container: true,
      label: _t('Voice assistant player'),
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _t('Listen to response'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(_statusText,
                  style: Theme.of(context).textTheme.bodySmall),
            ),
            if (_status == _PlaybackStatus.loading)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(),
              ),
            Wrap(
              spacing: 4,
              children: [
                if (isSpeaking)
                  IconButton(
                    tooltip: _t('Pause'),
                    onPressed: _pause,
                    icon: const Icon(Icons.pause_rounded),
                  )
                else
                  IconButton(
                    tooltip: _status == _PlaybackStatus.paused
                        ? _t('Resume')
                        : _t('Play'),
                    onPressed: _status == _PlaybackStatus.loading
                        ? null
                        : () => unawaited(_speak(
                              resumePaused:
                                  _status == _PlaybackStatus.paused,
                            )),
                    icon: Icon(
                      _status == _PlaybackStatus.paused
                          ? Icons.play_arrow_rounded
                          : Icons.play_circle_outline_rounded,
                    ),
                  ),
                IconButton(
                  tooltip: _t('Stop'),
                  onPressed: _status == _PlaybackStatus.ready
                      ? null
                      : () => unawaited(_stop()),
                  icon: const Icon(Icons.stop_circle_outlined),
                ),
                IconButton(
                  tooltip: _t('Replay'),
                  onPressed: _status == _PlaybackStatus.loading
                      ? null
                      : () => unawaited(_speak()),
                  icon: const Icon(Icons.replay_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    ++_operation;
    if (identical(_activePlayer, this)) {
      _activePlayer = null;
      unawaited(_stopEngine());
    }
    super.dispose();
  }
}
