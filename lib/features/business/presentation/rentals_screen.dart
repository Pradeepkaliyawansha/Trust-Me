import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api.dart';
import '../../../core/router/route_names.dart';
import '../../../core/widgets/api_view.dart';
import '../../../core/widgets/form_dialog.dart';
import '../../../l10n/generated/app_localizations.dart';

class RentalsScreen extends ConsumerWidget {
  const RentalsScreen({super.key});

  Future<void> _addVehicle(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final values = await showFormDialog(context, l10n.addVehicle, [
      FieldSpec('regNo', l10n.regNo),
      FieldSpec('model', l10n.vehicleModel),
      FieldSpec('dailyRate', l10n.dailyRate, keyboard: TextInputType.number),
    ]);
    if (values == null || !context.mounted) return;
    await runAction(
      context,
      ref,
      () => ref.read(apiProvider).post('/rentals/vehicles', values),
    );
  }

  Future<String?> _pick(
    BuildContext context,
    List<dynamic> rows,
    String Function(dynamic) label,
  ) => showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      children: [
        for (final r in rows)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, r['id'] as String),
            child: Text(label(r)),
          ),
      ],
    ),
  );

  Future<void> _book(
    BuildContext context,
    WidgetRef ref,
    String vehicleId,
  ) async {
    final api = ref.read(apiProvider);
    List<dynamic> customers = [];
    final loaded = await runAction(context, ref, () async {
      customers = await api.get('/customers') as List;
    });
    if (!loaded || !context.mounted) return;
    final customerId = await _pick(
      context,
      customers,
      (c) => c['name'] as String,
    );
    if (customerId == null || !context.mounted) return;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (range == null || !context.mounted) return;
    String day(DateTime d) => d.toIso8601String().substring(0, 10);
    await runAction(
      context,
      ref,
      () => api.post('/rentals/bookings', {
        'vehicleId': vehicleId,
        'customerId': customerId,
        'startDate': day(range.start),
        'endDate': day(range.end),
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.rentals),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.vehicles),
              Tab(text: l10n.bookings),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: l10n.addVehicle,
          onPressed: () => _addVehicle(context, ref),
          child: const Icon(Icons.add),
        ),
        body: TabBarView(
          children: [
            ApiView(
              path: '/rentals/vehicles',
              builder: (data) => [
                for (final v in data as List)
                  ListTile(
                    title: Text('${v['regNo']} · ${v['model']}'),
                    subtitle: Text('LKR ${v['dailyRate']}'),
                    trailing: const Icon(Icons.event_available),
                    onTap: () => _book(context, ref, v['id'] as String),
                  ),
              ],
            ),
            ApiView(
              path: '/rentals/bookings',
              builder: (data) => [
                for (final b in data as List)
                  ListTile(
                    title: Text(
                      '${b['vehicle']['regNo']} · ${b['customer']['name']}',
                    ),
                    subtitle: Text(
                      '${(b['startDate'] as String).substring(0, 10)} → ${(b['endDate'] as String).substring(0, 10)}  ${b['status']}',
                    ),
                    onTap: () => context.push(
                      Routes.account(b['accountId'] as String, staff: true),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (status) => runAction(
                        context,
                        ref,
                        () => ref.read(apiProvider).patch(
                          '/rentals/bookings/${b['id']}',
                          {'status': status},
                        ),
                      ),
                      itemBuilder: (_) => [
                        for (final s in const [
                          'ACTIVE',
                          'RETURNED',
                          'CANCELLED',
                        ])
                          PopupMenuItem(value: s, child: Text(s)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
