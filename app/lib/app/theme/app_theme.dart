import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 猿视频全局语义扩展配色（通过 `Theme.of(context).extension<AppSemanticColors>()` 读取）。
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.cardBorder,
    required this.subtleText,
    required this.mutedSurface,
    required this.pillBackground,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.success,
    required this.warning,
    required this.badgeBackground,
  });

  /// 卡片微边框颜色。
  final Color cardBorder;

  /// 次级辅助文本颜色。
  final Color subtleText;

  /// 轻量容器底色。
  final Color mutedSurface;

  /// 胶囊标签背景色。
  final Color pillBackground;

  /// 骨架屏底色。
  final Color skeletonBase;

  /// 骨架屏流光高光色。
  final Color skeletonHighlight;

  /// 成功状态色。
  final Color success;

  /// 提示警告色。
  final Color warning;

  /// 封面角标半透明底色。
  final Color badgeBackground;

  /// 浅色主题默认语义色板。
  static const light = AppSemanticColors(
    cardBorder: Color(0xFFE6EAF2),
    subtleText: Color(0xFF5D667B),
    mutedSurface: Color(0xFFEDF1F8),
    pillBackground: Color(0xFFEAEFFA),
    skeletonBase: Color(0xFFE7ECF5),
    skeletonHighlight: Color(0xFFF5F8FD),
    success: Color(0xFF1F9D68),
    warning: Color(0xFFD97706),
    badgeBackground: Color(0xCC161A26),
  );

  /// 深色主题默认语义色板。
  static const dark = AppSemanticColors(
    cardBorder: Color(0xFF262B3A),
    subtleText: Color(0xFF97A1B7),
    mutedSurface: Color(0xFF1E222E),
    pillBackground: Color(0xFF232942),
    skeletonBase: Color(0xFF1E222E),
    skeletonHighlight: Color(0xFF2B3142),
    success: Color(0xFF34D399),
    warning: Color(0xFFF59E0B),
    badgeBackground: Color(0xCC0C0E14),
  );

  @override
  AppSemanticColors copyWith({
    Color? cardBorder,
    Color? subtleText,
    Color? mutedSurface,
    Color? pillBackground,
    Color? skeletonBase,
    Color? skeletonHighlight,
    Color? success,
    Color? warning,
    Color? badgeBackground,
  }) {
    return AppSemanticColors(
      cardBorder: cardBorder ?? this.cardBorder,
      subtleText: subtleText ?? this.subtleText,
      mutedSurface: mutedSurface ?? this.mutedSurface,
      pillBackground: pillBackground ?? this.pillBackground,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      badgeBackground: badgeBackground ?? this.badgeBackground,
    );
  }

  @override
  AppSemanticColors lerp(covariant ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
      subtleText: Color.lerp(subtleText, other.subtleText, t) ?? subtleText,
      mutedSurface: Color.lerp(mutedSurface, other.mutedSurface, t) ?? mutedSurface,
      pillBackground: Color.lerp(pillBackground, other.pillBackground, t) ?? pillBackground,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t) ?? skeletonBase,
      skeletonHighlight:
          Color.lerp(skeletonHighlight, other.skeletonHighlight, t) ?? skeletonHighlight,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      badgeBackground:
          Color.lerp(badgeBackground, other.badgeBackground, t) ?? badgeBackground,
    );
  }
}

/// 便捷上下文读取主题语义色板扩展。
extension AppThemeContextX on BuildContext {
  /// 读取语义配色，兜底根据当前亮度选择浅色或深色色板。
  AppSemanticColors get appColors {
    final ext = Theme.of(this).extension<AppSemanticColors>();
    if (ext != null) return ext;
    final isDark = Theme.of(this).brightness == Brightness.dark;
    return isDark ? AppSemanticColors.dark : AppSemanticColors.light;
  }
}

/// 猿视频 Material 3 主题体系（传承旧版 #3F51B5 靛蓝科技基因并演化为主色 #4F5BD5）。
abstract final class AppTheme {
  /// 继承自旧版的经典基础靛蓝参考色。
  static const Color legacyIndigo = Color(0xFF3F51B5);

  /// 新一代主品牌靛蓝科技色。
  static const Color primaryIndigo = Color(0xFF4F5BD5);

  /// 辅助强调天青蓝。
  static const Color accentCobalt = Color(0xFF3B82F6);

  /// 浅色主题页面冷灰底色。
  static const Color lightBackground = Color(0xFFF4F6FA);

  /// 浅色主题纯白卡片底色。
  static const Color lightCard = Color(0xFFFFFFFF);

  /// 深色主题夜色底色。
  static const Color darkBackground = Color(0xFF0F1117);

  /// 深色主题卡片底色。
  static const Color darkCard = Color(0xFF181B24);

  /// 影院播放器纯黑背景常量。
  static const Color cinemaBlack = Color(0xFF000000);

  /// 影院控件半透明浮层底色。
  static const Color cinemaOverlay = Color(0xCC11131B);

  /// 影院视频遮罩渐变起止色。
  static const Color cinemaScrim = Color(0xB8000000);

