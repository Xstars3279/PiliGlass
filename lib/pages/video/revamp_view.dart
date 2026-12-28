part of 'view.dart';

/// The redesigned video page. Kept apart from view.dart so that file stays
/// close to upstream.
extension _VideoRevamp on _VideoDetailPageVState {
  /// the buttons on the video before it plays, like those while it plays
  ButtonStyle? get _overlayBtnStyle =>
      Revamp.enabled ? Revamp.overlayButtonStyle : null;

  /// In portrait the comments are a sheet over the intro instead of a tab,
  /// raised from a preview card below the actions.
  bool get _replyInSheet =>
      Revamp.enabled &&
      GlassFeatures.commentSheet &&
      videoDetailController.showReply;

  /// Shows [panel] in the comment sheet, e.g. 合集; false if there is no
  /// sheet to show it in.
  bool _showInSheet(SheetPanelBuilder panel) =>
      _replyInSheet && CommentSheet.showPanel(_videoReplyController, panel);

  /// The sheet covers the player: pause, and play again once it leaves, if
  /// the sheet was what paused it.
  void _onCoverPlayer(bool covering) {
    final player = plPlayerController;
    if (player == null) return;
    if (covering) {
      // set afresh each time: a sheet gone while a dialog was over the page
      // could not hand the player back, and must not play a video the user
      // paused since
      _pausedBySheet = player.playerStatus.isPlaying;
      if (_pausedBySheet) player.pause();
    } else if (_pausedBySheet) {
      _pausedBySheet = false;
      player.play();
    }
  }

