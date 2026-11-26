import '../../../../l10n/generated/app_localizations.dart';

enum NicStatus {
  notSubmitted('NOT_SUBMITTED'),
  pending('PENDING'),
  verified('VERIFIED'),
  rejected('REJECTED');

  const NicStatus(this.apiValue);
  final String apiValue;

  static NicStatus fromApi(String value) => NicStatus.values.firstWhere(
        (s) => s.apiValue == value,
        orElse: () => NicStatus.notSubmitted,
      );

  String label(AppLocalizations l10n) => switch (this) {
        NicStatus.notSubmitted => l10n.nicStatusNotSubmitted,
        NicStatus.pending => l10n.nicStatusPending,
        NicStatus.verified => l10n.nicStatusVerified,
        NicStatus.rejected => l10n.nicStatusRejected,
      };
}
