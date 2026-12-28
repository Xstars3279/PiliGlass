import 'dart:async';
import 'dart:io';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/assets.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/dialog/export_import.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/flutter/list_tile.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/services/logger.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/android/bindings.g.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/cache_manager.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/update.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:material_ui/material_ui.dart' hide ListTile;

class AboutPage extends StatefulWidget {
  const AboutPage({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final currentVersion =
      '${BuildConfig.versionName}+${BuildConfig.versionCode}';
  RxString cacheSize = ''.obs;

  late int _pressCount = 0;

  @override
  void initState() {
    super.initState();
    getCacheSize();
  }

  @override
  void dispose() {
    cacheSize.close();
    super.dispose();
  }

  void getCacheSize() {
    CacheManager.loadApplicationCache().then((res) {
      if (mounted) {
        cacheSize.value = res.formatSize;
      }
    });
  }

  void _showDialog() => showGlassDialog(
    context: context,
    builder: (context) => GlassAlertDialog(
      constraints: Style.dialogFixedConstraints,
      content: TextField(
        autofocus: true,
        onSubmitted: (value) {
          Get.back();
          if (value.isNotEmpty) {
            PiliScheme.routePushFromUrl(value);
          }
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const style = TextStyle(fontSize: 15);
    final outline = theme.colorScheme.outline;
    final subTitleStyle = TextStyle(fontSize: 13, color: outline);
    final showAppBar = widget.showAppBar;
    final padding = MediaQuery.viewPaddingOf(context);
    final children = <Widget>[
      GestureDetector(
        onTap: () {
          if (++_pressCount == 5) {
            _pressCount = 0;
            _showDialog();
          }
        },
        onSecondaryTap: PlatformUtils.isDesktop ? _showDialog : null,
        child: Image.asset(
          width: 150,
          height: 150,
          excludeFromSemantics: true,
          cacheWidth: 150.cacheSize(context),
          Assets.logo,
        ),
      ),
      ListTile(
        title: Text(
          Constants.appName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium!.copyWith(height: 2),
        ),
        subtitle: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              // GPL-3.0: say whose work this builds on
              '基于 PiliPlus 的B站第三方客户端',
              style: TextStyle(color: outline),
              semanticsLabel: '与你一起，发现不一样的世界',
            ),
            const Icon(
              Icons.accessibility_new,
              semanticLabel: "无障碍适配",
              size: 18,
            ),
          ],
        ),
      ),
      ..._group([
        ListTile(
          onLongPress: () => Utils.copyText(currentVersion),
          onSecondaryTap: PlatformUtils.isMobile
              ? null
              : () => Utils.copyText(currentVersion),
          title: const Text('当前版本'),
          leading: revampLeading(const Icon(Icons.commit_outlined)),
          trailing: Text(
            currentVersion,
            style: subTitleStyle,
          ),
        ),
        Obx(() {
          final checking = Update.isChecking.value;
          final latest = Update.latestRelease.value;
          return ListTile(
            onTap: checking
                ? null
                : latest != null
                ? () => Update.openReleasePage(latest)
                : () => Update.checkUpdate(false),
            onLongPress: checking ? null : () => Update.checkUpdate(false, true),
            leading: revampLeading(const Icon(Icons.system_update_outlined)),
            title: Text(latest != null ? '发现新版本' : '检查更新'),
            subtitle: checking
                ? const Text('正在检查更新...', style: TextStyle(fontSize: 13))
                : latest != null
                ? Text(
                    '点击查看 ${latest['tag_name']} 更新内容',
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.primary,
                    ),
                  )
                : null,
            trailing: checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : latest != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(12),
                          ),
                        ),
                        child: Text(
                          '${latest['tag_name']}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  )
                : Icon(Icons.arrow_forward, size: 16, color: outline),
          );
        }),
        ListTile(
          title: Text(
            '''
Build Time: ${DateFormatUtils.format(BuildConfig.buildTime, format: DateFormatUtils.longFormatDs)}
Commit Hash: ${BuildConfig.commitHash}''',
            style: const TextStyle(fontSize: 14),
          ),
          leading: revampLeading(const Icon(Icons.info_outline)),
          onTap: () => PageUtils.launchURL(
            '${Constants.sourceCodeUrl}/commit/${BuildConfig.commitHash}',
          ),
          onLongPress: () => Utils.copyText(BuildConfig.commitHash),
          onSecondaryTap: PlatformUtils.isMobile
              ? null
              : () => Utils.copyText(BuildConfig.commitHash),
        ),
      ]),
      if (!Revamp.enabled)
        Divider(
          thickness: 1,
          height: 30,
          color: theme.colorScheme.outlineVariant,
        ),
      ..._group([
        ListTile(
          onTap: () => PageUtils.launchURL(Constants.sourceCodeUrl),
          leading: revampLeading(const Icon(Icons.code)),
          title: const Text('Source Code'),
          subtitle: Text(Constants.sourceCodeUrl, style: subTitleStyle),
        ),
        // GPL-3.0 §5d and Apache-2.0 §4a: the app shows its legal notices
        // and the licenses of the code it contains
        ListTile(
          onTap: () => showLicensePage(
            context: context,
            applicationName: Constants.appName,
            applicationVersion: currentVersion,
            applicationLegalese:
                'Copyright (C) 2026 Xstars3279\n'
                '基于 PiliPlus 修改，以 GPL-3.0 协议开源，不提供任何担保。',
          ),
          leading: revampLeading(const Icon(Icons.gavel_outlined)),
          title: const Text('开源许可'),
          subtitle: Text('本应用及所用开源项目的协议', style: subTitleStyle),
          trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
        ),
        if (Platform.isAndroid)
          ListTile(
            onTap: AndroidHelper.openLinkVerifySettings,
            leading: revampLeading(const Icon(MdiIcons.linkBoxOutline)),
            title: const Text('打开受支持的链接'),
            trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
          ),
        ListTile(
          onTap: () => PageUtils.launchURL('${Constants.sourceCodeUrl}/issues'),
          leading: revampLeading(const Icon(Icons.feedback_outlined)),
          title: const Text('问题反馈'),
          trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
        ),
        ListTile(
          onTap: () => Get.toNamed('/logs'),
          onLongPress: LoggerUtils.clearLogs,
          onSecondaryTap: PlatformUtils.isMobile ? null : LoggerUtils.clearLogs,
          leading: revampLeading(const Icon(Icons.bug_report_outlined)),
          title: const Text('错误日志'),
          subtitle: Text('长按清除日志', style: subTitleStyle),
          trailing: Icon(Icons.arrow_forward, size: 16, color: outline),
        ),
      ]),
      ..._group([
        ListTile(
          onTap: () {
            if (cacheSize.value.isNotEmpty) {
              showConfirmDialog(
                context: context,
                title: const Text('提示'),
                content: const Text('该操作将清除图片及网络请求缓存数据，确认清除？'),
                onConfirm: () async {
                  SmartDialog.showLoading(msg: '正在清除...');
                  try {
                    await CacheManager.clearLibraryCache();
                    SmartDialog.showToast('清除成功');
                  } catch (err) {
                    SmartDialog.showToast(err.toString());
                  } finally {
                    SmartDialog.dismiss();
                  }
                  getCacheSize();
                },
              );
            }
          },
          leading: revampLeading(const Icon(Icons.delete_outline)),
          title: const Text('清除缓存'),
          subtitle: Obx(
            () => Text(
              '图片及网络缓存 ${cacheSize.value}',
              style: subTitleStyle,
            ),
          ),
        ),
        ListTile(
          title: const Text('导入/导出登录信息'),
          leading: revampLeading(const Icon(Icons.import_export_outlined)),
          onTap: () => showImportExportDialog<Map<String, dynamic>>(
            context,
            title: '登录信息',
            localFileName: () => 'account',
            onExport: () => Utils.jsonEncoder.convert(Accounts.account.toMap()),
            onImport: Accounts.importJsonAccount,
          ),
        ),
        ListTile(
          title: const Text('导入/导出设置'),
          dense: false,
          leading: revampLeading(const Icon(Icons.import_export_outlined)),
          onTap: () => showImportExportDialog<Map<String, dynamic>>(
            context,
            title: '设置',
            localFileName: () => 'setting_${DeviceUtils.platformName}',
            onExport: GStorage.exportAllSettings,
            onImport: GStorage.importAllJsonSettings,
          ),
        ),
        ListTile(
          title: const Text('导入/导出所有数据'),
          dense: false,
          leading: revampLeading(const Icon(Icons.archive_outlined)),
          onTap: () => showDataImportExportDialog(context),
        ),
        ListTile(
          title: const Text('重置所有设置'),
          leading: revampLeading(
            const Icon(Icons.settings_backup_restore_outlined),
          ),
          onTap: () => showGlassDialog(
            context: context,
            builder: (context) {
              return GlassSimpleDialog(
                clipBehavior: Clip.hardEdge,
                title: const Text('是否重置所有设置？'),
                children: [
                  DialogOption(
                    onPressed: () async {
                      Get.back();
                      await Future.wait([
                        GStorage.setting.clear(),
                        GStorage.video.clear(),
                      ]);
                      SmartDialog.showToast('重置成功');
                    },
                    child: const Text('重置可导出的设置', style: style),
                  ),
                  DialogOption(
                    onPressed: () async {
                      Get.back();
                      await GStorage.clear();
                      SmartDialog.showToast('重置成功');
                    },
                    child: const Text('重置所有数据（含登录信息）', style: style),
                  ),
                ],
              );
            },
          ),
        ),
      ]),
    ];
    final listPadding = EdgeInsets.only(
      left: showAppBar ? padding.left : 0,
      right: showAppBar ? padding.right : 0,
      bottom: padding.bottom + 100,
    );
    return SimpleScaffold(
      appBar: showAppBar && !Revamp.enabled
          ? AppBar(title: const Text('关于'))
          : null,
      body: Revamp.enabled
          // large title that collapses as the page scrolls
          ? CustomScrollView(
              slivers: [
                RevampLargeAppBar(title: '关于', implyLeading: showAppBar),
                SliverPadding(
                  padding: listPadding,
                  sliver: SliverList.list(children: children),
                ),
              ],
            )
          : ListView(padding: listPadding, children: children),
    );
  }

  /// With the redesign, related rows sit in one rounded group.
  List<Widget> _group(List<Widget> rows) =>
      Revamp.enabled ? [RevampGroup(child: Column(children: rows))] : rows;
}
