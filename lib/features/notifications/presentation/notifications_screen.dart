import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api.dart';
import '../../../core/widgets/api_view.dart';
import '../../../l10n/generated/app_localizations.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).notifications)),
    body: ApiView(
      path: '/notifications',
      builder: (data) => [
        for (final n in data as List)
          ListTile(
            leading: Icon(
              n['readAt'] == null
                  ? Icons.notifications_active
                  : Icons.notifications_none,
            ),
            title: Text(n['title'] as String),
            subtitle: Text(n['body'] as String),
            onTap: () => runAction(
              context,
              ref,
              () =>
                  ref.read(apiProvider).post('/notifications/${n['id']}/read'),
            ),
          ),
      ],
    ),
  );
}
