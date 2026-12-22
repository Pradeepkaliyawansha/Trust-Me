import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api.dart';
import '../../../core/router/route_names.dart';
import '../../../core/utils/money_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../l10n/generated/app_localizations.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _query = '';

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final values = await showFormDialog(context, l10n.addCustomer, [
      FieldSpec('name', l10n.name),
      FieldSpec('phone', l10n.phoneNumber, keyboard: TextInputType.phone),
      FieldSpec('address', l10n.address, optional: true),
      FieldSpec(
        'creditLimit',
        l10n.creditLimit,
        keyboard: TextInputType.number,
        optional: true,
      ),
    ]);
    if (values == null || !mounted) return;
    values['phone'] = Validators.normalizePhone(values['phone']!);
    await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post('/customers', values),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.customers)),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.addCustomer,
        onPressed: _add,
        child: const Icon(Icons.person_add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                labelText: l10n.search,
                prefixIcon: const Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: ApiView(
              path: '/customers?q=${Uri.encodeQueryComponent(_query)}',
              builder: (data) => [
                for (final c in data as List)
                  Card(
                    child: ListTile(
                      title: Text(c['name'] as String),
                      subtitle: Text(c['phone'] as String),
                      trailing: Text(
                        MoneyFormatter.format(c['balance'] as String),
                      ),
                      onTap: () => context.push(
                        Routes.customerAccounts(c['id'] as String),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
