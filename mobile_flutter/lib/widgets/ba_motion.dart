import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';

/// 统一的碧蓝档案清透卡片外壳：
/// 外层负责柔和蓝调投影，内层 ClipRRect 裁切带底色头部，foregroundDecoration 顶层绘制不断角的均匀天空蓝圆角边框！
class BaCardShell extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final EdgeInsetsGeometry? padding;
  final bool elevated;

  const BaCardShell({
    super.key,
    required this.child,
    this.radius = 22,
    this.backgroundColor = BaColors.bgSurface,
    this.borderColor = BaColors.borderSky,
    this.borderWidth = 1.5,
    this.padding,
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final innerRadius = math.max(0.0, radius - borderWidth * 0.5);
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: elevated ? BaColors.cardShadow : null,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(innerRadius),
        child: padding != null ? Padding(padding: padding!, child: child) : child,
      ),
    );
  }
}

/// 兼容简写：弹性按压容器（内部委托给 BaSpringTap，120Hz 顺滑回弹）
class BaPressable extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final bool haptic;

  const BaPressable({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.97,
    this.haptic = false,
  });

  @override
  Widget build(BuildContext context) {
    return BaSpringTap(
      onTap: onTap,
      scaleTo: scaleDown,
      haptic: haptic,
      child: child,
    );
  }
}

/// 碧蓝档案 · 通用弹性按压容器（配合 RepaintBoundary，保障真机 120fps）
class BaSpringTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleTo;
  final bool haptic;

  const BaSpringTap({
    super.key,
    required this.child,
    required this.onTap,
    this.scaleTo = 0.97,
    this.haptic = true,
  });

  @override
  State<BaSpringTap> createState() => _BaSpringTapState();
}

class _BaSpringTapState extends State<BaSpringTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _down = false);
              if (widget.haptic) BaHaptics.button();
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? (BaHaptics.reducedMotion ? 0.99 : widget.scaleTo) : 1.0,
        duration: BaHaptics.reducedMotion
            ? const Duration(milliseconds: 50)
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// 统一平滑页面转场路由（轻柔水平滑入 + 淡入，支持 iOS/Android 顺滑返回）
PageRouteBuilder<T> baPageRoute<T>(Widget page) {
  final reduced = BaHaptics.reducedMotion;
  return PageRouteBuilder<T>(
    transitionDuration: Duration(milliseconds: reduced ? 90 : 260),
    reverseTransitionDuration: Duration(milliseconds: reduced ? 80 : 210),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, anim, __, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      if (reduced) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.07, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 碧蓝档案 · 动态切面玻璃天空背景（60/120fps CustomPainter + RepaintBoundary，支持静态省电切换）
class BaFacetedSkyBackground extends StatefulWidget {
  final Widget child;
  final bool animated;
  const BaFacetedSkyBackground({
    super.key,
    required this.child,
    this.animated = true,
  });

  @override
  State<BaFacetedSkyBackground> createState() => _BaFacetedSkyBackgroundState();
}

class _BaFacetedSkyBackgroundState extends State<BaFacetedSkyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    if (widget.animated && !BaHaptics.reducedMotion) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant BaFacetedSkyBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldRun = widget.animated && !BaHaptics.reducedMotion;
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: BaColors.bgCanvas)),
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => CustomPaint(
                painter: _SkyFacetPainter(_ctrl.value),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _SkyFacetPainter extends CustomPainter {
  final double t;
  _SkyFacetPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final wave = math.sin(t * math.pi);

    final p1 = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.68, 0)
      ..lineTo(size.width * 0.22 + wave * 18, size.height * 0.24 + wave * 10)
      ..lineTo(0, size.height * 0.19)
      ..close();
    canvas.drawPath(
      p1,
      Paint()..color = BaColors.borderSky.withValues(alpha: 0.26),
    );

    final p2 = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width * 0.56 - wave * 14, 0)
      ..lineTo(size.width * 0.78, size.height * 0.22 - wave * 8)
      ..lineTo(size.width, size.height * 0.14)
      ..close();
    canvas.drawPath(
      p2,
      Paint()..color = Colors.white.withValues(alpha: 0.68),
    );

    final linePaint = Paint()
      ..color = BaColors.borderSky.withValues(alpha: 0.35)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, size.height * 0.16 + wave * 6),
      Offset(size.width * 0.42, 0),
      linePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.62, 0),
      Offset(size.width, size.height * 0.18 - wave * 6),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(_SkyFacetPainter oldDelegate) => oldDelegate.t != t;
}

