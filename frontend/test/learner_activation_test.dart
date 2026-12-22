import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mif_app/src/api_client.dart';
import 'package:mif_app/src/learner_activation_page.dart';

void main() {
  testWidgets('school activation validates, handles expired codes and returns to sign in', (tester) async {
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    String? destination;
    final client = MockClient((req) async {
      expect(req.url.path, '/api/auth/learner-activation');
      expect(jsonDecode(req.body).keys, unorderedEquals(['token', 'password']));
      calls++;
      return calls == 1
          ? http.Response(jsonEncode({'message': 'Invitation expired.'}), 410)
          : http.Response(jsonEncode({'data': {'activated': true}}), 200);
    });
    await tester.pumpWidget(MaterialApp(home: LearnerActivationPage(
      api: MifApiClient(client: client), onNavigate: (path) => destination = path)));
    Future<void> tap(String text) async {
      final button = find.widgetWithText(FilledButton, text);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    await tap('Activate my account');
    expect(calls, 0);
    for (final (label, value) in [('Invitation code', 'a' * 43), ('New password', 'synthetic-password'), ('Confirm password', 'synthetic-password')]) {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }
    await tap('Activate my account');
    expect(find.text('Invitation expired.'), findsOneWidget);
    await tap('Activate my account');
    expect(find.text('Your school account is ready'), findsOneWidget);
    await tap('Sign in');
    expect(destination, '/login');
  });
}
