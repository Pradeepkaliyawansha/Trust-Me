import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps one idempotency key per unconfirmed entry, so retrying after a lost
/// response cannot record the same money twice. Lasts for this app run only.
final pendingKeysProvider = Provider((_) => <String, String>{});

String newKey() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
