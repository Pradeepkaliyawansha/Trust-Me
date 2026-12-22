import 'package:flutter/material.dart';

import '../../../core/widgets/api_view.dart';
import '../../../l10n/generated/app_localizations.dart';

class DisputesScreen extends StatelessWidget {
  const DisputesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).disputes)),
    body: ApiView(
      path: '/disputes',
      builder: (data) => [
        for (final d in data as List)
          Card(
            child: ListTile(
              title: Text(d['reason'] as String),
              subtitle: Text((d['resolution'] ?? '') as String),
              trailing: Text(d['status'] as String),
            ),
          ),
      ],
    ),
  );
}
