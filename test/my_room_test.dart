import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/my_room.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_layout.dart';

import 'progress_test.dart' show MemoryStore;

void main() {
  test(
    'legacy progress opens a furnished room and later changes survive rollover',
    () {
      final today = DateTime(2026, 12, 26);
      final original = Progress.empty(today);
      expect(original.encode(), isNot(contains('"room"')));
      final room = Progress.decode(original.encode()).room;
      expect(room[RoomSlot.house].item, 'tree_house');
      final updated = room
          .choose(RoomSlot.house, 'rock_house')
          .choose(RoomSlot.light, null)
          .move(RoomSlot.bed, -2, 4);
      final next = original
          .withRoom(updated)
          .complete(Mission.conversation)
          .onDay(DateTime(2026, 12, 27))
          .clearHistory()
          .withPlayerName('アキ');
      final loaded = Progress.decode(next.encode());
      expect(loaded.room.toJson(), updated.toJson());
      expect(loaded.points, 10);
      expect(loaded.room[RoomSlot.bed].x, RoomSlot.bed.width / 2);
      expect(loaded.room[RoomSlot.bed].y, 1 - RoomSlot.bed.height / 2);
    },
  );

  test(
    'a failed room save leaves the published room and points intact',
    () async {
      final store = MemoryStore();
      final controller = ProgressController(store);
      await controller.initialize();
      final before = controller.progress!;
      store.saveError = StateError('write failed');
      expect(
        await controller.saveRoom(before.room.choose(RoomSlot.bed, null)),
        isFalse,
      );
      expect(controller.progress, same(before));
      expect(controller.failure, isNotNull);
      expect(controller.busy, isFalse);
      controller.dispose();
    },
  );

  testWidgets('both room collections and the night clearing are bundled', (
    tester,
  ) async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets();
    for (final style in RoomStyle.values) {
      final items = style.slots.expand((slot) => slot.items.keys).toSet();
      final inside = style == RoomStyle.sunlit;
      expect(items, hasLength(inside ? 27 : 21));
      final folder = inside ? 'sunlit' : 'night_forest';
      for (final item in [...items, if (!inside) 'clearing']) {
        expect(assets, contains('assets/room/$folder/$item.png'));
      }
    }
  });

  test(
    'room switching and reset preserve the other style and legacy placements',
    () {
      final forest = const RoomLayout.initial()
          .choose(RoomSlot.house, 'rock_house')
          .choose(RoomSlot.light, 'cream_lamp');
      final indoor = forest
          .switchStyle(RoomStyle.sunlit)
          .choose(RoomSlot.wall, 'leaf_wall')
          .choose(RoomSlot.lamp, 'star_jar')
          .move(RoomSlot.sofa, .47, .54);
      final restored = RoomLayout.fromJson(indoor.toJson());
      expect(restored.style, RoomStyle.sunlit);
      expect(restored[RoomSlot.sofa].x, .47);
      expect(restored[RoomSlot.lamp].item, 'star_jar');
      expect(
        restored.resetCurrent().switchStyle(RoomStyle.forest).toJson(),
        forest.toJson(),
      );
      expect(
        RoomLayout.fromJson({
          'house': {'item': 'rock_house', 'x': .5, 'y': .4},
        }).style,
        RoomStyle.forest,
      );
    },
  );

  testWidgets('plush toys stay above overlapping furniture in both rooms', (
    tester,
  ) async {
    for (final style in RoomStyle.values) {
      final indoor = style == RoomStyle.sunlit;
      final slot = indoor ? RoomSlot.plush : RoomSlot.ornament;
      final furniture = indoor ? RoomSlot.sofa : RoomSlot.house;
      for (final toy in RoomSlot.plush.items.keys) {
        // The normal depth sort would put the taller furniture in front.
        final layout = const RoomLayout.initial()
            .switchStyle(style)
            .choose(slot, toy)
            .move(slot, furniture.x, furniture.y);
        await tester.pumpWidget(
          MaterialApp(
            home: MyRoom(
              key: ValueKey((style, toy)),
              playerName: 'アキ',
              initial: RoomLayout.fromJson(layout.toJson()),
              onSave: (_) async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('room-${slot.name}')).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('room-${furniture.name}')).hitTestable(),
          findsNothing,
        );
      }
    }
  });

  testWidgets(
    'switch rooms, change wallpaper and floor and save a furnished interior',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      RoomLayout? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: MyRoom(
            playerName: 'アキ',
            initial: const RoomLayout.initial(),
            onSave: (value) async {
              saved = value;
              return true;
            },
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Finder key(String name) => find.byKey(ValueKey(name));
      await tap(key('edit-room'));
      await tap(find.text('ひだまり'));
      expect(key('room-sofa'), findsOneWidget);
      expect(key('room-house'), findsNothing);
      await tap(key('choose-brick_wall'));
      await tap(key('category-indoorFloor'));
      await tap(key('choose-tatami'));
      await tap(key('category-sofa'));
      await tap(key('choose-gingham_chair'));
      await tap(find.text('夜の森'));
      expect(key('room-house'), findsOneWidget);
      await tap(find.text('ひだまり'));
      await tap(key('save-room'));
      expect(saved!.style, RoomStyle.sunlit);
      expect(saved![RoomSlot.wall].item, 'brick_wall');
      expect(saved![RoomSlot.indoorFloor].item, 'tatami');
      expect(saved![RoomSlot.sofa].item, 'gingham_chair');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact room can restore a removed item, reset and cancel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final initial = const RoomLayout.initial().choose(RoomSlot.house, null);
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: initial,
          onSave: (_) async => fail('Cancel must not save'),
        ),
      ),
    );
    final house = find.byKey(const ValueKey('room-house'));
    expect(house, findsNothing);
    await tester.tap(find.byKey(const ValueKey('edit-room')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choose-rock_house')));
    await tester.pumpAndSettle();
    expect(house, findsOneWidget);
    await tester.tap(find.text('初期配置'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('大木の家'), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(house, findsNothing);
    expect(find.byKey(const ValueKey('edit-room')), findsOneWidget);
  });
}
