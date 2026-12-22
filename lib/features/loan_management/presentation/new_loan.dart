import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../l10n/generated/app_localizations.dart';

Future<void> createLoan(
  BuildContext context,
  WidgetRef ref,
  String customerId,
) async {
  final l10n = AppLocalizations.of(context);
  final date = await showDatePicker(
    context: context,
    helpText: l10n.firstDueDate,
    initialDate: DateTime.now().add(const Duration(days: 30)),
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return;
  final frequency = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l10n.frequency),
      children: [
        for (final (value, label) in [
          ('DAILY', l10n.daily),
          ('WEEKLY', l10n.weekly),
          ('MONTHLY', l10n.monthly),
        ])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, value),
            child: Text(label),
          ),
      ],
    ),
  );
  if (frequency == null || !context.mounted) return;
  const number = TextInputType.number;
  final values = await showFormDialog(context, l10n.newLoan, [
    FieldSpec('principal', l10n.amount, keyboard: number),
    FieldSpec('interestRate', l10n.interestRate, keyboard: number),
    FieldSpec('installments', l10n.installments, keyboard: number),
  ]);
  if (values == null || !context.mounted) return;
  await runAction(
    context,
    ref,
    () => ref.read(apiProvider).post('/loans', {
      ...values,
      'customerId': customerId,
      'installments': int.tryParse(values['installments']!) ?? 0,
      'frequency': frequency,
      'firstDueDate': date.toIso8601String().substring(0, 10),
    }),
  );
}
