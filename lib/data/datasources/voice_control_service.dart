import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Wrapper around `speech_to_text` with safe fallbacks for emulators & tests.
class VoiceControlService {
  VoiceControlService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  bool _available = false;

  bool get isAvailable => _available;
  bool get isListening => _speech.isListening;

  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      _available = await _speech.initialize(
        onStatus: (status) => onStatus?.call(status),
        onError: (err) => onError?.call(err.errorMsg),
      );
    } catch (e) {
      debugPrint('VoiceControlService initialize fallback: $e');
      _available = false;
    }
    return _available;
  }

  Future<bool> startListening({
    required void Function(String words, bool isFinal) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    final ready = await initialize(onStatus: onStatus, onError: onError);
    if (!ready) return false;
    try {
      await _speech.listen(
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
          cancelOnError: true,
          partialResults: true,
        ),
      );
      return true;
    } catch (e) {
      onError?.call(e.toString());
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }
}
