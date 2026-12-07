import 'package:flutter/material.dart';
import '../models/api_models.dart';
import '../theme/ba_tokens.dart';
import 'ba_motion.dart';

class BaLessonCardView extends StatelessWidget {
  final LessonCardModel card;
  const BaLessonCardView({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    final isTakeaway = card.type == 'takeaway';
    final badgeIcon = switch (card.type) {
      'comparison' => Icons.balance_rounded,
      'code_prompt' => Icons.code_rounded,
      'takeaway' => Icons.check_circle_rounded,
      _ => Icons.lightbulb_rounded,
    };

    return BaCardShell(
      radius: 24,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isTakeaway ? BaColors.sparkYellowSoft : BaColors.brandSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isTakeaway ? BaColors.sparkYellowBorder : BaColors.borderSky,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        badgeIcon,
                        size: 14,
                        color: isTakeaway ? BaColors.sparkYellowInk : BaColors.brandPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        card.badge,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isTakeaway ? BaColors.sparkYellowInk : BaColors.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  card.title,
                  style: const TextStyle(
                    fontSize: 21,
                    height: 1.4,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                BaRichText(
                  text: card.body,
                  style: const TextStyle(
                    fontSize: 15.5,
                    height: 1.65,
                    color: BaColors.inkSecondary,
                  ),
                ),
                if (card.highlight != null) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BaColors.bgSubtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.tips_and_updates_rounded,
                              size: 16, color: BaColors.brandAccent),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: BaRichText(
                            text: card.highlight!,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.6,
                              fontWeight: FontWeight.w700,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (card.leftTitle != null && card.rightTitle != null) ...[
                  const SizedBox(height: 18),
                  _CompareBox(
                    title: card.leftTitle!,
                    body: card.leftText ?? '',
                    highlighted: false,
                  ),
                  const SizedBox(height: 10),
                  _CompareBox(
                    title: card.rightTitle!,
                    body: card.rightText ?? '',
                    highlighted: true,
                  ),
                ],
                if (card.codeContent != null) ...[
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: BaColors.bgCode,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF31446B)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _dot(BaColors.momoPink),
                            const SizedBox(width: 6),
                            _dot(BaColors.sparkYellow),
                            const SizedBox(width: 6),
                            _dot(BaColors.brandAccent),
                            const Spacer(),
                            Text(
                              card.codeLabel ?? 'Code',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: BaColors.borderSky,
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: Color(0x339FD8FF), height: 18),
                        Text(
                          card.codeContent!,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            height: 1.65,
                            color: BaColors.inkCode,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (card.bullets.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  for (int i = 0; i < card.bullets.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(top: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BaColors.brandSoft,
                            shape: BoxShape.circle,
                            border: Border.all(color: BaColors.borderSky),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: BaColors.brandPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: BaRichText(
                            text: card.bullets[i],
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.6,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}

class _CompareBox extends StatelessWidget {
  final String title;
  final String body;
  final bool highlighted;

  const _CompareBox({
    required this.title,
    required this.body,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted ? BaColors.brandSoft : BaColors.bgSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted ? BaColors.borderSky : BaColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: highlighted ? BaColors.brandPrimary : BaColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 5),
          BaRichText(
            text: body,
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              color: BaColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
