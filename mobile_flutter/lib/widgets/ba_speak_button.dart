import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/tts_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';

/// 通用碧蓝档案风语音朗读按钮（支持加载态、播报脉动态与一键停止）
class BaSpeakButton extends ConsumerWidget {
  final String id;
  final String text;
  final String label;
  final bool compact;
  final Color? accentColor;

  const BaSpeakButton({
    super.key,
    required this.id,
    required this.text,
    this.label = '朗读',
    this.compact = false,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tts = ref.watch(ttsProvider);
    final isMe = tts.activeId == id;
    final isLoading = isMe && tts.loading;
    final isPlaying = isMe && tts.playing;
    final accent = accentColor ?? BaColors.brandPrimary;

    return BaSpringTap(
      scaleTo: 0.94,
      onTap: () {
        BaHaptics.selection();
        ref.read(ttsProvider.notifier).speak(id: id, text: text);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 11,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          color: isPlaying
              ? accent
              : isLoading
                  ? accent.withValues(alpha: 0.14)
                  : BaColors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isMe ? accent : BaColors.borderSky,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent,
                ),
              )
            else
              Icon(
                isPlaying
                    ? Icons.stop_circle_rounded
                    : Icons.volume_up_rounded,
                size: compact ? 14 : 15,
                color: isPlaying ? Colors.white : accent,
              ),
            if (!compact || isPlaying || isLoading) ...[
              const SizedBox(width: 4),
              Text(
                isLoading
                    ? '合成中'
                    : isPlaying
                        ? '停止'
                        : label,
                style: TextStyle(
                  fontSize: compact ? 10.5 : 11.5,
                  fontWeight: FontWeight.w800,
                  color: isPlaying ? Colors.white : accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
