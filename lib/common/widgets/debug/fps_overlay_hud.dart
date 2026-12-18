import 'dart:async';
import 'dart:io' show ProcessInfo;
import 'dart:math' as math;

import 'package:PiliPlus/common/glass_features.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

class FpsOverlayHud extends StatefulWidget {
  const FpsOverlayHud({super.key, required this.child});

  final Widget child;

  @override
  State<FpsOverlayHud> createState() => _FpsOverlayHudState();
}

class _ChartPoint {
  const _ChartPoint({
    required this.fps,
    required this.uiMs,
    required this.gpuMs,
    required this.totalMs,
    required this.budgetPct,
  });

  final double fps;
  final double uiMs;
  final double gpuMs;
  final double totalMs;
  final double budgetPct;
}

class _FpsSnapshot {
  const _FpsSnapshot({
    required this.fps,
    required this.refreshHz,
    required this.uiMs,
    required this.uiMaxMs,
    required this.gpuMs,
    required this.gpuMaxMs,
    required this.totalMs,
    required this.jankRecent,
    required this.rssMb,
    required this.history,
  });

  final int fps;
  final int refreshHz;
  final double uiMs;
  final double uiMaxMs;
  final double gpuMs;
  final double gpuMaxMs;
  final double totalMs;
  final int jankRecent;
  final int rssMb;
  final List<_ChartPoint> history;
}

class _FpsOverlayHudState extends State<FpsOverlayHud> {
  static const int _maxHistory = 60; // ~6 seconds at 10Hz
  static const Duration _tickInterval = Duration(milliseconds: 100);

  final ValueNotifier<_FpsSnapshot?> _snapshot = ValueNotifier(null);
  final List<DateTime> _frameTicks = <DateTime>[];
  final List<_TimingSample> _timingSamples = <_TimingSample>[];
  final List<_ChartPoint> _history = <_ChartPoint>[];

  Timer? _ticker;
  bool _listening = false;
  bool _callbackRegistered = false;
  bool _expanded = true;
  Offset _offset = const Offset(12, 88);

  double _lastUiMs = 0;
  double _lastGpuMs = 0;
  double _lastTotalMs = 0;

  @override
  void initState() {
    super.initState();
    GlassFeatures.fpsOverlayNotifier.addListener(_syncListening);
    _syncListening();
  }

  @override
  void dispose() {
    GlassFeatures.fpsOverlayNotifier.removeListener(_syncListening);
    _stopListening();
    _snapshot.dispose();
    super.dispose();
  }

  void _syncListening() {
    if (GlassFeatures.fpsOverlayNotifier.value) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  void _startListening() {
    if (_listening) return;
    _listening = true;
    if (!_callbackRegistered) {
      _callbackRegistered = true;
      SchedulerBinding.instance.addPersistentFrameCallback(_onFrame);
    }
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker = Timer.periodic(_tickInterval, (_) => _emitTick());
    _emitTick();
  }

  void _stopListening() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker?.cancel();
    _ticker = null;
    _frameTicks.clear();
    _timingSamples.clear();
    _history.clear();
    _lastUiMs = 0;
    _lastGpuMs = 0;
    _lastTotalMs = 0;
    _snapshot.value = null;
  }

  void _onFrame(Duration _) {
    if (!_listening) return;
    _frameTicks.add(DateTime.now());
  }

