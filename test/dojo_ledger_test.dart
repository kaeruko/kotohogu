import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/dojo_puzzle.dart';

void main() {
  test('rewards follow the six difficulty levels', () {
    expect(DojoLevel.values.map(kotohodollarReward), [5, 10, 20, 35, 50, 80]);
  });

  test('legacy records survive migration without retroactive rewards', () async {
    final data = <String, String>{
      'kotohoguru.dojo.v1.solo.entry': '[3,12]',
      'kotohoguru.dojo.v1.duel.oni': '[1,80]',
    };
    final store = DojoLedgerStore(
      read: (key) async => data[key],
      write: (key, value) async { data[key] = value; },
    );
    final before = await store.load();
    expect(before.balance, 0);
    expect(before.record(DojoMode.solo, DojoLevel.entry), (3, 12));
    expect(data.containsKey(DojoLedgerStore.storageKey), isFalse);
    final first = await store.recordClear(DojoMode.solo, DojoLevel.entry, 9);
    expect(first.balance, 5);
    expect(first.record(DojoMode.solo, DojoLevel.entry), (4, 9));
    final second = await store.recordClear(DojoMode.duel, DojoLevel.oni, 90);
    expect(second.balance, 85);
    expect(second.record(DojoMode.duel, DojoLevel.oni), (2, 80));
    final reopened = DojoLedgerStore(read: store.read, write: store.write);
    expect((await reopened.load()).encode(), second.encode());
  });

  test('record and wallet are saved together; concurrent write is rejected', () async {
    final data = <String, String>{};
    final gate = Completer<void>();
    var writes = 0;
    final store = DojoLedgerStore(
      read: (key) async => data[key],
      write: (key, value) async {
        writes++;
        await gate.future;
        data[key] = value;
      },
    );
    final pending = store.recordClear(DojoMode.solo, DojoLevel.beginner, 15);
    await expectLater(
      store.recordClear(DojoMode.solo, DojoLevel.beginner, 15),
      throwsStateError,
    );
    expect(data.isEmpty, isTrue);
    gate.complete();
    final result = await pending;
    expect(writes, 1);
    expect(result.balance, 10);
    expect(result.record(DojoMode.solo, DojoLevel.beginner), (1, 15));
    final raw = jsonDecode(data[DojoLedgerStore.storageKey]!);
    expect(raw['balance'], 10);
    expect(raw['records']['solo.beginner'], [1, 15]);
  });

  test('failed save keeps original error and stops further writes', () async {
    final error = StateError('disk error');
    var writes = 0;
    final store = DojoLedgerStore(
      read: (_) async => null,
      write: (_, _) async { writes++; throw error; },
    );
    await expectLater(
      store.recordClear(DojoMode.duel, DojoLevel.entry, 30),
      throwsA(same(error)),
    );
    await expectLater(store.load(), throwsA(same(error)));
    await expectLater(
      store.recordClear(DojoMode.solo, DojoLevel.entry, 10),
      throwsA(same(error)),
    );
    expect(writes, 1);
  });

  test('corrupt new data is not replaced by old records or zero balance', () async {
    final store = DojoLedgerStore(
      read: (key) async {
        expect(key, DojoLedgerStore.storageKey);
        return '{"version":1,"balance":-1,"records":{}}';
      },
      write: (_, _) async => fail('must not write'),
    );
    await expectLater(store.load(), throwsFormatException);
    await expectLater(
      store.recordClear(DojoMode.solo, DojoLevel.entry, 1),
      throwsFormatException,
    );
  });
}
