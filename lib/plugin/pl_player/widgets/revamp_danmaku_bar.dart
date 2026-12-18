import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/revamp_player_metrics.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// The middle of the full screen controls in the redesign: a field to send
/// a danmaku, as in the official app, the switch to show them, and their
/// settings, all on the smoked glass of the other buttons over the video.
/// Showing or hiding danmaku from the redesign's own buttons, the way the
/// player's header does it: kept for next time unless the player's settings
/// are only for this video.
extension RevampDanmakuToggle on PlPlayerController {
  void toggleDanmaku() {
    final on = !enableShowDanmaku.value;
    enableShowDanmaku.value = on;
    if (!tempPlayerConf) {
      GStorage.setting.put(SettingBoxKey.enableShowDanmaku, on);
    }
  }
}

class RevampDanmakuBar extends StatelessWidget {
  const RevampDanmakuBar({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onSettings,
  });

  final PlPlayerController controller;
  final VoidCallback onSend;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final maxBarWidth = math.min(360.0, MediaQuery.sizeOf(context).width * 0.42);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxBarWidth),
        child: Row(
          spacing: RevampPlayerMetrics.compactGap,
          children: [
            Obx(() {
              final on = controller.enableShowDanmaku.value;
              return IconButton(
                tooltip: '${on ? '关闭' : '开启'}弹幕',
                style: RevampPlayerMetrics.compactButtonStyle,
                onPressed: controller.toggleDanmaku,
                icon: Icon(
                  on ? CustomIcons.dm_on : CustomIcons.dm_off,
                  size: RevampPlayerMetrics.compactIconSize,
                  color: white,
                ),
              );
            }),
            Expanded(
              child: SizedBox(
                // A compact 32dp capsule; other pages keep their taller fields.
                height: RevampPlayerMetrics.danmakuFieldHeight,
                child: DecoratedBox(
                  decoration: const ShapeDecoration(
                    color: Color(0x29FFFFFF),
                    shape: StadiumBorder(),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onSend,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          spacing: 8,
                          children: [
                            Icon(Icons.edit_outlined, size: 16, color: white),
                            Flexible(
                              child: Text(
                                '发个友善的弹幕见证当下',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xB3FFFFFF),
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
            IconButton(
              tooltip: '弹幕设置',
              style: RevampPlayerMetrics.compactButtonStyle,
              onPressed: onSettings,
              icon: const Icon(
                CustomIcons.dm_settings,
                size: RevampPlayerMetrics.compactIconSize,
                color: white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
