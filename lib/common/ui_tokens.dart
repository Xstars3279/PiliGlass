import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flex_seed_scheme/flex_seed_scheme.dart' show FlexSchemeVariant;
import 'package:material_ui/material_ui.dart';

/// The one set of values the redesign draws with: colors, spacing, corners
/// and type. A page takes its values from here, never a number of its own.
///
/// Three rules decide what is not written down:
/// 1. the content is loud, the shell quiet: neutral surfaces, the color is
///    the covers' and the avatars';
/// 2. the accent marks only what is selected, the main action, progress and
///    switches, and links;
/// 3. glass only for the shell floating over the content; what carries text
///    to read is solid, and the content never glass.

/// Spacing: 4, 8, 12, 16, 24, 32 and nothing else.
abstract final class UiSpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;

  /// left and right of a page
  static const double page = s16;

  /// inside a card or a group
  static const double card = s16;

  /// between the columns, and the rows, of the video grid
  static const double gridColumn = s8;
  static const double gridRow = s16;

  /// between an icon and its text
  static const double iconText = s12;

  /// between the elements of one group
  static const double inGroup = s8;

  /// between one section and the next
  static const double section = s24;

  /// the dock: its height, and its gap to the bottom's safe area
  static double get dock => UiGlass.dockHeight;
  static const double dockGap = s8;

  /// the room under a list on a page with the dock, so its last row
  /// scrolls clear of it: the dock, its gap and the safe area, and 24
  static double underDock(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).bottom + dockGap + dock + s24;
}

/// Corners. An inner corner is the outer one less the space between them,
/// and never under [small]: see [nested].
abstract final class UiRadius {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 28;
  static const double alert = 34;

  /// badges, the labels on a cover, the selected block in a menu
  static const double small = sm;

  /// covers, posters, thumbnails, the sub-replies, a quoted card
  static const double medium = 12;

  /// groups, menus, dialogs, the top of a sheet
  static const double large = xl;

  // buttons, capsules, the bars, search and input fields are fully round:
  // a StadiumBorder, half their height

  static double nested(double outer, double gap) =>
      outer - gap < small ? small : outer - gap;
}

/// Type: unified scale inspired by iOS / prism_ui Dynamic Type with zero
/// extra letter spacing and crisp line heights. Respects user font weight.
abstract final class UiType {
  static FontWeight _w(FontWeight weight) {
    final user = Pref.appFontWeight;
    return user == FontWeight.normal ? weight : user;
  }

  static TextStyle _style(double size, double line, FontWeight weight) =>
      TextStyle(
        fontSize: size,
        height: line / size,
        fontWeight: _w(weight),
        letterSpacing: 0,
      );

  /// the title of a top level page
  static TextStyle get largeTitle => _style(24, 30, FontWeight.w600);

  /// a bar's title, a section's, a video's on its page, a name
  static TextStyle get title => _style(17, 22, FontWeight.w600);

  /// a row's title, a comment
  static TextStyle get body => _style(15.5, 22, FontWeight.w400);

  /// a card's title
  static TextStyle get bodyStrong => _style(15.5, 22, FontWeight.w500);

  /// an UP's name, views, a description, a time
  static TextStyle get caption => _style(13, 18, FontWeight.w400);

  /// badges, the figures on a cover, the dock's labels
  static TextStyle get label => _style(11, 14, FontWeight.w500);

  /// prism_ui grouped settings typography
  static TextStyle get settingHeader => _style(15, 20, FontWeight.w600);
  static TextStyle get settingTitle => _style(16, 22, FontWeight.w400);
  static TextStyle get settingSubtitle => _style(13.5, 18.5, FontWeight.w400);
  static TextStyle get settingValue => _style(14, 19, FontWeight.w400);

  /// the weight a card's title takes, at the size it has
  static FontWeight get cardTitleWeight => _w(FontWeight.w500);
}

