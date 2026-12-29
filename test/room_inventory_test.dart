import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/room_inventory.dart';
import 'package:future_lift/room_layout.dart';

import 'progress_test.dart' show MemoryStore;

final _today = DateTime(2026, 12, 29);

Progress _funded() {
  var progress = Progress.empty(_today);
  for (final mission in Mission.values.take(10)) {
    progress = progress.complete(mission);
  }
  return progress;
}

int _balance(Progress progress) =>
    progress.residents.availableKotohogi(progress.points);

void main() {
  test('furniture purchase, placement, sale and gacha use one durable balance', () {
    final initial = _funded();
    final price = RoomInventory.buyPrice('teddy');
    expect(initial.roomInventory.owned('teddy'), 0);
    expect(initial.roomInventory.allows(initial.room), isTrue);
    expect(() => initial.withRoom(initial.room.choose(RoomSlot.plush, 'teddy')),
        throwsStateError);

    var progress = initial.buyFurniture('teddy').buyFurniture('teddy');
    expect(progress.points, initial.points);
    expect(_balance(progress), _balance(initial) - 2 * price);
    expect(progress.roomInventory.owned('teddy'), 2);

    final one = progress.room.choose(RoomSlot.plush, 'teddy');
    final two = one.duplicate(RoomSlot.plush);
    progress = progress.withRoom(two);
    expect(() => progress.withRoom(two.duplicate(RoomSlot.plush)), throwsStateError);
    expect(() => progress.sellFurniture('teddy'), throwsStateError);

    progress = progress.withRoom(one).sellFurniture('teddy');
    expect(progress.roomInventory.owned('teddy'), 1);
    expect(_balance(progress),
        _balance(initial) - 2 * price + RoomInventory.sellPrice('teddy'));

    final beforeDraw = _balance(progress);
    progress = progress.acquireResident(TownResident.bear);
    expect(_balance(progress), beforeDraw - 30);
    final beforeRollover = _balance(progress);
    final restored = Progress.decode(progress.onDay(_today.add(
        const Duration(days: 1))).withPlayerName('アキ').clearHistory().encode());
    expect(_balance(restored), beforeRollover);
    expect(restored.roomInventory.counts, progress.roomInventory.counts);
    expect(restored.room.toJson(), one.toJson());
  });

  test('floor patterns are reusable but cannot be sold while stamped', () {
    final progress = _funded().buyFurniture('wood_floor_01');
    expect(() => progress.buyFurniture('wood_floor_01'), throwsStateError);
    final stamped = progress.room.stampFloor(0, 0, 'wood_floor_01')
        .stampFloor(1, 1, 'wood_floor_01');
    final placed = progress.withRoom(stamped);
    expect(placed.roomInventory.owned('wood_floor_01'), 1);
    expect(() => placed.sellFurniture('wood_floor_01'), throwsStateError);
    final sold = placed.withRoom(stamped.clearFloorCells()).sellFurniture('wood_floor_01');
    expect(sold.roomInventory.owned('wood_floor_01'), 0);
  });

  test('selling a removed starter item credits the wallet without changing points', () {
    final initial = Progress.empty(_today);
    expect(() => initial.buyFurniture('teddy'), throwsStateError);
    final sold = initial.withRoom(initial.room.choose(RoomSlot.bed, null))
        .sellFurniture('hammock');
    final restored = Progress.decode(sold.encode());
    expect(restored.points, 0);
    expect(_balance(restored), RoomInventory.sellPrice('hammock'));
    expect(restored.roomInventory.owned('hammock'), 0);
  });

  test('a new player owns the starting room and the original forest set', () {
    final initial = Progress.empty(_today);
    expect(initial.room.toJson(), const RoomLayout.starting().toJson());
    expect(initial.roomInventory.allows(initial.room), isTrue);
    for (final item in [
      'tatami_02',
      'panel_wall',
      'tea_table',
      'flower_pillow',
      'cream_lamp',
    ]) {
      expect(initial.roomInventory.owned(item), 1, reason: item);
    }
    // The earlier forest starters stay owned, so old rooms still load.
    for (final item in [
      'tree_house',
      'moss',
      'hammock',
      'standing_lamp',
      'stump',
      'mushrooms',
      'owl_statue',
      'hanging_lights',
      'moss_rocks',
    ]) {
      expect(initial.roomInventory.owned(item), 1, reason: item);
    }
    final oldRoom = const RoomLayout.initial();
    expect(initial.roomInventory.allows(oldRoom), isTrue);
  });

  test('a save containing unowned placements fails instead of granting them', () {
    final progress = _funded();
    final raw = jsonDecode(progress.encode()) as Map<String, dynamic>;
    raw['room'] = progress.room.choose(RoomSlot.plush, 'teddy').toJson();
    expect(() => Progress.decode(jsonEncode(raw)), throwsFormatException);
  });

  test('failed purchase does not publish balance or owned furniture', () async {
    final store = MemoryStore()..raw = _funded().encode();
    final controller = ProgressController(store, clock: () => _today);
    addTearDown(controller.dispose);
    await controller.initialize();
    final before = controller.progress!;
    final error = StateError('disk unavailable');
    store.saveError = error;
    expect(await controller.buyFurniture('teddy'), isFalse);
    expect(controller.progress, same(before));
    expect(controller.failure!.error, same(error));
    expect(Progress.decode(store.raw!).roomInventory.owned('teddy'), 0);
    expect(_balance(Progress.decode(store.raw!)), _balance(before));
  });
}
