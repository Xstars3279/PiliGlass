import 'package:PiliPlus/common/motion/springs.dart';
import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_box.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/liquid_press.dart';
import 'package:material_ui/material_ui.dart' hide Springs;

/// Shows a dialog route without wrapping the glass surface in an entry
/// `FadeTransition` / `OpacityLayer`, so Impeller renders `LiquidGlass` blur
/// and refraction on frame 0 without a 0.2s–0.4s pop-in delay.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  Color? barrierColor,
  RouteSettings? routeSettings,
  bool? requestFocus,
}) {
  if (!Revamp.enabled) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      useSafeArea: useSafeArea,
      useRootNavigator: useRootNavigator,
      barrierColor: barrierColor,
      routeSettings: routeSettings,
      requestFocus: requestFocus,
      builder: builder,
    );
  }
  final theme = Theme.of(context);
  final effectiveBarrier =
      barrierColor ??
      theme.dialogTheme.barrierColor ??
      Colors.black.withValues(
        alpha: theme.brightness == Brightness.dark ? 0.5 : 0.14,
      );
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      settings: routeSettings,
      requestFocus: requestFocus,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: effectiveBarrier,
      transitionDuration: Springs.alertDuration,
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (routeContext, _, _) {
        final child = Builder(builder: builder);
        return useSafeArea ? SafeArea(child: child) : child;
      },
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (animation.status == AnimationStatus.reverse) {
          return FadeTransition(opacity: animation, child: child);
        }
        return child;
      },
    ),
  );
}

/// Shared `prism_ui`-inspired liquid glass dialog shell:
/// - `34dp` superellipse corners (`UiRadius.alert`)
/// - `LiquidPress` elastic feedback + `GlassBox` blur, rim, and shadow
/// - Critically damped spring entry settle matching `prism_ui`'s `_AlertTransition`
/// - Centered headline title + scrollable content + optional capsule [actions]
class GlassDialogShell extends StatefulWidget {
  const GlassDialogShell({
    super.key,
    this.title,
    required this.content,
    this.actions,
    this.maxWidth = 348,
    this.titlePadding = const EdgeInsets.fromLTRB(24, 21, 24, 10),
    this.contentPadding = const EdgeInsets.fromLTRB(12, 2, 12, 14),
    this.scrollable = true,
  });

  final Widget? title;
  final Widget content;
  final Widget? actions;
  final double maxWidth;
  final EdgeInsetsGeometry titlePadding;
  final EdgeInsetsGeometry contentPadding;
  final bool scrollable;

  @override
  State<GlassDialogShell> createState() => _GlassDialogShellState();
}

class _GlassDialogShellState extends State<GlassDialogShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryCtr = AnimationController(
    vsync: this,
    duration: Springs.alertDuration,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 1.12,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _entryCtr, curve: Springs.alertCurve));

  @override
  void initState() {
    super.initState();
    _entryCtr.forward();
  }

  @override
  void dispose() {
    _entryCtr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final titleStyle = UiType.title.copyWith(color: colorScheme.onSurface);
    final bodyStyle = UiType.settingSubtitle.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    final body = widget.scrollable
        ? SingleChildScrollView(
            padding: widget.contentPadding,
            child: widget.content,
          )
        : Padding(
            padding: widget.contentPadding,
            child: widget.content,
          );

    return AnimatedPadding(
      padding:
          MediaQuery.viewInsetsOf(context) +
          const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      duration: Duration.zero,
      child: MediaQuery.removeViewInsets(
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        context: context,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: 280, maxWidth: widget.maxWidth),
            // Avoid wrapping GlassBox/BackdropFilter in an OpacityLayer
            // (FadeTransition), which on Impeller delays backdrop blur until
            // opacity reaches 1.0.
            child: ScaleTransition(
              scale: _scale,
              child: LiquidPress(
                maxGrowth: 10,
                pullPastEdges: true,
                child: GlassBox(
                  radius: UiRadius.alert,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.title != null)
                          Padding(
                            padding: widget.titlePadding,
                            child: DefaultTextStyle.merge(
                              style: titleStyle,
                              textAlign: TextAlign.center,
                              child: widget.title!,
                            ),
                          ),
                        Flexible(
                          child: DefaultTextStyle.merge(
                            style: bodyStyle,
                            child: body,
                          ),
                        ),
                        ?widget.actions,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS / `prism_ui`-style paired capsule action bar at the bottom of a dialog:
/// secondary/cancel in raised neutral fill, primary/confirm in solid accent
/// (or error color when [destructive] is true).
class GlassDialogActions extends StatelessWidget {
  const GlassDialogActions({
    super.key,
    required this.onConfirm,
    this.onCancel,
    this.cancelLabel = '取消',
    this.confirmLabel = '确定',
    this.destructive = false,
  });

  final VoidCallback onConfirm;
  final VoidCallback? onCancel;
  final String cancelLabel;
  final String confirmLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final cancelBg = colorScheme.surfaceContainerHighest.withValues(
      alpha: colorScheme.brightness == Brightness.dark ? 0.65 : 0.78,
    );
    final confirmBg = destructive ? colorScheme.error : colorScheme.primary;
    final confirmFg = destructive ? colorScheme.onError : colorScheme.onPrimary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        spacing: 8,
        children: [
          if (onCancel != null)
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: cancelBg,
                  foregroundColor: colorScheme.onSurface,
                  elevation: 0,
                  minimumSize: const Size(0, 44),
                  shape: const StadiumBorder(),
                  textStyle: UiType.bodyStrong,
                ),
                onPressed: onCancel,
                child: Text(cancelLabel),
              ),
            ),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: confirmBg,
                foregroundColor: confirmFg,
                elevation: 0,
                minimumSize: const Size(0, 44),
                shape: const StadiumBorder(),
                textStyle: UiType.bodyStrong.copyWith(fontWeight: FontWeight.w600),
              ),
              onPressed: onConfirm,
              child: Text(confirmLabel),
            ),
          ),
        ],
      ),
    );
  }
}