/// Colors: the accent of the scheme as it is, its surfaces neutral grays.
abstract final class UiColor {
  /// [scheme] with the surfaces, the text on them and the outlines of a
  /// near-gray scheme from the same seed: a light gray page with white
  /// blocks on it, a near black one with blocks a little lighter.
  ///
  /// As the scheme itself changes, the pages not redesigned turn gray and
  /// white too.
  static ColorScheme neutralize(ColorScheme scheme) {
    final dark = scheme.brightness.isDark;
    final n = scheme.primary.asColorSchemeSeed(
      FlexSchemeVariant.neutral,
      scheme.brightness,
    );
    final secondaryBg = Color.alphaBlend(
      scheme.primary.withValues(alpha: dark ? 0.24 : 0.13),
      dark ? const Color(0xFF1A1B21) : Colors.white,
    );
    return scheme.copyWith(
      // FlClash-inspired clean cool-gray canvas with pure white cards
      surface: dark ? const Color(0xFF0E0F13) : const Color(0xFFF2F3F7),
      surfaceContainerLowest: dark ? const Color(0xFF090A0D) : Colors.white,
      surfaceContainerLow: dark ? const Color(0xFF1A1B21) : Colors.white,
      surfaceContainer: dark
          ? const Color(0xFF202229)
          : const Color(0xFFF6F7FA),
      surfaceContainerHigh: dark
          ? const Color(0xFF282B34)
          : const Color(0xFFECEEF3),
      surfaceContainerHighest: dark
          ? const Color(0xFF323642)
          : const Color(0xFFE3E6ED),
      surfaceDim: n.surfaceDim,
      surfaceBright: dark ? const Color(0xFF2C2F3A) : Colors.white,
      secondaryContainer: secondaryBg,
      onSecondaryContainer: dark
          ? Color.lerp(scheme.primary, scheme.onPrimaryContainer, 0.35)!
          : scheme.primary,
      onSurface: n.onSurface,
      onSurfaceVariant: n.onSurfaceVariant,
      outline: n.outline,
      outlineVariant: dark
          ? const Color(0xFF2E313C)
          : const Color(0xFFDCDFE6),
      inverseSurface: n.inverseSurface,
      onInverseSurface: n.onInverseSurface,
      // no accent mixed into a raised surface
      surfaceTint: Colors.transparent,
    );
  }
}

/// 透明效果 in 设置 › PiliGlass 特性: how much of the content shows
/// through what floats over it. 无 by default: floating, but solid.
///
/// 增强 is the redesign's look until now, the level that used to be called
/// 极致. 极致 is the liquid glass of v0.1.4: the shell a clear lens, and the
/// panels bend what is behind them as well.
enum DockSizeLevel {
  compact('紧凑 (54dp)', 54),
  medium('适中 (59dp)', 59),
  standard('标准 (64dp)', 64);

  const DockSizeLevel(this.label, this.height);
  final String label;
  final double height;
}

enum UiGlassLevel {
  none('无'),
  standard('标准'),
  enhanced('增强'),
  extreme('极致');

  const UiGlassLevel(this.label);

  final String label;
}

/// What floats over the content, in two kinds:
/// - the shell (G1): the dock, the rail, the home tabs, the round buttons;
/// - a panel (G2): the comments, menus, sheets, dialogs, input bars, which
///   carry text to read and so are always all but solid.
///
/// Both are white blocks with a shadow, an outline instead in the dark,
/// where a shadow does not show. The player's controls (G3) keep their dark
/// gradient at every level, and the content is solid at every level.
abstract final class UiGlass {
  static const String key = 'glassLevel';
  static const String extremeShellAlphaKey = 'glassExtremeShellAlpha';
  static const String extremeShellBlurKey = 'glassExtremeShellBlur';
  static const String extremeRefractionScaleKey = 'glassExtremeRefractionScale';
  static const String extremeRoundBtnFollowsShellKey =
      'glassExtremeRoundBtnShell';
  static const String extremeMenuClearKey = 'glassExtremeMenuClear';
  static const String extremeMenuRefractionKey = 'glassExtremeMenuRefraction';
  static const String extremeSheetClearKey = 'glassExtremeSheetClear';
  static const String extremeSheetRefractionKey = 'glassExtremeSheetRefraction';

  static const double extremeShellAlphaDefault = 0.30;
  static const double extremeShellBlurDefault = 3.0;
  static const double extremeRefractionScaleDefault = 1.0;

