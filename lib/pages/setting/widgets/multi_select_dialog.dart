import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class MultiSelectDialog<T> extends StatefulWidget {
  final Iterable<T> initValues;
  final String title;
  final Map<T, String> values;

  const MultiSelectDialog({
    super.key,
    required this.initValues,
    required this.values,
    required this.title,
  });

  @override
  State<MultiSelectDialog<T>> createState() => _MultiSelectDialogState<T>();
}

class _MultiSelectDialogState<T> extends State<MultiSelectDialog<T>> {
  late Set<T> _tempValues;

  @override
  void initState() {
    super.initState();
    _tempValues = widget.initValues.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (Revamp.enabled) {
      final colorScheme = theme.colorScheme;
      return GlassDialogShell(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            for (final entry in widget.values.entries)
              Builder(
                builder: (context) {
                  final isChecked = _tempValues.contains(entry.key);
                  return GlassDialogOptionTile(
                    title: Text(entry.value),
                    selected: isChecked,
                    trailing: Icon(
                      isChecked
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: isChecked
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    onTap: () {
                      isChecked
                          ? _tempValues.remove(entry.key)
                          : _tempValues.add(entry.key);
                      setState(() {});
                    },
                  );
                },
              ),
          ],
        ),
        actions: GlassDialogActions(
          onCancel: Get.back,
          onConfirm: () => Get.back(result: _tempValues),
        ),
      );
    }
    return AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: Text(widget.title),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.only(top: 4),
      content: Material(
        type: .transparency,
        child: ListTileTheme.merge(
          minTileHeight: 48,
          minVerticalPadding: 4,
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.values.entries.map((i) {
                return Builder(
                  builder: (context) {
                    bool isChecked = _tempValues.contains(i.key);
                    return CheckboxListTile(
                      dense: true,
                      value: isChecked,
                      title: Text(
                        i.value,
                        style: theme.textTheme.titleMedium!,
                      ),
                      onChanged: (value) {
                        isChecked
                            ? _tempValues.remove(i.key)
                            : _tempValues.add(i.key);
                        (context as Element).markNeedsBuild();
                      },
                    );
                  },
                );
              }).toList(),
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      actions: [
        TextButton(
          onPressed: Get.back,
          child: Text(
            '取消',
            style: TextStyle(
              color: theme.colorScheme.outline,
            ),
          ),
        ),
        TextButton(
          onPressed: () => Get.back(result: _tempValues),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
