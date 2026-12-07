import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/l10n/app_localizations.dart';

/// The text for a refused request, chosen by the reply's `code`. The API words
/// its errors in English only, so none of its text is returned.
String apiErrorMessage(
  AppLocalizations t,
  http.Response response, {
  required String fallback,
}) {
  // A proxy in front of the API may limit the rate without sending a code.
  if (response.statusCode == 429) return t.rate_limited;
  Object? code;
  try {
    final body = jsonDecode(response.body);
    if (body is Map) code = body['code'];
  } on FormatException {
    return fallback;
  }
  return switch (code) {
    'invalid_credentials' => t.invalid_credentials,
    'credentials_required' ||
    'fields_required' ||
    'passwords_required' => t.fill_all_fields,
    'email_taken' => t.email_taken,
    'username_taken' => t.username_taken,
    'weak_password' => t.weak_password,
    'wrong_current_password' => t.change_password_wrong_current,
    'password_unchanged' => t.change_password_same_as_current,
    'rate_limited' => t.rate_limited,
    _ => fallback,
  };
}
