import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';

/// 夏莱 (SCHALE) 碧蓝档案标志性斜切几何与战术 HUD 组件库
class SchaleTokens {
  SchaleTokens._();

  static const double skew = -0.17; // ~10° 标志性平行四边形倾角
  static const Color electricCyan = Color(0xFF00C2FF);
  static const Color ssrPink = Color(0xFFFF6FAE);
  static const Color ssrViolet = Color(0xFF9C7BFF);
  static const Color ssrSoft = Color(0xFFFFEEF7);
  static const Color srGold = Color(0xFFFFB82E);
  static const Color srSoft = Color(0xFFFFF8E1);
  static const Color rBlue = Color(0xFF289BFF);
  static const Color rSoft = Color(0xFFE7F5FF);
}

/// 检查用户是否已经从手机本地相册设置了有效立绘
bool hasValidCustomImage(String? path) {
  if (kIsWeb || path == null || path.isEmpty) return false;
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

/// 统一渲染用户本地相册立绘，未上传时展示精致的夏莱光环战术蓝图背景
class SchaleArtwork extends StatelessWidget {
  final String? customFilePath;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? placeholder;

  const SchaleArtwork({
    super.key,
    this.customFilePath,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.topCenter,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = placeholder ?? const SchaleHaloBackdrop();
    if (hasValidCustomImage(customFilePath)) {
      return Image.file(
        File(customFilePath!),
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return fallback;
  }
}

/// 未上传自定义立绘时的默认夏莱光环战术天穹背景（零外部图片依赖，120Hz 锐利矢量）
class SchaleHaloBackdrop extends StatelessWidget {
  final bool pinkGlow;
  const SchaleHaloBackdrop({super.key, this.pinkGlow = false});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SchaleHaloPainter(pinkGlow: pinkGlow),
      size: Size.infinite,
    );
  }
}

class _SchaleHaloPainter extends CustomPainter {
  final bool pinkGlow;
  const _SchaleHaloPainter({required this.pinkGlow});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgGrad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: pinkGlow
          ? const [Color(0xFFFFEEF8), Color(0xFFEAF3FF), Color(0xFFD6EEFF)]
          : const [Color(0xFFD4EEFF), Color(0xFFEBF7FF), Color(0xFFFFFFFF)],
    );
    canvas.drawRect(rect, Paint()..shader = bgGrad.createShader(rect));

    // Subtle diagonal Schale rays
    final rayPaint = Paint()
      ..color = (pinkGlow ? SchaleTokens.ssrPink : BaColors.brandPrimary)
          .withValues(alpha: 0.065)
      ..style = PaintingStyle.fill;
    final ray1 = Path()
      ..moveTo(size.width * 0.56, 0)
      ..lineTo(size.width * 0.94, 0)
      ..lineTo(size.width * 0.62, size.height)
      ..lineTo(size.width * 0.24, size.height)
      ..close();
    canvas.drawPath(ray1, rayPaint);

    // Tactical grid
    final gridPaint = Paint()
      ..color = BaColors.brandPrimary.withValues(alpha: 0.06)
      ..strokeWidth = 0.8;
    const step = 26.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Iconic Schale concentric geometric halo emblem
    final center = Offset(size.width * 0.72, size.height * 0.42);
    final r = math.min(size.width, size.height) * 0.34;
    final haloColor = pinkGlow ? SchaleTokens.ssrPink : BaColors.brandPrimary;

    canvas.drawCircle(
      center,
      r * 1.12,
      Paint()
        ..color = haloColor.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      center,
      r * 0.82,
      Paint()
        ..color = haloColor.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(
      center,
      r * 0.54,
      Paint()
        ..color = SchaleTokens.electricCyan.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 4-point tactical crosshair ticks
    final tickPaint = Paint()
      ..color = haloColor.withValues(alpha: 0.36)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      final p1 = Offset(center.dx + math.cos(a) * r * 0.66,
          center.dy + math.sin(a) * r * 0.66);
      final p2 = Offset(center.dx + math.cos(a) * r * 1.0,
          center.dy + math.sin(a) * r * 1.0);
      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SchaleHaloPainter oldDelegate) =>
      oldDelegate.pinkGlow != pinkGlow;
}

/// 平行四边形斜切容器：外框按 ~10° 倾斜，内部文字自动反向扶正保持锐利可读
class SchaleSkewBox extends StatelessWidget {
  final Widget child;
  final Color color;
  final Color? borderColor;
  final double borderWidth;
  final double radius;
  final double skew;
  final EdgeInsetsGeometry padding;
  final List<BoxShadow>? shadows;
  final Gradient? gradient;

  const SchaleSkewBox({
    super.key,
    required this.child,
    this.color = BaColors.bgSurface,
    this.borderColor,
    this.borderWidth = 1.4,
    this.radius = 9,
    this.skew = SchaleTokens.skew,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.shadows,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.skewX(skew),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? color : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(radius),
          border: borderColor != null
              ? Border.all(color: borderColor!, width: borderWidth)
              : null,
          boxShadow: shadows,
        ),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(-skew),
          child: child,
        ),
      ),
    );
  }
}

/// 碧蓝档案风斜切 3D 战术按钮（带回弹、底唇厚度与可选箭头）
class SchaleSkewButton extends StatelessWidget {
  final String label;
  final String? subLabel;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color fillColor;
  final Color depthColor;
  final Color textColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final bool showChevrons;
  final bool expand;

