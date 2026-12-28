import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:material_ui/material_ui.dart';

class AppBarAni extends StatelessWidget {
  const AppBarAni({
    super.key,
    required this.child,
    required this.toolbarAnimCtr,
    required this.isTop,
    required this.isFullScreen,
    required this.removeSafeArea,
  });

  final Widget child;
  final AnimationController toolbarAnimCtr;
  final bool isTop;
  final bool isFullScreen;
  final bool removeSafeArea;

  static final _topPos = Tween<Offset>(
    begin: const Offset(0.0, -1.0),
    end: Offset.zero,
  );

  static const _topDecoration = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: <Color>[
      Colors.transparent,
      Color(0xBF000000),
    ],
    tileMode: TileMode.mirror,
  );

  static final _bottomPos = Tween<Offset>(
    begin: const Offset(0, 1.2),
    end: Offset.zero,
  );

  static const _bottomDecoration = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Colors.transparent,
      Color(0xBF000000),
    ],
    tileMode: TileMode.mirror,
  );

  @override
  Widget build(BuildContext context) {
    // the redesign's scrims: 60% at the top, 70% at the bottom (7.2)
    final gradient = Revamp.enabled
        ? LinearGradient(
            begin: isTop ? Alignment.bottomCenter : Alignment.topCenter,
            end: isTop ? Alignment.topCenter : Alignment.bottomCenter,
            colors: <Color>[
              Colors.transparent,
              isTop ? const Color(0x99000000) : const Color(0xB3000000),
            ],
            tileMode: TileMode.mirror,
          )
        : (isTop ? _topDecoration : _bottomDecoration);
    return SlideTransition(
      position: toolbarAnimCtr.drive(isTop ? _topPos : _bottomPos),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: removeSafeArea
            ? child
            : ViewSafeArea.only(
                left: isFullScreen,
                right: isFullScreen,
                child: child,
              ),
      ),
    );
  }
}
