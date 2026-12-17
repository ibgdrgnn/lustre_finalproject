import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/ronda_ui.dart';
import 'auth_gate.dart';

/// Professional, minimalist Welcome Splash Screen for RefillRonda.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Brand colors requested:
  // Primary teal: #0B806F, Pale mint: #EAF6F2
  static const Color _primaryTeal = Color(0xFF0B806F);
  static const Color _paleMint = Color(0xFFEAF6F2);

  late final AnimationController _entranceController;
  late final AnimationController _refillController;
  late final AnimationController _leafController;
  late final AnimationController _dotsController;

  @override
  void initState() {
    super.initState();

    // A. Entrance: smooth fade-in and scale-up
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    // B & C. Liquid filling & falling droplets animation loop
    _refillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    // D. Subtle swaying leaf animation loop
    _leafController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    // Sequential pulsing for 3 loading dots
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      // Ensure splash is visible gracefully while checking auth & services (minimum brief smooth appearance)
      await Future.wait([
        AuthService().authChanges().first,
        Future.delayed(const Duration(milliseconds: 1400)),
      ]);
    } catch (_) {
      // AuthGate handles auth errors and loading state if the initial check fails.
    }

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, animation, secondaryAnimation) => const AuthGate(),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _refillController.dispose();
    _leafController.dispose();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _primaryTeal,
      body: CustomPaint(
        painter: const RondaBackdrop(),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  // Upper-middle section: Animated Bottle Logo, App Name, Tagline
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Smooth animated refilling bottle with entrance fade/scale, rising liquid, droplets, swaying leaves
                          AnimatedRefillBottle(
                            entranceAnimation: _entranceController,
                            refillAnimation: _refillController,
                            leafAnimation: _leafController,
                            size: 78,
                          ),
                          const SizedBox(height: 26),

                          // Application Name
                          const Text(
                            'RefillRonda',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                              fontFamily: 'Montserrat',
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Main Tagline (ONLY this slogan)
                          const Text(
                            'Refill good habits.\nOne order at a time.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _paleMint,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Loading Indicator & Message
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 36,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Animated 3-dot loading indicator
                        _ThreeDotsIndicator(
                          controller: _dotsController,
                          dotColor: Colors.white,
                          dotSize: 7.0,
                          spacing: 8.0,
                        ),
                        const SizedBox(height: 14),

                        // Loading status message
                        const Text(
                          'Preparing your refill journey...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _paleMint,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Smooth, elegant animated RefillRonda bottle refilling widget
class AnimatedRefillBottle extends StatelessWidget {
  final AnimationController entranceAnimation;
  final AnimationController refillAnimation;
  final AnimationController leafAnimation;
  final double size;

  const AnimatedRefillBottle({
    super.key,
    required this.entranceAnimation,
    required this.refillAnimation,
    required this.leafAnimation,
    this.size = 76,
  });

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: entranceAnimation,
        curve: Curves.easeOut,
      ),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.82, end: 1.0).animate(
          CurvedAnimation(parent: entranceAnimation, curve: Curves.easeOutBack),
        ),
        child: AnimatedBuilder(
          animation: Listenable.merge([refillAnimation, leafAnimation]),
          builder: (context, child) {
            return SizedBox(
              width: size,
              height: size * 1.15, // extra room for top droplets & leaves
              child: CustomPaint(
                painter: _RefillBottlePainter(
                  refillProgress: refillAnimation.value,
                  leafSway: leafAnimation.value,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RefillBottlePainter extends CustomPainter {
  final double refillProgress; // 0.0 to 1.0
  final double leafSway; // 0.0 to 1.0

  _RefillBottlePainter({required this.refillProgress, required this.leafSway});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48.0;

    canvas.save();
    canvas.scale(scale, scale);

    // 1. Draw Falling Water Droplets (above the bottle opening y: 0 to 14)
    _drawDroplets(canvas);

    // 2. Draw Leaves above the bottle with subtle sway
    _drawSwayingLeaves(canvas);

    // 3. Draw White Bottle Body Outline & Background
    _drawBottle(canvas);

    // 4. Draw Rising Liquid inside the bottle (clipped to bottle interior)
    _drawRisingLiquid(canvas);

    // 5. Draw the bottle inner accent details (line & dot)
    _drawBottleAccents(canvas);

    canvas.restore();
  }

  void _drawDroplets(Canvas canvas) {
    // 2 small droplets falling in sequence
    // Cycle progress 0.0 to 1.0
    final drop1Progress = (refillProgress * 1.8) % 1.0;
    final drop2Progress = ((refillProgress + 0.45) * 1.8) % 1.0;

    // Droplet 1 falls from y=1 to y=13.5 (just entering bottle mouth)
    if (drop1Progress < 0.9) {
      final y1 = 1.0 + (drop1Progress * 12.5);
      final opacity1 = (1.0 - (drop1Progress / 0.9)).clamp(0.0, 1.0);
      final paint1 = Paint()
        ..color = const Color(0xFFEAF6F2).withValues(alpha: opacity1 * 0.85)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(24.0, y1), 1.2, paint1);
    }

    // Droplet 2
    if (drop2Progress < 0.9) {
      final y2 = 1.0 + (drop2Progress * 12.5);
      final opacity2 = (1.0 - (drop2Progress / 0.9)).clamp(0.0, 1.0);
      final paint2 = Paint()
        ..color = const Color(0xFFEAF6F2).withValues(alpha: opacity2 * 0.85)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(24.0, y2), 1.0, paint2);
    }
  }

  void _drawSwayingLeaves(Canvas canvas) {
    // Subtle rotation around leaf base (23, 11)
    final swayAngle =
        (leafSway - 0.5) * 0.12; // -0.06 to +0.06 radians (~3.5 deg)

    canvas.save();
    canvas.translate(23.0, 11.0);
    canvas.rotate(swayAngle);
    canvas.translate(-23.0, -11.0);

    // Stem: M23 11v3
    final stemPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(23, 11), const Offset(23, 14), stemPaint);

    // Mint Leaf (Right): M23 11c-.4-3.8 1.8-6.4 5.4-7.4.8 3.2-.9 5.8-5.4 7.4Z
    final leafMintPath = Path()
      ..moveTo(23, 11)
      ..cubicTo(22.6, 7.2, 24.8, 4.6, 28.4, 3.6)
      ..cubicTo(29.2, 6.8, 27.5, 9.4, 23, 11)
      ..close();
    final mintPaint = Paint()
      ..color = const Color(0xFFA8DCC0)
      ..style = PaintingStyle.fill;
    canvas.drawPath(leafMintPath, mintPaint);

    // White Leaf (Left): M23 11c-3-2.5-3.4-5.3-1.4-7.8 3.1 1.4 4 4 1.4 7.8Z
    final leafWhitePath = Path()
      ..moveTo(23, 11)
      ..cubicTo(20.0, 8.5, 19.6, 5.7, 21.6, 3.2)
      ..cubicTo(24.7, 4.6, 25.6, 7.2, 23, 11)
      ..close();
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(leafWhitePath, whitePaint);

    canvas.restore();
  }

  Path _getBottlePath() {
    // M20 14h8v3l2 2v14a2.5 2.5 0 0 1-2.5 2.5h-7A2.5 2.5 0 0 1 18 33V19l2-2z
    final path = Path()
      ..moveTo(20, 14)
      ..lineTo(28, 14)
      ..lineTo(28, 17)
      ..lineTo(30, 19)
      ..lineTo(30, 33)
      ..arcToPoint(const Offset(27.5, 35.5), radius: const Radius.circular(2.5))
      ..lineTo(20.5, 35.5)
      ..arcToPoint(const Offset(18, 33), radius: const Radius.circular(2.5))
      ..lineTo(18, 19)
      ..lineTo(20, 17)
      ..close();
    return path;
  }

  void _drawBottle(Canvas canvas) {
    final bottlePath = _getBottlePath();

    // Solid white bottle body
    final bottleFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(bottlePath, bottleFill);

    // Crisp white stroke outline
    final bottleStroke = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(bottlePath, bottleStroke);
  }

  void _drawRisingLiquid(Canvas canvas) {
    // Bottle interior bounds: y ranges from 35.5 (bottom) to 19 (shoulders) to 14 (neck)
    // Refill loops continuously: filling upward from 0.0 to 1.0
    // Ease-in-out curve for smooth liquid rising and subtle wave
    final fillLevel = Curves.easeInOut.transform(refillProgress);

    // Liquid surface y goes from 35.5 (empty) up to 20.0 (near full)
    final liquidY = 35.5 - (fillLevel * 15.0);

    canvas.save();
    // Clip strictly to the bottle interior so liquid NEVER overflows outside
    canvas.clipPath(_getBottlePath());

    final wavePath = Path();
    wavePath.moveTo(15, 37);

    // Animated gentle wave across the bottle width (x: 15 to 33)
    final waveOffset = refillProgress * math.pi * 2;
    wavePath.lineTo(15, liquidY);

    for (double x = 15; x <= 33; x += 1.5) {
      final y = liquidY + math.sin((x * 0.45) + waveOffset) * 0.6;
      wavePath.lineTo(x, y);
    }

    wavePath.lineTo(33, 37);
    wavePath.close();

    // Soft mint liquid fill (#EAF6F2 with high opacity for clean visible contrast on white)
    final liquidPaint = Paint()
      ..color = const Color(0xFFC7EBD9)
      ..style = PaintingStyle.fill;
    canvas.drawPath(wavePath, liquidPaint);

    // Slightly deeper mint surface highlight line
    final surfacePaint = Paint()
      ..color = const Color(0xFF7EC8A7)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    final surfacePath = Path();
    surfacePath.moveTo(17, liquidY);
    for (double x = 17; x <= 31; x += 1.5) {
      final y = liquidY + math.sin((x * 0.45) + waveOffset) * 0.6;
      surfacePath.lineTo(x, y);
    }
    canvas.drawPath(surfacePath, surfacePaint);

    canvas.restore();
  }

  void _drawBottleAccents(Canvas canvas) {
    // Inner bottle accent line: M20.5 25h7
    final linePaint = Paint()
      ..color = const Color(0xFF0B806F)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(20.5, 25), const Offset(27.5, 25), linePaint);

    // Center circular dot: cx="24" cy="31" r="1.4"
    final dotPaint = Paint()
      ..color = const Color(0xFF0B806F)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(24, 31), 1.4, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _RefillBottlePainter oldDelegate) =>
      oldDelegate.refillProgress != refillProgress ||
      oldDelegate.leafSway != leafSway;
}

/// Minimalist animated 3-dot loading indicator
class _ThreeDotsIndicator extends StatelessWidget {
  final AnimationController controller;
  final Color dotColor;
  final double dotSize;
  final double spacing;

  const _ThreeDotsIndicator({
    required this.controller,
    required this.dotColor,
    required this.dotSize,
    required this.spacing,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            // Sequential delay for each dot
            final double progress = (controller.value - (index * 0.2)) % 1.0;
            // Sine pulse for smooth opacity & scale between 0.35 and 1.0
            final double val = (math.sin(progress * math.pi * 2) + 1) / 2;
            final double opacity = 0.3 + (val * 0.7);
            final double scale = 0.8 + (val * 0.3);

            return Container(
              margin: EdgeInsets.symmetric(horizontal: spacing / 2),
              child: Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
