import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import 'loading_animation.dart';

Future<void> showLogoutFlow(BuildContext context, {bool admin = false}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(admin ? 'Log out of admin?' : 'Log out of your account?'),
      content: const Text('You will return to the RefillRonda login screen.'),
      actions: [
        TextButton.icon(
          onPressed: () => Navigator.pop(dialogContext, false),
          icon: const Icon(Icons.close_rounded, size: 18), label: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(dialogContext, true),
          icon: const Icon(Icons.logout_rounded, size: 18), label: const Text('Log out'),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  final loading = DialogRoute<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.38),
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LoadingAnimation(size: 64, showLogo: false),
                SizedBox(height: 16),
                Text(
                  'Logging out…',
                  style: TextStyle(fontWeight: FontWeight.w700, color: rrInk),
                ),
                SizedBox(height: 4),
                Text(
                  'Please wait a moment',
                  style: TextStyle(color: rrMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  navigator.push(loading);
  var signedOut = false;
  try {
    await AuthService().signOut();
    signedOut = true;
  } catch (_) {
    if (messenger.mounted)
      messenger.showSnackBar(
        const SnackBar(content: Text('Unable to log out. Please try again.')),
      );
  } finally {
    if (navigator.mounted && loading.isActive) navigator.removeRoute(loading);
  }
  if (signedOut && navigator.mounted)
    navigator.popUntil((route) => route.isFirst);
}