/// Option row pill used inside [SelectDialog], [MultiSelectDialog], and
/// [OrderedMultiSelectDialog].
class GlassDialogOptionTile extends StatelessWidget {
  const GlassDialogOptionTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    this.trailing,
    required this.onTap,
  });

  final Widget title;
  final Widget? subtitle;
  final bool selected;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return InkWell(
      borderRadius: const BorderRadius.all(Radius.circular(UiRadius.md)),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(UiRadius.md)),
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.07)
              : Colors.transparent,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle.merge(
                    style: UiType.settingTitle.copyWith(
                      color: selected
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: UiType.caption.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: trailing,
              ),
          ],
        ),
      ),
    );
  }
}

/// Drop-in liquid glass replacement for [AlertDialog].
class GlassAlertDialog extends StatelessWidget {
  const GlassAlertDialog({
    super.key,
    this.icon,
    this.iconPadding,
    this.iconColor,
    this.title,
    this.titlePadding,
    this.titleTextStyle,
    this.content,
    this.contentPadding,
    this.contentTextStyle,
    this.actions,
    this.actionsPadding,
    this.actionsAlignment,
    this.actionsOverflowDirection,
    this.actionsOverflowButtonSpacing,
    this.buttonPadding,
    this.backgroundColor,
    this.elevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.clipBehavior,
    this.insetPadding,
    this.shape,
    this.alignment,
    this.constraints,
    this.scrollable = false,
  });

  final Widget? icon;
  final EdgeInsetsGeometry? iconPadding;
  final Color? iconColor;
  final Widget? title;
  final EdgeInsetsGeometry? titlePadding;
  final TextStyle? titleTextStyle;
  final Widget? content;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? contentTextStyle;
  final List<Widget>? actions;
  final EdgeInsetsGeometry? actionsPadding;
  final MainAxisAlignment? actionsAlignment;
  final VerticalDirection? actionsOverflowDirection;
  final double? actionsOverflowButtonSpacing;
  final EdgeInsetsGeometry? buttonPadding;
  final Color? backgroundColor;
  final double? elevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final Clip? clipBehavior;
  final EdgeInsets? insetPadding;
  final ShapeBorder? shape;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;
  final bool scrollable;

