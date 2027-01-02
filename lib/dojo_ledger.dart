import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dojo_puzzle.dart';

enum DojoMode { solo, duel }

int kotohodollarReward(DojoLevel level) => switch (level) {
  DojoLevel.entry => 5,
  DojoLevel.beginner => 10,
  DojoLevel.intermediate => 20,
  DojoLevel.advanced => 35,
  DojoLevel.master => 50,
  DojoLevel.oni => 80,
};

typedef DojoRecord = (int, int);

String _recordKey(DojoMode mode, DojoLevel level) =>
    '${mode.name}.${level.name}';

final _recordKeys = {
  for (final mode in DojoMode.values)
    for (final level in DojoLevel.values) _recordKey(mode, level),
};

DojoRecord _decodeRecord(Object? value, String key) {
  if (value is! List || value.length != 2 ||
      value[0] is! int || value[1] is! int) {
    throw FormatException('Invalid dojo record: $key', value);
  }
  final count = value[0] as int;
  final best = value[1] as int;
  if (count < 0 || best < 0 || (count == 0 && best != 0)) {
    throw FormatException('Invalid dojo record: $key', value);
  }
  return (count, best);
}

/// One snapshot holds the wallet and all dojo records. A successful clear
/// updates both in the same write; legacy records do not earn past rewards.
class DojoLedger {
  DojoLedger._(this.balance, Map<String, DojoRecord> records)
      : _records = Map.unmodifiable(records);

  final int balance;
  final Map<String, DojoRecord> _records;

  DojoRecord record(DojoMode mode, DojoLevel level) =>
      _records[_recordKey(mode, level)]!;

  DojoLedger _complete(DojoMode mode, DojoLevel level, int seconds) {
    if (seconds < 0) throw ArgumentError.value(seconds, 'seconds');
    final (count, best) = record(mode, level);
    return DojoLedger._(balance + kotohodollarReward(level), {
      ..._records,
      _recordKey(mode, level): (count + 1, count == 0 ? seconds : min(best, seconds)),
    });
  }

  /// Spend kotohodollar with a positive amount, credit it with a negative
  /// one. Furniture trades use this; the dojo only ever credits rewards.
  DojoLedger trade(int amount) {
    if (amount == 0) throw ArgumentError.value(amount, 'amount');
    final next = balance - amount;
    if (next < 0) {
      throw StateError('Kotohodollar balance would go below zero: $next');
    }
    return DojoLedger._(next, _records);
  }

  String encode() => jsonEncode({
    'version': 1,
    'balance': balance,
    'records': {
      for (final entry in _records.entries)
        entry.key: [entry.value.$1, entry.value.$2],
    },
  });

  factory DojoLedger.decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map || data.length != 3 || data['version'] != 1 ||
        data['balance'] is! int || (data['balance'] as int) < 0 ||
        data['records'] is! Map) {
      throw FormatException('Invalid dojo wallet', raw);
    }
    final records = data['records'] as Map;
    if (records.length != _recordKeys.length ||
        !_recordKeys.every(records.containsKey)) {
      throw FormatException('Invalid dojo wallet record keys', raw);
    }
    return DojoLedger._(data['balance'] as int, {
      for (final key in _recordKeys) key: _decodeRecord(records[key], key),
    });
  }
}

class DojoLedgerStore extends ChangeNotifier {
  DojoLedgerStore({required this.read, required this.write});

  factory DojoLedgerStore.preferences() {
    final preferences = SharedPreferencesAsync();
    return DojoLedgerStore(
      read: preferences.getString,
      write: preferences.setString,
    );
  }

  static DojoLedgerStore? _shared;
  static DojoLedgerStore get shared => _shared ??= DojoLedgerStore.preferences();

  /// Tests install a fresh preferences platform before each case. Do not
  /// retain a store bound to a previous test's platform or write failure.
  @visibleForTesting
  static void resetSharedForTest() {
    _shared = null;
  }
  static const storageKey = 'kotohoguru.dojo.wallet.v1';

  final Future<String?> Function(String key) read;
  final Future<void> Function(String key, String value) write;
  bool _writing = false;
  AsyncError? _failure;

  Future<DojoLedger> load() async {
    final failure = _failure;
    if (failure != null) {
      Error.throwWithStackTrace(failure.error, failure.stackTrace);
    }
    final raw = await read(storageKey);
    if (raw != null) return DojoLedger.decode(raw);
    // Explicit migration only when the new snapshot has never been created.
    final records = <String, DojoRecord>{};
    for (final key in _recordKeys) {
      final old = await read('kotohoguru.dojo.v1.$key');
      if (old == null) {
        records[key] = (0, 0);
      } else {
        final record = _decodeRecord(jsonDecode(old), key);
        if (record.$1 == 0) {
          throw FormatException('Invalid legacy dojo record: $key', old);
        }
        records[key] = record;
      }
    }
    return DojoLedger._(0, records);
  }

  Future<DojoLedger> recordClear(
    DojoMode mode, DojoLevel level, int seconds,
  ) async {
    if (seconds < 0) throw ArgumentError.value(seconds, 'seconds');
    if (_writing) throw StateError('Dojo wallet write already in progress');
    _writing = true;
    try {
      final next = (await load())._complete(mode, level, seconds);
      await write(storageKey, next.encode());
      notifyListeners();
      return next;
    } catch (error, stack) {
      _failure = AsyncError(error, stack);
      notifyListeners();
      rethrow;
    } finally {
      _writing = false;
    }
  }

  /// One durable wallet-only write, with the same failure handling as
  /// [recordClear]: a failed write is remembered and stops later loads
  /// and writes.
  Future<DojoLedger> trade(int amount) async {
    if (amount == 0) throw ArgumentError.value(amount, 'amount');
    if (_writing) throw StateError('Dojo wallet write already in progress');
    _writing = true;
    try {
      final next = (await load()).trade(amount);
      await write(storageKey, next.encode());
      notifyListeners();
      return next;
    } catch (error, stack) {
      _failure = AsyncError(error, stack);
      notifyListeners();
      rethrow;
    } finally {
      _writing = false;
    }
  }
}
