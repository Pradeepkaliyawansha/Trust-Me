import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/error_message.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/utils/validation_messages.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/registration_controller.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.phone});

  final String phone;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref.read(registrationControllerProvider.notifier).resetPassword(
          phone: widget.phone,
          code: _code.text.trim(),
          newPassword: _password.text,
        );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (ok) {
      _snack(l10n.passwordResetDone);
      context.go(Routes.login);
    } else {
      final error = ref.read(registrationControllerProvider).error;
      if (error != null) _snack(localizedError(l10n, error));
    }
  }

  Future<void> _resend() async {
    final ok = await ref
        .read(registrationControllerProvider.notifier)
        .forgotPassword(widget.phone);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (ok) _snack(l10n.otpResent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final submitting =
        ref.watch(registrationControllerProvider.select((s) => s.isSubmitting));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.resetPasswordTitle)),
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
                    Text(l10n.otpSentTo(widget.phone)),
                    const SizedBox(height: 24),
                    AppTextField(
                      controller: _code,
                      label: l10n.otpCode,
                      prefixIcon: Icons.sms_outlined,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      textInputAction: TextInputAction.next,
                      validator: (v) => Validators.otp(v).message(l10n),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _password,
                      label: l10n.newPassword,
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
                      onSubmitted: (_) => _submit(),
                      validator: (v) =>
                          Validators.confirmPassword(v, _password.text).message(l10n),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: l10n.resetPasswordTitle,
                      isLoading: submitting,
                      onPressed: _submit,
                    ),
                    TextButton(
                      onPressed: submitting ? null : _resend,
                      child: Text(l10n.resendCode),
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
