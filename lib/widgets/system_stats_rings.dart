import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../flauncher_channel.dart';
import '../providers/wallpaper_service.dart';
import 'app_bar_focus_ring.dart';

enum _RingKind { cpu, ram }

/// Compact CPU and RAM circular ring gauges for the top bar.
/// Polls every 2.5 seconds only while the launcher is resumed/visible.
class SystemStatsRings extends StatefulWidget {
  final bool showCpu;
  final bool showRam;

  const SystemStatsRings({
    super.key,
    this.showCpu = true,
    this.showRam = true,
  });

  @override
  State<SystemStatsRings> createState() => _SystemStatsRingsState();
}

class _SystemStatsRingsState extends State<SystemStatsRings>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final FLauncherChannel _channel = FLauncherChannel();
  Timer? _pollTimer;
  double _cpuPercent = 0.0;
  double _ramPercent = 0.0;
  bool _isCleaning = false;
  bool _isLightBackground = false;
  int _lastWallpaperRevision = -1;
  String? _lastGradientUuid;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  late final AnimationController _ramSpinController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBackgroundContrast();
  }

  @override
  void dispose() {
    _stopPolling();
    _clearImageListener();
    WidgetsBinding.instance.removeObserver(this);
    _ramSpinController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  void _clearImageListener() {
    if (_imageStream != null && _imageListener != null) {
      _imageStream!.removeListener(_imageListener!);
    }
    _imageStream = null;
    _imageListener = null;
  }

  void _syncBackgroundContrast() {
    final wallpaperService = context.watch<WallpaperService>();
    final rev = wallpaperService.wallpaperRevision;
    final gradUuid = wallpaperService.gradient.uuid;
    if (rev == _lastWallpaperRevision && gradUuid == _lastGradientUuid) {
      return;
    }
    _lastWallpaperRevision = rev;
    _lastGradientUuid = gradUuid;

    final imageProvider = wallpaperService.wallpaper;
    if (imageProvider == null) {
      _clearImageListener();
      final colors = wallpaperService.gradient.gradient.colors;
      double totalLum = 0.0;
      for (final c in colors) {
        totalLum += c.computeLuminance();
      }
      final avgLum = colors.isEmpty ? 0.0 : totalLum / colors.length;
      final isLight = avgLum > 0.55;
      if (_isLightBackground != isLight) {
        setState(() => _isLightBackground = isLight);
      }
      return;
    }

    _clearImageListener();
    final stream = imageProvider.resolve(ImageConfiguration.empty);
    _imageStream = stream;
    _imageListener = ImageStreamListener((ImageInfo info, bool _) async {
      final isLight = await _sampleTopLeftIsLight(info.image);
      if (mounted && _isLightBackground != isLight) {
        setState(() => _isLightBackground = isLight);
      }
    }, onError: (_, __) {});
    stream.addListener(_imageListener!);
  }

  Future<bool> _sampleTopLeftIsLight(ui.Image image) async {
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (byteData == null) return false;
      final w = image.width;
      final h = image.height;
      final maxX = math.max(1, (w * 0.35).round());
      final maxY = math.max(1, (h * 0.15).round());
      final stepX = math.max(1, maxX ~/ 16);
      final stepY = math.max(1, maxY ~/ 8);

      double lumSum = 0.0;
      int samples = 0;
      for (int y = 0; y < maxY; y += stepY) {
        for (int x = 0; x < maxX; x += stepX) {
          final idx = (y * w + x) * 4;
          if (idx + 2 < byteData.lengthInBytes) {
            final r = byteData.getUint8(idx) / 255.0;
            final g = byteData.getUint8(idx + 1) / 255.0;
            final b = byteData.getUint8(idx + 2) / 255.0;
            lumSum += 0.299 * r + 0.587 * g + 0.114 * b;
            samples++;
          }
        }
      }
      if (samples == 0) return false;
      return (lumSum / samples) > 0.55;
    } catch (_) {
      return false;
    }
  }

  void _startPolling() {
    if (_pollTimer != null) return;
    _fetchStats();
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 2500),
      (_) => _fetchStats(),
    );
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _fetchStats() async {
    if (!mounted) return;
    final stats = await _channel.getSystemStats();
    if (!mounted || stats.isEmpty) return;

    final cpu = (stats['cpuPercent'] as num?)?.toDouble() ?? -1.0;
    final ram = (stats['ramPercent'] as num?)?.toDouble() ?? _ramPercent;
    setState(() {
      if (cpu >= 0) {
        _cpuPercent = cpu.clamp(0.0, 100.0);
      }
      _ramPercent = ram.clamp(0.0, 100.0);
    });
  }

  Future<void> _onRamPressed() async {
    if (_isCleaning) return;
    _isCleaning = true;
    _ramSpinController.forward(from: 0.0);

    final result = await _channel.cleanMemory();

    if (!mounted) return;
    final freedMb = (result['freedMb'] as num?)?.toInt() ?? 0;
    final stoppedCount = (result['stoppedCount'] as num?)?.toInt() ?? 0;
    final ram = (result['ramPercent'] as num?)?.toDouble();

    setState(() {
      if (ram != null) {
        _ramPercent = ram.clamp(0.0, 100.0);
      }
      _isCleaning = false;
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger.hideCurrentSnackBar();
      final msg = freedMb > 0
          ? 'Freed $freedMb MB RAM ($stoppedCount apps stopped)'
          : 'Memory cleaned ($stoppedCount background apps trimmed)';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xDD1A1A1A),
          duration: const Duration(seconds: 2),
          width: 320,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Color _ringColor(double percent) {
    if (percent > 85.0) return const Color(0xFFFF5252);
    if (percent >= 60.0) return const Color(0xFFFFC107);
    return const Color(0xFF4CAF50);
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = _isLightBackground ? Colors.black : Colors.white;
    final trackColor = _isLightBackground ? Colors.black26 : Colors.white24;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showCpu)
          AppBarFocusRing(
            onPressed: _fetchStats,
            semanticLabel: 'CPU usage ${_cpuPercent.round()}%',
            child: _RingGauge(
              percent: _cpuPercent,
              color: _ringColor(_cpuPercent),
              trackColor: trackColor,
              iconColor: iconColor,
              kind: _RingKind.cpu,
            ),
          ),
        if (widget.showCpu && widget.showRam) const SizedBox(width: 4),
        if (widget.showRam)
          AppBarFocusRing(
            onPressed: _onRamPressed,
            semanticLabel: 'RAM usage ${_ramPercent.round()}%, press to clean memory',
            child: AnimatedBuilder(
              animation: _ramSpinController,
              builder: (context, child) {
                final t = _ramSpinController.value;
                final pulse = 1.0 + 0.14 * math.sin(t * math.pi);
                return Transform.scale(
                  scale: pulse,
                  child: Transform.rotate(
                    angle: t * 2.0 * math.pi,
                    child: child,
                  ),
                );
              },
              child: _RingGauge(
                percent: _ramPercent,
                color: _ringColor(_ramPercent),
                trackColor: trackColor,
                iconColor: iconColor,
                kind: _RingKind.ram,
              ),
            ),
          ),
      ],
    );
  }
}