  /// Increments whenever an extreme-glass parameter changes so mounted
  /// persistent shell widgets rebuild live without restarting.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// read once, like the other features: a restart applies a change.
  /// 增强, the redesign's look until now, is where it starts.
  static final UiGlassLevel level =
      UiGlassLevel.values[(GStorage.setting.get(
                key,
                defaultValue: UiGlassLevel.enhanced.index,
              )
              as int)
          .clamp(0, UiGlassLevel.values.length - 1)];

  static double extremeShellAlpha =
      (GStorage.setting.get(
                extremeShellAlphaKey,
                defaultValue: extremeShellAlphaDefault,
              )
              as num)
          .toDouble()
          .clamp(0.0, 0.60);

  static double extremeShellBlur =
      (GStorage.setting.get(
                extremeShellBlurKey,
                defaultValue: extremeShellBlurDefault,
              )
              as num)
          .toDouble()
          .clamp(0.0, 6.0);

  static double extremeRefractionScale =
      (GStorage.setting.get(
                extremeRefractionScaleKey,
                defaultValue: extremeRefractionScaleDefault,
              )
              as num)
          .toDouble()
          .clamp(0.0, 2.0);

  static bool extremeRoundBtnFollowsShell =
      GStorage.setting.get(
        extremeRoundBtnFollowsShellKey,
        defaultValue: true,
      )
          as bool;

  static bool extremeMenuClear =
      GStorage.setting.get(extremeMenuClearKey, defaultValue: false) as bool;

  static bool extremeMenuRefraction =
      GStorage.setting.get(extremeMenuRefractionKey, defaultValue: true)
          as bool;

  static bool extremeSheetClear =
      GStorage.setting.get(extremeSheetClearKey, defaultValue: false) as bool;

  static bool extremeSheetRefraction =
      GStorage.setting.get(extremeSheetRefractionKey, defaultValue: true)
          as bool;

  static const String dockSizeKey = SettingBoxKey.dockSize;
  static int _dockSizeIndex =
      (GStorage.setting.get(dockSizeKey, defaultValue: 1) as int).clamp(0, 2);

  static DockSizeLevel get dockSize => DockSizeLevel.values[_dockSizeIndex];
  static double get dockHeight => dockSize.height;

  static Future<void> setDockSize(DockSizeLevel size) async {
    _dockSizeIndex = size.index;
    revision.value++;
    await GStorage.setting.put(dockSizeKey, size.index);
  }

  static Future<void> setExtremeShellAlpha(double v) async {
    extremeShellAlpha = v.clamp(0.0, 0.60);
    revision.value++;
    await GStorage.setting.put(extremeShellAlphaKey, extremeShellAlpha);
  }

  static Future<void> setExtremeShellBlur(double v) async {
    extremeShellBlur = v.clamp(0.0, 6.0);
    revision.value++;
    await GStorage.setting.put(extremeShellBlurKey, extremeShellBlur);
  }

  static Future<void> setExtremeRefractionScale(double v) async {
    extremeRefractionScale = v.clamp(0.0, 2.0);
    revision.value++;
    await GStorage.setting.put(
      extremeRefractionScaleKey,
      extremeRefractionScale,
    );
  }

  static Future<void> setExtremeRoundBtnFollowsShell(bool v) async {
    extremeRoundBtnFollowsShell = v;
    revision.value++;
    await GStorage.setting.put(extremeRoundBtnFollowsShellKey, v);
  }

  static Future<void> setExtremeMenuClear(bool v) async {
    extremeMenuClear = v;
    revision.value++;
    await GStorage.setting.put(extremeMenuClearKey, v);
  }

  static Future<void> setExtremeMenuRefraction(bool v) async {
    extremeMenuRefraction = v;
    revision.value++;
    await GStorage.setting.put(extremeMenuRefractionKey, v);
  }

  static Future<void> setExtremeSheetClear(bool v) async {
    extremeSheetClear = v;
    revision.value++;
    await GStorage.setting.put(extremeSheetClearKey, v);
  }

  static Future<void> setExtremeSheetRefraction(bool v) async {
    extremeSheetRefraction = v;
    revision.value++;
    await GStorage.setting.put(extremeSheetRefractionKey, v);
  }

