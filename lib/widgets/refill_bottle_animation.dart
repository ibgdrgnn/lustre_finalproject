import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Global route observer for the refill bottle animation to auto-replay
/// whenever the login screen becomes visible.
final RouteObserver<ModalRoute<dynamic>> refillBottleRouteObserver =
    RouteObserver<ModalRoute<dynamic>>();

class RefillBottleAnimation extends StatefulWidget {
  const RefillBottleAnimation({super.key});

  @override
  State<RefillBottleAnimation> createState() => _RefillBottleAnimationState();
}

class _RefillBottleAnimationState extends State<RefillBottleAnimation>
    with SingleTickerProviderStateMixin, RouteAware {
  late final AnimationController _controller = AnimationController(vsync: this);
  LottieComposition? _composition;

  void _onLoaded(LottieComposition composition) {
    _composition = composition;
    _play();
  }

  void _play() {
    final c = _composition;
    if (c == null) return;
    _controller.duration = c.duration * 1.4;
    _controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      refillBottleRouteObserver.subscribe(this, route);
    }
    // Replay every time the widget's dependencies change (e.g. fresh build)
    if (_composition != null) {
      _play();
    }
  }

  @override
  void didPopNext() {
    // Returned to this route from another route
    _play();
  }

  @override
  void dispose() {
    refillBottleRouteObserver.unsubscribe(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Lottie.asset(
    'assets/animations/handsoap_refilling.json',
    width: 64,
    height: 64,
    controller: _controller,
    repeat: false,
    fit: BoxFit.contain,
    onLoaded: _onLoaded,
  );
}

