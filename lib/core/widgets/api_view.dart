import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../errors/error_message.dart';
import '../network/api.dart';
import 'state_views.dart';

/// Loading, error, retry and pull-to-refresh around one GET request.
class ApiView extends ConsumerWidget {
  const ApiView({super.key, required this.path, required this.builder});

  final String path;
  final List<Widget> Function(dynamic data) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ref
        .watch(apiGetProvider(path))
        .when(
          loading: () => const LoadingView(),
          error: (error, _) => ErrorView(
            message: localizedError(l10n, error),
            onRetry: () => ref.invalidate(apiGetProvider(path)),
          ),
          data: (data) {
            final children = builder(data);
            return RefreshIndicator(
              onRefresh: () => ref.refresh(apiGetProvider(path).future),
              child: ListView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: children.isEmpty
                    ? const [SizedBox(height: 320, child: EmptyView())]
                    : children,
              ),
            );
          },
        );
  }
}

/// Runs a mutation, refreshes cached data and reports failures.
Future<bool> runAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context);
  try {
    await action();
    container.invalidate(apiGetProvider);
    return true;
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(localizedError(l10n, error))),
    );
    return false;
  }
}
