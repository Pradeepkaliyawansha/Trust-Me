import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/error_message.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/utils/validation_messages.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../authentication/application/auth_controller.dart';
import '../../../authentication/domain/entities/nic_status.dart';
import '../../application/profile_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _name = TextEditingController(text: user?.fullName ?? '');
    _email = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref.read(profileControllerProvider.notifier).updateProfile(
          fullName: _name.text,
          email: _email.text,
        );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final error = ref.read(profileControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? l10n.profileUpdated : localizedError(l10n, error!)),
    ));
  }

  Future<void> _changeLanguage(Locale locale) async {
    ref.read(localeControllerProvider.notifier).setLocale(locale);
    // Best effort: the server uses this for SMS/notification language.
    await ref
        .read(profileControllerProvider.notifier)
        .updateProfile(locale: locale.languageCode);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authControllerProvider).user;
    final saving =
        ref.watch(profileControllerProvider.select((s) => s.isSubmitting));
    if (user == null) return const Scaffold(body: LoadingView());

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profile)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: Text(user.role.label(l10n)),
                      subtitle: Text(user.phone),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        AppTextField(
                          controller: _name,
                          label: l10n.fullName,
                          prefixIcon: Icons.person_outline,
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                              Validators.fullName(v).message(l10n),
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _email,
                          label: l10n.emailOptional,
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) =>
                              Validators.optionalEmail(v).message(l10n),
                        ),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          label: l10n.saveChanges,
                          isLoading: saving,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(l10n.language,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (locale, name) in supportedLanguageOptions)
                        ChoiceChip(
                          label: Text(name),
                          selected:
                              Localizations.localeOf(context).languageCode ==
                                  locale.languageCode,
                          onSelected: (_) => _changeLanguage(locale),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        user.nicStatus == NicStatus.verified
                            ? Icons.verified
                            : Icons.badge_outlined,
                      ),
                      title: Text(l10n.identityNic),
                      subtitle: Text(user.nicStatus.label(l10n)),
                      trailing: user.nicStatus == NicStatus.verified
                          ? null
                          : const Icon(Icons.chevron_right),
                      onTap: user.nicStatus == NicStatus.verified
                          ? null
                          : () => context.push(Routes.nic),
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.logout),
                    label: Text(l10n.signOut),
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
