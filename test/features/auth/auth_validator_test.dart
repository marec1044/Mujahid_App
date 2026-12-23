import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/auth/domain/validators/auth_validator.dart';

void main() {
  group('AuthValidator.validateName', () {
    test('rejects empty names', () {
      expect(AuthValidator.validateName(null), isNotNull);
      expect(AuthValidator.validateName('   '), isNotNull);
    });

    test('rejects names shorter than two characters', () {
      expect(AuthValidator.validateName('م'), isNotNull);
    });

    test('accepts a normal Arabic name', () {
      expect(AuthValidator.validateName('مجاهد'), isNull);
    });
  });

  group('AuthValidator.validateEmail', () {
    test('rejects empty email', () {
      expect(AuthValidator.validateEmail(''), isNotNull);
    });

    test('rejects malformed email', () {
      expect(AuthValidator.validateEmail('not-an-email'), isNotNull);
      expect(AuthValidator.validateEmail('user@domain'), isNotNull);
    });

    test('accepts a valid email, ignoring surrounding spaces', () {
      expect(AuthValidator.validateEmail(' user@example.com '), isNull);
    });
  });

  group('AuthValidator.validatePassword', () {
    test('rejects empty and short passwords', () {
      expect(AuthValidator.validatePassword(null), isNotNull);
      expect(AuthValidator.validatePassword('1234567'), isNotNull);
    });

    test('accepts eight characters or more', () {
      expect(AuthValidator.validatePassword('12345678'), isNull);
    });
  });

  test('login accepts older short passwords but requires a value', () {
    expect(AuthValidator.validateLoginPassword('123456'), isNull);
    expect(AuthValidator.validateLoginPassword(''), isNotNull);
  });

  group('AuthValidator.validateConfirmPassword', () {
    test('rejects empty confirmation', () {
      expect(
        AuthValidator.validateConfirmPassword('', 'password123'),
        isNotNull,
      );
    });

    test('rejects a mismatched confirmation', () {
      expect(
        AuthValidator.validateConfirmPassword('password124', 'password123'),
        isNotNull,
      );
    });

    test('accepts a matching confirmation', () {
      expect(
        AuthValidator.validateConfirmPassword('password123', 'password123'),
        isNull,
      );
    });
  });
}
