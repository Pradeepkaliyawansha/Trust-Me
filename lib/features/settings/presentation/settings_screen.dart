import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../application/theme_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(themeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          ListTile(title: Text(l10n.theme)),
          for (final (value, label) in [
            (ThemeMode.system, l10n.themeSystem),
            (ThemeMode.light, l10n.themeLight),
            (ThemeMode.dark, l10n.themeDark),
          ])
            RadioListTile<ThemeMode>(
              title: Text(label),
              value: value,
              groupValue: mode,
              onChanged: (v) =>
                  ref.read(themeControllerProvider.notifier).set(v!),
            ),
          const Divider(),
          ListTile(title: Text(l10n.language)),
          for (final (value, name) in supportedLanguageOptions)
            RadioListTile<String>(
              title: Text(name),
              value: value.languageCode,
              groupValue: (locale ?? Localizations.localeOf(context))
                  .languageCode,
              onChanged: (_) => ref
                  .read(localeControllerProvider.notifier)
                  .setLocale(value),
            ),
        ],
      ),
    );
  }
}
