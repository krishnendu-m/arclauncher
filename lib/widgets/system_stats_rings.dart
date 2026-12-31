import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../flauncher_channel.dart';
import 'app_bar_focus_ring.dart';

/// Compact CPU and RAM circular ring gauges for the top bar.
/// Polls every 2.5 seconds only while the launcher is resumed/visible.
class SystemStatsRings extends StatefulWidget {
  const SystemStatsRings({super.key});

  @override
  State<SystemStatsRings> createState() => _SystemStatsRingsState();
}

class _SystemStatsRingsState extends State<SystemStatsRings>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Timer? _pollTimer;
  double _cpuPercent = 0.0;
  double _ramPercent = 0.0;
  bool _isCleaning = false;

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
  void dispose() {
    _stopPolling();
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
    final channel = context.read<FLauncherChannel>();
    final stats = await channel.getSystemStats();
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

    final channel = context.read<FLauncherChannel>();
    final result = await channel.cleanMemory();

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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppBarFocusRing(
          onPressed: _fetchStats,
          semanticLabel: 'CPU usage ${_cpuPercent.round()}%',
          child: _RingGauge(
            percent: _cpuPercent,
            color: _ringColor(_cpuPercent),
            label: 'C',
          ),
        ),
        const SizedBox(width: 4),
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
              label: 'R',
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
  final String label;

  const _RingGauge({
    required this.percent,
    required this.color,
    required this.label,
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
          ),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.0,
                shadows: [
                  Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingGaugePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RingGaugePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = Colors.white24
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
  }

  @override
  bool shouldRepaint(covariant _RingGaugePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
