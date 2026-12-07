import 'package:flutter/material.dart';

/// 碧蓝档案 · 配色模板 (Blue Archive Palette)
/// 规则：高明度 · 低对比 · 大留白 · 一个主蓝管全局 · 粉黄只点缀
class BaColors {
  BaColors._();

  // 背景与面板
  static const Color bgCanvas = Color(0xFFEAF6FF); // 雾白蓝 · 切面玻璃天空底
  static const Color bgSurface = Color(0xFFFFFFFF); // 纯白 · 面板与卡片主体
  static const Color bgSubtle = Color(0xFFF4FAFF); // 极浅雾蓝 · 次级容器
  static const Color bgElevated = Color(0xFFF9FDFF); // 高亮玻璃白
  static const Color bgCode = Color(0xFF1E2A45); // 藏青深蓝代码块底

  // 描边与分隔带
  static const Color borderSky = Color(0xFF9FD8FF); // 天空蓝 · 边框带
  static const Color borderSubtle = Color(0xFFD4ECFF); // 轻雾蓝分隔线
  static const Color borderStrong = Color(0xFF7CC6FF); // 强调描边

  // 文字（拒绝纯黑，藏青压阵）
  static const Color inkPrimary = Color(0xFF2B3B5E);
  static const Color inkSecondary = Color(0xFF5B6E94);
  static const Color inkTertiary = Color(0xFF889AB8);
  static const Color inkInverse = Color(0xFFFFFFFF);
  static const Color inkCode = Color(0xFFEAF6FF);

  // 主蓝与亮蓝
  static const Color brandPrimary = Color(0xFF128AFA); // 全场唯一高饱和主蓝
  static const Color brandPrimaryDepth = Color(0xFF0B6FD1);
  static const Color brandAccent = Color(0xFF4FB3FF); // 亮蓝图标与次级强调
  static const Color brandSoft = Color(0xFFE3F3FF);

  // MomoTalk 桃桃粉（专供聊天与助教点缀）
  static const Color momoPink = Color(0xFFFF8FAB);
  static const Color momoPinkDepth = Color(0xFFE66C8C);
  static const Color momoPinkSoft = Color(0xFFFFF0F5);
  static const Color momoPinkBorder = Color(0xFFFFC4D4);

  // 活力黄（极少量出现：必考、连胜、追问提醒）
  static const Color sparkYellow = Color(0xFFFFC93F);
  static const Color sparkYellowSoft = Color(0xFFFFF9E5);
  static const Color sparkYellowBorder = Color(0xFFFFE28A);
  static const Color sparkYellowInk = Color(0xFF946200);

  // 语义反馈色
  static const Color correct = Color(0xFF14A673);
  static const Color correctDepth = Color(0xFF0E855B);
  static const Color correctSoft = Color(0xFFEAFAF3);
  static const Color correctBorder = Color(0xFFA3E8CE);

  static const Color wrong = Color(0xFFE54D6D);
  static const Color wrongDepth = Color(0xFFC23554);
  static const Color wrongSoft = Color(0xFFFFF0F3);
  static const Color wrongBorder = Color(0xFFFFC2CE);

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: brandPrimary.withValues(alpha: 0.07),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get floatingShadow => [
        BoxShadow(
          color: inkPrimary.withValues(alpha: 0.16),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];
}

class BaTheme {
  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: BaColors.bgCanvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: BaColors.brandPrimary,
        primary: BaColors.brandPrimary,
        secondary: BaColors.brandAccent,
        surface: BaColors.bgSurface,
        onSurface: BaColors.inkPrimary,
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: BaColors.inkPrimary,
        displayColor: BaColors.inkPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: BaColors.brandPrimary,
        selectionColor: BaColors.borderSky.withValues(alpha: 0.45),
        selectionHandleColor: BaColors.brandPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: BaColors.inkPrimary,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}
