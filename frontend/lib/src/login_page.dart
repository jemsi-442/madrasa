import 'design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'public_shell.dart';
import 'public_entry_visuals.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.state,
    required this.onNavigate,
    required this.onSignedIn,
  });
  final AppState state;
  final PublicNavigate onNavigate;
  final VoidCallback onSignedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final loginController = TextEditingController();
  final passwordController = TextEditingController();
  final codeController = TextEditingController();
  bool platformLogin = false;
  bool revealPassword = false;

  @override
  void dispose() {
    loginController.dispose();
    passwordController.dispose();
    codeController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (widget.state.busy || !formKey.currentState!.validate()) return;
    final success = await widget.state.signIn(
      loginController.text,
      passwordController.text,
      code: platformLogin && codeController.text.isNotEmpty ? codeController.text.trim() : null,
    );
    if (success && mounted) {
      TextInput.finishAutofillContext();
      widget.onSignedIn();
    }
  }

  @override
  Widget build(BuildContext context) => AuthFrame(
    onNavigate: widget.onNavigate,
    mobileTitle: 'Sign in',
    child: AutofillGroup(
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EntryEyebrow('WELCOME TO AFAQ'),
            const SizedBox(height: 12),
            const Text(
              'Welcome Back',
              textAlign: TextAlign.left,
              style: TextStyle(
                fontFamily: 'NotoSerifDisplay',
                color: publicInk,
                fontSize: 36,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Sign in to your Afaq account to continue.',
              style: TextStyle(color: publicMuted, fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 28),
            LabeledField(
              label: 'Email / Username',
              child: TextFormField(
                key: const ValueKey('login-identifier'),
                controller: loginController,
                autofillHints: const [AutofillHints.username],
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'Enter your email or username',
                  prefixIcon: Icon(
                    Icons.mail_outline_rounded,
                    size: AfaqDesign.iconSmall,
                  ),
                ),
                validator: (value) => value?.trim().isEmpty ?? true
                    ? 'Enter your email or username.'
                    : null,
              ),
            ),
            const SizedBox(height: 22),
            LabeledField(
              label: 'Password',
              child: TextFormField(
                key: const ValueKey('login-password'),
                controller: passwordController,
                autofillHints: const [AutofillHints.password],
                obscureText: !revealPassword,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: platformLogin
                    ? TextInputAction.next
                    : TextInputAction.done,
                onFieldSubmitted: platformLogin ? null : (_) => submit(),
                decoration: InputDecoration(
                  hintText: 'Enter your password',
                  prefixIcon: const Icon(
                    Icons.lock_outline_rounded,
                    size: AfaqDesign.iconSmall,
                  ),
                  suffixIcon: IconButton(
                    tooltip: revealPassword ? 'Hide password' : 'Show password',
                    onPressed: () =>
                        setState(() => revealPassword = !revealPassword),
                    icon: Icon(
                      revealPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: AfaqDesign.iconSmall,
                    ),
                  ),
                ),
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Enter your password.' : null,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.security_outlined),
                onPressed: widget.state.busy
                    ? null
                    : () => setState(() {
                        platformLogin = !platformLogin;
                        codeController.clear();
                      }),
                label: Text(
                  platformLogin
                      ? 'Back to school sign-in'
                      : 'Platform staff sign-in',
                ),
              ),
            ),
            if (platformLogin)
              TextFormField(
                controller: codeController,
                decoration: const InputDecoration(
                  labelText: 'Authenticator code',
                  helperText: 'Required in production. Leave blank for development.',
                ),
                autofillHints: const [AutofillHints.oneTimeCode],
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                validator: (v) =>
                    (v ?? '').isEmpty || v?.length == 6 ? null : 'Enter your six-digit code.',
                onFieldSubmitted: (_) => submit(),
              ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.state.busy
                    ? null
                    : () => widget.onNavigate('/forgot-password'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1761AB),
                ),
                child: const Text(
                  'Forgot password?',
                  style: TextStyle(fontSize: 15),
                ),
              ),
            ),
            if (widget.state.error != null) ...[
              FormNotice(widget.state.error!),
              const SizedBox(height: 18),
            ],
            const SizedBox(height: 12),
            GoldAction(
              label: 'Login',
              icon: Icons.arrow_forward_rounded,
              busy: widget.state.busy,
              onPressed: submit,
            ),
            const SizedBox(height: 24),
            const Divider(color: publicBorder, height: 1),
            TextButton.icon(
              onPressed: widget.state.busy ? null : () => widget.onNavigate('/activate-learner'),
              icon: const Icon(Icons.school_outlined),
              label: const Text('Activate school account'),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  "Don't have an account?",
                  style: TextStyle(color: publicMuted, fontSize: 15),
                ),
                TextButton(
                  onPressed: widget.state.busy
                      ? null
                      : () => widget.onNavigate('/register'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF1761AB),
                  ),
                  child: const Text(
                    'Register here',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
