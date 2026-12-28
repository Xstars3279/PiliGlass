import 'package:PiliPlus/common/glass_features.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/pages/extreme_glass_settings.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/slider_dialog.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// 设置 › PiliGlass 特性: what PiliGlass adds to PiliPlus, each with its
/// own switch, in groups. See [GlassFeatures].
const List<(String, List<SettingsModel>)> glassSettingGroups = [
  (
    '界面',
    [
      SwitchModel(
        title: '新界面',
        leading: Icon(Icons.water_drop_outlined),
        setKey: SettingBoxKey.liquidGlassNavBar,
        defaultVal: true,
        needReboot: true,
      ),
      NormalModel(
        title: '底栏大小',
        leading: Icon(Icons.height_outlined),
        getSubtitle: _dockSizeSubtitle,
        onTap: _showDockSizeDialog,
      ),
      SwitchModel(
        title: '平板/横屏玻璃侧栏',
        leading: Icon(Icons.view_sidebar_outlined),
        setKey: GlassFeatures.railKey,
        defaultVal: true,
        needReboot: true,
      ),
      NormalModel(
        title: '侧栏切换宽度',
        leading: Icon(Icons.width_normal_outlined),
        getSubtitle: _railWidthSubtitle,
        onTap: _showRailWidthDialog,
      ),
      SwitchModel(
        title: '顶栏标签居中',
        leading: Icon(Icons.align_horizontal_center_outlined),
        setKey: GlassFeatures.centerTabsKey,
        defaultVal: true,
        onChanged: GlassFeatures.setCenterTabs,
      ),
      SwitchModel(
        title: '评论玻璃面板',
        leading: Icon(Icons.comment_outlined),
        setKey: GlassFeatures.commentSheetKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '全屏底部弹幕栏',
        leading: Icon(Icons.subtitles_outlined),
        setKey: GlassFeatures.danmakuBarKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '封面取色氛围背景',
        leading: Icon(Icons.gradient_outlined),
        setKey: GlassFeatures.ambientKey,
        defaultVal: true,
        needReboot: true,
      ),
    ],
  ),
  (
    '玻璃效果',
    [
      NormalModel(
        title: '透明效果',
        leading: Icon(Icons.lens_blur_outlined),
        getSubtitle: _glassLevelSubtitle,
        onTap: _showGlassLevelDialog,
      ),
      NormalModel(
        title: '极致液态玻璃微调',
        leading: Icon(Icons.tune_outlined),
        getSubtitle: _extremeGlassSubtitle,
        onTap: _openExtremeGlassPage,
      ),
      SwitchModel(
        title: '玻璃提示框',
        leading: Icon(Icons.chat_bubble_outline),
        setKey: GlassFeatures.toastKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '玻璃下拉刷新球',
        leading: Icon(Icons.refresh_outlined),
        setKey: GlassFeatures.refreshBallKey,
        defaultVal: true,
        needReboot: true,
      ),
    ],
  ),
  (
    '动效',
    [
      SwitchModel(
        title: '流畅页面转场',
        subtitle: '全局右滑返回；开启时覆盖系统过渡动画',
        leading: Icon(Icons.swipe_right_outlined),
        setKey: SettingBoxKey.modernPageTransition,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '预测性返回动画',
        subtitle: '关闭「流畅页面转场」后生效',
        leading: Icon(Icons.swipe_left_outlined),
        setKey: SettingBoxKey.predictiveBack,
        defaultVal: false,
        needReboot: true,
      ),
      SwitchModel(
        title: '卡片弹簧升起',
        leading: Icon(Icons.view_agenda_outlined),
        setKey: GlassFeatures.riseInKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '按压回弹',
        leading: Icon(Icons.touch_app_outlined),
        setKey: GlassFeatures.pressKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '封面飞入播放器',
        leading: Icon(Icons.flight_takeoff_outlined),
        setKey: GlassFeatures.coverHeroKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '弹窗弹簧',
        leading: Icon(Icons.vertical_align_top_outlined),
        setKey: GlassFeatures.sheetSpringKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '图片放大弹簧',
        leading: Icon(Icons.zoom_out_map_outlined),
        setKey: GlassFeatures.imageSpringKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '三连弹跳',
        leading: Icon(Icons.thumb_up_outlined),
        setKey: GlassFeatures.actionPopKey,
        defaultVal: true,
        needReboot: true,
      ),
      SwitchModel(
        title: '果冻开关',
        leading: Icon(MdiIcons.toggleSwitchOutline),
        setKey: GlassFeatures.jellySwitchKey,
        defaultVal: true,
        needReboot: true,
      ),
    ],
  ),
  (
    '更新',
    [
      SwitchModel(
        title: '更新下载使用安全 DNS',
        leading: Icon(Icons.dns_outlined),
        setKey: GlassFeatures.updateDohKey,
        defaultVal: true,
      ),
    ],
  ),
  (
    '调试',
    [
      SwitchModel(
        title: '实时帧率浮窗',
        leading: Icon(Icons.speed_outlined),
        setKey: GlassFeatures.fpsOverlayKey,
        defaultVal: false,
        onChanged: GlassFeatures.setFpsOverlay,
      ),
    ],
  ),
];

