import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/api_models.dart';
import '../providers/glossary_guide_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';

/// 真双面 3D 透视翻转名词闪卡（正面人话+类比，背面面试答法，支持直达图解精讲页）
class BaGlossaryFlashcard extends StatefulWidget {
  final GlossaryTerm term;
  final TermRichGuide? guide;
  final VoidCallback onToggleMaster;
  final VoidCallback onAskInterviewer;
  final VoidCallback? onOpenDetail;

  const BaGlossaryFlashcard({
    super.key,
    required this.term,
    this.guide,
    required this.onToggleMaster,
    required this.onAskInterviewer,
    this.onOpenDetail,
  });

  @override
  State<BaGlossaryFlashcard> createState() => _BaGlossaryFlashcardState();
}

class _BaGlossaryFlashcardState extends State<BaGlossaryFlashcard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipCtrl;
  late final Animation<double> _flipAnim;
  bool _isFront = true;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    );
    _flipAnim = CurvedAnimation(parent: _flipCtrl, curve: Curves.easeInOutBack);
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    BaHaptics.paging();
    _flipCtrl.duration = BaHaptics.reducedMotion
        ? const Duration(milliseconds: 180)
        : const Duration(milliseconds: 440);
    if (_isFront) {
      _flipCtrl.forward();
    } else {
      _flipCtrl.reverse();
    }
    _isFront = !_isFront;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTap: _toggleFlip,
        child: AnimatedBuilder(
        animation: _flipAnim,
        builder: (context, _) {
          final angle = _flipAnim.value * math.pi;
          final showBack = angle > math.pi / 2;
          final lift = -math.sin(_flipAnim.value.clamp(0.0, 1.0) * math.pi) * 8;

          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..translateByDouble(0.0, lift, 0.0, 1.0)
              ..rotateY(angle),
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _buildCardShell(isBack: true),
                  )
                : _buildCardShell(isBack: false),
          );
        },
      ),
      ),
    );
  }

  Widget _buildCardShell({required bool isBack}) {
    final t = widget.term;
    final g = widget.guide;
    final isMust = t.hotLevel == '必考';
    final hasDemo = g?.hasInteractiveDemo ?? false;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isBack ? BaColors.bgElevated : BaColors.bgSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isBack ? BaColors.brandPrimary : BaColors.borderSky,
          width: 1.5,
        ),
        boxShadow: BaColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pill(
                text: t.category,
                bg: BaColors.bgSubtle,
                border: BaColors.borderSubtle,
                fg: BaColors.inkSecondary,
              ),
              const SizedBox(width: 6),
              _Pill(
                text: t.hotLevel,
                bg: isMust ? BaColors.sparkYellowSoft : BaColors.brandSoft,
                border: isMust ? BaColors.sparkYellowBorder : BaColors.borderSky,
                fg: isMust ? BaColors.sparkYellowInk : BaColors.brandPrimary,
              ),
              if (hasDemo) ...[
                const SizedBox(width: 6),
                const _Pill(
                  icon: Icons.touch_app_rounded,
                  text: '交互动画',
                  bg: BaColors.brandSoft,
                  border: BaColors.borderSky,
                  fg: BaColors.brandPrimary,
                ),
              ],
              const Spacer(),
              GestureDetector(
                onTap: () {
                  BaHaptics.selection();
                  widget.onToggleMaster();
                },
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        transitionBuilder: (child, anim) =>
                            ScaleTransition(scale: anim, child: child),
                        child: Icon(
                          t.mastered
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          key: ValueKey(t.mastered),
                          size: 19,
                          color: t.mastered ? BaColors.correct : BaColors.borderStrong,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        t.mastered ? '已掌握' : '标记掌握',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: t.mastered ? BaColors.correct : BaColors.inkTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.term,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            t.chineseName,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: BaColors.brandAccent,
            ),
          ),
          const SizedBox(height: 12),
          if (!isBack) ...[
            BaRichText(
              text: g?.plainOneLiner ?? t.oneLiner,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.6,
                color: BaColors.inkPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (g != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: BaColors.sparkYellowSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BaColors.sparkYellowBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        size: 14.5, color: BaColors.sparkYellowInk),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '生活类比：${g.analogyTitle}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: BaColors.sparkYellowInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: BaColors.borderSubtle)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.flip_rounded,
                      size: 15, color: BaColors.brandAccent),
                  const SizedBox(width: 5),
                  const Expanded(
                    child: Text(
                      '轻点 3D 翻卡看面试答法',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: BaColors.inkTertiary,
                      ),
                    ),
                  ),
                  if (widget.onOpenDetail != null)
                    BaSpringTap(
                      scaleTo: 0.94,
                      onTap: widget.onOpenDetail,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: BaColors.brandPrimary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hasDemo ? '交互图解' : '图解精讲',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(Icons.arrow_forward_rounded,
                                size: 13, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: BaColors.brandSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.borderSky),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '30 秒面试标准答法',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: BaColors.brandPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  BaRichText(
                    text: t.interviewPitch,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: BaColors.sparkYellowSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.sparkYellowBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 14, color: BaColors.sparkYellowInk),
                      SizedBox(width: 5),
                      Text(
                        '面试官常挖追问 / 避坑',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: BaColors.sparkYellowInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  BaRichText(
                    text: t.interviewTrap,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                BaSpringTap(
                  scaleTo: 0.95,
                  onTap: widget.onAskInterviewer,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: BaColors.momoPinkSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: BaColors.momoPinkBorder),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.forum_rounded,
                          size: 13.5,
                          color: BaColors.momoPinkDepth,
                        ),
                        SizedBox(width: 5),
                        Text(
                          '模拟追问',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: BaColors.momoPinkDepth,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.onOpenDetail != null)
                  BaSpringTap(
                    scaleTo: 0.95,
                    onTap: widget.onOpenDetail,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: BaColors.brandSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: BaColors.borderSky),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_stories_rounded,
                            size: 13.5,
                            color: BaColors.brandPrimary,
                          ),
                          SizedBox(width: 5),
                          Text(
                            '完整图解',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: BaColors.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                const Text(
                  '点卡片翻回',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: BaColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color bg;
  final Color border;
  final Color fg;

  const _Pill({
    this.icon,
    required this.text,
    required this.bg,
    required this.border,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg),
          ),
        ],
      ),
    );
  }
}
