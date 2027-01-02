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

  Future<DojoLedgerStore> wallet({int clears = 7}) async {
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
    expect(layout[RoomSlot.floor].item, isNull);
    expect(layout.floorCells, isEmpty);
    expect(layout[RoomSlot.house].item, 'tree_house');
    expect(layout[RoomSlot.bed].item, 'log_bed');
    expect(layout[RoomSlot.wall].item, isNull);
    final counts = RoomInventory.placedCounts(layout);
    expect(counts.values.fold<int>(0, (a, b) => a + b), 21);
    expect(counts['moon_books'], 1);
    expect(counts['woodland_fern_shrub'], 3);
    final books = layout.pieces(RoomSlot.ornament).singleWhere((p) => p.item == 'moon_books');
    final stump = layout.pieces(RoomSlot.seat).singleWhere((p) => p.item == 'stump');
    expect(books.x, stump.x);
    expect(books.y, lessThan(stump.y));
    expect(counts['woodland_hydrangea'], 2);
    expect(RoomLayout.fromJson(layout.toJson()).toJson(), layout.toJson());
    expect(RoomPresetQuote.forLayout(layout, RoomInventory({})).total, 730);
    expect(RoomPresetQuote.forLayout(layout, RoomInventory.initial()).total, 500);
  });

  test('moonlit room uses eight separate pieces and two mushroom clusters', () {
    final room = moonlitOwlRoom.layout;
    expect(roomPresets, contains(moonlitOwlRoom));
    expect(room.style, RoomStyle.moonlit);
    expect(room[RoomSlot.floor].item, isNull);
    expect(room[RoomSlot.wall].item, isNull);
    final counts = RoomInventory.placedCounts(room);
    expect(counts, {
      'moonlit_hammock': 1, 'moonlit_nook': 1, 'moonlit_door': 1,
      'moonlit_desk': 1, 'moonlit_log': 1, 'moonlit_jar': 1,
      'moonlit_cushion': 1, 'moonlit_mushrooms': 2,
    });
    for (final item in counts.keys) {
      expect(RoomSlot.assetPath(item), 'assets/room/furniture/moonlit_grove/$item.webp');
      final slot = RoomInventory.catalog[item]!;
      final manual = RoomLayout.preset(RoomStyle.moonlit).choose(slot, item);
      expect(manual[slot], room.pieces(slot).firstWhere((p) => p.item == item));
    }
    expect(room[RoomSlot.bed].x, 617 / 1024);
    expect(room[RoomSlot.table].y, 782 / 1536);
    final changed = room.move(RoomSlot.table, .50, .60)
        .flip(RoomSlot.table).choose(RoomSlot.plants, null, index: 1);
    expect(changed[RoomSlot.table].x, .50);
    expect(changed[RoomSlot.table].flipped, isTrue);
    expect(changed.pieces(RoomSlot.plants), hasLength(1));
    expect(RoomLayout.fromJson(changed.toJson()).toJson(), changed.toJson());
    expect(RoomPresetQuote.forLayout(room, RoomInventory.initial()).total, 400);
    final partial = RoomInventory({'moonlit_mushrooms': 1, 'moonlit_door': 1});
    final quote = RoomPresetQuote.forLayout(room, partial);
    expect(quote.missingCounts['moonlit_mushrooms'], 1);
    expect(quote.missingCounts.containsKey('moonlit_door'), isFalse);
    expect(quote.total, 310);
  });

  test('moonlit purchase saves the background and only buys missing copies', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(await controller.buyFurniture('moonlit_mushrooms'), isTrue);
    final dollars = await wallet(clears: 5);
    final room = moonlitOwlRoom.layout;
    expect(await controller.applyRoomPreset(room, wallet: dollars,
        expected: controller.progress!, expectedCost: 370), isTrue);
    final saved = (await store.load())!;
    expect(RoomLayout.fromJson(saved.room.toJson()).toJson(), room.toJson());
    expect(saved.roomInventory.owned('moonlit_mushrooms'), 2);
    expect(RoomPresetQuote.forLayout(room, saved.roomInventory).total, 0);
    expect((await dollars.load()).balance, 30);
  });

  test('madoromi showroom matches the source layout and catalog', () {
    final layout = madoromiForestRoom.layout;
    expect(roomPresets, containsAll([owlReadingRoom, madoromiForestRoom]));
    expect(layout.style, RoomStyle.madoromi);
    expect(layout[RoomSlot.floor].item, isNull);
    expect(layout[RoomSlot.wall].item, isNull);
    expect(RoomInventory.placedCounts(layout), {
      'madoromi_sloth_tree': 1,
      'madoromi_log_bed': 1,
      'madoromi_daisies': 4,
      'madoromi_firefly_stump': 1,
      'madoromi_leaf_cushion': 1,
      'madoromi_hammock': 1,
      'madoromi_round_tree': 2,
      'madoromi_hibiscus': 2,
      'madoromi_pond': 1,
      'madoromi_fern_rock': 2,
      'madoromi_stepping_stone': 5,
    });
    expect(RoomInventory.catalog.keys.where((id) => id.startsWith('madoromi_')),
        unorderedEquals([
          'madoromi_daisies',
          'madoromi_fern_rock',
          'madoromi_firefly_jar',
          'madoromi_firefly_stump',
          'madoromi_hammock',
          'madoromi_hibiscus',
          'madoromi_leaf_cushion',
          'madoromi_log_bed',
          'madoromi_pond',
          'madoromi_round_tree',
          'madoromi_sloth',
          'madoromi_sloth_tree',
          'madoromi_stepping_stone',
          'madoromi_stump',
          'madoromi_tree',
        ]));
    for (final id in RoomInventory.catalog.keys.where((id) => id.startsWith('madoromi_'))) {
      expect(RoomSlot.assetPath(id), 'assets/room/furniture/madoromi_forest/$id.png');
      expect(RoomInventory.buyPrice(id), greaterThan(0));
      expect(RoomInventory.initial().owned(id), 0);
    }
    expect(layout.pieces(RoomSlot.trees).first.x, 258 / 1024);
    expect(layout.pieces(RoomSlot.trees).first.y, 265 / 1536);
    expect(RoomLayout.fromJson(layout.toJson()).toJson(), layout.toJson());
    expect(RoomInventory.placedCounts(RoomLayout.preset(RoomStyle.madoromi)), isEmpty);
    expect(RoomPresetQuote.forLayout(layout, RoomInventory.initial()).total, 700);
    final owned = RoomInventory({'madoromi_stepping_stone': 2});
    final quote = RoomPresetQuote.forLayout(layout, owned);
    expect(quote.missingCounts['madoromi_stepping_stone'], 3);
    expect(quote.total, 640);
  });

  test('madoromi showroom buys only missing copies and saves the background', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(await controller.buyFurniture('madoromi_stepping_stone'), isTrue);
    final dollars = await wallet(clears: 9);
    final before = controller.progress!;
    final layout = madoromiForestRoom.layout;
    final quote = RoomPresetQuote.forLayout(layout, before.roomInventory);
    expect(quote.total, 670);
    expect(await controller.applyRoomPreset(layout,
        wallet: dollars, expected: before, expectedCost: quote.total), isTrue);
    expect((await dollars.load()).balance, 50);
    final saved = (await store.load())!;
    expect(saved.room.toJson(), layout.toJson());
    expect(saved.roomInventory.allows(saved.room), isTrue);
    expect(saved.roomInventory.owned('madoromi_stepping_stone'), 5);
    expect(saved.roomInventory.owned('madoromi_daisies'), 4);
    expect(RoomPresetQuote.forLayout(saved.room, saved.roomInventory).total, 0);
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
    expect((await dollars.load()).balance, 60);
    final saved = await store.load();
    expect(saved!.room.toJson(), owlReadingRoom.layout.toJson());
    expect(saved.roomInventory.allows(saved.room), isTrue);
    expect(saved.roomInventory.owned('tatami_02'), before.roomInventory.owned('tatami_02'));
    expect(saved.roomInventory.owned('woodland_fern_shrub'), 3);
    expect(saved.points, before.points);
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: controller.progress!, expectedCost: 0), isTrue);
    expect((await dollars.load()).balance, 60);
    expect(controller.progress!.roomInventory.owned('woodland_fern_shrub'), 3);
  });

  test('insufficient balance and stale quote never change the room or wallet', () async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => today);
    addTearDown(controller.dispose);
    await controller.initialize();
    final dollars = await wallet(clears: 1);
    final before = controller.progress!;
    expect(await controller.applyRoomPreset(owlReadingRoom.layout,
        wallet: dollars, expected: before, expectedCost: 500), isFalse);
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
        wallet: dollars, expected: before, expectedCost: 500), isFalse);
    expect(controller.progress, same(before));
    expect(controller.failure!.error, same(error));
    expect(controller.failure!.diagnostics, contains('取り消しました'));
    expect((await dollars.load()).balance, 560);
  });
}
