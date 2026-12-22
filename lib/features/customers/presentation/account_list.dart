import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/route_names.dart';
import '../../../core/utils/money_formatter.dart';

List<Widget> accountCards(
  BuildContext context,
  List<dynamic> accounts, {
  required bool staff,
}) => [
  for (final a in accounts)
    Card(
      child: ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text('${a['type']} · ${a['customerName']}'),
        subtitle: Text(a['status'] as String),
        trailing: Text(MoneyFormatter.format(a['balance'] as String)),
        onTap: () =>
            context.push(Routes.account(a['id'] as String, staff: staff)),
      ),
    ),
];