  static bool _shouldScroll(Widget? content, bool scrollable) {
    if (scrollable) return true;
    if (content == null ||
        content is SingleChildScrollView ||
        content is ScrollView ||
        content is SizedBox ||
        content is ConstrainedBox) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    if (!Revamp.enabled) {
      return AlertDialog(
        icon: icon,
        iconPadding: iconPadding,
        iconColor: iconColor,
        title: title,
        titlePadding: titlePadding,
        titleTextStyle: titleTextStyle,
        content: content,
        contentPadding: contentPadding,
        contentTextStyle: contentTextStyle,
        actions: actions,
        actionsPadding: actionsPadding,
        actionsAlignment: actionsAlignment,
        actionsOverflowDirection: actionsOverflowDirection,
        actionsOverflowButtonSpacing: actionsOverflowButtonSpacing,
        buttonPadding: buttonPadding,
        backgroundColor: backgroundColor,
        elevation: elevation,
        shadowColor: shadowColor,
        surfaceTintColor: surfaceTintColor,
        clipBehavior: clipBehavior,
        insetPadding: insetPadding,
        shape: shape,
        alignment: alignment,
        constraints: constraints,
        scrollable: scrollable,
      );
    }

    final maxW = constraints != null && constraints!.maxWidth.isFinite
        ? constraints!.maxWidth
        : 348.0;
    final hasActions = actions != null && actions!.isNotEmpty;
    final effectivePadding = content == null
        ? const EdgeInsets.only(bottom: 8)
        : (title == null
              ? EdgeInsets.fromLTRB(20, 18, 20, hasActions ? 14 : 18)
              : EdgeInsets.fromLTRB(20, 4, 20, hasActions ? 14 : 18));

    Widget body = content ?? const SizedBox.shrink();
    if (contentTextStyle != null && content != null) {
      body = DefaultTextStyle.merge(style: contentTextStyle!, child: body);
    }

    Widget? titleWidget = title;
    if (titleWidget != null && titleTextStyle != null) {
      titleWidget = DefaultTextStyle.merge(
        style: titleTextStyle!,
        child: titleWidget,
      );
    }

    return GlassDialogShell(
      maxWidth: maxW,
      scrollable: _shouldScroll(content, scrollable),
      title: titleWidget,
      contentPadding: effectivePadding,
      content: body,
      actions: hasActions ? _GlassConvertedActions(actions: actions!) : null,
    );
  }
}

class _GlassConvertedActions extends StatelessWidget {
  const _GlassConvertedActions({required this.actions});

  final List<Widget> actions;

  static const _cancelLabels = {
    '取消',
    '关闭',
    '点错了',
    '暂不',
    '算了',
    '返回',
    '否',
    '取消订阅',
    '下次再说',
    '不再提示',
    '稍后',
  };

  static const _destructiveKeywords = [
    '删除',
    '清空',
    '移除',
    '注销',
    '登出',
    '清除',
    '重置',
    '退回',
  ];

  static String? _labelOf(Widget? w) {
    if (w is Text) return w.data ?? w.textSpan?.toPlainText();
    if (w is Padding) return _labelOf(w.child);
    if (w is Center) return _labelOf(w.child);
    return null;
  }

  static bool _isErrorStyle(Widget w, ColorScheme colorScheme) {
    if (w is ButtonStyleButton) {
      final fg = w.style?.foregroundColor?.resolve(const {});
      if (fg != null && fg == colorScheme.error) return true;
      final child = w.child;
      if (child is Text && child.style?.color == colorScheme.error) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final allButtons = actions.every((w) => w is ButtonStyleButton);
    if (!allButtons) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              shape: const StadiumBorder(),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions,
          ),
        ),
      );
    }

    final buttons = actions.cast<ButtonStyleButton>().toList();
    final cancelBg = colorScheme.surfaceContainerHighest.withValues(
      alpha: colorScheme.brightness == Brightness.dark ? 0.65 : 0.78,
    );

    Widget buildCapsule(ButtonStyleButton btn, int index) {
      final label = (_labelOf(btn.child) ?? '').trim();
      final isCancel = _cancelLabels.contains(label) ||
          (buttons.length >= 2 &&
              index == 0 &&
              !_isErrorStyle(btn, colorScheme) &&
              !_destructiveKeywords.any(label.contains));
      final isDestructive = _isErrorStyle(btn, colorScheme) ||
          _destructiveKeywords.any(label.contains);
      final isLast = index == buttons.length - 1;

      final Color bg;
      final Color fg;
      if (isCancel) {
        bg = cancelBg;
        fg = colorScheme.onSurface;
      } else if (isDestructive) {
        if (isLast) {
          bg = colorScheme.error;
          fg = colorScheme.onError;
        } else {
          bg = colorScheme.error.withValues(alpha: 0.14);
          fg = colorScheme.error;
        }
      } else if (isLast || buttons.length == 1) {
        bg = colorScheme.primary;
        fg = colorScheme.onPrimary;
      } else {
        bg = cancelBg;
        fg = colorScheme.onSurface;
      }

      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
          textStyle: UiType.bodyStrong.copyWith(
            fontWeight: isLast && !isCancel ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        onPressed: btn.onPressed,
        child: btn.child != null
            ? DefaultTextStyle.merge(
                style: TextStyle(color: fg),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: btn.child!,
              )
            : const SizedBox.shrink(),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        spacing: 8,
        children: [
          for (var i = 0; i < buttons.length; i++)
            Expanded(child: buildCapsule(buttons[i], i)),
        ],
      ),
    );
  }
}

