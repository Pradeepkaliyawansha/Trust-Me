import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api.dart';
import '../../../core/router/route_names.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../authentication/domain/entities/auth_user.dart';
import '../../authentication/domain/entities/user_role.dart';
import '../../customers/presentation/account_list.dart';
import 'dashboard_summary.dart';

/// Workspace tools for staff, plus the user's own balances.
class HomeBody extends ConsumerWidget {
  const HomeBody({super.key, required this.user});

  final AuthUser user;

  Future<void> _addEmployee(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final values = await showFormDialog(context, l10n.addEmployee, [
      FieldSpec('phone', l10n.phoneNumber, keyboard: TextInputType.phone),
    ]);
    if (values == null || !context.mounted) return;
    await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post('/employees', {
        'phone': Validators.normalizePhone(values['phone']!),
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    Widget tile(IconData icon, String label, VoidCallback onTap) => Card(
          child: ListTile(
            leading: Icon(icon),
            title: Text(label),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );
    final mine = ref.watch(apiGetProvider('/my/accounts')).valueOrNull;
    final staff = user.tenantId != null;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(apiGetProvider),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (staff) ...[
            const DashboardSummary(),
            tile(
              Icons.people_outline,
              l10n.customers,
              () => context.push(Routes.customers),
            ),
            if (user.role != UserRole.moneyLender)
              tile(
                Icons.directions_car_outlined,
                l10n.rentals,
                () => context.push(Routes.rentals),
              ),
            if (user.role != UserRole.customer)
              tile(
                Icons.group_add_outlined,
                l10n.addEmployee,
                () => _addEmployee(context, ref),
              ),
          ],
          tile(
            Icons.notifications_outlined,
            l10n.notifications,
            () => context.push(Routes.notifications),
          ),
          tile(
            Icons.flag_outlined,
            l10n.disputes,
            () => context.push(Routes.disputes),
          ),
          tile(
            Icons.settings_outlined,
            l10n.settings,
            () => context.push(Routes.settings),
          ),
          if (mine != null)
            ...accountCards(context, mine as List, staff: false),
        ],
      ),
    );
  }
}
