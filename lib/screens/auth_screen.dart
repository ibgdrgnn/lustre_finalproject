import '../core/validation.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/auth_animated_background.dart';
import '../widgets/common_widgets.dart';
import '../widgets/loading_animation.dart';
import '../widgets/refill_bottle_animation.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.initialError});
  final String? initialError;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _register = false;
  bool _hideLoginPassword = true;
  bool _hideRegisterPassword = true;
  bool _hideConfirmPassword = true;
  bool _busy = false;
  bool _showLoadingLogo = true;
  late String? _error = widget.initialError;
  String _loadingMessage = 'Signing you in…';
  late final _auth = AuthService();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final activeFormKey = _register ? _registerFormKey : _loginFormKey;
    if (_busy || !InputCheck.validate(activeFormKey.currentState!)) return;
    setState(() {
      _busy = true;
      _showLoadingLogo = _register;
      _loadingMessage = _register
          ? 'Creating your account…'
          : 'Signing you in…';
      _error = null;
    });
    try {
      if (_register) {
        final localNumber = _phone.text.replaceAll(RegExp(r'\D'), '');
        await _auth.register(
          name: _name.text,
          email: _email.text,
          phoneNumber: '+63$localNumber',
          password: _password.text,
        );
      } else {
        await _auth.signIn(email: _email.text, password: _password.text);
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Unable to connect. Check your internet and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _busy = true;
      _showLoadingLogo = false;
      _loadingMessage = 'Signing in with Google…';
      _error = null;
    });
    try {
      await _auth.signInWithGoogle();
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } on GoogleSignInException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code == GoogleSignInExceptionCode.canceled
              ? null
              : _googleSignInMessage(error),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Google sign-in did not complete. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _googleSignInMessage(GoogleSignInException error) =>
      switch (error.code) {
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in is unavailable. Try signing in with email.',
        _ => 'Google sign-in failed. Please try again.',
      };

  String _authMessage(FirebaseAuthException error) => switch (error.code) {
    'email-already-in-use' => 'An account already uses that email.',
    'user-disabled' => 'Your account has been disabled. Contact the shop to restore access.',
    'invalid-email' => 'Enter a valid email address.',
    'weak-password' => 'Choose a password with at least 6 characters.',
    'user-not-found' ||
    'invalid-credential' ||
    'wrong-password' => 'Email or password is incorrect.',
    'network-request-failed' => 'Check your internet connection and try again.',
    'operation-not-allowed' => 'This sign-in method is unavailable.',
    'account-exists-with-different-credential' => 'This email already uses another sign-in method. Log in with that method first.',
    'too-many-requests' =>
      'Too many attempts. Wait a few minutes and try again.',
    _ => 'Authentication failed. Please try again.',
  };

  Widget _registerField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    bool obscureText = false,
    String? prefixText,
    List<TextInputFormatter>? inputFormatters,
    bool compact = false,
    bool isRequired = false,
    VoidCallback? onToggleVisibility,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: rrInk,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (isRequired)
            const Text(
              ' *',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        inputFormatters: inputFormatters,
        style: const TextStyle(
          fontSize: 15,
          color: rrInk,
          fontWeight: FontWeight.w500,
        ),
        textCapitalization: keyboardType == TextInputType.name
            ? TextCapitalization.words
            : TextCapitalization.none,
        autocorrect: keyboardType == TextInputType.name,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(
            onToggleVisibility != null
                ? Icons.lock_outline_rounded
                : keyboardType == TextInputType.emailAddress
                ? Icons.mail_outline_rounded
                : keyboardType == TextInputType.phone
                ? Icons.phone_iphone_rounded
                : Icons.person_outline_rounded,
            size: 19,
            color: rrGreen,
          ),
          prefixText: prefixText,
          prefixStyle: const TextStyle(color: rrInk, fontSize: 14),
          hintStyle: const TextStyle(
            color: Color(0xFF657B73),
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
          filled: true,
          fillColor: const Color(0xFFF7FAF8),
          suffixIcon: onToggleVisibility == null
              ? null
              : IconButton(
                  tooltip: obscureText ? 'Show password' : 'Hide password',
                  onPressed: onToggleVisibility,
                  icon: Icon(
                    obscureText
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                    color: rrMuted,
                  ),
                ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 15 : 13,
          ),
        ),
        validator: validator,
      ),
    ],
  );

  Widget _formPanel(List<Widget> fields) => Container(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: const Color(0xFFDBEAE3)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D075C52),
          blurRadius: 22,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: fields,
    ),
  );

  Widget _notice() {
    final success = _error == 'Password reset email sent.';
    final color = success ? rrDeepGreen : Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            success
                ? Icons.mark_email_read_outlined
                : Icons.error_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_error!, style: TextStyle(color: color, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _switchAction({required String prompt, required String action}) =>
      TextButton(
        onPressed: _busy
            ? null
            : () {
                FocusScope.of(context).unfocus();
                setState(() {
                  _register = !_register;
                  _error = null;
                });
              },
        child: Text.rich(
          TextSpan(
            text: '$prompt ',
            style: const TextStyle(color: Color(0xFF506860), fontSize: 13),
            children: [
              TextSpan(
                text: action,
                style: const TextStyle(
                  color: rrDeepGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      );

  Widget _buildRegisterForm() => ListView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
    children: [
      const _AuthHeading(
        title: 'Create account',
        subtitle: 'Save your details for easier refills and returns.',
      ),
      const SizedBox(height: 22),
      _formPanel([
        Form(
          key: _registerFormKey,
          child: Column(
            children: [
              _registerField(
                label: 'Full name',
                isRequired: true,
                hint: 'Your full name',
                controller: _name,
                keyboardType: TextInputType.name,
                validator: (v) => InputCheck.name(v),
              ),
              const SizedBox(height: 14),
              _registerField(
                label: 'Email address',
                isRequired: true,
                hint: 'name@example.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                validator: (value) => !InputCheck.email(value)
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 14),
              _registerField(
                label: 'Mobile number',
                isRequired: true,
                hint: '9XX XXX XXXX',
                prefixText: '+63   ',
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (value) => !RegExp(r'^9\d{9}$').hasMatch(value ?? '')
                    ? 'Enter 10 digits starting with 9.'
                    : null,
              ),
              const SizedBox(height: 14),
              _registerField(
                label: 'Password',
                isRequired: true,
                hint: 'Create a password',
                controller: _password,
                obscureText: _hideRegisterPassword,
                onToggleVisibility: () => setState(
                  () => _hideRegisterPassword = !_hideRegisterPassword,
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty || value.length < 6
                    ? 'Use at least 6 characters.'
                    : null,
              ),
              const SizedBox(height: 14),
              _registerField(
                label: 'Confirm password',
                isRequired: true,
                hint: 'Re-enter password',
                controller: _confirmPassword,
                obscureText: _hideConfirmPassword,
                onToggleVisibility: () => setState(
                  () => _hideConfirmPassword = !_hideConfirmPassword,
                ),
                validator: (value) =>
                    value != _password.text ? 'Passwords do not match.' : null,
              ),
            ],
          ),
        ),

        if (_error != null) _notice(),
        const SizedBox(height: 16),
        const Text(
          "By creating an account, you agree to the shop’s terms and privacy notice.",
          style: TextStyle(color: Color(0xFF536C62), fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Create account',
          onPressed: _busy ? () {} : _submit,
        ),
      ]),
      const SizedBox(height: 8),
      _switchAction(prompt: 'Already have an account?', action: 'Log in'),
    ],
  );

  Widget _buildLoginForm() {
    final compact = MediaQuery.sizeOf(context).height < 750;
    return ListView(
      shrinkWrap: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(18, compact ? 8 : 16, 18, 16),
      children: [
        Center(
          child: Container(
            width: compact ? 68 : 90,
            height: compact ? 68 : 90,
            padding: EdgeInsets.all(compact ? 6 : 12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: const Color(0xFFCEE6DA)),
              boxShadow: const [
                BoxShadow(color: Color(0x90E0F3E9), spreadRadius: 7),
                BoxShadow(
                  color: Color(0x10075C52),
                  offset: Offset(0, 6),
                  blurRadius: 18,
                ),
              ],
            ),
            child: const RefillBottleAnimation(),
          ),
        ),
        SizedBox(height: compact ? 12 : 20),
        const _AuthHeading(
          title: 'Welcome back',
          subtitle: 'Sign in to continue your refill journey.',
        ),
        SizedBox(height: compact ? 16 : 24),
        _formPanel([
          Form(
            key: _loginFormKey,
            child: Column(
              children: [
                _registerField(
                  label: 'Email address',
                  hint: 'name@example.com',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  compact: true,
                  validator: (value) => !InputCheck.email(value)
                      ? 'Enter a valid email address.'
                      : null,
                ),
                const SizedBox(height: 18),
                _registerField(
                  label: 'Password',
                  hint: '••••••••••',
                  controller: _password,
                  obscureText: _hideLoginPassword,
                  onToggleVisibility: () =>
                      setState(() => _hideLoginPassword = !_hideLoginPassword),
                  compact: true,
                  validator: (value) => value == null || value.length < 6
                      ? 'Use at least 6 characters.'
                      : null,
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy ? null : _resetPassword,
              child: const Text('Forgot password?'),
            ),
          ),

          if (_error != null) _notice(),
          const SizedBox(height: 4),
          PrimaryButton(label: 'Log in', onPressed: _busy ? () {} : _submit),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(child: Divider(height: 1)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'or',
                    style: TextStyle(fontSize: 12, color: Color(0xFF536C62)),
                  ),
                ),
                Expanded(child: Divider(height: 1)),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : _signInWithGoogle,
            icon: Image.asset(
              'assets/google_g_logo.png',
              width: 19,
              height: 19,
            ),
            label: const Text(
              'Continue with Google',
              textAlign: TextAlign.center,
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              foregroundColor: rrInk,
              side: const BorderSide(color: Color(0xFFCFE1D9)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        _switchAction(prompt: 'New to RefillRonda?', action: 'Create account'),
      ],
    );
  }

  Widget _buildAuthExperience() {
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: AuthAnimatedBackground()),
        Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  child: BrandHeader(),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    reverseDuration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.05, 0.035),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey<bool>(_register),
                      child: _register
                          ? _buildRegisterForm()
                          : _buildLoginForm(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _resetPassword() async {
    if (_busy) return;
    if (!InputCheck.email(_email.text)) {
      setState(() => _error = 'Enter a valid email to reset your password.');
      return;
    }
    setState(() {
      _busy = true;
      _showLoadingLogo = true;
      _loadingMessage = 'Sending reset email…';
      _error = null;
    });
    try {
      await _auth.resetPassword(_email.text.trim());
      if (mounted) setState(() => _error = 'Password reset email sent.');
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authMessage(error));
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not send the reset email. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Stack(
        children: [
          Positioned.fill(child: _buildAuthExperience()),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.38),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LoadingAnimation(size: 64, showLogo: _showLoadingLogo),
                        const SizedBox(height: 16),
                        Text(
                          _loadingMessage,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: rrInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'This may take a moment',
                          style: TextStyle(color: rrMuted, fontSize: 12),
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
  );
}

class _AuthHeading extends StatelessWidget {
  const _AuthHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 31,
          letterSpacing: -1.1,
          height: 1.12,
          color: rrInk,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          height: 1.4,
          color: Color(0xFF506860),
        ),
      ),
    ],
  );
}
