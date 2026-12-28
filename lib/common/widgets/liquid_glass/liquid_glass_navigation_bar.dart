// Ported from SukiSU-Ultra's ui/component/FloatingBottomBar.kt and
// DampedDragAnimation.kt (GPL-3.0):
// https://github.com/SukiSU-Ultra/SukiSU-Ultra
// FloatingBottomBar.kt is adapted from the IosLiquidGlassNavigationBar example
// of compose-miuix-ui/miuix (Apache License 2.0):
// https://github.com/compose-miuix-ui/miuix
// The lens's motion and the bar's pull follow prism_ui's NavigationDock, the
// dock of FlClash (GPL-3.0): https://github.com/chen08209/prism_ui
// Modified for PiliGlass. See NOTICE, and LICENSES/Apache-2.0.txt.

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:PiliPlus/common/motion/springs.dart';
import 'package:PiliPlus/common/ui_icons.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_painters.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/lens_motion.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/liquid_glass.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/liquid_press.dart';
import 'package:flutter/gestures.dart' show VelocityTracker, kTouchSlop;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Springs;

/// Springs of SukiSU-Ultra's DampedDragAnimation, Compose `spring(ratio, k)`.
SpringDescription _spring(double ratio, double stiffness) =>
    SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: stiffness,
      ratio: ratio,
    );

final _followSpring = _spring(1, 1000);
final _pressSpring = _spring(1, 1000);
// different damping on each axis: the pill wobbles like jelly
final _scaleXSpring = _spring(0.6, 150);
final _scaleYSpring = _spring(0.7, 150);

// The bar goes after a finger that leaves it, as far as rubber lets it, and
// its glass widens, after prism_ui's NavigationDock (FlClash); the lens
// moves as LensMotion says.
final _pullSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 120),
);
// how far, as part of the bar's height
const _kPullLimit = 7 / 32;
const _kPullStretch = 0.5;

const _kBarPadding = 4.0;
const _kTabWidth = 82.0;
// pressed, the pill swells to 78 high as it always did, whatever its height
// at rest; and as wide as it always grew
const _kPressedScaleX = 78 / 56;
// dock: the bar and the search button side by side
const _kDockGap = UiSpace.s8;
const _kDockEdge = 16.0;
// prism_ui NavigationDock springs: smooth settle when collapsing, gentle bounce
// when expanding back out of the circle.
final _dockSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 420),
  bounce: 0.16,
);
final _expandSpring = SpringDescription.withDurationAndBounce(
  duration: const Duration(milliseconds: 480),
  bounce: 0.28,
);

class LiquidGlassNavigationDestination {
  const LiquidGlassNavigationDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final Widget icon;
  final Widget selectedIcon;
  final String label;
}

/// A floating, liquid glass bottom bar, ported from SukiSU-Ultra's
/// FloatingBottomBar (itself adapted from compose-miuix-ui's
/// IosLiquidGlassNavigationBar).
///
/// Press anywhere to lift the indicator into a glass lens, drag to slide it
/// across the tabs, release to select the tab under it.
/// A button for the round slot next to the bar, see
/// [LiquidGlassNavigationBar.action].
class LiquidGlassDockAction {
  const LiquidGlassDockAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.onTapWithContext,
  }) : assert(onTap != null || onTapWithContext != null);

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onTapWithContext;
}

class LiquidGlassNavigationBar extends StatefulWidget {
  const LiquidGlassNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.destinations,
    this.onDestinationSelected,
    this.bottomPadding = 6.0,
    this.onSearch,
    this.searchHint,
    this.action,
    this.minimized = false,
  }) : assert(destinations.length >= 2);

  final int selectedIndex;
  final List<LiquidGlassNavigationDestination> destinations;
  final ValueChanged<int>? onDestinationSelected;
  final double bottomPadding;

  /// Shows a round search button next to the bar. Tapping it turns the bar
  /// into a circle and the button into a search field, then calls this.
  final VoidCallback? onSearch;

  /// shown in the search field while it opens, e.g. today's suggested word
  final String? searchHint;

  /// Takes the search button's place on a tab with a main action of its own,
  /// e.g. posting on 动态. Tapping it calls the action instead of searching.
  final LiquidGlassDockAction? action;

  /// While scrolling, the bar shrinks to a circle with the current tab's
  /// icon instead of hiding; a tap brings it back. Needs [onSearch].
  final bool minimized;

  @override
  State<LiquidGlassNavigationBar> createState() =>
      _LiquidGlassNavigationBarState();
}

