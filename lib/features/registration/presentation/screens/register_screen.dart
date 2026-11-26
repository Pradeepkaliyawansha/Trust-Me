import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/error_message.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/utils/validation_messages.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../application/registration_controller.dart';
import '../../domain/entities/registration_request.dart';

const _selfServiceRoles = [
  UserRole.businessOwner,
  UserRole.moneyLender,
  UserRole.customer,
];

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  UserRole _role = UserRole.customer;

  @override
  void dispose() {
    for (final c in [_name, _phone, _business, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _localeCode {
    final code = Localizations.localeOf(context).languageCode;
    return const {'en', 'si', 'ta'}.contains(code) ? code : 'en';
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final challenge = await ref.read(registrationControllerProvider.notifier).register(
          RegistrationRequest(
            fullName: _name.text,
            phone: _phone.text,
            password: _password.text,
            role: _role,
            email: _email.text,
            businessName: _role == UserRole.customer ? null : _business.text,
            locale: _localeCode,
          ),
        );
    if (!mounted) return;
    if (challenge != null) {
      context.push(Routes.otpLocation(challenge.phone));
    } else {
      final error = ref.read(registrationControllerProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(localizedError(AppLocalizations.of(context), error))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final submitting =
        ref.watch(registrationControllerProvider.select((s) => s.isSubmitting));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.createAccount)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.accountType,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final role in _selfServiceRoles)
                          ChoiceChip(
                            label: Text(role.label(l10n)),
                            selected: _role == role,
                            onSelected: (_) => setState(() => _role = role),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AppTextField(
                      controller: _name,
                      label: l10n.fullName,
                      prefixIcon: Icons.person_outline,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      validator: (v) => Validators.fullName(v).message(l10n),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _phone,
                      label: l10n.phoneNumber,
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      validator: (v) => Validators.phone(v).message(l10n),
                    ),
                    if (_role != UserRole.customer) ...[
                      const SizedBox(height: 16),
                      AppTextField(
                        controller: _business,
                        label: _role == UserRole.businessOwner
                            ? l10n.businessName
                            : l10n.workspaceNameOptional,
                        prefixIcon: Icons.storefront_outlined,
                        textInputAction: TextInputAction.next,
                        validator: (v) => _role == UserRole.businessOwner
                            ? Validators.required(v).message(l10n)
                            : null,
                      ),
                    ],
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _email,
                      label: l10n.emailOptional,
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => Validators.optionalEmail(v).message(l10n),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _password,
                      label: l10n.password,
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: (v) => Validators.password(v).message(l10n),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _confirm,
                      label: l10n.confirmPassword,
                      prefixIcon: Icons.lock_outline,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      validator: (v) =>
                          Validators.confirmPassword(v, _password.text).message(l10n),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: l10n.createAccount,
                      isLoading: submitting,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: Text(l10n.alreadyHaveAccount),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
