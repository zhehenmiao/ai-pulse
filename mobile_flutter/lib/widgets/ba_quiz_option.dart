import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/api_models.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';

enum BaOptionState { idle, selected, correct, wrong, dimmed }

class BaQuizOptionCard extends StatefulWidget {
  final QuizOption option;
  final BaOptionState state;
  final bool disabled;
  final VoidCallback onSelect;

  const BaQuizOptionCard({
    super.key,
    required this.option,
    required this.state,
    required this.disabled,
    required this.onSelect,
  });

  @override
  State<BaQuizOptionCard> createState() => _BaQuizOptionCardState();
}

class _BaQuizOptionCardState extends State<BaQuizOptionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fxCtrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _fxCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didUpdateWidget(covariant BaQuizOptionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state &&
        (widget.state == BaOptionState.wrong || widget.state == BaOptionState.correct)) {
      _fxCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (bg, border, badgeBg, badgeFg, textColor) = switch (widget.state) {
      BaOptionState.selected => (
          BaColors.brandSoft,
          BaColors.brandPrimary,
          BaColors.brandPrimary,
          BaColors.inkInverse,
          BaColors.inkPrimary,
        ),
      BaOptionState.correct => (
          BaColors.correctSoft,
          BaColors.correct,
          BaColors.correct,
          BaColors.inkInverse,
          BaColors.inkPrimary,
        ),
      BaOptionState.wrong => (
          BaColors.wrongSoft,
          BaColors.wrong,
          BaColors.wrong,
          BaColors.inkInverse,
          BaColors.inkPrimary,
        ),
      BaOptionState.dimmed => (
          BaColors.bgSurface,
          BaColors.borderSubtle,
          BaColors.bgSubtle,
          BaColors.inkTertiary,
          BaColors.inkTertiary,
        ),
      BaOptionState.idle => (
          BaColors.bgSurface,
          BaColors.borderSky,
          BaColors.bgSubtle,
          BaColors.inkPrimary,
          BaColors.inkPrimary,
        ),
    };

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _fxCtrl,
        builder: (_, child) {
          double dx = 0;
          double scale = _pressed ? (BaHaptics.reducedMotion ? 0.99 : 0.975) : 1.0;
          if (!BaHaptics.reducedMotion) {
            if (widget.state == BaOptionState.wrong && _fxCtrl.isAnimating) {
              dx = math.sin(_fxCtrl.value * math.pi * 4) * 7 * (1 - _fxCtrl.value);
            } else if (widget.state == BaOptionState.correct && _fxCtrl.isAnimating) {
              scale = 1.0 + math.sin(_fxCtrl.value * math.pi) * 0.025;
            }
          }
          return Transform.translate(
            offset: Offset(dx, 0),
            child: AnimatedScale(
              scale: scale,
              duration: const Duration(milliseconds: 100),
              child: child,
            ),
          );
        },
        child: GestureDetector(
        onTapDown: widget.disabled ? null : (_) => setState(() => _pressed = true),
        onTapUp: widget.disabled
            ? null
            : (_) {
                setState(() => _pressed = false);
                BaHaptics.button();
                widget.onSelect();
              },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(15),
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: border,
              width: widget.state == BaOptionState.idle || widget.state == BaOptionState.dimmed
                  ? 1.5
                  : 2.0,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: widget.state == BaOptionState.correct
                    ? Icon(Icons.check_rounded, size: 17, color: badgeFg)
                    : widget.state == BaOptionState.wrong
                        ? Icon(Icons.close_rounded, size: 17, color: badgeFg)
                        : Text(
                            widget.option.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: badgeFg,
                            ),
                          ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: BaRichText(
                  text: widget.option.text,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