  /// In place of a tab bar with just 简介: a field to send a danmaku, as
  /// in the official app, and the switch to show them (6.2).
  Widget _danmakuBar() {
    final ctr = videoDetailController.plPlayerController;
    const capsule = StadiumBorder();
    return SizedBox(
      height: 36 + UiSpace.s8 * 2,
      child: Padding(
        padding: const .symmetric(
          horizontal: UiSpace.page,
          vertical: UiSpace.s8,
        ),
        child: Row(
          spacing: UiSpace.s8,
          children: [
            Expanded(
              child: Align(
                alignment: .centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Builder(
                    builder: (barContext) => SizedBox(
                      height: 36,
                      child: Material(
                        // the same white as a field straight on the page
                        color: Revamp.onPage(colorScheme),
                        shape: capsule,
                        clipBehavior: .antiAlias,
                        child: InkWell(
                          onTap: () =>
                              videoDetailController.showShootDanmakuSheet(
                                from: morphRectOf(barContext),
                              ),
                          child: Padding(
                            padding: const .symmetric(horizontal: UiSpace.s12),
                            child: Row(
                              spacing: UiSpace.s8,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 17,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                Expanded(
                                  child: Text(
                                    '发个友善的弹幕见证当下',
                                    maxLines: 1,
                                    overflow: .ellipsis,
                                    style: UiType.caption.copyWith(
                                      color: colorScheme.onSurfaceVariant,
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
              ),
            ),
            Obx(() {
              final on = ctr.enableShowDanmaku.value;
              return IconButton(
                tooltip: '${on ? '关闭' : '开启'}弹幕',
                onPressed: ctr.toggleDanmaku,
                style: IconButton.styleFrom(
                  // a 36 round of the field's own white; the icon alone
                  // carries the state
                  backgroundColor: Revamp.onPage(colorScheme),
                  fixedSize: const Size.square(36),
                  minimumSize: const Size.square(36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  on ? CustomIcons.dm_on : CustomIcons.dm_off,
                  size: 20,
                  color: on
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  /// The comment sheet over the whole portrait page, so it can rise over
  /// the player; it stays away while the video is full screen.
  Widget _withCommentSheet(Widget page) {
    if (!_replyInSheet) return page;
    return Obx(() => _commentSheet(isFullScreen, page));
  }

  Widget _commentSheet(bool isFullScreen, Widget page) {
    return CommentSheet(
      heroTag: heroTag,
      cover: videoDetailController.cover,
      hidden: isFullScreen,
      // the intro starts where the player ends
      playerBottom: () {
        final box =
            videoDetailController.childKey.currentContext?.findRenderObject()
                as RenderBox?;
        return box != null && box.hasSize
            ? box.localToGlobal(Offset.zero).dy
            : MediaQuery.sizeOf(context).height * 0.4;
      },
      onCoverPlayer: _onCoverPlayer,
      playerPaused: () =>
          !(plPlayerController?.playerStatus.isPlaying ?? false),
      // what used to open on the comments tab
      openAtStart:
          Pref.defaultShowComment ||
          videoDetailController.args.containsKey(rootRpIdKey),
      child: page,
    );
  }

  List<String> _syncVideoTabs({
    String? introText,
    bool showIntro = true,
    bool replyTab = true,
  }) {
    final tabs = [
      if (showIntro)
        videoDetailController.isFileSource ? '离线视频' : introText ?? '简介',
      if (videoDetailController.showReply && replyTab) '评论',
      if (_shouldShowSeasonPanel) '播放列表',
    ];
    if (videoDetailController.tabCtr.length != tabs.length) {
      videoDetailController.tabCtr.dispose();
      videoDetailController.tabCtr = TabController(
        vsync: videoDetailController,
        length: tabs.length,
        initialIndex: tabs.isEmpty
            ? 0
            : videoDetailController.tabCtr.index.clamp(0, tabs.length - 1),
      );
    }
    return tabs;
  }

  Widget _revampTabBody({
    required Widget Function() tabViewBuilder,
    String? introText,
    bool showIntro = true,
    bool replyTab = true,
    VoidCallback? onTap,
    bool showDanmakuBar = true,
  }) {
    final tabs = _syncVideoTabs(
      introText: introText,
      showIntro: showIntro,
      replyTab: replyTab,
    );
    final tabView = tabViewBuilder();
    final showFloating = tabs.length > 1 || tabs.contains('评论');
    final wrappedTabView = RevampTopInset(
      inset: showFloating ? 44 : 0,
      child: RepaintBoundary(child: tabView),
    );
    return Column(
      children: [
        if (showDanmakuBar) _danmakuBar(),
        Expanded(
          child: showFloating
              ? BackdropGroup(
                  child: Stack(
                    children: [
                      wrappedTabView,
                      Positioned(
                        top: 0,
                        left: 16,
                        right: 16,
                        child: _floatingTabAndSortBar(
                          tabs: tabs,
                          onTap: onTap,
                        ),
                      ),
                    ],
                  ),
                )
              : wrappedTabView,
        ),
      ],
    );
  }

  Widget _floatingTabAndSortBar({
    required List<String> tabs,
    VoidCallback? onTap,
  }) {
    return Row(
      mainAxisAlignment: .spaceBetween,
      children: [
        if (tabs.isEmpty)
          const SizedBox.shrink()
        else
          Flexible(
            child: Obx(() {
              final count = _videoReplyController.count.value;
              return GlassTabStrip(
                items: [
                  for (final text in tabs)
                    GlassTabItem(
                      text == '评论'
                          ? '评论${count == -1 ? '' : ' ${NumUtils.numFormat(count)}'}'
                          : text,
                    ),
                ],
                controller: videoDetailController.tabCtr,
                capsule: true,
                refraction: UiGlass.liquid,
                centered: false,
                shrinkWrap: true,
                alignment: Alignment.centerLeft,
                pillInset: 4,
                pillColor: UiGlass.dockSelected(colorScheme),
                selectedColor: colorScheme.primary,
                drag: GlassTabDrag.scrub,
                height: 36,
                labelPadding: 12,
                onTap: (value) {
                  if (videoDetailController.tabCtr.indexIsChanging) return;
                  if (onTap != null) {
                    onTap();
                    return;
                  }
                  final text = tabs[value];
                  if (videoDetailController.isFileSource ||
                      text == '简介' ||
                      text == '相关视频') {
                    videoDetailController.introScrollCtr?.animToTop();
                  } else if (text.startsWith('评论')) {
                    _videoReplyController.animateToTop();
                  }
                },
              );
            }),
          ),
        AnimatedBuilder(
          animation: videoDetailController.tabCtr,
          builder: (context, _) {
            final idx = tabs.isEmpty
                ? 0
                : videoDetailController.tabCtr.index.clamp(0, tabs.length - 1);
            final showSort =
                tabs.isNotEmpty &&
                tabs[idx] == '评论' &&
                videoDetailController.showReply;
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                  alignment: .centerRight,
                  child: child,
                ),
              ),
              child: showSort
                  ? Padding(
                      key: const ValueKey('reply_sort_pill'),
                      padding: const .only(left: 8),
                      child: _floatingSortCapsule(),
                    )
                  : const SizedBox.shrink(key: ValueKey('reply_sort_none')),
            );
          },
        ),
      ],
    );
  }

  Widget _floatingSortCapsule() {
    return Obx(() {
      final sortType = _videoReplyController.sortType.value;
      return LiquidPress(
        maxGrowth: 8,
        child: GlassPopupAnchor<ReplySortType>(
          itemBuilder: (context) => [
            for (final type in const [ReplySortType.hot, ReplySortType.time])
              PopupMenuItem<ReplySortType>(
                value: type,
                onTap: () => _videoReplyController.setSortType(type),
                child: Text(
                  type.descShort,
                  style: type == sortType
                      ? TextStyle(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        )
                      : null,
                ),
              ),
          ],
          targetBuilder: (open) => GlassCapsule(
            refraction: UiGlass.liquid,
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: open,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              child: SizedBox(
                height: 36,
                child: Padding(
                  padding: const .symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: .min,
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.sort,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      Text(
                        sortType.descShort,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}
