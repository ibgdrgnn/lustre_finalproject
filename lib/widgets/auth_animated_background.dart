import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Soft, continuously floating mint bubbles behind the authentication forms.
class AuthAnimatedBackground extends StatefulWidget {
  const AuthAnimatedBackground({super.key});

  @override
  State<AuthAnimatedBackground> createState() => _AuthAnimatedBackgroundState();
}

class _AuthAnimatedBackgroundState extends State<AuthAnimatedBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 22),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _AuthBackgroundPainter(
          MediaQuery.disableAnimationsOf(context)
              ? const AlwaysStoppedAnimation<double>(0)
              : _controller,
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _AuthBackgroundPainter extends CustomPainter {
  _AuthBackgroundPainter(this.phaseAnimation) : super(repaint: phaseAnimation);
  final Animation<double> phaseAnimation;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF1FAF5), Color(0xFFFBFEFC)],
        ).createShader(rect),
    );

    // Layered water contours echo the curves on the shop and rewards panels.
    final w = size.width;
    final h = size.height;
    final radius = math.min(w * .46, 220.0);
    final pool = Offset(w - radius * .15, -radius * .61);
    canvas.drawCircle(
      pool,
      radius * 1.35,
      Paint()..color = const Color(0xFFDDF3E9),
    );
    final contour = Paint()
      ..color = const Color(0x5527A184)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75;
    for (final factor in [1.0, 1.13, 1.26]) {
      canvas.drawCircle(pool, radius * factor, contour);
    }
    final lower = Offset(-radius * .34, h + radius * .36);
    canvas.drawCircle(
      lower,
      radius * 1.05,
      Paint()..color = const Color(0xFFDDF3E9),
    );
    contour.color = const Color(0x2D27A184);
    for (final factor in [.78, .92, 1.06]) {
      canvas.drawCircle(lower, radius * factor, contour);
    }

    final phase = phaseAnimation.value * math.pi * 2;
    const bubbles = <({double x, double y, double radius, double phase})>[
      (x: .07, y: .16, radius: 34, phase: .1),
      (x: .91, y: .13, radius: 48, phase: 1.3),
      (x: .04, y: .40, radius: 24, phase: 2.6),
      (x: .96, y: .46, radius: 38, phase: 3.7),
      (x: .08, y: .72, radius: 46, phase: 4.4),
      (x: .90, y: .84, radius: 29, phase: 5.2),
      (x: .45, y: .10, radius: 20, phase: 2.0),
      (x: .53, y: .93, radius: 23, phase: 3.0),
    ];

    for (final bubble in bubbles) {
      final localPhase = phase + bubble.phase;
      final center = Offset(
        size.width * bubble.x + math.sin(localPhase) * 8,
        size.height * bubble.y + math.cos(localPhase) * 13,
      );
      final scale = 1 + .07 * math.sin(localPhase * 2);
      final opacity = .62 + .30 * (1 + math.cos(localPhase + .5)) / 2;
      canvas.drawCircle(
        center,
        bubble.radius * scale,
        Paint()..color = const Color(0xFFEAF6F2).withValues(alpha: opacity),
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: bubble.radius * scale * .74),
        math.pi * 1.12,
        .7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuthBackgroundPainter oldDelegate) =>
      oldDelegate.phaseAnimation != phaseAnimation;
}
