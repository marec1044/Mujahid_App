class AuthException implements Exception {
  const AuthException(this.message, [this.code]);

  final String message;
  final String? code;

  @override
  String toString() => 'AuthException$code: $message';
}

class UserNotFoundException extends AuthException {
  const UserNotFoundException({String? code})
    : super('المستخدم غير موجود', code);
}

class WrongPasswordException extends AuthException {
  const WrongPasswordException({String? code})
    : super('كلمة المرور غير صحيحة', code);
}

class EmailAlreadyInUseException extends AuthException {
  const EmailAlreadyInUseException({String? code})
    : super('البريد الإلكتروني مستخدم مسبقاً', code);
}

class InvalidEmailException extends AuthException {
  const InvalidEmailException({String? code})
    : super('البريد الإلكتروني غير صالح', code);
}

class WeakPasswordException extends AuthException {
  const WeakPasswordException({String? code})
    : super('كلمة المرور ضعيفة جداً', code);
}

class TooManyRequestsException extends AuthException {
  const TooManyRequestsException({String? code})
    : super('محاولات كثيرة جداً، حاول لاحقاً', code);
}

class NetworkRequestFailedException extends AuthException {
  const NetworkRequestFailedException({String? code})
    : super('فشل الاتصال بالشبكة', code);
}

class UserCancelledException extends AuthException {
  const UserCancelledException({
    String? code,
    String message = 'تم الإلغاء من قبل المستخدم',
  }) : super(message, code);
}

class UnknownAuthException extends AuthException {
  const UnknownAuthException({String? code, required String message})
    : super(message, code);
}
