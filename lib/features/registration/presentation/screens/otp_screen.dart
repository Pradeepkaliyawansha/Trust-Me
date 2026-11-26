import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_message.dart';
import '../../../../core/utils/validation_messages.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/registration_controller.dart';

/// Verifies the phone number after registration (or a login on an unverified
/// account). [phone] is E.164.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.phone});

  final String phone;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _cooldown = 60; // matches the server resend cooldown

  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = _cooldown;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsLeft = _cooldown;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsLeft = _secondsLeft > 0 ? _secondsLeft - 1 : 0);
      if (_secondsLeft == 0) t.cancel();
    });
  }

  void _showError() {
    final error = ref.read(registrationControllerProvider).error;
    if (error == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(localizedError(AppLocalizations.of(context), error))),
    );
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(registrationControllerProvider.notifier)
        .verifyOtp(widget.phone, _code.text.trim());
    if (!ok) _showError();
    // On success the auth state changes and the router opens the role home.
  }

  Future<void> _resend() async {
    final ok = await ref
        .read(registrationControllerProvider.notifier)
        .resendOtp(widget.phone);
    if (!mounted) return;
    if (ok) {
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).otpResent)),
      );
    } else {
      _showError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final submitting =
        ref.watch(registrationControllerProvider.select((s) => s.isSubmitting));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verifyPhoneTitle)),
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
                    Text(l10n.otpSentTo(widget.phone),
                        style: Theme.of(context).textTheme.bodyLarge),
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
                      onSubmitted: (_) => _verify(),
                      validator: (v) => Validators.otp(v).message(l10n),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: l10n.verify,
                      isLoading: submitting,
                      onPressed: _verify,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: (_secondsLeft == 0 && !submitting) ? _resend : null,
                      child: Text(_secondsLeft == 0
                          ? l10n.resendCode
                          : l10n.resendIn(_secondsLeft)),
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
