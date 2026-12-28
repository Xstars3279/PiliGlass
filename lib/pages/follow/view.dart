import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_action_bar.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_dialog.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_icon_button.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_menu.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/glass_tab_strip.dart';
import 'package:PiliPlus/common/widgets/liquid_glass/revamp_fab.dart';
import 'package:PiliPlus/common/widgets/dialog/dialog.dart';
import 'package:PiliPlus/common/widgets/dialog/simple_dialog_option.dart';
import 'package:PiliPlus/common/widgets/loading_widget/loading_widget.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/common/widgets/scroll_physics.dart' show tabBarView;
import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/member/tags.dart';
import 'package:PiliPlus/pages/common/fab_mixin.dart';
import 'package:PiliPlus/pages/follow/child/child_controller.dart';
import 'package:PiliPlus/pages/follow/child/child_view.dart';
import 'package:PiliPlus/pages/follow/controller.dart';
import 'package:PiliPlus/pages/follow_tag_sort/view.dart';
import 'package:PiliPlus/utils/bili_utils.dart';
import 'package:PiliPlus/utils/parse_int.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/request_utils.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class FollowPage extends StatefulWidget {
  const FollowPage({super.key});

  @override
  State<FollowPage> createState() => _FollowPageState();

  static void toFollowPage({dynamic mid, String? name}) {
    if (mid == null) return;
    Get.toNamed(
      '/follow',
      arguments: {
        'mid': safeToInt(mid),
        'name': name,
      },
    );
  }
}

