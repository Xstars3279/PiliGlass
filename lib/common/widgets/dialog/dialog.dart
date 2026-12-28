import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/widgets/grow_from.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> showConfirmDialog({
  required BuildContext context,
  required Widget title,
  Widget? content,
  // @Deprecated('use `bool result = await showConfirmDialog()` instead')
  VoidCallback? onConfirm,
}) async {
  return await showGlassDialog<bool>(
        context: context,
        builder: (context) {
          if (Revamp.enabled) {
            return GlassDialogShell(
              title: title,
              contentPadding: content != null
                  ? const EdgeInsets.fromLTRB(24, 0, 24, 14)
                  : const EdgeInsets.only(bottom: 8),
              content: content ?? const SizedBox.shrink(),
              actions: GlassDialogActions(
                onCancel: Get.back,
                onConfirm: () {
                  Get.back(result: true);
                  onConfirm?.call();
                },
                confirmLabel: '确认',
              ),
            );
          }
          return GlassAlertDialog(
            title: title,
            content: content,
            actions: [
              TextButton(
                onPressed: Get.back,
                child: Text(
                  '取消',
                  style: TextStyle(color: ColorScheme.of(context).outline),
                ),
              ),
              TextButton(
                onPressed: () {
                  Get.back(result: true);
                  onConfirm?.call();
                },
                child: const Text('确认'),
              ),
            ],
          );
        },
      ) ??
      false;
}

Widget _statusItem({
  required bool enabled,
  required String text,
  required VoidCallback onTap,
}) {
  return ListTile(
    dense: true,
    enabled: enabled,
    title: Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Text(
        '标记为 $text',
        style: const TextStyle(fontSize: 14),
      ),
    ),
    trailing: !enabled ? const Icon(size: 22, Icons.check) : null,
    onTap: onTap,
  );
}

void showPgcFollowDialog({
  required BuildContext context,
  required String type,
  required int followStatus,
  required ValueChanged<int> onUpdateStatus,
  Rect? from,
}) {
  final items = [
    ...const [
      (followStatus: 3, title: '看过'),
      (followStatus: 2, title: '在看'),
      (followStatus: 1, title: '想看'),
    ].map(
      (item) => _statusItem(
        enabled: followStatus != item.followStatus,
        text: item.title,
        onTap: () {
          Get.back();
          onUpdateStatus(item.followStatus);
        },
      ),
    ),
    ListTile(
      dense: true,
      title: Padding(
        padding: const EdgeInsets.only(left: 10),
        child: Text(
          '取消$type',
          style: const TextStyle(fontSize: 14),
        ),
      ),
      onTap: () {
        Get.back();
        onUpdateStatus(-1);
      },
    ),
  ];
  if (Revamp.enabled && from != null) {
    showGrowingDialog(
      context: context,
      from: from,
      glass: true,
      anchor: Alignment.bottomLeft,
      builder: (_) => IntrinsicWidth(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          ),
        ),
      ),
    );
    return;
  }
  showGlassDialog(
    context: context,
    builder: (context) => GlassSimpleDialog(
      clipBehavior: Clip.hardEdge,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      children: items,
    ),
  );
}