class _RingGauge extends StatelessWidget {
  final double percent;
  final Color color;
  final Color trackColor;
  final Color iconColor;
  final _RingKind kind;

  const _RingGauge({
    required this.percent,
    required this.color,
    required this.trackColor,
    required this.iconColor,
    required this.kind,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: SizedBox(
        width: 22,
        height: 22,
        child: CustomPaint(
          painter: _RingGaugePainter(
            progress: (percent / 100.0).clamp(0.0, 1.0),
            color: color,
            trackColor: trackColor,
            iconColor: iconColor,
            kind: kind,
          ),
        ),
      ),
    );
  }
}

class _RingGaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final Color iconColor;
  final _RingKind kind;

  const _RingGaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.iconColor,
    required this.kind,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.4;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }

    final iconPaint = Paint()
      ..color = iconColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (kind == _RingKind.cpu) {
      _drawCpuWireframe(canvas, center, iconPaint);
    } else {
      _drawRamWireframe(canvas, center, iconPaint);
    }
  }

  void _drawCpuWireframe(Canvas canvas, Offset c, Paint paint) {
    // Outer chip square
    final outer = Rect.fromCenter(center: c, width: 7.2, height: 7.2);
    canvas.drawRRect(RRect.fromRectAndRadius(outer, const Radius.circular(1.0)), paint);
    // Inner die square
    final inner = Rect.fromCenter(center: c, width: 3.2, height: 3.2);
    canvas.drawRect(inner, paint);
    // Pins (2 per side)
    for (final offset in const [-1.6, 1.6]) {
      canvas.drawLine(Offset(c.dx + offset, outer.top), Offset(c.dx + offset, outer.top - 1.5), paint);
      canvas.drawLine(Offset(c.dx + offset, outer.bottom), Offset(c.dx + offset, outer.bottom + 1.5), paint);
      canvas.drawLine(Offset(outer.left, c.dy + offset), Offset(outer.left - 1.5, c.dy + offset), paint);
      canvas.drawLine(Offset(outer.right, c.dy + offset), Offset(outer.right + 1.5, c.dy + offset), paint);
    }
  }

  void _drawRamWireframe(Canvas canvas, Offset c, Paint paint) {
    // Horizontal RAM module body
    final body = Rect.fromCenter(center: c.translate(0, -0.5), width: 9.6, height: 5.4);
    canvas.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(0.9)), paint);
    // Two memory chips inside
    canvas.drawRect(Rect.fromCenter(center: c.translate(-2.2, -0.5), width: 2.2, height: 2.4), paint);
    canvas.drawRect(Rect.fromCenter(center: c.translate(2.2, -0.5), width: 2.2, height: 2.4), paint);
    // Bottom edge connector pins
    for (final dx in const [-3.2, -1.1, 1.1, 3.2]) {
      canvas.drawLine(Offset(c.dx + dx, body.bottom), Offset(c.dx + dx, body.bottom + 1.6), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.iconColor != iconColor ||
        oldDelegate.kind != kind;
  }
}
