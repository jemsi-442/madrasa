import 'dart:convert';
import 'package:flutter/material.dart';
import 'api_client.dart';
import 'public_shell.dart';

class LearnerActivationPage extends StatefulWidget {
  const LearnerActivationPage({
    super.key,
    required this.api,
    required this.onNavigate,
  });
  final MifApiClient api;
  final PublicNavigate onNavigate;
  @override
  State<LearnerActivationPage> createState() => _ActivationState();
}

class _ActivationState extends State<LearnerActivationPage> {
  final form = GlobalKey<FormState>();
  final code = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool busy = false, activated = false;
  String? error;

  @override
  void dispose() {
    code.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.request(
        '/api/auth/learner-activation',
        method: 'POST',
        body: {'token': code.text.trim(), 'password': password.text},
      );
      if (!mounted) return;
      if (result is! Map || result['activated'] != true) {
        throw const FormatException();
      }
      code.clear();
      password.clear();
      confirm.clear();
      setState(() => activated = true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException
              ? e.message
              : 'Activation could not be confirmed. Try signing in or contact your school.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthFrame(
    onNavigate: widget.onNavigate,
    mobileTitle: 'School account',
    child: Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            activated
                ? 'Your school account is ready'
                : 'Activate school account',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          Text(
            activated
                ? 'Sign in with the email your school invited and the password you just chose.'
                : 'Use the private invitation from your school. Your class and previous learning records stay with you.',
          ),
          const SizedBox(height: 20),
          if (!activated) ...[
            TextFormField(
              controller: code,
              enabled: !busy,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Invitation code'),
              validator: (v) =>
                  RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter the full invitation code.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: password,
              enabled: !busy,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(labelText: 'New password'),
              validator: (v) => (v ?? '').length < 8
                  ? 'Use at least 8 characters.'
                  : utf8.encode(v!).length > 72
                  ? 'Use a shorter password.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: confirm,
              enabled: !busy,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              validator: (v) =>
                  v == password.text ? null : 'Passwords must match.',
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(liveRegion: true, child: Text(error!)),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? 'Activating...' : 'Activate my account'),
            ),
          ] else
            FilledButton(
              onPressed: () => widget.onNavigate('/login'),
              child: const Text('Sign in'),
            ),
        ],
      ),
    ),
  );
}