  static Future<void> resetExtremeDefaults() async {
    extremeShellAlpha = extremeShellAlphaDefault;
    extremeShellBlur = extremeShellBlurDefault;
    extremeRefractionScale = extremeRefractionScaleDefault;
    extremeRoundBtnFollowsShell = true;
    extremeMenuClear = false;
    extremeMenuRefraction = true;
    extremeSheetClear = false;
    extremeSheetRefraction = true;
    revision.value++;
    await GStorage.setting.put(extremeShellAlphaKey, extremeShellAlpha);
    await GStorage.setting.put(extremeShellBlurKey, extremeShellBlur);
    await GStorage.setting.put(
      extremeRefractionScaleKey,
      extremeRefractionScale,
    );
    await GStorage.setting.put(extremeRoundBtnFollowsShellKey, true);
    await GStorage.setting.put(extremeMenuClearKey, false);
    await GStorage.setting.put(extremeMenuRefractionKey, true);
    await GStorage.setting.put(extremeSheetClearKey, false);
    await GStorage.setting.put(extremeSheetRefractionKey, true);
  }

  /// anything showing through at all
  static bool get clear => level != UiGlassLevel.none;

  /// the shell bending what is behind it, at 增强 and 极致
  static bool get refraction => level.index >= UiGlassLevel.enhanced.index;

  /// the liquid glass of 极致: much clearer, and the panels bend too
  static bool get liquid => level == UiGlassLevel.extreme;

  /// the colors behind the glass made more vivid where it shows them
  static double get saturation => clear ? 1.95 : 1;

  /// The unified alpha value across shell and panel floating surfaces.
  /// none: 1.0 (纯白不透明)
  /// standard: 0.80
  /// enhanced: 0.56 (通透折射玻璃，接近 prism_ui regular 0x8AFDFDFD)
  /// extreme: 0.30 (极致透明液态玻璃)
  static double get alpha => switch (level) {
    UiGlassLevel.none => 1.0,
    UiGlassLevel.standard => 0.80,
    UiGlassLevel.enhanced => 0.56,
    UiGlassLevel.extreme => extremeShellAlpha,
  };

  /// the shell: solid, 80%, 56% or the clear 30% of 极致 (tunable)
  static double get shellAlpha => alpha;
  static double get shellBlur => switch (level) {
    UiGlassLevel.none => 0,
    UiGlassLevel.standard => 4,
    UiGlassLevel.enhanced => 3,
    // v0.1.4 let the lens do the work, not the blur
    UiGlassLevel.extreme => extremeShellBlur,
  };
  static double get shellRefractionScale =>
      liquid ? extremeRefractionScale : 1.0;

