import 'package:flutter/material.dart';

import '../core/app_colors.dart';

const customerNavItems = [
  (Icons.home_outlined, Icons.home_rounded, 'Home'),
  (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Browse'),
  (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
  (Icons.recycling_outlined, Icons.recycling_rounded, 'My Ronda'),
  (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
];

class RondaNavBar extends StatelessWidget {
  const RondaNavBar({
    super.key,
    required this.index,
    required this.onChanged,
    required this.items,
  });
  final int index;
  final ValueChanged<int> onChanged;
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: Color(0xFFE0ECE6))),
      boxShadow: [
        BoxShadow(
          color: Color(0x08073229),
          blurRadius: 22,
          offset: Offset(0, -5),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onChanged(i),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(2, 8, 2, 9),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              curve: Curves.easeOutCubic,
                              duration: const Duration(milliseconds: 240),
                              height: 32,
                              width: i == index ? 51 : 36,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? const Color(0xFFD8F3E6)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Icon(
                                i == index ? items[i].$2 : items[i].$1,
                                color: i == index ? rrDeepGreen : rrMuted,
                                size: 23,
                              ),
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                items[i].$3,
                                style: TextStyle(
                                  color: i == index ? rrDeepGreen : rrMuted,
                                  fontSize: 11.5,
                                  letterSpacing: -.1,
                                  fontWeight: i == index
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RondaSectionTitle extends StatelessWidget {
  const RondaSectionTitle(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
            letterSpacing: -.55,
            color: rrInk,
            height: 1.17,
          ),
        ),
      ),
      if (action != null)
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.only(left: 10),
            minimumSize: const Size(0, 38),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 18),
            ],
          ),
        ),
    ],
  );
}

class RondaHero extends StatelessWidget {
  const RondaHero({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.child,
    this.artwork,
  });
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? child;
  final Widget? artwork;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF064D44), rrGreen],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x17065043),
          blurRadius: 18,
          offset: Offset(0, 7),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: CustomPaint(
      painter: const RondaBackdrop(),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (eyebrow.isNotEmpty) ...[
                          Text(
                            eyebrow.toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFFBEF2D8),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              fontSize: 10.5,
                            ),
                          ),
                          const SizedBox(height: 7),
                        ],
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 27,
                            height: 1.12,
                            letterSpacing: -.85,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            subtitle!,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Color(0xFFE1F7EF),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (artwork != null) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .25,
                      ),
                      child: artwork!,
                    ),
                  ],
                ],
              ),
              if (child != null) ...[const SizedBox(height: 16), child!],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Translucent water contours shared by the header panels and splash screen.
class RondaBackdrop extends CustomPainter {
  const RondaBackdrop();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()..color = const Color(0x1278F0BD);
    canvas.drawPath(
      Path()
        ..moveTo(w * .27, h)
        ..cubicTo(w * .66, h * .87, w * .54, h * .55, w * .86, h * .34)
        ..quadraticBezierTo(w * .99, h * .24, w * 1.03, -4)
        ..lineTo(w, h)
        ..close(),
      p,
    );
    p.color = const Color(0x187FE4B7);
    canvas.drawPath(
      Path()
        ..moveTo(w * .59, h)
        ..cubicTo(w * .81, h * .86, w * .74, h * .67, w, h * .52)
        ..lineTo(w, h)
        ..close(),
      p,
    );
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x239CEACA);
    for (final r in [.42, .50, .58]) {
      canvas.drawCircle(Offset(w * .96, h * .04), size.shortestSide * r, p);
    }
  }

  @override
  bool shouldRepaint(RondaBackdrop oldDelegate) => false;
}
