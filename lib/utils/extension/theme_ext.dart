import 'package:PiliPlus/utils/bili_colors.dart';
import 'package:flex_seed_scheme/flex_seed_scheme.dart';
import 'package:material_ui/material_ui.dart'
    show ThemeData, Color, ColorScheme, Brightness, Colors;

extension ThemeDataExt on ThemeData {
  bool get isLight => brightness.isLight;

  bool get isDark => brightness.isDark;
}

extension ColorSchemeExt on ColorScheme {
  Color get vipColor =>
      brightness.isLight ? BiliColors.pinkLight : BiliColors.pinkDark;

  Color get blue =>
      brightness.isLight ? BiliColors.blueLight : BiliColors.blueDark;

  Color get btnColor =>
      brightness.isLight ? BiliColors.pinkLight : const Color(0xFF8F0030);

  Color get freeColor =>
      brightness.isLight ? const Color(0xFFFF7F24) : const Color(0xFFD66011);

  bool get isLight => brightness.isLight;

  bool get isDark => brightness.isDark;
}

extension ColorExtension on Color {
  Color darken([double amount = .5]) {
    assert(amount >= 0 && amount <= 1, 'Amount must be between 0 and 1');
    return Color.lerp(this, Colors.black, amount)!;
  }

  ColorScheme asColorSchemeSeed([
    FlexSchemeVariant variant = .material,
    Brightness brightness = .light,
  ]) => SeedColorScheme.fromSeeds(
    primaryKey: this,
    variant: variant,
    brightness: brightness,
    useExpressiveOnContainerColors: false,
  );
}

extension BrightnessExt on Brightness {
  Brightness get reverse => isLight ? Brightness.dark : Brightness.light;

  bool get isLight => this == Brightness.light;

  bool get isDark => this == Brightness.dark;
}

extension FlexSchemeVariantExt on FlexSchemeVariant {
  String get labelZh => switch (this) {
    .tonalSpot => '色调点（默认）',
    .fidelity => '高保真',
    .monochrome => '单色极简',
    .neutral => '中性灰',
    .vibrant => '鲜明活力',
    .expressive => '表现力',
    .content => '内容取色',
    .rainbow => '彩虹',
    .fruitSalad => '水果沙拉',
    .material => '谷歌 MD3',
    .material3Legacy => '旧版谷歌 MD3',
    .soft => '柔和',
    .vivid => '鲜艳',
    .vividSurfaces => '鲜艳表面',
    .highContrast => '高对比度',
    .ultraContrast => '超高对比度',
    .jolly => '明快活泼',
    .vividBackground => '鲜艳背景',
    .oneHue => '单色相',
    .candyPop => '糖果色彩',
    .chroma => '高彩度',
  };
}