/// all of them in one list, for the settings search
final List<SettingsModel> glassSettings = [
  for (final (_, models) in glassSettingGroups) ...models,
];

String _extremeGlassSubtitle() {
  if (UiGlass.level != UiGlassLevel.extreme) {
    return '需将「透明效果」设为「极致」并重启后才能进入';
  }
  return '壳体模糊 ${UiGlass.extremeShellBlur.toStringAsFixed(1)} · '
      '不透明 ${(UiGlass.extremeShellAlpha * 100).round()}% · '
      '折射 ${UiGlass.extremeRefractionScale.toStringAsFixed(1)}x';
}

Future<void> _openExtremeGlassPage(
  BuildContext context,
  VoidCallback setState,
) async {
  if (UiGlass.level != UiGlassLevel.extreme) {
    SmartDialog.showToast('请先将“透明效果”设为“极致”并重启软件');
    return;
  }
  await Get.to(() => const ExtremeGlassPage());
  setState();
}

/// as set, while [UiGlass.level] keeps what the app started with
UiGlassLevel _glassLevelNow() =>
    UiGlassLevel.values[(GStorage.setting.get(
      UiGlass.key,
      defaultValue: UiGlassLevel.enhanced.index,
    ) as int).clamp(0, UiGlassLevel.values.length - 1)];

String _glassLevelSubtitle() => _glassLevelNow().label;

Future<void> _showGlassLevelDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showGlassDialog<UiGlassLevel>(
    context: context,
    builder: (context) => SelectDialog<UiGlassLevel>(
      title: '透明效果',
      value: _glassLevelNow(),
      values: [for (final e in UiGlassLevel.values) (e, e.label)],
    ),
  );
  if (res != null) {
    await GStorage.setting.put(UiGlass.key, res.index);
    SmartDialog.showToast('重启生效');
    setState();
    Get.forceAppUpdate();
  }
}

/// as set, while [GlassFeatures.railWidth] keeps what the app started with
double _railWidthNow() =>
    (GStorage.setting.get(GlassFeatures.railWidthKey, defaultValue: 0) as num)
        .toDouble();

String _railWidthSubtitle() {
  final width = _railWidthNow();
  final window = Get.context == null
      ? ''
      : '（当前宽 ${MediaQuery.widthOf(Get.context!).round()}dp）';
  return width > 0 ? '≥ ${width.round()}dp 时用侧栏$window' : '自动$window';
}

Future<void> _showRailWidthDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showGlassDialog<double>(
    context: context,
    builder: (context) => SliderDialog(
      title: const Text('侧栏切换宽度（0 为自动）'),
      value: _railWidthNow(),
      min: 0,
      max: 1200,
      divisions: 60,
      precise: 0,
      suffix: 'dp',
    ),
  );
  if (res != null) {
    await GStorage.setting.put(GlassFeatures.railWidthKey, res);
    SmartDialog.showToast('重启生效');
    setState();
  }
}

String _dockSizeSubtitle() => UiGlass.dockSize.label;

Future<void> _showDockSizeDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showGlassDialog<DockSizeLevel>(
    context: context,
    builder: (context) => SelectDialog<DockSizeLevel>(
      title: '底栏大小',
      value: UiGlass.dockSize,
      values: [for (final e in DockSizeLevel.values) (e, e.label)],
    ),
  );
  if (res != null) {
    await UiGlass.setDockSize(res);
    setState();
    Get.forceAppUpdate();
  }
}