class _LiquidGlassNavigationBarState extends State<LiquidGlassNavigationBar>
    with TickerProviderStateMixin {
  SpringFollower _follower(double value, SpringDescription spring) =>
      SpringFollower(vsync: this, value: value, spring: spring);

  /// indicator position, in tabs
  late final _position = _follower(
    widget.selectedIndex.toDouble(),
    _followSpring,
  );

  /// 0 idle .. 1 pressed
  late final _press = _follower(0, _pressSpring);
  late final _scaleX = _follower(1, _scaleXSpring);
  late final _scaleY = _follower(1, _scaleYSpring);

  /// how far the bar goes after a finger past its ends, in dp
  late final _pull = _follower(0, _pullSpring);

  /// the lens stretched along its motion (> 0) or squashed (< 0)
  late final _jelly = _follower(0, LensMotion.jelly);

  /// 1: the bar is a circle because of scrolling
  late final _mini = _follower(widget.minimized ? 1 : 0, _dockSpring);

  /// 1: the bar is a circle and the search button a field
  late final _search = _follower(0, _dockSpring);

  late final Listenable _animation = Listenable.merge([
    _position,
    _press,
    _scaleX,
    _scaleY,
    _pull,
    _jelly,
    _mini,
    _search,
  ]);

  late int _currentIndex = widget.selectedIndex;
  int? _pointer;

  /// where the finger came down, to tell a tap from a drag
  double _downX = 0;

  /// the finger has moved past the slop: the lens follows it
  bool _dragging = false;

  /// the tab the lens is over while pressed
  int _pressedIndex = 0;

  VelocityTracker? _tracker;

  @override
  void initState() {
    super.initState();
    _position.addListener(_wobble);
    UiGlass.revision.addListener(_onGlassChanged);
  }

  void _onGlassChanged() {
    if (mounted) setState(() {});
  }

  int get _count => widget.destinations.length;

  /// [_kTabWidth], narrower where the dock would not fit otherwise, e.g. a
  /// small screen, a large UI scale or split screen; set on layout
  late double _tabWidth = _tabWidthMax;

  double get _width => _count * _tabWidth + 2 * _barPadding;

  @override
  void didUpdateWidget(LiquidGlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // selected from outside, e.g. by the back button
    if (widget.selectedIndex != _currentIndex && _pointer == null) {
      _currentIndex = widget.selectedIndex;
      _travelTo(_currentIndex);
    }
    if (widget.minimized != oldWidget.minimized) {
      _mini.animateTo(
        widget.minimized ? 1 : 0,
        spring: widget.minimized ? _dockSpring : _expandSpring,
      );
    }
  }

  bool _searching = false;

  /// the bar reached full width since it last started shrinking
  bool _expanded = true;

  void _openSearch() {
    if (_searching) return;
    _searching = true;
    _search.animateTo(1);
    // let the field grow first, then open the search page over it; once that
    // page covers the dock, put the dock back for when the user returns
    Future.delayed(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      widget.onSearch?.call();
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        _searching = false;
        _search.jumpTo(0);
      });
    });
  }

  @override
  void dispose() {
    UiGlass.revision.removeListener(_onGlassChanged);
    _position.dispose();
    _press.dispose();
    _scaleX.dispose();
    _scaleY.dispose();
    _pull.dispose();
    _jelly.dispose();
    _mini.dispose();
    _search.dispose();
    super.dispose();
  }

  int get _lastIndex => math.max(0, _count - 1);

  /// to a tab, landing with a little bounce
  void _travelTo(int index) {
    _position.animateTo(index.toDouble(), spring: LensMotion.travel);
  }

  /// The lens stretches after its speed and squashes as it brakes, on a
  /// spring of its own, so it overshoots both ways and wobbles to rest.
  void _wobble() {
    final target = LensMotion.jellyTarget(_position);
    if ((target - _jelly.target).abs() > 1e-4) _jelly.animateTo(target);
  }

  /// the tab under [x], in tabs, centered: 0 in the middle of the first;
  /// past the end tabs it pulls back like rubber
  double _positionAt(double x) =>
      LensMotion.banded((x - _barPadding) / _tabWidth - 0.5, _lastIndex);

  int _indexAt(double position) => position.round().clamp(0, _lastIndex);

  void _select(int index) {
    if (index != _pressedIndex) {
      HapticFeedback.selectionClick();
      _pressedIndex = index;
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_pointer != null) return;
    // shrunk to a circle: a tap brings the bar back
    if (_mini.target > 0.5 || _search.target > 0.5) {
      if (!_searching) _mini.animateTo(0, spring: _expandSpring);
      return;
    }
    _pointer = event.pointer;
    _downX = event.position.dx;
    _dragging = false;
    _tracker = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.localPosition);
    _press.animateTo(1);
    _scaleX.animateTo(_kPressedScaleX);
    _scaleY.animateTo(_pressedScaleY);
    _pressedIndex = _indexAt(_positionAt(event.localPosition.dx));
    _travelTo(_pressedIndex);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _tracker?.addPosition(event.timeStamp, event.localPosition);
    final x = event.localPosition.dx;
    if (!_dragging) {
      if ((event.position.dx - _downX).abs() < kTouchSlop) return;
      _dragging = true;
    }
    // the bar goes after a finger that leaves it, as far as rubber lets it
    final overshoot = x - x.clamp(0.0, _width);
    _pull.animateTo(
      LensMotion.rubberBand(overshoot, _barHeight * _kPullLimit),
    );
    final position = _positionAt(x);
    _position.animateTo(position, spring: LensMotion.drag);
    _select(_indexAt(position));
  }

  /// A drag let go mid-flick goes on to the next tab, one past the one under
  /// the finger at most.
  void _fling(double velocityX) {
    if (!_dragging) return;
    _select(
      LensMotion.flung(
        target: _position.target,
        velocity: velocityX / _tabWidth,
        pressed: _pressedIndex,
        lastIndex: _lastIndex,
      ),
    );
  }

  void _onPointerEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    final tracker = _tracker;
    _tracker = null;
    final up = event is PointerUpEvent;
    if (up && tracker != null) {
      _fling(tracker.getVelocity().pixelsPerSecond.dx);
    }
    final index = up ? _pressedIndex : _currentIndex;
    _dragging = false;
    _travelTo(index);
    _press.animateTo(0);
    _scaleX.animateTo(1);
    _scaleY.animateTo(1);
    _pull.animateTo(0, spring: _pressSpring);
    if (!up) return;
    if (index != _currentIndex) {
      _currentIndex = index;
      widget.onDestinationSelected?.call(index);
    } else if ((event.position.dx - _downX).abs() < kTouchSlop) {
      // a tap on the current tab: the page goes to its top, or refreshes
      widget.onDestinationSelected?.call(index);
    }
  }

  double get _panelOffset => _pull.value;

  /// the bar's glass widening after a finger past its ends
  double get _pullStretch => 1 + _pull.value.abs() / _width * _kPullStretch;

  Widget _tabs({required bool selected, double scale = 1}) {
    return Row(
      children: [
        for (final (i, e) in widget.destinations.indexed)
          SizedBox(
            width: _tabWidth,
            child: Semantics(
              selected: i == _currentIndex,
              button: true,
              label: e.label,
              onTap: () {
                _currentIndex = i;
                _travelTo(i);
                widget.onDestinationSelected?.call(i);
              },
              excludeSemantics: true,
              child: Transform.scale(
                scale: scale,
                child: Column(
                  mainAxisAlignment: .center,
                  spacing: _barHeight <= 56 ? 0 : 1,
                  children: [
                    selected ? e.selectedIcon : e.icon,
                    Text(
                      e.label,
                      maxLines: 1,
                      style: UiType.label.copyWith(
                        fontSize: (UiType.label.fontSize ?? 11) * _dockScale,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  double get _barHeight => UiSpace.dock;
  double get _dockScale => _barHeight / 64.0;
  double get _barPadding => _kBarPadding * _dockScale;
  double get _dockGap => _kDockGap * _dockScale;
  double get _dockEdge => _kDockEdge * _dockScale;
  double get _tabWidthMax => _kTabWidth * _dockScale;
  double get _pillHeight => _barHeight - 2 * _barPadding;
  double get _pressedScaleY => 78 / _pillHeight;

  /// The bar with its indicator, at full width.
  Widget _fullBar({
    required ColorScheme colorScheme,
    required bool isDark,
    required Color barTint,
    required Color selectedFill,
    required Widget baseTabs,
  }) {
    final barRadius = Radius.circular(_barHeight / 2);
    final press = _press.value.clamp(0.0, 1.0);
    final panelOffset = _panelOffset;

    // stretched along the motion and thinner across it, or squashed braking
    final jelly = _jelly.value;
    final scaleX = _scaleX.value * (1 + jelly);
    final scaleY =
        _scaleY.value * (1 - jelly * LensMotion.jellyAspect).clamp(0.5, 1.5);
    final stretch = _pullStretch;

    final pillCenter = Offset(
      _barPadding + (_position.value + 0.5) * _tabWidth + panelOffset,
      _barHeight / 2,
    );
    final pillRect = Rect.fromCenter(
      center: pillCenter,
      width: _tabWidth * scaleX,
      height: _pillHeight * scaleY,
    );
    final pillRRect = RRect.fromRectAndRadius(
      pillRect,
      Radius.circular(pillRect.height / 2),
    );
    final barScale = lerpDouble(1, 1 + 16 / _width, press)!;
    final splitLens = UiGlass.refraction && press > 0.001;

    final outerGlass = Transform.translate(
      offset: Offset(panelOffset, 0),
      child: Transform(
        alignment: .center,
        transform: Matrix4.diagonal3Values(
          barScale * stretch,
          barScale,
          1,
        ),
        child: CustomPaint(
          painter: GlassShadowPainter.of(
            radius: barRadius,
            shadow: UiGlass.shadowIn(colorScheme, UiGlass.shellShadow),
          ),
          foregroundPainter: GlassRimPainter(
            radius: barRadius,
            opacity: UiGlass.rim,
            isDark: isDark,
            edge: UiGlass.edge(colorScheme),
            // the light under the finger is the glass's
            glow: UiGlass.refraction ? press : 0,
            glowCenter: pillCenter.dx - panelOffset,
          ),
          child: LiquidGlass(
            blurSigma: UiGlass.shellBlur,
            refractionHeight:
                UiGlass.refraction ? 24 * UiGlass.shellRefractionScale : 0,
            refractionAmount:
                UiGlass.refraction ? 24 * UiGlass.shellRefractionScale : 0,
            saturation: UiGlass.saturation,
            color: barTint,
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: .none,
      children: [
        // Only split the pill backdrop from the outer bar while pressed so the
        // moving lens sees crisp content behind it; at rest a single glass pass
        // avoids double-tinting around the pill rim and cuts blur passes.
        if (splitLens)
          Positioned.fill(
            child: ClipPath(
              clipper: _PillClipper(pillRRect),
              child: Stack(
                clipBehavior: .none,
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: Offset(
                        _width / 2 + panelOffset,
                        _barHeight / 2,
                      ),
                      width: _width * barScale * stretch + 2,
                      height: _pillHeight,
                    ),
                    child: LiquidGlass(
                      blurSigma: UiGlass.shellBlur,
                      saturation: UiGlass.saturation,
                      color: barTint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Positioned.fill(
          child: splitLens
              ? ClipPath(
                  clipper: _PillClipper(pillRRect, inverse: true),
                  child: outerGlass,
                )
              : outerGlass,
        ),
        // the selected tab's pill; pressed, almost nothing where the lens
        // of clear glass shows instead (极致), solid everywhere else
        Positioned.fromRect(
          rect: pillRect,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: UiGlass.refraction
                  ? Color.lerp(
                      selectedFill,
                      Colors.black.withValues(alpha: 0.03),
                      press,
                    )
                  : selectedFill,
            ),
          ),
        ),
        // the tabs, only outside the pill: inside it the accent
        // tabs replace them instead of being drawn on top
        Positioned.fill(
          child: ClipPath(
            clipper: _PillClipper(pillRRect, inverse: true),
            child: Padding(
              padding: .only(
                left: _barPadding + panelOffset,
                top: _barPadding,
                bottom: _barPadding,
              ),
              child: baseTabs,
            ),
          ),
        ),
        // the tabs in the accent color, only inside the pill
        Positioned.fill(
          child: ClipPath(
            clipper: _PillClipper(pillRRect),
            child: Padding(
              padding: .only(
                left: _barPadding + panelOffset,
                top: _barPadding,
                bottom: _barPadding,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  size: 24 * _dockScale,
                  color: colorScheme.primary,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colorScheme.primary),
                  child: _tabs(
                    selected: true,
                    scale: lerpDouble(1, 1.2, press)!,
                  ),
                ),
              ),
            ),
          ),
        ),
        // The pill's lens, above the accent tabs so they bend too.
        // Without blur: pressed, the pill is clear glass. Only where the
        // shell is glass (极致); elsewhere the pill stays as it is.
        if (UiGlass.refraction && press > 0.001)
          Positioned.fromRect(
            rect: pillRect,
            child: CustomPaint(
              foregroundPainter: GlassRimPainter(
                radius: Radius.circular(pillRect.height / 2),
                opacity: press,
                isDark: isDark,
                innerShadow: press,
              ),
              child: LiquidGlass(
                refractionHeight: 10 * press * UiGlass.shellRefractionScale,
                refractionAmount: 14 * press * UiGlass.shellRefractionScale,
                depthEffect: true,
                chromaticAberration: 0.5,
              ),
            ),
          ),
      ],
    );
  }

  /// The bar shrunk to a circle (or on its way there): plain glass, the tabs
  /// fading out and the current tab's icon fading in. No pill layers here:
  /// fading glass with an Opacity would put it in its own render pass, and
  /// the lens shader would sample the wrong place.
  Widget _collapsedBar({
    required ColorScheme colorScheme,
    required bool isDark,
    required Color barTint,
    required Widget baseTabs,
    required double collapse,
  }) {
    final barRadius = Radius.circular(_barHeight / 2);
    final tabsOpacity = (1 - collapse * 4).clamp(0.0, 1.0);
    final iconOpacity = (collapse * 3 - 1.4).clamp(0.0, 1.0);
    return Stack(
      clipBehavior: .none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: GlassShadowPainter.of(
              radius: barRadius,
              shadow: UiGlass.shadowIn(colorScheme, UiGlass.shellShadow),
            ),
            foregroundPainter: GlassRimPainter(
              radius: barRadius,
              opacity: UiGlass.rim,
              isDark: isDark,
              edge: UiGlass.edge(colorScheme),
            ),
            child: LiquidGlass(
              blurSigma: UiGlass.shellBlur,
              refractionHeight:
                  UiGlass.refraction ? 24 * UiGlass.shellRefractionScale : 0,
              refractionAmount:
                  UiGlass.refraction ? 24 * UiGlass.shellRefractionScale : 0,
              saturation: UiGlass.saturation,
              color: barTint,
            ),
          ),
        ),
        if (tabsOpacity > 0)
          Positioned(
            left: _barPadding,
            top: _barPadding,
            bottom: _barPadding,
            child: Opacity(
              opacity: tabsOpacity,
              // the tabs grow with the bar, so they pop out with it
              child: Transform.scale(
                scale: 1 - 0.15 * collapse,
                alignment: .centerLeft,
                child: baseTabs,
              ),
            ),
          ),
        if (iconOpacity > 0)
          Positioned.fill(
            child: Opacity(
              opacity: iconOpacity,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    size: 26 * _dockScale,
                    color: colorScheme.primary,
                  ),
                  child: widget.destinations[_currentIndex].selectedIcon,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// A round glass button that grows into a search field.
  Widget _searchButton({
    required ColorScheme colorScheme,
    required bool isDark,
    required Color barTint,
  }) {
    final radius = Radius.circular(_barHeight / 2);
    final action = widget.action;
    final hintOpacity = action != null
        ? 0.0
        : (_search.value * 2 - 0.6).clamp(0.0, 1.0);
    final icon = UiIcons.of(action?.icon ?? Icons.search);
    return Semantics(
      button: true,
      label: action?.label ?? '搜索',
      excludeSemantics: true,
      child: LiquidPress(
        maxGrowth: 10,
        child: Builder(
          builder: (actionContext) => GestureDetector(
            onTap: action?.onTapWithContext != null
                ? () => action!.onTapWithContext!(actionContext)
                : (action?.onTap ?? _openSearch),
            child: CustomPaint(
          painter: GlassShadowPainter.of(
            radius: radius,
            shadow: UiGlass.shadowIn(colorScheme, UiGlass.shellShadow),
          ),
          foregroundPainter: GlassRimPainter(
            radius: radius,
            opacity: UiGlass.rim,
            isDark: isDark,
            edge: UiGlass.edge(colorScheme),
          ),
          child: LiquidGlass(
            blurSigma: UiGlass.shellBlur,
            refractionHeight:
                UiGlass.refraction ? 20 * UiGlass.shellRefractionScale : 0,
            refractionAmount:
                UiGlass.refraction ? 20 * UiGlass.shellRefractionScale : 0,
            saturation: UiGlass.saturation,
            color: barTint,
            child: Padding(
              padding: .symmetric(horizontal: (_barHeight - 24 * _dockScale) / 2),
              child: IconTheme.merge(
                data: IconThemeData(size: 24 * _dockScale),
                child: Row(
                  spacing: hintOpacity > 0 ? 10 * _dockScale : 0,
                  children: [
                    // the icon pops when the tab swaps the button's action
                    AnimatedSwitcher(
                    duration: const Duration(milliseconds: 700),
                    switchInCurve: SpringCurve(
                      Springs.bouncy,
                      const Duration(milliseconds: 700),
                    ),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      icon,
                      key: ValueKey(icon),
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (hintOpacity > 0)
                    Expanded(
                      child: Opacity(
                        opacity: hintOpacity,
                        child: Text(
                          widget.searchHint?.isNotEmpty == true
                              ? widget.searchHint!
                              : '搜索视频、番剧、UP 主',
                          maxLines: 1,
                          softWrap: false,
                          overflow: .fade,
                          style: TextStyle(
                            fontSize: 15 * _dockScale,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: UiGlass.revision,
      builder: (context, _) => _buildBar(context),
    );
  }

  Widget _buildBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == .dark;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final barTint = UiGlass.shell(colorScheme);
    final selectedFill = UiGlass.dockSelected(colorScheme);

    final hasSearch = widget.onSearch != null;

    final dock = Padding(
      padding: .fromLTRB(
        viewPadding.left,
        0,
        viewPadding.right,
        widget.bottomPadding + viewPadding.bottom,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          // room for the tabs beside the search button, edges and gap kept
          final room = hasSearch
              ? w - 2 * _dockEdge - _dockGap - _barHeight
              : w;
          _tabWidth = ((room - 2 * _barPadding) / _count).clamp(
            48.0 * _dockScale,
            _tabWidthMax,
          );
          final baseTabs = IconTheme.merge(
            data: IconThemeData(
              size: 24 * _dockScale,
              color: colorScheme.onSurfaceVariant,
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: colorScheme.onSurfaceVariant),
              child: _tabs(selected: false),
            ),
          );
          return SizedBox(
            width: hasSearch ? w : _width,
            height: _barHeight,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) {
                // dock layout: normal -> minimized (scrolling) -> search open
                final mini = hasSearch ? _mini.value : 0.0;
                final search = hasSearch ? _search.value : 0.0;
                final collapse = mini > search ? mini : search;
                final circle = _barHeight;
                final edge = _dockEdge;
                final groupX = hasSearch
                    ? (w - (_width + _dockGap + circle)) / 2
                    : 0.0;
                final barX = lerpDouble(groupX, edge, collapse)!;
                final barW = lerpDouble(
                  _width,
                  circle,
                  collapse,
                )!.clamp(circle * 0.8, double.infinity);
                final searchX = lerpDouble(
                  lerpDouble(
                    groupX + _width + _dockGap,
                    w - edge - circle,
                    mini,
                  ),
                  edge + circle + _dockGap,
                  search,
                )!;
                final searchW = lerpDouble(
                  circle,
                  w - edge * 2 - circle - _dockGap,
                  search,
                )!.clamp(circle * 0.8, double.infinity);

                // Once the bar is back to full width, keep drawing the full
                // bar until it shrinks again: the expand spring swings a
                // little past full width and back, and switching on every
                // swing would make the pill flicker.
                final shrinking = _mini.target > 0.5 || _search.target > 0.5;
                if (shrinking) {
                  _expanded = false;
                } else if (collapse <= 0.001) {
                  _expanded = true;
                }
                final bar = collapse > 0.001 && !_expanded
                    ? _collapsedBar(
                        colorScheme: colorScheme,
                        isDark: isDark,
                        barTint: barTint,
                        baseTabs: baseTabs,
                        collapse: collapse.clamp(0.0, 1.0),
                      )
                    : _fullBar(
                        colorScheme: colorScheme,
                        isDark: isDark,
                        barTint: barTint,
                        selectedFill: selectedFill,
                        baseTabs: baseTabs,
                      );

                return Stack(
                  clipBehavior: .none,
                  children: [
                    Positioned(
                      left: barX,
                      top: 0,
                      width: barW,
                      height: _barHeight,
                      child: Listener(
                        behavior: .opaque,
                        onPointerDown: _onPointerDown,
                        onPointerMove: _onPointerMove,
                        onPointerUp: _onPointerEnd,
                        onPointerCancel: _onPointerEnd,
                        child: bar,
                      ),
                    ),
                    if (hasSearch)
                      Positioned(
                        left: searchX,
                        top: 0,
                        width: searchW,
                        height: _barHeight,
                        child: _searchButton(
                          colorScheme: colorScheme,
                          isDark: isDark,
                          barTint: barTint,
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
    // the content fades out behind the dock when solid, so no half line of
    // text shows by its edges; transparent glass lets the content show
    return Stack(
      clipBehavior: .none,
      children: [
        if (!UiGlass.clear)
          Positioned(
            left: 0,
            right: 0,
            top: -40,
            bottom: 0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: .topCenter,
                    end: .bottomCenter,
                    colors: [
                      colorScheme.surface.withValues(alpha: 0),
                      colorScheme.surface.withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),
            ),
          ),
        dock,
      ],
    );
  }
}

class _PillClipper extends CustomClipper<Path> {
  _PillClipper(this.rrect, {this.inverse = false});

  final RRect rrect;

  /// clip to everything but the pill
  final bool inverse;

  @override
  Path getClip(Size size) {
    if (!inverse) return Path()..addRRect(rrect);
    return Path()
      ..fillType = .evenOdd
      ..addRect((Offset.zero & size).inflate(rrect.height))
      ..addRRect(rrect);
  }

  @override
  bool shouldReclip(_PillClipper oldClipper) =>
      oldClipper.rrect != rrect || oldClipper.inverse != inverse;
}