  static Color shell(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerLow.withValues(alpha: shellAlpha);

  static Color roundButtonFill(ColorScheme colorScheme) =>
      liquid && extremeRoundBtnFollowsShell
      ? shell(colorScheme)
      : panel(colorScheme);

  /// a panel: solid, 90%, 75%, or the thick glass of 极致
  static double get panelAlpha => switch (level) {
    UiGlassLevel.none => 1.0,
    UiGlassLevel.standard => 0.90,
    UiGlassLevel.enhanced => 0.75,
    UiGlassLevel.extreme => 0.66,
  };
  static double get panelBlur => switch (level) {
    UiGlassLevel.none => 0,
    UiGlassLevel.standard => 4,
    UiGlassLevel.enhanced => 4,
    // v0.1.4's GlassBox
    UiGlassLevel.extreme => 16,
  };
  static Color panel(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerLow.withValues(alpha: panelAlpha);

  static double get sheetAlpha =>
      liquid && extremeSheetClear ? extremeShellAlpha : panelAlpha;
  static double get sheetBlur =>
      liquid && extremeSheetClear ? extremeShellBlur : panelBlur;
  static Color sheetPanel(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerLow.withValues(alpha: sheetAlpha);

  static double get dialogAlpha => switch (level) {
    UiGlassLevel.none => 1.0,
    UiGlassLevel.standard => 0.88,
    UiGlassLevel.enhanced => 0.76,
    UiGlassLevel.extreme => 0.58,
  };
  static Color dialog(ColorScheme colorScheme) => colorScheme.brightness.isDark
      ? panel(colorScheme)
      : Colors.white.withValues(alpha: dialogAlpha);

  /// A menu floats over the content and is read at a glance, so it takes
  /// more of what is behind it as the glass gets deeper: solid at 无, nearly
  /// solid at 标准, and clearly liquid at 极致.
  static double get menuAlpha => switch (level) {
    UiGlassLevel.none => 1.0,
    UiGlassLevel.standard => 0.90,
    UiGlassLevel.enhanced => 0.78,
    UiGlassLevel.extreme => extremeMenuClear ? extremeShellAlpha : 0.54,
  };
  static double get menuBlur =>
      liquid && extremeMenuClear ? extremeShellBlur : panelBlur;
  static Color menu(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerLow.withValues(alpha: menuAlpha);

  static bool get menuRefraction => liquid && extremeMenuRefraction;
  static double get menuRefractionHeight =>
      menuRefraction ? 16 * extremeRefractionScale : 0;
  static double get menuRefractionAmount =>
      menuRefraction ? 18 * extremeRefractionScale : 0;

  /// The pill behind the selected tab, in the bottom bar and the top tabs.
  /// At 极致 it lets 30% of the content behind it through, so the moving
  /// indicator reads as a tinted lens rather than a solid chip.
  static double get selectedAlpha => liquid ? 0.70 : 1.0;
  static Color selected(ColorScheme colorScheme) =>
      colorScheme.secondaryContainer.withValues(alpha: selectedAlpha);

  /// The pill behind the selected item in the bottom dock only.
  static Color dockSelected(ColorScheme colorScheme) {
    if (!clear) return colorScheme.secondaryContainer;
    if (liquid) {
      return colorScheme.brightness.isDark
          ? Colors.white.withValues(alpha: 0.16)
          : Colors.black.withValues(alpha: 0.10);
    }
    return colorScheme.primary.withValues(
      alpha: colorScheme.brightness.isDark ? 0.22 : 0.13,
    );
  }

  /// a panel bending what is behind it, at 极致 only, as v0.1.4's GlassBox
  /// did
  static double get panelRefractionHeight =>
      liquid && extremeSheetRefraction ? 16 * extremeRefractionScale : 0;
  static double get panelRefractionAmount =>
      liquid && extremeSheetRefraction ? 18 * extremeRefractionScale : 0;

  /// the lit rim of a panel, back with the thick glass of 极致
  static double get panelRim => liquid ? 0.75 : 0;

  /// a bar floating over content, as the comment sheet's: the dock's clear
  /// glass at 极致 (v0.1.4's input bar), the panel's tint elsewhere
  static Color input(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerHigh.withValues(alpha: inputAlpha);
  static double get inputAlpha => switch (level) {
    UiGlassLevel.none => 1.0,
    UiGlassLevel.standard => 0.90,
    UiGlassLevel.enhanced => 0.75,
    UiGlassLevel.extreme => 0.40,
  };

  static const shellShadow = BoxShadow(
    color: Color(0x14000000),
    offset: Offset(0, 2),
    blurRadius: 8,
  );
  static const panelShadow = BoxShadow(
    color: Color(0x1F000000),
    offset: Offset(0, 8),
    blurRadius: 24,
  );

  /// [shadow] in the light, none in the dark
  static BoxShadow? shadowIn(ColorScheme colorScheme, BoxShadow shadow) =>
      colorScheme.brightness.isDark ? null : shadow;

  /// a subtle light-gray rim in the light and outlineVariant in the dark
  static Color? edge(ColorScheme colorScheme) => colorScheme.brightness.isDark
      ? colorScheme.outlineVariant
      : colorScheme.outlineVariant.withValues(alpha: 0.75);

  /// the glass outline as a side, for a shape
  static BorderSide side(ColorScheme colorScheme) => switch (edge(
    colorScheme,
  )) {
    final color? => BorderSide(
      color: color,
      width: colorScheme.brightness.isDark ? 1.0 : 0.8,
    ),
    null => BorderSide.none,
  };

  /// the lit rim of glass, at 增强 and 极致, where the shell is glass
  static double get rim => refraction ? 0.75 : 0;
}
