import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_colors.dart';

class LoadingAnimation extends StatelessWidget {
  const LoadingAnimation({super.key, this.size = 72, this.showLogo = true});

  final double size;
  final bool showLogo;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const CircularProgressIndicator(
          strokeWidth: 3,
          color: rrGreen,
          backgroundColor: rrMint,
          strokeCap: StrokeCap.round,
          semanticsLabel: 'Loading',
        ),
        if (showLogo)
          Padding(
            padding: EdgeInsets.all(size * .09),
            child: SvgPicture.asset(
              'assets/refillronda_mark.svg',
              excludeFromSemantics: true,
            ),
          ),
      ],
    ),
  );
}
