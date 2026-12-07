import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/api_error_message.dart';

void main() {
  final pt = lookupAppLocalizations(const Locale('pt'));

  String message(String body, [int status = 400]) =>
      apiErrorMessage(pt, http.Response(body, status), fallback: 'fallback');

  final codes = {
    'invalid_credentials': pt.invalid_credentials,
    'credentials_required': pt.fill_all_fields,
    'fields_required': pt.fill_all_fields,
    'passwords_required': pt.fill_all_fields,
    'email_taken': pt.email_taken,
    'username_taken': pt.username_taken,
    'weak_password': pt.weak_password,
    'wrong_current_password': pt.change_password_wrong_current,
    'password_unchanged': pt.change_password_same_as_current,
    'rate_limited': pt.rate_limited,
  };
  codes.forEach((code, text) {
    test('$code has its own text', () {
      expect(message('{"detail": "English", "code": "$code"}'), text);
    });
  });

  for (final body in [
    '{"code": "something_new", "detail": "English"}',
    '{"detail": "English"}',
    '{"email": ["Enter a valid email address."]}',
    '["English"]',
    '<html>',
    '',
  ]) {
    test('the reply "$body" gets the fallback', () {
      expect(message(body), 'fallback');
    });
  }

  test('a 429 without a code is a rate limit', () {
    expect(message('<html>', 429), pt.rate_limited);
  });
}