  /// 获取浅色主题配置。
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryIndigo,
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFE3E7FF),
      onPrimaryContainer: Color(0xFF18226E),
      secondary: Color(0xFF535D7E),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFE7ECF8),
      onSecondaryContainer: Color(0xFF1A223A),
      tertiary: accentCobalt,
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFDBEAFE),
      onTertiaryContainer: Color(0xFF102A56),
      error: Color(0xFFDC2626),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF7F1D1D),
      surface: lightBackground,
      onSurface: Color(0xFF161A26),
      surfaceContainerLowest: lightCard,
      surfaceContainerLow: Color(0xFFF8FAFD),
      surfaceContainer: Color(0xFFEEF2F8),
      surfaceContainerHigh: Color(0xFFE6ECF6),
      surfaceContainerHighest: Color(0xFFDCE4F2),
      onSurfaceVariant: Color(0xFF5A6378),
      outline: Color(0xFFD0D7E5),
      outlineVariant: Color(0xFFE6EAF2),
      shadow: Color(0x140F172A),
      scrim: Color(0x660F172A),
      inverseSurface: Color(0xFF1E222E),
      onInverseSurface: Color(0xFFF2F4F8),
      inversePrimary: Color(0xFFBAC3FF),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      semanticColors: AppSemanticColors.light,
      scaffoldBackground: lightBackground,
      cardBackground: lightCard,
      dividerColor: const Color(0xFFE6EAF2),
      overlayStyle: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: lightCard,
      ),
    );
  }

  /// 获取深色主题配置。
  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF7D89FF),
      onPrimary: Color(0xFF0E1338),
      primaryContainer: Color(0xFF28327A),
      onPrimaryContainer: Color(0xFFE2E6FF),
      secondary: Color(0xFFA7B2D4),
      onSecondary: Color(0xFF161C31),
      secondaryContainer: Color(0xFF23283B),
      onSecondaryContainer: Color(0xFFDDE3F6),
      tertiary: Color(0xFF60A5FA),
      onTertiary: Color(0xFF0A1D3D),
      tertiaryContainer: Color(0xFF1B3664),
      onTertiaryContainer: Color(0xFFDBEAFE),
      error: Color(0xFFF87171),
      onError: Color(0xFF3F0D0D),
      errorContainer: Color(0xFF5C1919),
      onErrorContainer: Color(0xFFFEE2E2),
      surface: darkBackground,
      onSurface: Color(0xFFF1F4FA),
      surfaceContainerLowest: Color(0xFF0A0C10),
      surfaceContainerLow: Color(0xFF141720),
      surfaceContainer: darkCard,
      surfaceContainerHigh: Color(0xFF202431),
      surfaceContainerHighest: Color(0xFF292E3E),
      onSurfaceVariant: Color(0xFF97A1B7),
      outline: Color(0xFF343B4E),
      outlineVariant: Color(0xFF242936),
      shadow: Color(0x4D000000),
      scrim: Color(0x99000000),
      inverseSurface: Color(0xFFF1F4FA),
      onInverseSurface: Color(0xFF161A26),
      inversePrimary: primaryIndigo,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      semanticColors: AppSemanticColors.dark,
      scaffoldBackground: darkBackground,
      cardBackground: darkCard,
      dividerColor: const Color(0xFF242936),
      overlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: darkCard,
      ),
    );
  }

  /// 构建沉浸式影院纯黑主题（供全屏播放器界面按需包裹）。
  static ThemeData cinemaDark() {
    final base = dark();
    return base.copyWith(
      scaffoldBackgroundColor: cinemaBlack,
      canvasColor: cinemaBlack,
      colorScheme: base.colorScheme.copyWith(
        surface: cinemaBlack,
        surfaceContainerLowest: cinemaBlack,
      ),
    );
  }

  /// 将 ThemeMode 枚举转换为中文名称。
  static String themeModeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => '跟随系统',
      ThemeMode.light => '浅色模式',
      ThemeMode.dark => '深色模式',
    };
  }

  /// 在 跟随系统 -> 浅色 -> 深色 之间循环切换主题模式。
  static ThemeMode nextThemeMode(ThemeMode current) {
    return switch (current) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required AppSemanticColors semanticColors,
    required Color scaffoldBackground,
    required Color cardBackground,
    required Color dividerColor,
    required SystemUiOverlayStyle overlayStyle,
  }) {
    final borderSide = BorderSide(color: semanticColors.cardBorder, width: 1);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      dividerColor: dividerColor,
      extensions: [semanticColors],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: borderSide,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: borderSide,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: dividerColor,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: colorScheme.primary, size: 23);
          }
          return IconThemeData(color: semanticColors.subtleText, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: colorScheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            );
          }
          return TextStyle(
            color: semanticColors.subtleText,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardBackground,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.14),
        selectedIconTheme: IconThemeData(color: colorScheme.primary, size: 24),
        unselectedIconTheme: IconThemeData(color: semanticColors.subtleText, size: 22),
        selectedLabelTextStyle: TextStyle(
          color: colorScheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: semanticColors.subtleText,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: colorScheme.primary,
        unselectedLabelColor: semanticColors.subtleText,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: semanticColors.mutedSurface,
        selectedColor: colorScheme.primary.withValues(alpha: 0.15),
        side: BorderSide(color: semanticColors.cardBorder, width: 0.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: semanticColors.mutedSurface,
        hintStyle: TextStyle(color: semanticColors.subtleText, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semanticColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semanticColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          side: BorderSide(color: semanticColors.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(color: colorScheme.onInverseSurface, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