class _FollowPageState extends State<FollowPage>
    with SingleTickerProviderStateMixin, BaseFabMixin, LazyFabMixin {
  final _tag = Utils.generateRandomString(8);
  late final FollowController _followController;

  @override
  void initState() {
    super.initState();
    _followController = Get.put(FollowController(_tag), tag: _tag);
  }

  @override
  bool onNotification(UserScrollNotification notification) {
    if (notification.metrics.axisDirection == .down) {
      return super.onNotification(notification);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.viewPaddingOf(context);
    return SimpleScaffold(
      appBar: _buildAppBar,
      body: _followController.isOwner
          ? fabAnimWrapper(
              child: Obx(() => _buildBody(_followController.followState.value)),
            )
          : _childPage(),
      fab: _followController.isOwner
          ? SlideTransition(
              position: fabAnimation,
              child: Padding(
                padding: .only(
                  right: kFloatingActionButtonMargin + padding.right,
                  bottom: kFloatingActionButtonMargin + padding.bottom,
                ),
                child: RevampFab.extended(
                  onPressed: _followController.toggleOrderType,
                  icon: const Icon(Icons.format_list_bulleted, size: 20),
                  label: Obx(
                    () => Text(_followController.orderType.value.title),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  PreferredSizeWidget get _buildAppBar => AppBar(
    title: _followController.isOwner
        ? const Text('我的关注')
        : Obx(() {
            final name = _followController.name.value;
            if (name != null) return Text('$name的关注');
            return const SizedBox.shrink();
          }),
    actions: _followController.isOwner
        ? [
            GlassActionBar(
              actions: [
                IconButton(
                  onPressed: () => RequestUtils.createFavTag(
                    context,
                    _followController.onCreateFavTag,
                  ),
                  icon: const Icon(Icons.add),
                  tooltip: '新建分组',
                ),
                IconButton(
                  onPressed: () {
                    if (_followController.followState.value is! Success) {
                      return;
                    }
                    Get.to(FollowTagSortPage(controller: _followController));
                  },
                  icon: const Icon(Icons.sort),
                  tooltip: '分组排序',
                ),
                IconButton(
                  onPressed: () => Get.toNamed(
                    '/followSearch',
                    arguments: {
                      'mid': _followController.mid,
                    },
                  ),
                  icon: const Icon(Icons.search_outlined),
                  tooltip: '搜索',
                ),
              ],
            ),
            const SizedBox(width: 4),
            GlassPopupAnchor<Object?>(
              itemBuilder: (context) => <PopupMenuEntry>[
                PopupMenuItem(
                  onTap: () => Get.toNamed('/blackListPage'),
                  child: const Row(
                    spacing: 10,
                    mainAxisSize: .min,
                    children: [
                      Icon(Icons.block, size: 19),
                      Text('黑名单管理'),
                    ],
                  ),
                ),
              ],
              targetBuilder: (open) => GlassIconButton(
                tapSize: 44,
                tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                onTap: open,
                icon: const Icon(Icons.more_vert),
              ),
            ),
            const SizedBox(width: 4),
          ]
        : null,
  );

  Widget _childPage([MemberTagItemModel? item]) => FollowChildPage(
    tag: _tag,
    controller: _followController,
    mid: _followController.mid,
    tagid: item?.tagid,
  );

  Widget _buildBody(LoadingState loadingState) {
    return switch (loadingState) {
      Loading() => m3eLoading,
      Success() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ViewSafeArea.horizontal(
            child: Revamp.enabled
                ? Obx(
                    () => GlassTabStrip(
                      items: [
                        for (int index = 0;
                            index < _followController.tabs.length;
                            index++)
                          () {
                            final item = _followController.tabs[index];
                            final count = item.count;
                            final label =
                                '${item.name}${count != null ? '($count)' : ''}';
                            if (BiliUtils.isCustomFollowTag(item.tagid)) {
                              return GlassTabItem(
                                label,
                                trailing: const Icon(Icons.menu, size: 16),
                                onLongPress: () {
                                  Feedback.forLongPress(context);
                                  _onHandleTag(index, item);
                                },
                                onSecondaryTap: PlatformUtils.isMobile
                                    ? null
                                    : () => _onHandleTag(index, item),
                              );
                            }
                            return GlassTabItem(label);
                          }(),
                      ],
                      controller: _followController.tabController,
                      capsule: true,
                      refraction: false,
                      centered: false,
                      drag: GlassTabDrag.scrub,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      onSelected: (value) {
                        if (value == _followController.tabController!.index) {
                          final item = _followController.tabs[value];
                          try {
                            Get.find<FollowChildController>(
                              tag: '$_tag${item.tagid}',
                            ).animateToTop();
                          } catch (_) {}
                        }
                      },
                    ),
                  )
                : TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    controller: _followController.tabController,
                    tabs: List.generate(_followController.tabs.length, (index) {
                      return Obx(() {
                        final item = _followController.tabs[index];
                        int? count = item.count;
                        if (BiliUtils.isCustomFollowTag(item.tagid)) {
                          return GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onLongPress: () {
                              Feedback.forLongPress(context);
                              _onHandleTag(index, item);
                            },
                            onSecondaryTap: PlatformUtils.isMobile
                                ? null
                                : () => _onHandleTag(index, item),
                            child: Tab(
                              child: Row(
                                children: [
                                  Text(
                                    '${item.name}${count != null ? '($count)' : ''} ',
                                  ),
                                  const Icon(Icons.menu, size: 18),
                                ],
                              ),
                            ),
                          );
                        }
                        return Tab(
                          text: '${item.name}${count != null ? '($count)' : ''}',
                        );
                      });
                    }),
                    onTap: (value) {
                      if (!_followController.tabController!.indexIsChanging) {
                        final item = _followController.tabs[value];
                        // if (_isCustomTag(item.tagid)) {
                        //   _onHandleTag(value, item);
                        // }
                        try {
                          Get.find<FollowChildController>(
                            tag: '$_tag${item.tagid}',
                          ).animateToTop();
                        } catch (_) {}
                      }
                    },
                  ),
          ),
          Expanded(
            child: tabBarView(
              controller: _followController.tabController,
              children: _followController.tabs.map(_childPage).toList(),
            ),
          ),
        ],
      ),
      Error() => _childPage(),
    };
  }

  void _onHandleTag(int index, MemberTagItemModel item) {
    showGlassDialog(
      context: context,
      builder: (context) => GlassSimpleDialog(
        clipBehavior: Clip.hardEdge,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          DialogOption(
            onPressed: () {
              Get.back();
              String tagName = item.name!;
              showConfirmDialog(
                context: context,
                title: const Text('编辑分组名称'),
                content: TextFormField(
                  autofocus: true,
                  initialValue: tagName,
                  onChanged: (value) => tagName = value,
                  inputFormatters: [LengthLimitingTextInputFormatter(16)],
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                ),
                onConfirm: () {
                  if (tagName.isNotEmpty) {
                    _followController.onUpdateTag(item, tagName);
                  }
                },
              );
            },
            child: const Text('修改名称', style: TextStyle(fontSize: 14)),
          ),
          DialogOption(
            onPressed: () {
              Get.back();
              showConfirmDialog(
                context: context,
                title: const Text('删除分组'),
                content: const Text('删除后，该分组下的用户依旧保留？'),
                onConfirm: () => _followController.onDelTag(index, item.tagid!),
              );
            },
            child: const Text('删除分组', style: TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
