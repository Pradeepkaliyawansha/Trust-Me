import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';

class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.keyboard,
    this.optional = false,
    this.initial = '',
  });

  final String key;
  final String label;
  final TextInputType? keyboard;
  final bool optional;
  final String initial;
}

/// Returns the entered values (empty optional fields omitted), or null.
Future<Map<String, String>?> showFormDialog(
  BuildContext context,
  String title,
  List<FieldSpec> fields,
) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _FormDialog(title: title, fields: fields),
);

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.fields});

  final String title;
  final List<FieldSpec> fields;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final f in widget.fields)
      f.key: TextEditingController(text: f.initial),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.fields)
                TextFormField(
                  controller: _controllers[f.key],
                  keyboardType: f.keyboard,
                  decoration: InputDecoration(labelText: f.label),
                  validator: (v) => !f.optional && (v ?? '').trim().isEmpty
                      ? l10n.fieldRequired
                      : null,
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, {
              for (final e in _controllers.entries)
                if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
            });
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
