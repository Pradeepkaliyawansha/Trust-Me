import '../../l10n/generated/app_localizations.dart';
import 'validators.dart';

/// Maps a validator result to localized text. Shared by every form.
extension ValidationErrorMessage on ValidationError? {
  String? message(AppLocalizations l10n) => switch (this) {
        null => null,
        ValidationError.required => l10n.fieldRequired,
        ValidationError.invalidPhone => l10n.invalidPhone,
        ValidationError.passwordTooShort => l10n.passwordTooShort,
        ValidationError.invalidNic => l10n.invalidNic,
        ValidationError.invalidEmail => l10n.invalidEmail,
        ValidationError.invalidOtp => l10n.invalidOtp,
        ValidationError.passwordMismatch => l10n.passwordMismatch,
        ValidationError.nameTooShort => l10n.nameTooShort,
      };
}
