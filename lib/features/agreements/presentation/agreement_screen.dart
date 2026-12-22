import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../digital_signature/presentation/signature_screen.dart';

class AgreementScreen extends ConsumerWidget {
  const AgreementScreen({
    super.key,
    required this.accountId,
    required this.staff,
  });

  final String accountId;
  final bool staff;

  String get _path => '/accounts/$accountId/agreement';

  Future<void> _draft(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final values = await showFormDialog(context, l10n.draftAgreement, [
      FieldSpec('terms', l10n.terms, keyboard: TextInputType.multiline),
    ]);
    if (values == null || !context.mounted) return;
    await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post(_path, values),
    );
  }

  Future<void> _sign(
    BuildContext context,
    WidgetRef ref,
    String versionId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final image = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const SignatureScreen()),
    );
    if (image == null || !context.mounted) return;
    final sent = await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post('$_path/otp'),
    );
    if (!sent || !context.mounted) return;
    final values = await showFormDialog(context, l10n.enterCode, [
      FieldSpec('code', l10n.enterCode, keyboard: TextInputType.number),
    ]);
    if (values == null || !context.mounted) return;
    await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post('$_path/sign', {
        'versionId': versionId,
        'code': values['code'],
        'imagePng': image,
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.agreement)),
      floatingActionButton: staff
          ? FloatingActionButton.extended(
              onPressed: () => _draft(context, ref),
              label: Text(l10n.draftAgreement),
            )
          : null,
      body: ApiView(
        path: _path,
        builder: (data) => [
          Text(data['content'] as String),
          const SizedBox(height: 16),
          Text(
            'v${data['version']} · ${(data['signedBy'] as List).join(', ')}',
          ),
          const SizedBox(height: 16),
          if (data['fullySigned'] != true)
            FilledButton(
              onPressed: () => _sign(context, ref, data['versionId'] as String),
              child: Text(l10n.sign),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
