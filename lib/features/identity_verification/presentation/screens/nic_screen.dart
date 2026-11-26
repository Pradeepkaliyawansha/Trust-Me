import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/error_message.dart';
import '../../../../core/utils/validation_messages.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/application/profile_controller.dart';

/// Submits the NIC number for administrator verification (Phase 7 reviews it).
/// NIC photo upload is added with the secure document-upload work (Phase 2b).
class NicScreen extends ConsumerStatefulWidget {
  const NicScreen({super.key});

  @override
  ConsumerState<NicScreen> createState() => _NicScreenState();
}

class _NicScreenState extends ConsumerState<NicScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nic = TextEditingController();

  @override
  void dispose() {
    _nic.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref.read(profileControllerProvider.notifier).submitNic(_nic.text);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.nicSubmitted)));
      context.pop();
    } else {
      final error = ref.read(profileControllerProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(localizedError(l10n, error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final submitting =
        ref.watch(profileControllerProvider.select((s) => s.isSubmitting));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verifyIdentity)),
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
                    AppTextField(
                      controller: _nic,
                      label: l10n.nicNumber,
                      prefixIcon: Icons.badge_outlined,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      validator: (v) => Validators.nic(v).message(l10n),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: l10n.submitForVerification,
                      isLoading: submitting,
                      onPressed: _submit,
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
