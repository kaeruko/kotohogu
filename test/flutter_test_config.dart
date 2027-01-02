import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Widget tests run without the native preferences plugin. Supply the
// package's in-memory implementation explicitly, never in production.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    DojoLedgerStore.resetSharedForTest();
  });
  await testMain();
}
