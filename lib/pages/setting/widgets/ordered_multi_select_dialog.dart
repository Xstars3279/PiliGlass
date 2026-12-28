import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:PiliPlus/pages/setting/widgets/checkbox_num_list_tile.dart';
import 'package:collection/collection.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class OrderedMultiSelectDialog<T> extends StatefulWidget {
  final Iterable<T> initValues;
  final Widget title;
  final Map<T, String> values;

  const OrderedMultiSelectDialog({
    super.key,
    required this.initValues,
    required this.values,
    required this.title,
  });

  @override
  State<OrderedMultiSelectDialog<T>> createState() =>
      _OrderedMultiSelectDialogState<T>();
}

class _OrderedMultiSelectDialogState<T>
    extends State<OrderedMultiSelectDialog<T>> {
  late Map<T, int> _tempValues;

  @override
  void initState() {
    super.initState();
    _tempValues = {for (final (i, j) in widget.initValues.indexed) j: i + 1};
  }

  void _toggle(T key) {
    if (_tempValues[key] == null) {
      _tempValues[key] = _tempValues.length + 1;
    } else {
      final pos = _tempValues.remove(key)!;
      if (pos != _tempValues.length + 1) {
        _tempValues.updateAll((_, v) => v > pos ? v - 1 : v);
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (Revamp.enabled) {
      final colorScheme = theme.colorScheme;
      return GlassDialogShell(
        title: widget.title,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            for (final entry in widget.values.entries)
              Builder(
                builder: (context) {
                  final order = _tempValues[entry.key];
                  final selected = order != null;
                  return GlassDialogOptionTile(
                    title: Text(entry.value),
                    selected: selected,
                    trailing: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? colorScheme.primary
                            : Colors.transparent,
                        border: selected
                            ? null
                            : Border.all(
                                color: colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.45,
                                ),
                                width: 1.5,
                              ),
                      ),
                      child: selected
                          ? Text(
                              '$order',
                              style: UiType.label.copyWith(
                                color: colorScheme.onPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                    ),
                    onTap: () => _toggle(entry.key),
                  );
                },
              ),
          ],
        ),
        actions: GlassDialogActions(
          onCancel: Get.back,
          onConfirm: () {
            assert(_tempValues.values.isSorted(Comparable.compare));
            Get.back(result: _tempValues.keys.toList());
          },
        ),
      );
    }
    return AlertDialog(
      clipBehavior: Clip.hardEdge,
      title: widget.title,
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
                    return OrderedCheckboxListTile(
                      dense: true,
                      value: _tempValues[i.key],
                      title: Text(
                        i.value,
                        style: theme.textTheme.titleMedium!,
                      ),
                      onChanged: (value) {
                        if (value == null) {
                          _tempValues[i.key] = _tempValues.length + 1;
                          (context as Element).markNeedsBuild();
                        } else {
                          final pos = _tempValues.remove(i.key)!;
                          if (pos == _tempValues.length + 1) {
                            (context as Element).markNeedsBuild();
                          } else {
                            _tempValues.updateAll(
                              (key, value) => value > pos ? value - 1 : value,
                            );
                            setState(() {});
                          }
                        }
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
          onPressed: () {
            assert(_tempValues.values.isSorted(Comparable.compare));
            Get.back(result: _tempValues.keys.toList());
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
