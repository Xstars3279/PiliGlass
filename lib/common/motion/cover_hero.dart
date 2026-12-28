import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:PiliPlus/common/glass_features.dart';

/// Tag for the cover of one list item. The same video can be in several
/// lists at once (recommended, hot...), each with its own item object, so
/// the item's identity keeps the tags apart.
String coverHeroTag(Object item) => 'cover-hero-${identityHashCode(item)}';

/// Underdamped spring curve tuned to match the route duration (~380ms):
/// glides smoothly from the card across the flight and settles softly with a
/// subtle (~2%) cushion, normalized so t=1 ends exactly at 1.
class _PrismZoomCurve extends Curve {
  const _PrismZoomCurve();

  static const _zeta = 0.80;
  static const _omega = 7.5;
  static const _wd = _omega * 0.6; // _omega * sqrt(1 - _zeta^2)

  static double _raw(double t) {
    final decay = math.exp(-_zeta * _omega * t);
    return 1 -
        decay *
            (math.cos(_wd * t) + (_zeta * _omega / _wd) * math.sin(_wd * t));
  }

  static final double _residual = 1 - _raw(1.0);

  @override
  double transformInternal(double t) => _raw(t) + _residual * t;
}

const _zoomCurve = _PrismZoomCurve();

/// A video cover that flies between a list card and the player.
///
/// The corner radius morphs from the card's to the player's during the
/// flight, so [child] must not round its own corners: this widget clips it
/// with [borderRadius]. With [tag] null it only clips.
class CoverHero extends StatelessWidget {
  const CoverHero({
    super.key,
    required this.tag,
    required this.borderRadius,
    required this.child,
  });

  final Object? tag;

  /// the radius at this end of the flight
  final BorderRadius borderRadius;
  final Widget child;

  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    // the animation is the upper route's: 0 = card, 1 = player
    final push = direction == HeroFlightDirection.push;
    final card = (push ? fromHeroContext : toHeroContext)
        .findAncestorWidgetOfExactType<CoverHero>()!;
    final player = (push ? toHeroContext : fromHeroContext)
        .findAncestorWidgetOfExactType<CoverHero>()!;
    // Hero drives `animation` directly with `curve: _zoomCurve`.
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => ClipRRect(
        borderRadius: BorderRadius.lerp(
          card.borderRadius,
          player.borderRadius,
          animation.value.clamp(0.0, 1.0),
        )!,
        child: child,
      ),
      // the card's image is already decoded at the right size
      child: card.child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final clipped = borderRadius == BorderRadius.zero
        ? child
        : ClipRRect(borderRadius: borderRadius, child: child);
    if (tag == null || !GlassFeatures.coverHero) return clipped;
    return Hero(
      tag: tag!,
      curve: _zoomCurve,
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      transitionOnUserGestures: true,
      flightShuttleBuilder: _shuttle,
      child: clipped,
    );
  }
}