  const SchaleSkewButton({
    super.key,
    required this.label,
    this.subLabel,
    this.icon,
    this.onPressed,
    this.fillColor = BaColors.brandPrimary,
    this.depthColor = BaColors.brandPrimaryDepth,
    this.textColor = Colors.white,
    this.borderColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.showChevrons = false,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final bg = disabled ? BaColors.borderSubtle : fillColor;
    final depth = disabled ? BaColors.borderSky : depthColor;
    final fg = disabled ? BaColors.inkTertiary : textColor;

    final inner = Transform(
      alignment: Alignment.center,
      transform: Matrix4.skewX(SchaleTokens.skew),
      child: Container(
        width: expand ? double.infinity : null,
        padding: const EdgeInsets.only(bottom: 3.2),
        decoration: BoxDecoration(
          color: depth,
          borderRadius: BorderRadius.circular(11),
          boxShadow: disabled
              ? null
              : [
                  BoxShadow(
                    color: bg.withValues(alpha: 0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
        ),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1.2)
                : null,
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-SchaleTokens.skew),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: expand
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: fg,
                          letterSpacing: 0.2,
                        ),
                      ),
                      if (subLabel != null)
                        Text(
                          subLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: fg.withValues(alpha: 0.88),
                          ),
                        ),
                    ],
                  ),
                ),
                if (showChevrons) ...[
                  const SizedBox(width: 6),
                  Text(
                    '»',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: fg.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return BaSpringTap(
      onTap: disabled
          ? null
          : () {
              BaHaptics.button();
              onPressed?.call();
            },
      scaleTo: 0.96,
      child: inner,
    );
  }
}

/// 碧蓝档案斜切徽章（如 SSR ★★★ / SECTOR 01 / SCHALE LIVE）
class SchaleSkewBadge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final Color? border;
  final IconData? icon;
  final double fontSize;

  const SchaleSkewBadge({
    super.key,
    required this.text,
    this.bg = BaColors.brandPrimary,
    this.fg = Colors.white,
    this.border,
    this.icon,
    this.fontSize = 10.5,
  });

  @override
  Widget build(BuildContext context) {
    return SchaleSkewBox(
      color: bg,
      borderColor: border,
      borderWidth: 1.1,
      radius: 6,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              color: fg,
              letterSpacing: 0.4,
              fontFeatures: BaColors.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

/// 标志性夏莱斜向警报/装饰条纹带
class SchaleHazardStripe extends StatelessWidget {
  final double height;
  final Color color;
  final double opacity;

  const SchaleHazardStripe({
    super.key,
    this.height = 5,
    this.color = BaColors.brandAccent,
    this.opacity = 0.25,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _HazardStripePainter(color: color.withValues(alpha: opacity)),
      ),
    );
  }
}

class _HazardStripePainter extends CustomPainter {
  final Color color;
  const _HazardStripePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    const step = 14.0;
    const stripeW = 5.5;
    for (double x = -size.height * 2; x < size.width + size.height * 2; x += step) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + size.height * 1.1, 0)
        ..lineTo(x + size.height * 1.1 + stripeW, 0)
        ..lineTo(x + stripeW, size.height)
        ..close();
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HazardStripePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 夏莱风章节标题栏（斜切色块 + 大写英文遥测副标 + 右侧计数）
class SchaleTechHeader extends StatelessWidget {
  final String code;
  final String title;
  final String? trailing;

  const SchaleTechHeader({
    super.key,
    required this.code,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SchaleSkewBadge(
          text: code,
          bg: BaColors.inkPrimary,
          fg: SchaleTokens.electricCyan,
          fontSize: 10,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Text(
            trailing!,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: BaColors.brandPrimary,
              fontFeatures: BaColors.tabular,
            ),
          ),
        ],
      ],
    );
  }
}

/// 标志性青辉石（学习钻石）计数胶囊
class SchalePyroxenePill extends StatelessWidget {
  final int amount;
  final VoidCallback? onTap;
  final bool compact;

  const SchalePyroxenePill({
    super.key,
    required this.amount,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final pill = SchaleSkewBox(
      color: BaColors.bgSurface,
      borderColor: BaColors.borderSky,
      borderWidth: 1.4,
      radius: 9,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      shadows: [
        BoxShadow(
          color: BaColors.brandPrimary.withValues(alpha: 0.1),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 16 : 18,
            height: compact ? 16 : 18,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [SchaleTokens.electricCyan, BaColors.brandPrimary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Icon(
              Icons.diamond_rounded,
              size: compact ? 11 : 12.5,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$amount',
            style: TextStyle(
              fontSize: compact ? 12.5 : 13.5,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
              fontFeatures: BaColors.tabular,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 4),
            const Text(
              '青辉石',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: BaColors.brandPrimary,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return pill;
    return BaSpringTap(
      onTap: () {
        BaHaptics.selection();
        onTap!();
      },
      scaleTo: 0.94,
      child: pill,
    );
  }
}

/// 微妙的夏莱战术网格背景
class SchaleGridOverlay extends StatelessWidget {
  final Color lineColor;
  final double spacing;

  const SchaleGridOverlay({
    super.key,
    this.lineColor = const Color(0x16128AFA),
    this.spacing = 24,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _SchaleGridPainter(lineColor: lineColor, spacing: spacing),
        size: Size.infinite,
      ),
    );
  }
}

class _SchaleGridPainter extends CustomPainter {
  final Color lineColor;
  final double spacing;
  const _SchaleGridPainter({required this.lineColor, required this.spacing});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = lineColor
      ..strokeWidth = 0.8;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _SchaleGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.spacing != spacing;
}
