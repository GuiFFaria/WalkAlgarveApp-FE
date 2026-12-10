import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/screens/change_password/change_password_screen.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/register/register_screen.dart';

import 'auth_screens_test.dart' show connect, fillRegister, open, submit;

List<List<String>?> hints(WidgetTester tester) => [
  for (final field in tester.widgetList<TextField>(find.byType(TextField)))
    field.autofillHints?.toList(),
];

/// What the app told the password manager when it closed a form: true to save.
List<bool> closings(WidgetTester tester) => [
  for (final call in tester.testTextInput.log)
    if (call.method == 'TextInput.finishAutofillContext')
      call.arguments as bool,
];

Future<void> answering(int status, Future<void> Function() body) =>
    http.runWithClient(
      body,
      () => MockClient(
        (_) async => http.Response(
          '{"access": "access", "refresh": "refresh", "user": {"id": 7}}',
          status,
        ),
      ),
    );

Future<void> signIn(WidgetTester tester) async {
  await open(tester, const LoginScreen());
  await tester.enterText(find.byType(TextField).at(0), 'hiker@example.com');
  await tester.enterText(find.byType(TextField).at(1), 'secret123');
  await submit(tester);
}

Future<void> register(WidgetTester tester) async {
  await open(tester, const RegisterScreen());
  await fillRegister(tester, password: 'secret123', confirmation: 'secret123');
  await submit(tester);
}

Future<void> changePassword(WidgetTester tester) async {
  await open(tester, const ChangePasswordScreen());
  await tester.enterText(find.byType(TextField).at(0), 'secret123');
  await tester.enterText(find.byType(TextField).at(1), 'secret456');
  await tester.enterText(find.byType(TextField).at(2), 'secret456');
  await submit(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'auth_token': 'token'});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  testWidgets('login asks for the saved email and password', (tester) async {
    await open(tester, const LoginScreen());

    expect(hints(tester), [
      [AutofillHints.username, AutofillHints.email],
      [AutofillHints.password],
    ]);
  });

  testWidgets('registration saves the email as the username', (tester) async {
    await open(tester, const RegisterScreen());

    expect(hints(tester), [
      [AutofillHints.nickname],
      [AutofillHints.username, AutofillHints.email],
      [AutofillHints.newPassword],
      [AutofillHints.newPassword],
    ]);
  });

  testWidgets('change password tells the old password from the new', (
    tester,
  ) async {
    await open(tester, const ChangePasswordScreen());

    expect(hints(tester), [
      [AutofillHints.password],
      [AutofillHints.newPassword],
      [AutofillHints.newPassword],
    ]);
  });

  for (final (name, screen) in [
    ('login', const LoginScreen()),
    ('registration', const RegisterScreen()),
    ('change password', const ChangePasswordScreen()),
  ]) {
    testWidgets('$name fills its fields as one set', (tester) async {
      await open(tester, screen);

      final groups = {
        for (final field in find.byType(TextField).evaluate())
          field.findAncestorWidgetOfExactType<AutofillGroup>(),
      };

      expect(groups, hasLength(1));
      expect(groups.single?.onDisposeAction, AutofillContextAction.cancel);
    });
  }

  for (final (name, form, accepted) in [
    ('login', signIn, 200),
    ('registration', register, 201),
    ('change password', changePassword, 200),
  ]) {
    testWidgets('$name offers to save what the server accepted', (
      tester,
    ) async {
      connect(tester, online: true);
      await answering(accepted, () => form(tester));

      expect(closings(tester).first, isTrue);
    });

    testWidgets('$name does not offer to save what the server refused', (
      tester,
    ) async {
      connect(tester, online: true);
      await answering(400, () => form(tester));
      await tester.pumpWidget(const SizedBox());

      expect(closings(tester), isNot(contains(true)));
    });
  }
}
