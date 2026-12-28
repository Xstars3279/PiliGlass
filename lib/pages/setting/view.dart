import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:PiliPlus/pages/setting/pages/ai_subtitle_page.dart';
import 'package:PiliPlus/pages/setting/pages/glass_features.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/widgets/icon/custom_icons.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/http/login.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/about/view.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/pages/setting/widgets/multi_select_dialog.dart';
import 'package:PiliPlus/pages/webdav/view.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class _SettingsModel {
  final SettingType type;
  final String? subtitle;
  final Icon icon;

  const _SettingsModel({
    required this.type,
    this.subtitle,
    required this.icon,
  });
}

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  late SettingType _type = .privacySetting;
  final RxBool _noAccount = Accounts.account.isEmpty.obs;
  late bool _isPortrait;
  late ThemeData theme;

  static const List<_SettingsModel> _items = [
    _SettingsModel(
      type: .glassSetting,
      subtitle: '液态玻璃、弹簧动效等 PiliGlass 新功能的开关',
      icon: Icon(Icons.water_drop_outlined),
    ),
    _SettingsModel(
      type: .privacySetting,
      subtitle: '账号、黑名单',
      icon: Icon(Icons.privacy_tip_outlined),
    ),
    _SettingsModel(
      type: .recommendSetting,
      subtitle: '推荐来源（web/app）、刷新保留内容、过滤器',
      icon: Icon(Icons.explore_outlined),
    ),
    _SettingsModel(
      type: .videoSetting,
      subtitle: '画质、音质、解码、缓冲、音频输出等',
      icon: Icon(Icons.video_settings_outlined),
    ),
    _SettingsModel(
      type: .playSetting,
      subtitle: '双击/长按、全屏、后台播放、弹幕、字幕、底部进度条等',
      icon: Icon(Icons.touch_app_outlined),
    ),
    _SettingsModel(
      type: .dmSetting,
      subtitle: '点击弹幕、弹幕行高、彩色弹幕、合并弹幕',
      icon: Icon(CustomIcons.dm_settings),
    ),
    _SettingsModel(
      type: .downloadSetting,
      subtitle: '默认下载路径、MP4合并导出说明',
      icon: Icon(Icons.download_outlined),
    ),
    _SettingsModel(
      type: .replySetting,
      subtitle: '过滤、屏蔽、记录、默认展示等',
      icon: Icon(Icons.comment_outlined),
    ),
    _SettingsModel(
      type: .dynSetting,
      subtitle: '过滤、屏蔽、默认展示等',
      icon: Icon(CustomIcons.motion_photos_on_outlined),
    ),
    _SettingsModel(
      type: .styleSetting,
      subtitle: '横屏适配（平板）、侧栏、列宽、首页、动态红点、主题、字号、图片、帧率等',
      icon: Icon(Icons.style_outlined),
    ),
    _SettingsModel(
      type: .extraSetting,
      subtitle: '震动、搜索、收藏、评论、动态、代理、更新检查等',
      icon: Icon(Icons.extension_outlined),
    ),
    _SettingsModel(
      type: .aiSubtitleSetting,
      subtitle: '云端 API 配置、识别语言、字幕缓存管理',
      icon: Icon(Icons.subtitles_outlined),
    ),
    _SettingsModel(
      type: .webdavSetting,
      icon: Icon(MdiIcons.databaseCogOutline),
    ),
    _SettingsModel(
      type: .about,
      icon: Icon(Icons.info_outline),
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    theme = Theme.of(context);
    _isPortrait = MediaQuery.isPortraitOf(context);
  }

  /// Large title that collapses as the list scrolls, and the entries in
  /// rounded groups: the settings, the account, about.
  Widget _buildRevamp() => Scaffold(body: _revampList());

  /// The same list on the left of a wide screen, and the chosen settings on
  /// the right, with a large title of their own and in a group too, the way
  /// a tablet's system settings look.
  Widget _buildRevampWide() {
    final padding = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      body: Row(
        crossAxisAlignment: .start,
        children: [
          Expanded(
            flex: 4,
            child: Padding(
              padding: .only(left: padding.left),
              child: _revampList(),
            ),
          ),
          Expanded(
            flex: 6,
            child: Padding(
              padding: .only(right: padding.right),
              child: switch (_type) {
                .webdavSetting => const WebDavSettingPage(showAppBar: false),
                .aiSubtitleSetting => const AiSubtitleSettingPage(
                  showAppBar: false,
                ),
                .about => const AboutPage(showAppBar: false),
                .glassSetting => const GlassFeaturesPage(showAppBar: false),
                _ => CommonSetting(settingType: _type, showAppBar: false),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _revampList() {
    final colorScheme = theme.colorScheme;
    final titleStyle = UiType.settingTitle.copyWith(
      color: colorScheme.onSurface,
    );
    final subTitleStyle = UiType.settingSubtitle.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final chevron = Icon(
      Icons.chevron_right_rounded,
      size: 20,
      color: colorScheme.onSurfaceVariant,
    );
    _SettingsModel item(SettingType type) =>
        _items.firstWhere((e) => e.type == type);
    Widget tile(SettingType type, {bool showSubtitle = false}) {
      final model = item(type);
      return ListTile(
        // on a wide screen, the one shown on the right, in the tabs' pill
        tileColor: !_isPortrait && type == _type
            ? colorScheme.surfaceContainerHighest
            : null,
        onTap: () => _toPage(type),
        leading: RevampIconTile(icon: model.icon),
        title: Text(type.title, style: titleStyle),
        subtitle: !showSubtitle || model.subtitle == null
            ? null
            : Text(
                model.subtitle!,
                style: subTitleStyle,
                maxLines: 1,
                overflow: .ellipsis,
              ),
        trailing: type == .about
            ? Obx(
                () => Row(
                  mainAxisSize: .min,
                  spacing: 6,
                  children: [
                    if (Update.latestRelease.value != null)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (_isPortrait) chevron,
                  ],
                ),
              )
            : _isPortrait
            ? chevron
            : null,
      );
    }

    // a small label above a group, as in the system settings
    Widget section(String label, List<SettingType> types) => SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: .start,
        children: [
          RevampGroupLabel(label),
          RevampGroup(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: RevampSeparatedColumn(
                children: types.map(tile).toList(),
              ),
            ),
          ),
        ],
      ),
    );
    final padding = MediaQuery.viewPaddingOf(context);
    return CustomScrollView(
      slivers: [
        const RevampLargeAppBar(title: '设置'),
        SliverToBoxAdapter(child: _revampSearch()),
        SliverToBoxAdapter(child: _revampAccount(titleStyle, chevron)),
        // what PiliGlass adds, on its own above upstream's settings
        SliverToBoxAdapter(child: RevampGroup(child: tile(.glassSetting))),
        section('内容', const [
          .privacySetting,
          .recommendSetting,
          .replySetting,
          .dynSetting,
        ]),
        section('播放与下载', const [
          .videoSetting,
          .playSetting,
          .dmSetting,
          .downloadSetting,
        ]),
        section('外观与其他', const [
          .styleSetting,
          .extraSetting,
          .aiSubtitleSetting,
          .webdavSetting,
        ]),
        SliverToBoxAdapter(
          child: RevampGroup(child: tile(.about, showSubtitle: false)),
        ),
        // signing out at the very end, on its own, in red
        SliverToBoxAdapter(
          child: Obx(
            () => _noAccount.value
                ? const SizedBox.shrink()
                : RevampGroup(
                    child: ListTile(
                      onTap: () => _logoutDialog(context),
                      leading: Icon(
                        Icons.logout_rounded,
                        color: colorScheme.error,
                      ),
                      title: Text(
                        '退出登录',
                        style: UiType.body.copyWith(color: colorScheme.error),
                      ),
                    ),
                  ),
          ),
        ),
        SliverPadding(padding: EdgeInsets.only(bottom: padding.bottom + 60)),
      ],
    );
  }

  /// A field-like white capsule on the page that opens the settings search.
  Widget _revampSearch() {
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const .fromLTRB(16, 0, 16, 12),
      child: Material(
        color: Revamp.onPage(colorScheme),
        shape: const StadiumBorder(),
        clipBehavior: .antiAlias,
        child: InkWell(
          onTap: () => Get.toNamed('/settingsSearch'),
          child: Padding(
            padding: const .symmetric(horizontal: 16, vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                Icon(
                  Icons.search,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                Text(
                  '搜索设置',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The account on top, like the system settings' own card: who is
  /// signed in, switching account, signing out.
  Widget _revampAccount(TextStyle titleStyle, Widget chevron) {
    final colorScheme = theme.colorScheme;
    final account = Get.find<AccountService>();
    final face = account.face;
    return RevampGroup(
      child: Column(
        children: [
          ListTile(
            contentPadding: const .symmetric(
              horizontal: UiSpace.card,
              vertical: UiSpace.s12,
            ),
            onTap: () => LoginPageController.switchAccountDialog(context),
            leading: Obx(
              () => face.value.isEmpty
                  ? CircleAvatar(
                      radius: 24,
                      backgroundColor: colorScheme.surfaceContainerHigh,
                      child: Icon(
                        Icons.person_outline,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    )
                  : NetworkImgLayer(
                      src: face.value,
                      width: 48,
                      height: 48,
                      type: .avatar,
                    ),
            ),
            // read again when the account changes or signs out, like the
            // avatar
            title: Obx(() {
              face.value;
              final user = account.isLogin.value ? Pref.userInfoCache : null;
              return Text(
                user?.uname ?? '未登录',
                style: UiType.bodyStrong.copyWith(color: colorScheme.onSurface),
              );
            }),
            subtitle: Text(
              '切换账号',
              style: UiType.caption.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            trailing: chevron,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Revamp.enabled) {
      return _isPortrait ? _buildRevamp() : _buildRevampWide();
    }
    return SimpleScaffold(
      appBar: AppBar(
        title: _isPortrait ? const Text('设置') : Text(_type.title),
      ),
      body: ViewSafeArea.horizontal(
        child: _isPortrait
            ? _buildList(theme)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: _buildList(theme),
                  ),
                  VerticalDivider(
                    width: 1,
                    color: theme.colorScheme.outline.withValues(alpha: 0.1),
                  ),
                  Expanded(
                    flex: 6,
                    child: switch (_type) {
                      .webdavSetting => const WebDavSettingPage(
                        showAppBar: false,
                      ),
                      .aiSubtitleSetting => const AiSubtitleSettingPage(
                        showAppBar: false,
                      ),
                      .about => const AboutPage(showAppBar: false),
                      .glassSetting => const GlassFeaturesPage(
                        showAppBar: false,
                      ),
                      _ => CommonSetting(settingType: _type, showAppBar: false),
                    },
                  ),
                ],
              ),
      ),
    );
  }

  @override
  void dispose() {
    _noAccount.close();
    super.dispose();
  }

  void _toPage(SettingType type) {
    if (_isPortrait) {
      Get.to(
        () => switch (type) {
          .webdavSetting => const WebDavSettingPage(),
          .aiSubtitleSetting => const AiSubtitleSettingPage(),
          .about => const AboutPage(),
          .glassSetting => const GlassFeaturesPage(),
          _ => CommonSetting(settingType: type),
        },
      );
    } else {
      _type = type;
      setState(() {});
    }
  }

  Color? _getTileColor(ThemeData theme, SettingType type) {
    if (_isPortrait) {
      return null;
    } else {
      return type == _type ? theme.colorScheme.onInverseSurface : null;
    }
  }

  Widget _buildList(ThemeData theme) {
    final padding = MediaQuery.viewPaddingOf(context);
    TextStyle titleStyle = theme.textTheme.titleMedium!;
    TextStyle subTitleStyle = theme.textTheme.labelMedium!.copyWith(
      color: theme.colorScheme.outline,
    );
    return ListView(
      padding: EdgeInsets.only(bottom: padding.bottom + 100),
      children: [
        _buildSearchItem(theme),
        ..._items
            .take(_items.length - 1)
            .map(
              (item) => ListTile(
                tileColor: _getTileColor(theme, item.type),
                onTap: () => _toPage(item.type),
                leading: item.icon,
                title: Text(item.type.title, style: titleStyle),
                subtitle: item.subtitle == null
                    ? null
                    : Text(item.subtitle!, style: subTitleStyle),
              ),
            ),
        ListTile(
          onTap: () => LoginPageController.switchAccountDialog(context),
          leading: const Icon(Icons.switch_account_outlined),
          title: Text('切换账号', style: titleStyle),
        ),
        Obx(
          () => _noAccount.value
              ? const SizedBox.shrink()
              : ListTile(
                  leading: const Icon(Icons.logout_outlined),
                  onTap: () => _logoutDialog(context),
                  title: Text('退出登录', style: titleStyle),
                ),
        ),
        ListTile(
          tileColor: _getTileColor(theme, _items.last.type),
          onTap: () => _toPage(_items.last.type),
          leading: _items.last.icon,
          title: Text(_items.last.type.title, style: titleStyle),
          trailing: Obx(
            () => Update.latestRelease.value != null
                ? Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  Future<void> _removeAccounts(Set<LoginAccount> accounts) async {
    await Accounts.deleteAll(accounts);
    if (mounted) _noAccount.value = Accounts.account.isEmpty;
  }

  static Future<LoginAccount?> _logoutWrapper(LoginAccount account) async {
    try {
      final res = await LoginHttp.logout(account);
      return res.isSuccess ? account : null;
    } catch (e, s) {
      Utils.reportError(e, s);
      return null;
    }
  }

  Future<void> _logoutDialog(BuildContext context) async {
    final result = await showGlassDialog<Set<LoginAccount>>(
      context: context,
      builder: (context) => MultiSelectDialog<LoginAccount>(
        title: '选择要登出的账号uid',
        initValues: const Iterable.empty(),
        values: {
          for (final i in Accounts.account.values) i: i.mid.toString(),
        },
      ),
    );
    if (!context.mounted || result == null || result.isEmpty) return;

    showGlassDialog(
      context: context,
      builder: (context) {
        return GlassAlertDialog(
          title: const Text('提示'),
          content: Text(
            "确认要退出以下账号登录吗\n\n${result.map((i) => i.mid).join('\n')}",
          ),
          actions: [
            TextButton(
              onPressed: Get.back,
              child: Text(
                '点错了',
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                _removeAccounts(result);
              },
              child: Text(
                '仅登出',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
            TextButton(
              onPressed: () async {
                SmartDialog.showLoading();
                final res = await Future.wait(result.map(_logoutWrapper));
                SmartDialog.dismiss();
                final logoutAccounts = res.nonNulls.toSet();
                if (logoutAccounts.isEmpty) {
                  SmartDialog.showToast('所选账号均退出登录失败');
                } else {
                  Get.back();
                  _removeAccounts(logoutAccounts);
                  if (logoutAccounts.length != result.length) {
                    result.removeWhere(logoutAccounts.contains);
                    SmartDialog.showToast(
                      '账号 ${result.map((i) => i.mid).join(",")} 退出登录失败',
                    );
                  }
                }
              },
              child: const Text('确认'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchItem(ThemeData theme) => Padding(
    padding: const EdgeInsets.only(
      left: 16,
      right: 16,
      bottom: 8,
    ),
    child: Material(
      color: theme.colorScheme.onInverseSurface,
      borderRadius: const BorderRadius.all(Radius.circular(50)),
      child: InkWell(
        onTap: () => Get.toNamed('/settingsSearch'),
        borderRadius: const BorderRadius.all(Radius.circular(50)),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  size: 18,
                  applyTextScaling: true,
                  Icons.search,
                ),
                Text(
                  ' 搜索',
                  style: TextStyle(height: 1),
                  strutStyle: StrutStyle(height: 1, leading: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
