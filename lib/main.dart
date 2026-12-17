import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'core/ronda_theme.dart';
import 'screens/splash_screen.dart';
import 'widgets/refill_bottle_animation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const RefillRondaBootstrap());
}

class RefillRondaBootstrap extends StatelessWidget {
  const RefillRondaBootstrap({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'RefillRonda',
    navigatorObservers: [refillBottleRouteObserver],
    theme: rondaTheme(),
    home: const SplashScreen(),
  );
}
