import 'package:flutter_test/flutter_test.dart';
import 'package:warehouse_app/core/utils/username.dart';

void main() {
  test('username becomes fake email, trimmed and lowercased', () {
    expect(usernameToEmail('  Ahmed.Ali '), 'ahmed.ali@company.local');
  });
  test('validateUsername', () {
    expect(validateUsername(''), isNotNull);
    expect(validateUsername('ab'), isNotNull);
    expect(validateUsername('أحمد'), isNotNull);
    expect(validateUsername('ahmed_1'), isNull);
  });
  test('validatePassword', () {
    expect(validatePassword('12345'), isNotNull);
    expect(validatePassword('123456'), isNull);
  });
}
