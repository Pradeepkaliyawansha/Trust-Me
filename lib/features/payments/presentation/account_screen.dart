import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/api.dart';
import '../../../core/router/route_names.dart';
import '../../../core/utils/money_formatter.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'pending_keys.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({
    super.key,
    required this.accountId,
    required this.staff,
  });

  final String accountId;
  final bool staff;

  Future<void> _entry(BuildContext context, WidgetRef ref, String type) async {
    final l10n = AppLocalizations.of(context);
    final values = await showFormDialog(
      context,
      type == 'PAYMENT' ? l10n.recordPayment : l10n.addCharge,
      [
        FieldSpec('amount', l10n.amount, keyboard: TextInputType.number),
        FieldSpec('note', l10n.note, optional: true),
      ],
    );
    if (values == null || !context.mounted) return;
    final keys = ref.read(pendingKeysProvider);
    final intent = '$accountId|$type|${values['amount']}';
    await runAction(context, ref, () async {
      try {
        await ref.read(apiProvider).post('/accounts/$accountId/entries', {
          ...values,
          'type': type,
          'idempotencyKey': keys.putIfAbsent(intent, newKey),
        });
        keys.remove(intent);
      } on AppException catch (e) {
        // A definite rejection frees the key; network doubt keeps it.
        final status = e.statusCode ?? 0;
        if (status >= 400 && status < 500) keys.remove(intent);
        rethrow;
      }
    });
  }

  Future<void> _withReason(
    BuildContext context,
    WidgetRef ref,
    String title,
    Future<void> Function(String reason) send,
  ) async {
    final values = await showFormDialog(context, title, [
      FieldSpec('reason', AppLocalizations.of(context).reason),
    ]);
    if (values == null || !context.mounted) return;
    await runAction(context, ref, () => send(values['reason']!));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(apiProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.accounts),
        actions: [
          IconButton(
            tooltip: l10n.agreement,
            icon: const Icon(Icons.description_outlined),
            onPressed: () =>
                context.push(Routes.agreement(accountId, staff: staff)),
          ),
          IconButton(
            tooltip: l10n.raiseDispute,
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => _withReason(
              context,
              ref,
              l10n.raiseDispute,
              (reason) => api.post('/disputes', {
                'accountId': accountId,
                'reason': reason,
              }),
            ),
          ),
        ],
      ),
      body: ApiView(
        path: '/accounts/$accountId',
        builder: (data) => [
          Card(
            child: ListTile(
              title: Text(l10n.balance),
              subtitle: Text(data['customerName'] as String),
              trailing: Text(
                MoneyFormatter.format(data['balance'] as String),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          if (staff)
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () => _entry(context, ref, 'PAYMENT'),
                  child: Text(l10n.recordPayment),
                ),
                if (data['type'] == 'CREDIT')
                  OutlinedButton(
                    onPressed: () => _entry(context, ref, 'CHARGE'),
                    child: Text(l10n.addCharge),
                  ),
              ],
            ),
          for (final s in data['schedule'] as List)
            ListTile(
              title: Text(MoneyFormatter.format(s['amount'] as String)),
              subtitle: Text(s['dueDate'] as String),
              trailing: StatusChip(
                status: switch (s['status']) {
                  'PAID' => PaymentStatus.paid,
                  'OVERDUE' => PaymentStatus.overdue,
                  _ => PaymentStatus.upcoming,
                },
              ),
            ),
          const Divider(),
          for (final e in (data['entries'] as List).reversed)
            ListTile(
              title: Text('${e['type']}  ${e['note'] ?? ''}'),
              subtitle: Text((e['createdAt'] as String).substring(0, 10)),
              trailing: Text(MoneyFormatter.format(e['amount'] as String)),
              onLongPress: !staff || e['type'] == 'REVERSAL'
                  ? null
                  : () => _withReason(
                      context,
                      ref,
                      l10n.reverseEntry,
                      (reason) => api.post('/entries/${e['id']}/reverse', {
                        'reason': reason,
                      }),
                    ),
            ),
        ],
      ),
    );
  }
}
