import 'dart:io';

import 'package:PiliPlus/common/glass_features.dart';
import 'package:PiliPlus/common/motion/spring_slide.dart';
import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/ui_icons.dart';
import 'package:PiliPlus/common/widgets/floating_navigation_bar.dart';
import 'package:PiliPlus/common/widgets/flutter/pop_scope.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/liquid_glass_navigation_bar.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/liquid_glass_navigation_rail.dart';
import 'package:PiliPlus/common/widgets/main_layout.dart';
import 'package:PiliPlus/common/widgets/navigation_bar_style.dart';
import 'package:PiliPlus/common/widgets/route_aware_mixin.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/pages/home/controller.dart';
import 'package:PiliPlus/pages/home/view.dart';
import 'package:PiliPlus/pages/main/dock_scroll.dart';
import 'package:PiliPlus/pages/dynamics_create/view.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/desktop/tray_controller.dart';
import 'package:PiliPlus/utils/desktop/window_controller.dart';
import 'package:PiliPlus/utils/extension/theme_ext.dart';
import 'package:PiliPlus/utils/mobile_observer.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nativeapi/nativeapi.dart' as nativeapi;

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends PopScopeState<MainApp>
    with RouteAware, RouteAwareMixin, WidgetsBindingObserver {
  final _mainController = Get.put(MainController());
  late EdgeInsets _padding;
  late ColorScheme _colorScheme;
  Brightness? _brightness;

  @override
  bool get initCanPop => false;

  @override
  void initState() {
    super.initState();
    addObserverMobile(this);
    if (Platform.isMacOS) {
      HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    }
    if (PlatformUtils.isDesktop) {
      WindowController.instance.init();
      TrayController.instance.init();
    }
    if (!Platform.isMacOS) {
      PiliScheme.init();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _padding = MediaQuery.viewPaddingOf(context);
    _colorScheme = ColorScheme.of(context);
    final brightness = _colorScheme.brightness;
    NetworkImgLayer.reduce =
        NetworkImgLayer.reduceLuxColor != null && brightness.isDark;
    if (PlatformUtils.isDesktop) {
      if (_brightness != brightness) {
        _brightness = brightness;
        nativeapi.Application.instance.setBrightness(
          brightness == .dark ? .dark : .light,
        );
      }
    }
    _mainController.useBottomNav = _mainController.bottomNavFor(
      MediaQuery.sizeOf(context),
    );
  }

  @override
  void didPopNext() {
    addObserverMobile(this);
    _mainController
      ..checkUnreadDynamic()
      ..checkDefaultSearch(true)
      ..checkUnread(_mainController.useBottomNav);
    super.didPopNext();
  }

  @override
  void didPushNext() {
    removeObserverMobile(this);
    super.didPushNext();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _mainController
        ..checkUnreadDynamic()
        ..checkDefaultSearch(true)
        ..checkUnread(_mainController.useBottomNav);
    }
  }

  @override
  void dispose() {
    if (Platform.isMacOS) {
      HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    }
    if (PlatformUtils.isDesktop) {
      WindowController.instance.dispose();
      TrayController.instance.dispose();
    }
    removeObserverMobile(this);
    PiliScheme.listener?.cancel();
    GStorage.close();
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    return event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.keyR &&
        HardwareKeyboard.instance.isMetaPressed &&
        _mainController.refreshRecommendations();
  }

  @pragma('vm:prefer-inline')
  static void _onBack() {
    if (Platform.isAndroid) {
      AndroidHelper.back();
    }
  }

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (_mainController.directExitOnBack) {
      _onBack();
    } else {
      if (_mainController.selectedIndex.value != 0) {
        _mainController
          ..setIndex(0)
          ..barOffset?.value = 0.0
          ..showBottomBar?.value = true
          ..setSearchBar();
      } else {
        _onBack();
      }
    }
  }

  /// the dock shrunk to a circle, see [DockScrollWatcher]
  final _dockMinimized = false.obs;

  /// The dock as a rail on the left, for wide screens: icons at rest, the
  /// labels when held, search and 发布动态 below. See [LiquidGlassNavigationRail].
  Widget _glassRail() => Obx(() {
    final home = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : null;
    final hint = home != null && home.enableSearchWord
        ? home.defaultSearch.value
        : null;
    final bars = _mainController.navigationBars;
    return LiquidGlassNavigationRail(
      onDestinationSelected: _mainController.setIndex,
      selectedIndex: _mainController.selectedIndex.value,
      action:
          bars.length > 1 &&
              bars[_mainController.selectedIndex.value] ==
                  NavigationBarType.dynamics
          ? LiquidGlassDockAction(
              icon: Icons.add_rounded,
              label: '发布动态',
              onTap: () => CreateDynPanel.onCreateDyn(context),
            )
          : null,
      // the avatar, messages and search at the top left, as on the
      // original side bar
      avatar: userAvatar(
        colorScheme: _colorScheme,
        mainController: _mainController,
      ),
      messages: _mainController.accountService.isLogin.value
          ? msgBadge(_mainController)
          : null,
      onSearch: () => Get.toNamed(
        '/search',
        parameters: hint?.isNotEmpty == true ? {'hintText': hint!} : null,
      ),
      // left out of a short rail, the messages float on the home page's
      // tabs, as on a phone held upright
      onMessagesShown: (shown) => _mainController.railMessages.value = shown,
      destinations: bars
          .map(
            (e) => LiquidGlassNavigationDestination(
              label: e.label,
              icon: _buildIcon(type: e),
              selectedIcon: _buildIcon(type: e, selected: true),
            ),
          )
          .toList(),
    );
  });

  Widget? get _bottomNav {
    Widget? bottomNav;
    if (_mainController.navigationBars.length > 1) {
      if (_mainController.dockSearch) {
        // the dock never slides away: where the bar would hide, it shrinks
        // to a circle next to the search button
        final hide = _mainController.hideBottomBar;
        return Obx(() {
          final minimized = hide && _dockMinimized.value;
          final home = Get.isRegistered<HomeController>()
              ? Get.find<HomeController>()
              : null;
          final hint = home != null && home.enableSearchWord
              ? home.defaultSearch.value
              : null;
          return LiquidGlassNavigationBar(
            onDestinationSelected: (index) {
              _dockMinimized.value = false;
              _mainController.setIndex(index);
            },
            selectedIndex: _mainController.selectedIndex.value,
            // on 动态 the round button posts, where the page had its +
            action:
                _mainController.navigationBars[_mainController
                        .selectedIndex
                        .value] ==
                    NavigationBarType.dynamics
                ? LiquidGlassDockAction(
                    icon: Icons.add_rounded,
                    label: '发布动态',
                    onTap: () => CreateDynPanel.onCreateDyn(context),
                  )
                : null,
            minimized: minimized,
            searchHint: hint,
            onSearch: () => Get.toNamed(
              '/search',
              parameters: hint?.isNotEmpty == true ? {'hintText': hint!} : null,
            ),
            destinations: _mainController.navigationBars
                .map(
                  (e) => LiquidGlassNavigationDestination(
                    label: e.label,
                    icon: _buildIcon(type: e),
                    selectedIcon: _buildIcon(type: e, selected: true),
                  ),
                )
                .toList(),
          );
        });
      } else if (_mainController.floatingNavBar) {
        bottomNav = Obx(
          () => FloatingNavigationBar(
            onDestinationSelected: _mainController.setIndex,
            selectedIndex: _mainController.selectedIndex.value,
            destinations: _mainController.navigationBars
                .map(
                  (e) => FloatingNavigationDestination(
                    label: e.label,
                    icon: _buildIcon(type: e),
                    selectedIcon: _buildIcon(type: e, selected: true),
                  ),
                )
                .toList(),
          ),
        );
      } else if (_mainController.enableMYBar) {
        bottomNav = Obx(
          () => CompactNavigationBarTheme(
            child: NavigationBar(
              maintainBottomViewPadding: true,
              onDestinationSelected: _mainController.setIndex,
              selectedIndex: _mainController.selectedIndex.value,
              destinations: _mainController.navigationBars
                  .map(
                    (e) => NavigationDestination(
                      label: e.label,
                      icon: _buildIcon(type: e),
                      selectedIcon: _buildIcon(type: e, selected: true),
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      } else {
        bottomNav = Obx(
          () => BottomNavigationBar(
            currentIndex: _mainController.selectedIndex.value,
            onTap: _mainController.setIndex,
            iconSize: 16,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            type: .fixed,
            items: _mainController.navigationBars
                .map(
                  (e) => BottomNavigationBarItem(
                    label: e.label,
                    icon: _buildIcon(type: e),
                    activeIcon: _buildIcon(type: e, selected: true),
                  ),
                )
                .toList(),
          ),
        );
      }

      if (_mainController.hideBottomBar) {
        if (_mainController.barOffset case final barOffset?) {
          return Obx(
            () => FractionalTranslation(
              translation: Offset(
                0.0,
                barOffset.value / Style.topBarHeight,
              ),
              child: bottomNav,
            ),
          );
        }
        if (_mainController.showBottomBar case final showBottomBar?) {
          return Obx(
            () => SpringSlide(
              offset: showBottomBar.value ? 0 : 1,
              overshootColor: _mainController.floatingNavBar
                  ? null
                  : dockedBottomBarColor(
                      context,
                      md3: _mainController.enableMYBar,
                    ),
              child: bottomNav,
            ),
          );
        }
      }
    }

    return bottomNav;
  }

  Widget _sideBar() {
    if (_mainController.navigationBars.length > 1) {
      if (MediaQuery.isTabletOf(context) && _mainController.optTabletNav) {
        return Padding(
          padding: const .only(top: 25),
          child: MediaQuery.removePadding(
            context: context,
            removeRight: true,
            child: Obx(
              () => DrawerTheme(
                data: DrawerThemeData(
                  width:
                      (_mainController.hideSideBarLabel ? 80 : 130) +
                      _padding.left,
                ),
                child: NavigationDrawer(
                  /// apply `lib/scripts/navigation_drawer.patch`
                  flex: 5,
                  backgroundColor: Colors.transparent,
                  onDestinationSelected: _mainController.setIndex,
                  selectedIndex: _mainController.selectedIndex.value,
                  header: Expanded(flex: 4, child: userAndSearchVertical()),
                  tilePadding: const .symmetric(vertical: 5, horizontal: 12),
                  indicatorShape: _mainController.hideSideBarLabel
                      ? const RoundedRectangleBorder(
                          borderRadius: .all(.circular(12)),
                        )
                      : const RoundedRectangleBorder(
                          borderRadius: .all(.circular(16)),
                        ),
                  children: _mainController.navigationBars
                      .map(
                        (e) => NavigationDrawerDestination(
                          label: _mainController.hideSideBarLabel
                              ? Semantics(
                                  label: e.label,
                                  child: const SizedBox.shrink(),
                                )
                              : Text(e.label),
                          icon: _buildIcon(type: e),
                          selectedIcon: _buildIcon(
                            type: e,
                            selected: true,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
        );
      }
      return Obx(
        () => NavigationRail(
          groupAlignment: 0.5,
          labelType: _mainController.hideSideBarLabel ? .none : .selected,
          leading: userAndSearchVertical(),
          backgroundColor: Colors.transparent,
          onDestinationSelected: _mainController.setIndex,
          selectedIndex: _mainController.selectedIndex.value,
          destinations: _mainController.navigationBars
              .map(
                (e) => NavigationRailDestination(
                  label: Text(e.label),
                  icon: _buildIcon(type: e),
                  selectedIcon: _buildIcon(type: e, selected: true),
                ),
              )
              .toList(),
        ),
      );
    }
    return Container(
      width: 80,
      margin: .only(top: 12 + _padding.top, left: _padding.left),
      child: userAndSearchVertical(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasGlassRail =
        !_mainController.useBottomNav &&
        _mainController.dockSearch &&
        GlassFeatures.rail;
    final fullBleedTop = _mainController.dockSearch;
    final topPad = _padding.top > 0
        ? _padding.top
        : Revamp.topPaddingOf(context);
    List<Widget> pages() => _mainController.navigationBars.map((i) {
      final leftPad = hasGlassRail && i != NavigationBarType.home
          ? LiquidGlassNavigationRail.extent
          : 0.0;
      final top =
          fullBleedTop &&
              i != NavigationBarType.home &&
              i != NavigationBarType.dynamics
          ? topPad
          : 0.0;
      if (leftPad > 0 || top > 0) {
        return Padding(
          padding: EdgeInsets.only(top: top, left: leftPad),
          child: i.page,
        );
      }
      return i.page;
    }).toList();

    Widget child;
    if (_mainController.mainTabBarView) {
      child = TabBarView(
        controller: _mainController.controller,
        physics: const NeverScrollableScrollPhysics(),
        scrollDirection: _mainController.useBottomNav ? .horizontal : .vertical,
        children: pages(),
      );
    } else if (Revamp.enabled) {
      child = Obx(
        () => _LazyTabStack(
          index: _mainController.selectedIndex.value,
          children: pages(),
        ),
      );
    } else {
      child = PageView(
        controller: _mainController.controller,
        physics: const NeverScrollableScrollPhysics(),
        children: pages(),
      );
    }

    if (_mainController.dockSearch && _mainController.hideBottomBar) {
      child = DockScrollWatcher(minimized: _dockMinimized, child: child);
    }

    Widget? sideBar;
    Widget? bottomNav;
    Widget? rail;
    final EdgeInsets padding;
    if (hasGlassRail) {
      // the rail floats over the page, so it can open over it; non-home tabs
      // keep clear of it while it is closed, and Home lets content pass under
      rail = _glassRail();
      padding = .only(
        top: fullBleedTop ? 0 : _padding.top,
        left: _padding.left,
        right: _padding.right,
      );
    } else if (_mainController.useBottomNav) {
      bottomNav = _bottomNav;
      if (bottomNav != null) {
        bottomNav = BackdropGroup(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: bottomNav,
          ),
        );
      }
      padding = _padding.copyWith(
        top: fullBleedTop ? 0 : null,
        bottom: 0,
      );
    } else {
      sideBar = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(
              color: _colorScheme.outline.withValues(alpha: 0.06),
            ),
          ),
        ),
        child: _sideBar(),
      );
      padding = .only(
        top: fullBleedTop ? 0 : _padding.top,
        right: _padding.right,
      );
    }

    child = MainLayout(
      sideBar: sideBar,
      bottomNav: bottomNav,
      body: Padding(padding: padding, child: child),
    );
    if (rail != null) {
      child = Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(top: 0, bottom: 0, left: 0, child: rail),
        ],
      );
    }
    child = Material(child: child);

    if (PlatformUtils.isMobile) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarBrightness: _colorScheme.brightness,
          statusBarIconBrightness: _colorScheme.brightness.reverse,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: _colorScheme.brightness.reverse,
        ),
        child: child,
      );
    }

    return child;
  }

  Widget _buildIcon({required NavigationBarType type, bool selected = false}) {
    final icon = Revamp.enabled
        ? UiIcons.nav(type)
        : selected
        ? type.selectIcon
        : type.icon;
    if (type == .dynamics) {
      return Obx(
        () {
          final dynCount = _mainController.dynCount.value;
          return Badge(
            isLabelVisible: dynCount > 0,
            label: _mainController.dynamicBadgeMode == .number
                ? Text(dynCount.toString())
                : null,
            padding: const .symmetric(horizontal: 6),
            child: icon,
          );
        },
      );
    }
    if (type == .mine) {
      return Obx(
        () => Badge(
          isLabelVisible: Update.latestRelease.value != null,
          child: icon,
        ),
      );
    }
    return icon;
  }

  Widget userAndSearchVertical() {
    return Column(
      children: [
        userAvatar(colorScheme: _colorScheme, mainController: _mainController),
        const SizedBox(height: 8),
        msgBadge(_mainController),
        IconButton(
          tooltip: '搜索',
          icon: const Icon(
            Icons.search_outlined,
            semanticLabel: '搜索',
          ),
          onPressed: () => Get.toNamed('/search'),
        ),
      ],
    );
  }
}

class _LazyTabStack extends StatefulWidget {
  const _LazyTabStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_LazyTabStack> createState() => _LazyTabStackState();
}

class _LazyTabStackState extends State<_LazyTabStack> {
  late List<bool> _built = _initBuilt();

  List<bool> _initBuilt() => List<bool>.generate(
    widget.children.length,
    (i) => i == widget.index,
  );

  @override
  void didUpdateWidget(covariant _LazyTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.children.length != widget.children.length) {
      _built = _initBuilt();
    } else if (widget.index >= 0 && widget.index < _built.length) {
      _built[widget.index] = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          if (_built[i])
            Offstage(
              offstage: i != widget.index,
              child: TickerMode(
                enabled: i == widget.index,
                child: widget.children[i],
              ),
            ),
      ],
    );
  }
}
