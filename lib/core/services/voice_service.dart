import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Contract for Voice Assistant capabilities (Speech-to-Text & Text-to-Speech).
abstract class VoiceService {
  Future<bool> initializeStt({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  });

  Future<void> startListening({
    required String localeId,
    required void Function(String text, bool isFinal) onResult,
  });

  Future<void> stopListening();
  Future<void> cancelListening();
  bool get isListening;

  Future<void> speak(
    String text, {
    required String language,
    required double speechRate,
    VoidCallback? onStart,
    VoidCallback? onComplete,
    VoidCallback? onPause,
    void Function(String error)? onError,
  });

  Future<void> pauseSpeaking();
  Future<void> stopSpeaking();
}

/// Device implementation using `speech_to_text` and `flutter_tts`.
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({SpeechToText? stt, FlutterTts? tts})
    : _stt = stt ?? SpeechToText(),
      _tts = tts ?? FlutterTts();

  final SpeechToText _stt;
  final FlutterTts _tts;
  bool _sttAvailable = false;

  @override
  bool get isListening => _stt.isListening;

  @override
  Future<bool> initializeStt({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    try {
      _sttAvailable = await _stt.initialize(
        onStatus: (status) => onStatus?.call(status),
        onError: (err) => onError?.call(err.errorMsg),
      );
      return _sttAvailable;
    } catch (e) {
      onError?.call('Pengenalan suara tidak tersedia: ${e.toString()}');
      return false;
    }
  }

  @override
  Future<void> startListening({
    required String localeId,
    required void Function(String text, bool isFinal) onResult,
  }) async {
    if (!_sttAvailable) {
      throw StateError(
        'Izin mikrofon ditolak atau pengenalan suara tidak tersedia di perangkat ini.',
      );
    }

    await _stt.listen(
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        localeId: localeId,
      ),
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
    );
  }

  @override
  Future<void> stopListening() async {
    if (_stt.isListening) {
      await _stt.stop();
    }
  }

  @override
  Future<void> cancelListening() async {
    if (_stt.isListening) {
      await _stt.cancel();
    }
  }

  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speechRate,
    VoidCallback? onStart,
    VoidCallback? onComplete,
    VoidCallback? onPause,
    void Function(String error)? onError,
  }) async {
    try {
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(speechRate);
      await _tts.setPitch(1.0);

      _tts.setStartHandler(() => onStart?.call());
      _tts.setCompletionHandler(() => onComplete?.call());
      _tts.setCancelHandler(() => onComplete?.call());
      _tts.setPauseHandler(() => onPause?.call());
      _tts.setErrorHandler((msg) => onError?.call(msg.toString()));

      await _tts.speak(text);
    } catch (e) {
      onError?.call('Text-to-Speech gagal: ${e.toString()}');
    }
  }

  @override
  Future<void> pauseSpeaking() async {
    try {
      await _tts.pause();
    } catch (_) {}
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