/// Drop-in liquid glass replacement for [SimpleDialog].
class GlassSimpleDialog extends StatelessWidget {
  const GlassSimpleDialog({
    super.key,
    this.title,
    this.titlePadding = const EdgeInsets.fromLTRB(24, 24, 24, 0),
    this.children,
    this.contentPadding = const EdgeInsets.fromLTRB(0, 12, 0, 16),
    this.backgroundColor,
    this.elevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.clipBehavior,
    this.insetPadding,
    this.shape,
    this.alignment,
    this.constraints,
  });

  final Widget? title;
  final EdgeInsetsGeometry titlePadding;
  final List<Widget>? children;
  final EdgeInsetsGeometry contentPadding;
  final Color? backgroundColor;
  final double? elevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final Clip? clipBehavior;
  final EdgeInsets? insetPadding;
  final ShapeBorder? shape;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;

  Widget _mapOption(BuildContext context, Widget child) {
    if (child is SimpleDialogOption) {
      return InkWell(
        key: child.key,
        borderRadius: const BorderRadius.all(Radius.circular(UiRadius.md)),
        onTap: child.onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: DefaultTextStyle.merge(
            style: UiType.settingTitle.copyWith(
              color: ColorScheme.of(context).onSurface,
            ),
            child: child.child ?? const SizedBox.shrink(),
          ),
        ),
      );
    }
    return child;
  }

  @override
  Widget build(BuildContext context) {
    if (!Revamp.enabled) {
      return SimpleDialog(
        title: title,
        titlePadding: titlePadding,
        contentPadding: contentPadding,
        backgroundColor: backgroundColor,
        elevation: elevation,
        shadowColor: shadowColor,
        surfaceTintColor: surfaceTintColor,
        clipBehavior: clipBehavior,
        insetPadding: insetPadding,
        shape: shape,
        alignment: alignment,
        constraints: constraints,
        children: children,
      );
    }

    final maxW = constraints != null && constraints!.maxWidth.isFinite
        ? constraints!.maxWidth
        : 336.0;
    final items = children ?? const <Widget>[];
    return GlassDialogShell(
      maxWidth: maxW,
      title: title,
      contentPadding: EdgeInsets.fromLTRB(12, title == null ? 14 : 2, 12, 14),
      content: ListTileTheme.merge(
        dense: true,
        minTileHeight: 44,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(UiRadius.md)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        titleTextStyle: UiType.settingTitle.copyWith(
          color: ColorScheme.of(context).onSurface,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [for (final c in items) _mapOption(context, c)],
        ),
      ),
    );
  }
}

/// Drop-in liquid glass replacement for bare [Dialog].
class GlassBareDialog extends StatelessWidget {
  const GlassBareDialog({
    super.key,
    this.backgroundColor,
    this.elevation,
    this.shadowColor,
    this.surfaceTintColor,
    this.insetPadding,
    this.clipBehavior,
    this.shape,
    this.alignment,
    this.constraints,
    this.child,
  });

  final Color? backgroundColor;
  final double? elevation;
  final Color? shadowColor;
  final Color? surfaceTintColor;
  final EdgeInsets? insetPadding;
  final Clip? clipBehavior;
  final ShapeBorder? shape;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (!Revamp.enabled) {
      return Dialog(
        backgroundColor: backgroundColor,
        elevation: elevation,
        shadowColor: shadowColor,
        surfaceTintColor: surfaceTintColor,
        insetPadding: insetPadding,
        clipBehavior: clipBehavior,
        shape: shape,
        alignment: alignment,
        constraints: constraints,
        child: child,
      );
    }

    final maxW = constraints != null && constraints!.maxWidth.isFinite
        ? constraints!.maxWidth
        : 360.0;
    return GlassDialogShell(
      maxWidth: maxW,
      scrollable: false,
      contentPadding: EdgeInsets.zero,
      content: child ?? const SizedBox.shrink(),
    );
  }
}
