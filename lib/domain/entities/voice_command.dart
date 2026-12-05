import 'detected_context.dart';

/// Supported intents recognized by the ContextOS Voice Control Layer.
enum VoiceCommandIntent {
  activateTravelMode,
  enableFocusMode,
  enableCollegeMode,
  optimizeBattery,
  showRecommendations,
  resetToAdaptive,
  unknown,
}

/// Parsed voice command with human-readable confirmation feedback.
class ParsedVoiceCommand {
  const ParsedVoiceCommand({
    required this.intent,
    required this.rawTranscript,
    required this.feedbackMessage,
    this.targetMode,
  });

  final VoiceCommandIntent intent;
  final String rawTranscript;
  final String feedbackMessage;
  final CompositeContextMode? targetMode;

  bool get isRecognized => intent != VoiceCommandIntent.unknown;
}

/// Deterministic natural-language command parser for speech-to-text transcripts.
class VoiceCommandParser {
  const VoiceCommandParser._();

  static const List<String> sampleCommands = [
    'Activate Travel Mode',
    'Enable Focus Mode',
    'Optimize Battery',
    'Show Recommendations',
    'Activate College Mode',
  ];

  static ParsedVoiceCommand parse(String transcript) {
    final normalized = transcript.trim().toLowerCase();
    if (normalized.isEmpty) {
      return const ParsedVoiceCommand(
        intent: VoiceCommandIntent.unknown,
        rawTranscript: '',
        feedbackMessage: 'No speech detected. Try saying "Activate Travel Mode".',
      );
    }

    if (normalized.contains('travel')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.activateTravelMode,
        rawTranscript: transcript,
        targetMode: CompositeContextMode.travel,
        feedbackMessage: 'Activated Travel Mode with balanced GPS & batched sync.',
      );
    }

    if (normalized.contains('college') ||
        normalized.contains('student') ||
        normalized.contains('campus')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.enableCollegeMode,
        rawTranscript: transcript,
        targetMode: CompositeContextMode.collegeMode,
        feedbackMessage:
            'Activated College Mode: notifications silenced and Focus enabled.',
      );
    }

    if (normalized.contains('focus') || normalized.contains('study')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.enableFocusMode,
        rawTranscript: transcript,
        targetMode: CompositeContextMode.quietFocus,
        feedbackMessage:
            'Enabled Focus Mode: distractions reduced and CPU throttled.',
      );
    }

    if (normalized.contains('battery') ||
        normalized.contains('optimize') ||
        normalized.contains('power') ||
        normalized.contains('save')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.optimizeBattery,
        rawTranscript: transcript,
        targetMode: CompositeContextMode.lowBatterySaver,
        feedbackMessage:
            'Battery optimization enabled: brightness dimmed & sync throttled.',
      );
    }

    if (normalized.contains('recommend') ||
        normalized.contains('suggestion') ||
        normalized.contains('advice')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.showRecommendations,
        rawTranscript: transcript,
        feedbackMessage: 'Opening AI Recommendation Panel.',
      );
    }

    if (normalized.contains('auto') ||
        normalized.contains('normal') ||
        normalized.contains('reset')) {
      return ParsedVoiceCommand(
        intent: VoiceCommandIntent.resetToAdaptive,
        rawTranscript: transcript,
        feedbackMessage: 'Returned to autonomous context adaptation.',
      );
    }

    return ParsedVoiceCommand(
      intent: VoiceCommandIntent.unknown,
      rawTranscript: transcript,
      feedbackMessage:
          'Unrecognized command "$transcript". Try "Activate Travel Mode", "Enable Focus Mode", "Optimize Battery", or "Show Recommendations".',
    );
  }
}
