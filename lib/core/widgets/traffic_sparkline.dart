import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Smooth Liquid Glass spline graph showing live download & upload throughput.
class TrafficSparkline extends StatelessWidget {
  final List<double> downloadSamples;
  final List<double> uploadSamples;
  final double height;

  const TrafficSparkline({
    super.key,
    required this.downloadSamples,
    required this.uploadSamples,
    this.height = 84,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPaletteScope.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          down: downloadSamples,
          up: uploadSamples,
          downColor: AppTokens.connected,
          upColor: p.accent,
          gridColor: p.divider,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> down;
  final List<double> up;
  final Color downColor;
  final Color upColor;
  final Color gridColor;

  _SparklinePainter({
    required this.down,
    required this.up,
    required this.downColor,
    required this.upColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 2; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double maxVal = 1024;
    for (final v in down) {
      maxVal = math.max(maxVal, v);
    }
    for (final v in up) {
      maxVal = math.max(maxVal, v);
    }
    maxVal *= 1.15;

    _drawSeries(canvas, size, up, maxVal, upColor, fillAlpha: 0.10, width: 1.6);
    _drawSeries(canvas, size, down, maxVal, downColor, fillAlpha: 0.18, width: 2.2);
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> samples,
    double maxVal,
    Color color, {
    required double fillAlpha,
    required double width,
  }) {
    if (samples.length < 2) return;
    final path = Path();
    final step = size.width / (samples.length - 1);
    for (int i = 0; i < samples.length; i++) {
      final x = i * step;
      final norm = (samples[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - norm * (size.height - 8) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = (i - 1) * step;
        final prevNorm = (samples[i - 1] / maxVal).clamp(0.0, 1.0);
        final prevY = size.height - prevNorm * (size.height - 8) - 4;
        final cx = (prevX + x) / 2;
        path.cubicTo(cx, prevY, cx, y, x, y);
      }
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          color.withValues(alpha: fillAlpha),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => true;
}
