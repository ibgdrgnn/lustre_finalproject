import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app/refillronda_app.dart';
import '../core/admin_access.dart';
import '../services/auth_service.dart';
import '../services/customer_repository.dart';
import '../widgets/loading_animation.dart';
import 'auth_screen.dart';
import 'admin_dashboard_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final _sessions = AuthService().authChanges();

  String? _notice;
  // A restored session should never consume a number after a profile reset.
  String? _restoredUid = FirebaseAuth.instance.currentUser?.uid;

  Future<void> _deny(String uid, String message) async {
    final auth = FirebaseAuth.instance;
    if (!mounted || auth.currentUser?.uid != uid) return;
    _notice = message;
    Navigator.of(context).popUntil((route) => route.isFirst);
    ScaffoldMessenger.of(context).clearSnackBars();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _sessions,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Scaffold(
          body: Center(child: Text('Could not connect to Firebase.')),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: LoadingAnimation(size: 100)));
      }
      final user = snapshot.data;
      if (user == null) {
        _restoredUid = null;
        return AuthScreen(initialError: _notice);
      }
      if (isAdminUser(user)) {
        _notice = null;
        return AdminDashboardScreen(
          key: ValueKey(user.uid),
          userId: adminAccountId(user.uid),
        );
      }
      return _CustomerSession(
        key: ValueKey(user.uid),
        user: user,
        restoring: _restoredUid == user.uid,
        onDenied: (message) => _deny(user.uid, message),
        onAllowed: () => _notice = null,
      );
    },
  );
}

class _CustomerSession extends StatefulWidget {
  const _CustomerSession({
    super.key,
    required this.user,
    required this.restoring,
    required this.onDenied,
    required this.onAllowed,
  });
  final User user;
  final bool restoring;
  final Future<void> Function(String) onDenied;
  final VoidCallback onAllowed;

  @override
  State<_CustomerSession> createState() => _CustomerSessionState();
}

class _CustomerSessionState extends State<_CustomerSession> {
  final _customers = CustomerRepository();
  late final String _code;
  late final _access = _resolve();

  Stream<bool> _resolve() async* {
    _code = widget.restoring
        ? await _customers.codeForUid(widget.user.uid)
        : await _customers.ensureProfile(widget.user);
    yield* _customers.watchAccess(_code);
  }

  @override
  Widget build(BuildContext context) => CustomerAccessGate(
    access: _access,
    onDenied: widget.onDenied,
    onAllowed: widget.onAllowed,
    child: Builder(builder: (_) => RefillRondaApp(customerId: _code)),
  );
}

/// Each instance belongs to one signed-in UID. Never show the customer UI
/// until the server confirms access, including for restored sessions.
class CustomerAccessGate extends StatefulWidget {
  const CustomerAccessGate({
    super.key,
    required this.access,
    required this.onDenied,
    required this.onAllowed,
    required this.child,
  });
  final Stream<bool> access;
  final Future<void> Function(String) onDenied;
  final VoidCallback onAllowed;
  final Widget child;

  @override
  State<CustomerAccessGate> createState() => _CustomerAccessGateState();
}

class _CustomerAccessGateState extends State<CustomerAccessGate> {
  static const disabled =
      'Your account has been disabled. Contact the shop to restore access.';
  static const unavailable =
      'Could not verify account access. Check your connection and sign in again.';
  late final StreamSubscription<bool> _subscription;
  Timer? _deadline;
  bool _allowed = false;
  bool _denied = false;
  bool _retry = false;

  @override
  void initState() {
    super.initState();
    _deadline = Timer(const Duration(seconds: 15), () => _reject(unavailable));
    _subscription = widget.access.listen(
      (allowed) {
        if (!mounted || _denied) return;
        _deadline?.cancel();
        if (!allowed) {
          _reject(disabled);
        } else if (!_allowed) {
          widget.onAllowed();
          setState(() => _allowed = true);
        }
      },
      onError: (Object error) {
        if (error is FirebaseAuthException &&
            error.code == 'profile-unavailable') {
          _reject('Please sign in again or create a new account.');
          return;
        }
        _reject(
          error is FirebaseException && error.code == 'permission-denied'
              ? disabled
              : unavailable,
        );
      },
    );
  }

  Future<void> _reject(String reason) async {
    if (!mounted || _denied) return;
    _deadline?.cancel();
    setState(() {
      _allowed = false;
      _denied = true;
      _retry = false;
    });
    try {
      await widget.onDenied(reason);
    } catch (_) {
      if (mounted) setState(() => _retry = true);
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return widget.child;
    return Scaffold(
      body: Center(
        child: _retry
            ? TextButton.icon(
                onPressed: () {
                  _denied = false;
                  _reject(unavailable);
                },
                icon: const Icon(Icons.logout),
                label: const Text('Retry sign out'),
              )
            : const LoadingAnimation(size: 64, showLogo: false),
      ),
    );
  }
}