  int _readRefreshHz() {
    final displays = WidgetsBinding.instance.platformDispatcher.displays;
    if (displays.isEmpty) return 60;
    return math.max(1, displays.first.refreshRate.round());
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!mounted || !_listening || timings.isEmpty) return;
    final now = DateTime.now();
    var uiSum = 0;
    var gpuSum = 0;
    var totalSum = 0;
    for (final t in timings) {
      final uiUs = t.buildDuration.inMicroseconds;
      final gpuUs = t.rasterDuration.inMicroseconds;
      final totalUs = t.totalSpan.inMicroseconds;
      uiSum += uiUs;
      gpuSum += gpuUs;
      totalSum += totalUs;
      _timingSamples.add(
        _TimingSample(at: now, uiUs: uiUs, gpuUs: gpuUs, totalUs: totalUs),
      );
    }
    final n = timings.length;
    _lastUiMs = uiSum / n / 1000.0;
    _lastGpuMs = gpuSum / n / 1000.0;
    _lastTotalMs = totalSum / n / 1000.0;
  }

  void _emitTick() {
    if (!mounted || !_listening) return;
    final now = DateTime.now();
    final fpsCutoff = now.subtract(const Duration(milliseconds: 400));
    final timingCutoff = now.subtract(const Duration(seconds: 2));

    _frameTicks.removeWhere((t) => t.isBefore(fpsCutoff));
    _timingSamples.removeWhere((s) => s.at.isBefore(timingCutoff));

    final hz = _readRefreshHz();
    final budgetUs = 1000000.0 / hz;
    final rssMb = ProcessInfo.currentRss ~/ (1024 * 1024);

    // Measure actual FPS from persistent frame callbacks over the last 400ms.
    double fps = 0;
    if (_frameTicks.length >= 2) {
      final spanUs = _frameTicks.last.difference(_frameTicks.first).inMicroseconds;
      if (spanUs > 0 && now.difference(_frameTicks.last).inMilliseconds < 400) {
        fps = ((_frameTicks.length - 1) * 1000000.0 / spanUs).clamp(
          1.0,
          hz.toDouble(),
        );
      }
    } else if (_frameTicks.length == 1 &&
        now.difference(_frameTicks.last).inMilliseconds < 400) {
      fps = 1;
    }

    if (fps == 0) {
      _lastUiMs = 0;
      _lastGpuMs = 0;
      _lastTotalMs = 0;
    }

    var uiMaxUs = 0;
    var gpuMaxUs = 0;
    var jankRecent = 0;
    for (final s in _timingSamples) {
      if (s.uiUs > uiMaxUs) uiMaxUs = s.uiUs;
      if (s.gpuUs > gpuMaxUs) gpuMaxUs = s.gpuUs;
      if (s.uiUs > budgetUs || s.gpuUs > budgetUs || s.totalUs > budgetUs * 1.5) {
        jankRecent++;
      }
    }

    final budgetMs = 1000.0 / hz;
    final budgetPct = budgetMs > 0
        ? (math.max(_lastUiMs, _lastGpuMs) / budgetMs * 100.0).clamp(0.0, 200.0)
        : 0.0;

    _history.add(
      _ChartPoint(
        fps: fps,
        uiMs: _lastUiMs,
        gpuMs: _lastGpuMs,
        totalMs: _lastTotalMs,
        budgetPct: budgetPct,
      ),
    );
    if (_history.length > _maxHistory) {
      _history.removeAt(0);
    }

    _snapshot.value = _FpsSnapshot(
      fps: fps.round(),
      refreshHz: hz,
      uiMs: _lastUiMs,
      uiMaxMs: uiMaxUs / 1000.0,
      gpuMs: _lastGpuMs,
      gpuMaxMs: gpuMaxUs / 1000.0,
      totalMs: _lastTotalMs,
      jankRecent: jankRecent,
      rssMb: rssMb,
      history: List<_ChartPoint>.unmodifiable(_history),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        ValueListenableBuilder<bool>(
          valueListenable: GlassFeatures.fpsOverlayNotifier,
          builder: (context, enabled, _) {
            if (!enabled) return const SizedBox.shrink();
            return Positioned(
              left: _offset.dx,
              top: _offset.dy,
              child: RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) {
                    final size = MediaQuery.sizeOf(context);
                    final cardW = _expanded ? 228.0 : 176.0;
                    final cardH = _expanded ? 210.0 : 48.0;
                    setState(() {
                      _offset = Offset(
                        (_offset.dx + details.delta.dx).clamp(
                          0.0,
                          math.max(0.0, size.width - cardW),
                        ),
                        (_offset.dy + details.delta.dy).clamp(
                          0.0,
                          math.max(0.0, size.height - cardH),
                        ),
                      );
                    });
                  },
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: _expanded ? 228 : 176,
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      decoration: BoxDecoration(
                        color: const Color(0xD9111318),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 0.8,
                        ),
                      ),
                      child: ValueListenableBuilder<_FpsSnapshot?>(
                        valueListenable: _snapshot,
                        builder: (context, s, _) {
                          if (s == null) {
                            return const Text(
                              'FPS --',
                              style: TextStyle(color: Colors.white, fontSize: 11),
                            );
                          }
                          final fpsColor = s.fps == 0
                              ? Colors.white60
                              : s.fps >= s.refreshHz * 0.85
                              ? const Color(0xFF4ADE80)
                              : s.fps >= s.refreshHz * 0.55
                              ? const Color(0xFFFACC15)
                              : const Color(0xFFF87171);
                          final jankColor = s.jankRecent == 0
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFFF87171);
                          final budgetMs = 1000.0 / s.refreshHz;

                          return DefaultTextStyle(
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              height: 1.2,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${s.fps}',
                                      style: TextStyle(
                                        color: fpsColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '/${s.refreshHz}Hz',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '掉帧:${s.jankRecent}',
                                      style: TextStyle(
                                        color: jankColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () =>
                                          setState(() => _expanded = !_expanded),
                                      child: Icon(
                                        _expanded
                                            ? Icons.unfold_less_rounded
                                            : Icons.unfold_more_rounded,
                                        size: 16,
                                        color: Colors.white70,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () =>
                                          GlassFeatures.setFpsOverlay(false),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 15,
                                        color: Colors.white54,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_expanded) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'FPS 曲线',
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.72,
                                          ),
                                          fontSize: 10,
                                        ),
                                      ),
                                      Text(
                                        '${s.rssMb}MB',
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  SizedBox(
                                    height: 38,
                                    child: CustomPaint(
                                      painter: _SeriesChartPainter(
                                        history: s.history,
                                        maxY: math.max(144.0, s.refreshHz.toDouble()),
                                        referenceY: s.refreshHz.toDouble(),
                                        primaryColor: const Color(0xFF4ADE80),
                                        primaryValue: (p) => p.fps,
                                        fillPrimary: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'UI ${s.uiMs.toStringAsFixed(1)}ms',
                                        style: const TextStyle(
                                          color: Color(0xFF60A5FA),
                                          fontSize: 10,
                                        ),
                                      ),
                                      Text(
                                        'GPU ${s.gpuMs.toStringAsFixed(1)}ms',
                                        style: const TextStyle(
                                          color: Color(0xFFFB923C),
                                          fontSize: 10,
                                        ),
                                      ),
                                      Text(
                                        '峰值 ${math.max(s.uiMaxMs, s.gpuMaxMs).toStringAsFixed(1)}',
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  SizedBox(
                                    height: 40,
                                    child: CustomPaint(
                                      painter: _SeriesChartPainter(
                                        history: s.history,
                                        maxY: math.max(20.0, budgetMs * 2.2),
                                        referenceY: budgetMs,
                                        referenceColor: const Color(0x88F87171),
                                        primaryColor: const Color(0xFF60A5FA),
                                        primaryValue: (p) => p.uiMs,
                                        secondaryColor: const Color(0xFFFB923C),
                                        secondaryValue: (p) => p.gpuMs,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        '帧预算占用 / 总耗时',
                                        style: TextStyle(
                                          color: Color(0xFFC084FC),
                                          fontSize: 10,
                                        ),
                                      ),
                                      Text(
                                        '${s.totalMs.toStringAsFixed(1)}ms',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  SizedBox(
                                    height: 34,
                                    child: CustomPaint(
                                      painter: _SeriesChartPainter(
                                        history: s.history,
                                        maxY: 160,
                                        referenceY: 100,
                                        referenceColor: const Color(0x88F87171),
                                        primaryColor: const Color(0xFFC084FC),
                                        primaryValue: (p) => p.budgetPct,
                                        fillPrimary: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SeriesChartPainter extends CustomPainter {
  const _SeriesChartPainter({
    required this.history,
    required this.maxY,
    required this.primaryColor,
    required this.primaryValue,
    this.secondaryColor,
    this.secondaryValue,
    this.referenceY,
    this.referenceColor = const Color(0x55FFFFFF),
    this.fillPrimary = false,
  });

  final List<_ChartPoint> history;
  final double maxY;
  final Color primaryColor;
  final double Function(_ChartPoint) primaryValue;
  final Color? secondaryColor;
  final double Function(_ChartPoint)? secondaryValue;
  final double? referenceY;
  final Color referenceColor;
  final bool fillPrimary;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0x26FFFFFF);
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      bgPaint,
    );

    if (referenceY != null && maxY > 0) {
      final y =
          size.height - (referenceY! / maxY).clamp(0.0, 1.0) * size.height;
      final refPaint = Paint()
        ..color = referenceColor
        ..strokeWidth = 0.9;
      const dash = 4.0;
      const gap = 3.0;
      for (double x = 0; x < size.width; x += dash + gap) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + dash, size.width), y),
          refPaint,
        );
      }
    }

    if (history.length < 2) return;
    final dx = size.width / (_FpsOverlayHudState._maxHistory - 1);
    final startX = size.width - (history.length - 1) * dx;

    void drawSeries(
      double Function(_ChartPoint) getter,
      Color color,
      bool fill,
    ) {
      final path = Path();
      for (var i = 0; i < history.length; i++) {
        final x = startX + i * dx;
        final v = (getter(history[i]) / maxY).clamp(0.0, 1.0);
        final y = size.height - v * (size.height - 2) - 1;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (fill) {
        final fillPath = Path.from(path)
          ..lineTo(size.width, size.height)
          ..lineTo(startX, size.height)
          ..close();
        canvas.drawPath(
          fillPath,
          Paint()..color = color.withValues(alpha: 0.16),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeJoin = StrokeJoin.round,
      );
    }

    if (secondaryColor != null && secondaryValue != null) {
      drawSeries(secondaryValue!, secondaryColor!, false);
    }
    drawSeries(primaryValue, primaryColor, fillPrimary);
  }

  @override
  bool shouldRepaint(covariant _SeriesChartPainter oldDelegate) =>
      !identical(oldDelegate.history, history) ||
      oldDelegate.maxY != maxY ||
      oldDelegate.referenceY != referenceY;
}

class _TimingSample {
  const _TimingSample({
    required this.at,
    required this.uiUs,
    required this.gpuUs,
    required this.totalUs,
  });

  final DateTime at;
  final int uiUs;
  final int gpuUs;
  final int totalUs;
}
