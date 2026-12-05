import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/voice_command.dart';
import '../providers/di_providers.dart';
import '../viewmodels/context_os_viewmodel.dart';

/// Modal bottom sheet for Speech-to-Text voice commands with live mic input,
/// transcript display, quick command chips, and text command fallback.
class VoiceControlSheet extends ConsumerStatefulWidget {
  const VoiceControlSheet({
    super.key,
    required this.onShowRecommendations,
  });

  final VoidCallback onShowRecommendations;

  @override
  ConsumerState<VoiceControlSheet> createState() => _VoiceControlSheetState();
}

class _VoiceControlSheetState extends ConsumerState<VoiceControlSheet> {
  final TextEditingController _textController = TextEditingController();
  bool _isListening = false;
  String _transcript = '';
  String? _statusMessage;
  bool? _lastSuccess;

  @override
  void dispose() {
    ref.read(voiceControlServiceProvider).stopListening();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    final service = ref.read(voiceControlServiceProvider);
    if (_isListening) {
      await service.stopListening();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    setState(() {
      _isListening = true;
      _statusMessage = 'Listening... speak a command';
      _transcript = '';
    });

    final started = await service.startListening(
      onResult: (words, isFinal) async {
        if (!mounted) return;
        setState(() => _transcript = words);
        if (isFinal && words.trim().isNotEmpty) {
          setState(() => _isListening = false);
          await _handleCommand(words);
        }
      },
      onStatus: (status) {
        if (mounted && (status == 'done' || status == 'notListening')) {
          setState(() => _isListening = false);
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _isListening = false;
            _statusMessage = 'Speech unavailable ($err). Tap a command below.';
            _lastSuccess = false;
          });
        }
      },
    );

    if (!started && mounted) {
      setState(() {
        _isListening = false;
        _statusMessage =
            'Microphone speech recognition unavailable on this device. Use quick voice phrases or type a command.';
        _lastSuccess = false;
      });
    }
  }

  Future<void> _handleCommand(String command) async {
    final parsed = await ref
        .read(contextOsViewModelProvider.notifier)
        .executeVoiceCommand(command);
    if (!mounted) return;
    setState(() {
      _transcript = command;
      _statusMessage = parsed.feedbackMessage;
      _lastSuccess = parsed.isRecognized;
    });
    if (parsed.intent == VoiceCommandIntent.showRecommendations) {
      Navigator.of(context).pop();
      widget.onShowRecommendations();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mic_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Voice Control Layer',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Speak or tap a command to control ContextOS hands-free.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            Center(
              child: FilledButton.icon(
                onPressed: _toggleMic,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _isListening ? AppTheme.danger : scheme.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                ),
                icon: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded),
                label: Text(_isListening ? 'Stop Listening' : 'Tap to Speak'),
              ),
            ),
            if (_transcript.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Heard: "$_transcript"',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (_lastSuccess == true
                          ? AppTheme.success
                          : (_lastSuccess == false
                              ? AppTheme.warning
                              : scheme.primary))
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _lastSuccess == true
                        ? AppTheme.success
                        : scheme.onSurface,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Supported Voice Commands',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: VoiceCommandParser.sampleCommands
                  .map(
                    (cmd) => ActionChip(
                      avatar: const Icon(Icons.record_voice_over_rounded, size: 16),
                      label: Text(cmd),
                      onPressed: () => _handleCommand(cmd),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: 'Or type a voice phrase...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        _handleCommand(val);
                        _textController.clear();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () {
                    final text = _textController.text.trim();
                    if (text.isNotEmpty) {
                      _handleCommand(text);
                      _textController.clear();
                    }
                  },
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
