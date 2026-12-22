import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api.dart';
import '../../../core/widgets/api_view.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../authentication/application/auth_controller.dart';
import '../../authentication/domain/entities/user_role.dart';
import '../../loan_management/presentation/new_loan.dart';
import 'account_list.dart';

class CustomerAccountsScreen extends ConsumerWidget {
  const CustomerAccountsScreen({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lender =
        ref.watch(authControllerProvider).user?.role == UserRole.moneyLender;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accounts)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(lender ? l10n.newLoan : l10n.shopCredit),
        onPressed: () => lender
            ? createLoan(context, ref, customerId)
            : runAction(
                context,
                ref,
                () =>
                    ref.read(apiProvider).post('/customers/$customerId/credit'),
              ),
      ),
      body: ApiView(
        path: '/customers/$customerId/accounts',
        builder: (data) => accountCards(context, data as List, staff: true),
      ),
    );
  }
}
