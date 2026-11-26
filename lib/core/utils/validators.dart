import '../constants/app_constants.dart';

enum ValidationError {
  required,
  invalidPhone,
  passwordTooShort,
  invalidNic,
  invalidEmail,
  invalidOtp,
  passwordMismatch,
  nameTooShort,
}

class Validators {
  const Validators._();

  static final _phone = RegExp(r'^(?:\+94|0094|94|0)?7\d{8}$');
  static final _nicOld = RegExp(r'^\d{9}[VvXx]$');
  static final _nicNew = RegExp(r'^\d{12}$');
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _otp = RegExp(r'^\d{6}$');

  static ValidationError? required(String? v) =>
      (v == null || v.trim().isEmpty) ? ValidationError.required : null;

  static ValidationError? fullName(String? v) {
    if (required(v) != null) return ValidationError.required;
    return v!.trim().length < 2 ? ValidationError.nameTooShort : null;
  }

  static ValidationError? phone(String? v) {
    if (required(v) != null) return ValidationError.required;
    final cleaned = v!.replaceAll(RegExp(r'[\s-]'), '');
    return _phone.hasMatch(cleaned) ? null : ValidationError.invalidPhone;
  }

  static ValidationError? optionalEmail(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _email.hasMatch(v.trim()) ? null : ValidationError.invalidEmail;
  }

  static ValidationError? password(String? v) {
    if (v == null || v.isEmpty) return ValidationError.required;
    return v.length < AppConstants.minPasswordLength
        ? ValidationError.passwordTooShort
        : null;
  }

  static ValidationError? confirmPassword(String? v, String original) {
    if (v == null || v.isEmpty) return ValidationError.required;
    return v == original ? null : ValidationError.passwordMismatch;
  }

  static ValidationError? otp(String? v) {
    if (required(v) != null) return ValidationError.required;
    return _otp.hasMatch(v!.trim()) ? null : ValidationError.invalidOtp;
  }

  static ValidationError? nic(String? v) {
    if (required(v) != null) return ValidationError.required;
    final s = v!.trim();
    return (_nicOld.hasMatch(s) || _nicNew.hasMatch(s))
        ? null
        : ValidationError.invalidNic;
  }

  /// Normalizes to E.164 (+94XXXXXXXXX). Assumes [phone] already validated.
  static String normalizePhone(String input) {
    var s = input.replaceAll(RegExp(r'[\s-]'), '');
    if (s.startsWith('+94')) return s;
    if (s.startsWith('0094')) return '+94${s.substring(4)}';
    if (s.startsWith('94') && s.length == 11) return '+$s';
    if (s.startsWith('0')) s = s.substring(1);
    return '+94$s';
  }
}
