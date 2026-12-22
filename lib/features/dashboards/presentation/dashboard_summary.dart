import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api.dart';
import '../../../core/utils/money_formatter.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Staff totals plus a six-month collections bar chart.
class DashboardSummary extends ConsumerWidget {
  const DashboardSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(apiGetProvider('/dashboard')).valueOrNull;
    if (data == null) return const LinearProgressIndicator();
    final months = Map<String, dynamic>.from(data['collectionsByMonth'] as Map);
    final values = months.values
        .map((v) => double.tryParse(v as String) ?? 0)
        .toList();
    final max = values.fold<double>(1, (a, b) => b > a ? b : a);
    Widget total(String label, String amount) => ListTile(
      title: Text(label),
      trailing: Text(MoneyFormatter.format(amount)),
    );
    return Card(
      child: Column(
        children: [
          total(l10n.outstanding, data['outstanding'] as String),
          total(l10n.statusOverdue, data['overdue'] as String),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              height: 100,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < values.length; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: (values[i] / max * 72).clamp(2, 72),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          Text(months.keys.elementAt(i).substring(5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
