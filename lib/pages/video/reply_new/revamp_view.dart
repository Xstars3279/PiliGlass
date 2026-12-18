part of 'view.dart';

/// The reply panel's look in the redesign: a capsule of glass floating over
/// the keyboard, with the text and the tools inside. Opened from the glass
/// input bar, it grows out of the bar. Kept apart from view.dart so that
/// file stays close to upstream.
extension _ReplyRevamp on _ReplyPageState {
  static const _radius = Revamp.fieldRadius;

  Widget _wrapSubGlassPanel(Widget panel) {
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == .dark;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final bottomInset = _isFullscreenEdit
        ? viewPadding.bottom
        : max(8.0, viewPadding.bottom);
    final corner = Radius.circular(_isFullscreenEdit ? 0 : _radius);

    if (_isFullscreenEdit) {
      return ColoredBox(
        color: colorScheme.surface,
        child: Padding(
          padding: .only(bottom: bottomInset),
          child: panel,
        ),
      );
    }

    return Padding(
      padding: .fromLTRB(12, 0, 12, bottomInset),
      child: ListenableBuilder(
        listenable: UiGlass.revision,
        builder: (context, child) => CustomPaint(
          painter: GlassShadowPainter.of(
            radius: corner,
            shadow: UiGlass.shadowIn(colorScheme, UiGlass.panelShadow),
          ),
          foregroundPainter: GlassRimPainter(
            radius: corner,
            opacity: UiGlass.rim,
            isDark: isDark,
            edge: UiGlass.edge(colorScheme),
          ),
          child: LiquidGlass(
            radius: _radius,
            blurSigma: UiGlass.shellBlur,
            saturation: UiGlass.saturation,
            color: UiGlass.shell(colorScheme),
            child: child,
          ),
        ),
        child: panel,
      ),
    );
  }

  Widget _revampBody() {
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == .dark;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final panelChild = buildPanelContainer(Colors.transparent);
    final inputViews = buildInputView();
    final route = ModalRoute.of(context);

    final innerContent = Column(
      mainAxisSize: .min,
      mainAxisAlignment: .spaceBetween,
      crossAxisAlignment: .stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: inputViews.first,
          ),
        ),
        Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            ...inputViews.skip(1),
            buildImagePreview(),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Padding(
        padding: .only(left: viewPadding.left, right: viewPadding.right),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxH = constraints.maxHeight;
                  return TweenAnimationBuilder<double>(
                    tween: Tween(end: _isFullscreenEdit ? 1.0 : 0.0),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) {
                      final radius = lerpDouble(_radius, 0, t)!;
                      final corner = Radius.circular(radius);
                      final outerPad = EdgeInsets.lerp(
                        const .fromLTRB(12, 0, 12, 8),
                        .zero,
                        t,
                      )!;
                      final topSafe = viewPadding.top * t;
                      final maxW = lerpDouble(
                        min(640.0, constraints.maxWidth),
                        constraints.maxWidth,
                        t,
                      )!;
                      final glassWeight = 1.0 - t;

                      Widget card = GestureDetector(
                        behavior: .translucent,
                        onTap: t > 0.5
                            ? () {
                                focusNode.requestFocus();
                                updatePanelType(.keyboard);
                              }
                            : null,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: maxH * t,
                            maxHeight: maxH,
                          ),
                          child: ListenableBuilder(
                            listenable: UiGlass.revision,
                            builder: (context, cardChild) {
                              final bg = Color.lerp(
                                UiGlass.shell(colorScheme),
                                colorScheme.surface,
                                t,
                              )!;
                              return CustomPaint(
                                painter: glassWeight > 0.01
                                    ? GlassShadowPainter.of(
                                        radius: corner,
                                        shadow: UiGlass.shadowIn(
                                          colorScheme,
                                          BoxShadow.lerp(
                                            null,
                                            UiGlass.panelShadow,
                                            glassWeight,
                                          )!,
                                        ),
                                      )
                                    : null,
                                foregroundPainter: glassWeight > 0.01
                                    ? GlassRimPainter(
                                        radius: corner,
                                        opacity: UiGlass.rim * glassWeight,
                                        isDark: isDark,
                                        edge: UiGlass.edge(colorScheme),
                                      )
                                    : null,
                                child: LiquidGlass(
                                  radius: radius,
                                  blurSigma: UiGlass.shellBlur * glassWeight,
                                  refractionHeight:
                                      UiGlass.refraction && glassWeight > 0.01
                                      ? 20 *
                                            UiGlass.shellRefractionScale *
                                            glassWeight
                                      : 0,
                                  refractionAmount:
                                      UiGlass.refraction && glassWeight > 0.01
                                      ? 20 *
                                            UiGlass.shellRefractionScale *
                                            glassWeight
                                      : 0,
                                  saturation: lerpDouble(
                                    1,
                                    UiGlass.saturation,
                                    glassWeight,
                                  )!,
                                  color: bg,
                                  child: cardChild,
                                ),
                              );
                            },
                            child: Padding(
                              padding: .only(top: topSafe),
                              child: child,
                            ),
                          ),
                        ),
                      );

                      if (route is PublishRoute && route.morphFrom != null) {
                        card = GrowFromBottom(
                          from: route.morphFrom!,
                          animation: route.animation!,
                          radius: _radius,
                          child: card,
                        );
                      }

                      return Stack(
                        children: [
                          if (!_isFullscreenEdit)
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: .translucent,
                                onTap: () => Navigator.of(context).maybePop(),
                              ),
                            ),
                          Align(
                            alignment: .bottomCenter,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: maxW),
                              child: Padding(
                                padding: outerPad,
                                child: card,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                    child: innerContent,
                  );
                },
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: _isFullscreenEdit ? double.infinity : 640,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.65,
                ),
                child: panelChild,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// the text right on the glass, above the tools, with a top-right expand toggle
  Widget _revampField(Widget field) => Padding(
    padding: const .fromLTRB(16, 8, 8, 0),
    child: Row(
      crossAxisAlignment: .start,
      children: [
        Expanded(
          child: Padding(
            padding: const .only(top: 4),
            child: field,
          ),
        ),
        IconButton(
          tooltip: _isFullscreenEdit ? '收起' : '展开全屏',
          visualDensity: VisualDensity.compact,
          onPressed: _toggleFullscreenEdit,
          icon: Icon(
            _isFullscreenEdit
                ? Icons.close_fullscreen_rounded
                : Icons.open_in_full_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget get _revampSend => Obx(
    () => PressableScale(
      pressedScale: 0.9,
      // as wide as the tonal button it replaces: the toolbar has no room
      child: FilledButton(
        onPressed: enablePublish.value ? onPublishThrottle : null,
        style: FilledButton.styleFrom(
          tapTargetSize: .shrinkWrap,
          visualDensity: .compact,
          padding: const .symmetric(horizontal: 20, vertical: 10),
        ),
        child: const Text('发送'),
      ),
    ),
  );
}