/// 碧蓝档案 · 双层同心圆角立体按压按钮（零外溢直线，圆角 100% 贴合）
enum BaButtonVariant { primary, momo, success, secondary }

class BaTactileButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final BaButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool compact;

  const BaTactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BaButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.compact = false,
  });

  @override
  State<BaTactileButton> createState() => _BaTactileButtonState();
}

class _BaTactileButtonState extends State<BaTactileButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.loading;

    final (bg, depth, fg, isSecondary) = switch (widget.variant) {
      BaButtonVariant.primary => (
          BaColors.brandPrimary,
          BaColors.brandPrimaryDepth,
          BaColors.inkInverse,
          false,
        ),
      BaButtonVariant.momo => (
          BaColors.momoPink,
          BaColors.momoPinkDepth,
          BaColors.inkInverse,
          false,
        ),
      BaButtonVariant.success => (
          BaColors.correct,
          BaColors.correctDepth,
          BaColors.inkInverse,
          false,
        ),
      BaButtonVariant.secondary => (
          BaColors.bgSurface,
          BaColors.borderSky,
          BaColors.inkPrimary,
          true,
        ),
    };

    final outerRadius = widget.compact ? 14.0 : 16.0;
    const lipMax = 3.5;
    final lipNow = _pressed ? 1.0 : lipMax;
    final topGap = lipMax - lipNow;

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              BaHaptics.button();
              widget.onPressed?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? (BaHaptics.reducedMotion ? 0.99 : 0.975) : 1.0,
        duration: BaHaptics.reducedMotion
            ? const Duration(milliseconds: 50)
            : const Duration(milliseconds: 95),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: disabled ? 0.45 : 1.0,
          duration: const Duration(milliseconds: 150),
          // Outer lip shell keeps exact total height steady (no vertical layout jump)
          child: Padding(
            padding: EdgeInsets.only(top: topGap),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 85),
              padding: EdgeInsets.only(bottom: lipNow),
              decoration: BoxDecoration(
                color: depth,
                borderRadius: BorderRadius.circular(outerRadius),
              ),
              child: Container(
                constraints: BoxConstraints(minHeight: widget.compact ? 42 : 48),
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 14 : 20,
                  vertical: widget.compact ? 9 : 12,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(outerRadius - 1),
                  border: isSecondary
                      ? Border.all(color: BaColors.borderSky, width: 1.5)
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.loading)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.3, color: fg),
                      )
                    else ...[
                      if (widget.icon != null) ...[
                        Icon(widget.icon, size: widget.compact ? 16 : 18, color: fg),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: Text(
                          widget.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: widget.compact ? 13.5 : 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.25,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 等宽数字滚动计数器（防水平抖动）
class BaCountUpText extends StatelessWidget {
  final int value;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final Duration duration;

  const BaCountUpText({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, val, __) => Text(
        '$prefix$val$suffix',
        style: style.copyWith(fontFeatures: BaColors.tabular),
      ),
    );
  }
}

/// 平滑隐式动画进度条（零生硬跳变）
class BaAnimatedProgressBar extends StatelessWidget {
  final double progress;
  final double height;
  final Color fillColor;
  final Color trackColor;

  const BaAnimatedProgressBar({
    super.key,
    required this.progress,
    this.height = 7,
    this.fillColor = BaColors.brandPrimary,
    this.trackColor = BaColors.bgCanvas,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        color: trackColor,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: clamped),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (_, val, __) => FractionallySizedBox(
            widthFactor: val,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(height / 2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 通关多色物理礼花粒子画布（RepaintBoundary + CustomPainter）
class BaCelebrationParticles extends StatefulWidget {
  const BaCelebrationParticles({super.key});

  @override
  State<BaCelebrationParticles> createState() => _BaCelebrationParticlesState();
}

class _BaCelebrationParticlesState extends State<BaCelebrationParticles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => CustomPaint(
            size: const Size(220, 110),
            painter: _CelebrationPainter(Curves.easeOutCubic.transform(_ctrl.value)),
          ),
        ),
      ),
    );
  }
}

class _CelebrationPainter extends CustomPainter {
  final double t;
  _CelebrationPainter(this.t);

  static const _specs = [
    (-86.0, -42.0, BaColors.brandPrimary, 7.0),
    (88.0, -44.0, BaColors.momoPink, 7.5),
    (-56.0, -72.0, BaColors.sparkYellow, 6.5),
    (58.0, -68.0, BaColors.brandAccent, 6.5),
    (-100.0, 6.0, BaColors.sparkYellow, 5.5),
    (98.0, 10.0, BaColors.brandAccent, 5.5),
    (-24.0, -82.0, BaColors.momoPink, 6.0),
    (28.0, -78.0, BaColors.brandPrimary, 6.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.65);
    final opacity = t < 0.2
        ? (t / 0.2)
        : t > 0.75
            ? ((1 - t) / 0.25).clamp(0.0, 1.0)
            : 1.0;

    for (final (dx, dy, col, r) in _specs) {
      final pos = Offset(center.dx + dx * t, center.dy + dy * t + 18 * t * t);
      canvas.drawCircle(
        pos,
        r * (1 - 0.35 * t),
        Paint()..color = col.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter oldDelegate) => oldDelegate.t != t;
}

/// 横向滚动条右侧轻柔渐隐遮罩（纯渐变层零 saveLayer，保障真机 120fps）
class BaHorizontalFade extends StatelessWidget {
  final Widget child;
  final Color fadeColor;
  final double fadeWidth;

  const BaHorizontalFade({
    super.key,
    required this.child,
    this.fadeColor = BaColors.bgCanvas,
    this.fadeWidth = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: fadeWidth,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    fadeColor.withValues(alpha: 0),
                    fadeColor,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 渲染行内 **加粗**、*斜体* 和 `代码` 的纯净富文本组件
class BaRichText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Color? codeBg;
  final Color? codeFg;

  const BaRichText({
    super.key,
    required this.text,
    required this.style,
    this.codeBg,
    this.codeFg,
  });

  @override
  Widget build(BuildContext context) {
    final regex = RegExp(r'(\*\*.*?\*\*|\*[^*\n]+\*|`[^`]+`)');
    final spans = <InlineSpan>[];
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: style.copyWith(
            fontWeight: FontWeight.w800,
            color: style.color == BaColors.inkInverse
                ? BaColors.inkInverse
                : BaColors.inkPrimary,
          ),
        ));
      } else if (token.startsWith('*') && token.endsWith('*') && token.length > 2) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: style.copyWith(
            fontStyle: FontStyle.italic,
            fontSize: (style.fontSize ?? 14) - 1,
            color: style.color == BaColors.inkInverse
                ? BaColors.inkInverse.withValues(alpha: 0.85)
                : BaColors.inkTertiary,
          ),
        ));
      } else if (token.startsWith('`') && token.endsWith('`') && token.length > 2) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: codeBg ?? BaColors.brandSoft,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              token.substring(1, token.length - 1),
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: (style.fontSize ?? 14) - 1.5,
                fontWeight: FontWeight.w700,
                color: codeFg ?? BaColors.brandPrimary,
              ),
            ),
          ),
        ));
      }
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return Text.rich(TextSpan(style: style, children: spans));
  }
}

/// 赛道图标映射
IconData baTrackIcon(String name) => switch (name) {
      'cpu' => Icons.memory_rounded,
      'layers' => Icons.layers_rounded,
      'zap' => Icons.bolt_rounded,
      'terminal' => Icons.terminal_rounded,
      'database' => Icons.storage_rounded,
      'bot' => Icons.smart_toy_rounded,
      'network' => Icons.hub_rounded,
      'shield' => Icons.verified_user_rounded,
      _ => Icons.auto_awesome_rounded,
    };
