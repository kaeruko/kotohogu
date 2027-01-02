import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/dojo_puzzle.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_inventory.dart';
import 'package:future_lift/room_layout.dart';
import 'package:future_lift/room_presets.dart';

import 'progress_test.dart' show MemoryStore;

void main() {
  final today = DateTime(2026, 12, 29);

  Future<DojoLedgerStore> wallet({int clears = 4}) async {
    final data = <String, String>{};
    final store = DojoLedgerStore(
      read: (key) async => data[key],
      write: (key, value) async { data[key] = value; },
    );
    for (var i = 0; i < clears; i++) {
      await store.recordClear(DojoMode.solo, DojoLevel.oni, 90);
    }
    return store;
  }

  test('showroom has only the proposed furniture and round-trips', () {
    final layout = owlReadingRoom.layout;
    expect(layout.style, RoomStyle.forest);
    expect(layout[RoomSlot.floor].item, 'moss');
    expect(layout[RoomSlot.house].item, isNull);
    expect(layout[RoomSlot.bed].item, isNull);
    expect(layout[RoomSlot.wall].item, isNull);
    final counts = RoomInventory.placedCounts(layout);
    expect(counts.values.fold<int>(0, (a, b) => a + b), 14);
    expect(counts['moon_books'], 2);
    expect(counts['woodland_hydrangea'], 2);
    expect(RoomLayout.fromJson(layout.toJson()).toJson(), layout.toJson());
    expect(RoomPresetQuote.forLayout(layout, RoomInventory({})).total, 430);
    expect(RoomPresetQuote.forLayout(layout, RoomInventory.initial()).total, 310);
  });

  test('one purchase uses owned furniture and persists the new layout together', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    final dollars = await wallet();
    final before = controller.progress!;
    final quote = RoomPresetQuote.forLayout(owlReadingRoom.layout, before.roomInventory);
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: before, expectedCost: quote.total), isTrue);
    expect(store.writes, 1);
    expect((await dollars.load()).balance, 10);
    final saved = await store.load();
    expect(saved!.room.toJson(), owlReadingRoom.layout.toJson());
    expect(saved.roomInventory.allows(saved.room), isTrue);
    expect(saved.roomInventory.owned('tatami_02'), before.roomInventory.owned('tatami_02'));
    expect(saved.roomInventory.owned('moon_books'), 2);
    expect(saved.points, before.points);
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: controller.progress!, expectedCost: 0), isTrue);
    expect((await dollars.load()).balance, 10);
    expect(controller.progress!.roomInventory.owned('moon_books'), 2);
  });

  test('insufficient balance and stale quote never change the room or wallet', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    final dollars = await wallet(clears: 1);
    final before = controller.progress!;
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: before, expectedCost: 310), isFalse);
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: before, expectedCost: 0), isFalse);
    expect(controller.progress, same(before));
    expect(store.writes, 0);
    expect((await dollars.load()).balance, 80);
    expect(controller.failure, isNull);
  });

  test('confirmed failed save refunds and preserves the original error', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    final dollars = await wallet();
    final before = controller.progress!;
    final error = StateError('save failed');
    store.saveError = error;
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: before, expectedCost: 310), isFalse);
    expect(controller.progress, same(before));
    expect(controller.failure!.error, same(error));
    expect(controller.failure!.diagnostics, contains('取り消しました'));
    expect((await dollars.load()).balance, 320);
  });
}
