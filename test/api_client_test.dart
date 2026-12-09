import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/services/api_client.dart';

void main() {
  setUp(() {
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    SharedPreferences.setMockInitialValues({});
  });

  test('apiUri joins the base URL and the path', () {
    expect(
      apiUri('/trails/?zone=3').toString(),
      'http://api.test/api/trails/?zone=3',
    );
  });

  test('the default timeout is 15 seconds', () {
    expect(apiTimeout, const Duration(seconds: 15));
  });

  test('signed out: no Authorization header', () async {
    expect(await bearerHeaders(), isEmpty);
    expect(await authHeaders(), {'Content-Type': 'application/json'});
  });

  test('strips quotes and whitespace from the stored token', () async {
    SharedPreferences.setMockInitialValues({'auth_token': ' "abc.def" '});
    expect(await bearerHeaders(), {'Authorization': 'Bearer abc.def'});
  });

  test('authHeaders adds JSON content type on top of the bearer', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'tok'});
    expect(await authHeaders(), {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer tok',
    });
  });
}
