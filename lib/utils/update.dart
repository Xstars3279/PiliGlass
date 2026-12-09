import 'dart:io' show Platform;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/dialog/update_progress_dialog.dart';
import 'package:PiliPlus/common/widgets/simple_markdown.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

abstract final class Update {
  static final Rxn<Map> latestRelease = Rxn<Map>();
  static final RxBool isChecking = false.obs;

  static void ignoreVersion(String tag) {
    GStorage.setting.put(SettingBoxKey.ignoredUpdateVersion, tag);
    if ('${latestRelease.value?['tag_name'] ?? ''}' == tag) {
      latestRelease.value = null;
    }
    SmartDialog.showToast('已忽略版本 $tag');
  }
  /// Whether the release is newer than this build. PiliGlass's releases
  /// are tagged with the version (v0.1.1), so the versions are compared; a
  /// release's created_at is when it was tagged, always after the build,
  /// so by time a build would never be the latest.
  static bool _isNewer(Map data) {
    List<int>? parse(String name) {
      final parts = name.replaceFirst(RegExp('^v'), '').split('-').first;
      final nums = parts.split('.').map(int.tryParse).toList();
      return nums.contains(null) ? null : nums.cast<int>();
    }

    final latest = parse(data['tag_name'] ?? '');
    final current = parse(BuildConfig.versionName);
    if (latest != null && current != null) {
      for (var i = 0; i < latest.length || i < current.length; i++) {
        final a = i < latest.length ? latest[i] : 0;
        final b = i < current.length ? current[i] : 0;
        if (a != b) return a > b;
      }
      return false;
    }
    final time =
        DateTime.parse(data['created_at']).millisecondsSinceEpoch ~/ 1000;
    return BuildConfig.buildTime < time;
  }

  // 检查更新
  static Future<void> checkUpdate([bool isAuto = true, bool force = false]) async {
    if (kDebugMode || isChecking.value) return;
    if (!isAuto && !force && latestRelease.value != null) {
      openReleasePage(latestRelease.value!);
      return;
    }
    isChecking.value = true;
    try {
      final res = await Request().get(
        Api.latestApp,
        options: Options(
          headers: {'user-agent': BrowserUa.mob},
          extra: {'account': const NoAccount()},
        ),
      );
      if (res.data is Map || res.data.isEmpty) {
        if (!isAuto) {
          SmartDialog.showToast('检查更新失败，GitHub接口未返回数据，请检查网络');
        }
        return;
      }
      final data = res.data[0];
      if (!_isNewer(data)) {
        latestRelease.value = null;
        if (!isAuto) {
          SmartDialog.showToast('已是最新版本');
        }
      } else {
        final tag = '${data['tag_name'] ?? ''}';
        final ignored =
            GStorage.setting.get(SettingBoxKey.ignoredUpdateVersion) as String?;
        if (isAuto && ignored != null && ignored == tag) {
          latestRelease.value = null;
          return;
        }
        if (!isAuto) {
          await GStorage.setting.delete(SettingBoxKey.ignoredUpdateVersion);
        }
        latestRelease.value = data;
        if (!isAuto) {
          openReleasePage(data);
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('failed to check update: $e');
      if (!isAuto) {
        SmartDialog.showToast('检查更新失败，请检查网络');
      }
    } finally {
      isChecking.value = false;
    }
  }

  /// PiliGlass: the package for this phone, downloaded and installed in
  /// the app; the browser if there is none for it.
  static Future<void> _updateInApp(Map data) async {
    SmartDialog.dismiss();
    final abi = (await DeviceInfoPlugin().androidInfo).supportedAbis.first;
    Map? asset;
    for (final Map i in data['assets'] ?? const []) {
      if ((i['name'] as String).contains(abi)) {
        asset = i;
        break;
      }
    }
    if (asset == null) {
      onDownload(data);
      return;
    }
    SmartDialog.show(
      animationType: SmartAnimationType.centerFade_otherSlide,
      clickMaskDismiss: false,
      backType: SmartBackType.block,
      builder: (_) => UpdateProgressDialog(
        tag: '${data['tag_name']}',
        asset: asset!,
        onBrowser: () => onDownload(data),
      ),
    );
  }

  // 下载适用于当前系统的安装包
  static Future<void> onDownload(Map data, {String? ext}) async {
    SmartDialog.dismiss();
    try {
      void download(String plat) {
        if (data['assets'].isNotEmpty) {
          for (Map<String, dynamic> i in data['assets']) {
            final String name = i['name'];
            if (name.contains(plat) &&
                (ext == null || ext.isEmpty ? true : name.endsWith(ext))) {
              PageUtils.launchURL(i['browser_download_url']);
              return;
            }
          }
          throw UnsupportedError('platform not found: $plat');
        }
      }

      if (Platform.isAndroid) {
        // 获取设备信息
        AndroidDeviceInfo androidInfo = await DeviceInfoPlugin().androidInfo;
        // [arm64-v8a]
        download(androidInfo.supportedAbis.first);
      } else {
        download(Platform.operatingSystem);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('download error: $e');
      PageUtils.launchURL('${Constants.sourceCodeUrl}/releases/latest');
    }
  }

  static void openReleasePage(Map data) {
    Get.to(() => _ReleaseNotesPage(data: data));
  }
}

class _ReleaseNotesPage extends StatelessWidget {
  const _ReleaseNotesPage({required this.data});

  final Map data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final tag = '${data['tag_name'] ?? ''}';
    final body = '${data['body'] ?? ''}';
    final content = ListView(
      padding: EdgeInsets.fromLTRB(
        UiSpace.page,
        UiSpace.s12,
        UiSpace.page,
        padding.bottom + 96,
      ),
      children: [
        RevampGroup(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(UiSpace.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: UiSpace.s12,
              children: [
                Row(
                  children: [
                    Text('新版本 $tag', style: UiType.title),
                    const Spacer(),
                    Text(
                      '当前 ${BuildConfig.versionName}',
                      style: UiType.caption.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                SimpleMarkdown(body.isEmpty ? '暂无更新说明' : body),
                TextButton(
                  onPressed: () => PageUtils.launchURL(
                    '${Constants.sourceCodeUrl}/commits/main',
                  ),
                  child: const Text('点此查看完整更新 (commit) 内容'),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final bottomBar = Padding(
      padding: EdgeInsets.fromLTRB(
        UiSpace.page,
        UiSpace.s8,
        UiSpace.page,
        padding.bottom + UiSpace.s4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            spacing: UiSpace.s12,
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Update.onDownload(data),
                  child: const Text('GitHub 下载'),
                ),
              ),
              if (Platform.isAndroid)
                Expanded(
                  child: FilledButton(
                    onPressed: () => Update._updateInApp(data),
                    child: const Text('立即更新'),
                  ),
                ),
            ],
          ),
          TextButton(
            onPressed: () {
              Update.ignoreVersion(tag);
              Get.back();
            },
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: Theme.of(context).colorScheme.outline,
            ),
            child: const Text('忽略此版本'),
          ),
        ],
      ),
    );

    if (Revamp.enabled) {
      return Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            RevampLargeAppBar(title: '发现新版本 $tag'),
          ],
          body: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: content,
          ),
        ),
        bottomNavigationBar: bottomBar,
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('发现新版本 $tag')),
      body: content,
      bottomNavigationBar: bottomBar,
    );
  }
}
