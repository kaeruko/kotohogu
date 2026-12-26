import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/my_room.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_layout.dart';

import 'progress_test.dart' show MemoryStore;

void main() {
  test(
    'all movable categories support independent copies and only one surface',
    () {
      var layout = const RoomLayout.initial();
      for (final slot in RoomSlot.values) {
        layout = layout.switchStyle(slot.style);
        final original = layout[slot];
        layout = layout.duplicate(slot);
        if (slot.fixed) {
          expect(layout.pieces(slot), [original]);
          continue;
        }
        expect(layout.pieces(slot), hasLength(2));
        expect(layout.pieces(slot)[1].item, original.item);
        expect(layout.pieces(slot)[1], isNot(original));
        layout = layout.move(slot, -1, 2, index: 1);
        expect(layout[slot], original);
        expect(layout.pieces(slot)[1].x, slot.width / 2);
        expect(layout.pieces(slot)[1].y, 1 - slot.height / 2);
      }
      final restored = Progress.decode(
        Progress.empty(DateTime(2026, 12, 26)).withRoom(layout).encode(),
      ).room;
      expect(restored.toJson(), layout.toJson());
      final reset = restored.resetCurrent();
      expect(reset.pieces(RoomSlot.plush), hasLength(1));
      expect(
        reset.switchStyle(RoomStyle.forest).pieces(RoomSlot.house),
        hasLength(2),
      );
      expect(
        () => RoomLayout.fromJson({
          'wall': {
            'item': 'flower_wall',
            'x': .5,
            'y': .24,
            'extra': [
              {'item': 'brick_wall', 'x': .5, 'y': .24},
            ],
          },
        }),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'add, move, switch and remove individual plush toys on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      RoomLayout? saved;
      final initial = const RoomLayout.initial().switchStyle(RoomStyle.sunlit);
      Future<void> open(RoomLayout room) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MyRoom(
              key: ObjectKey(room),
              playerName: 'アキ',
              initial: room,
              onSave: (value) async {
                saved = RoomLayout.fromJson(value.toJson());
                return true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tap(String name) async {
        final button = find.byKey(ValueKey(name));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await open(initial);
      await tap('edit-room');
      expect(find.byKey(const ValueKey('add-room-item')), findsNothing);
      await tap('category-indoorFloor');
      expect(find.text('追加'), findsNothing);
      await tap('room-plush');
      await tap('add-room-item');
      expect(find.text('2 / 2'), findsOneWidget);
      await tap('choose-bunny');
      final copy = find.byKey(const ValueKey('room-plush-1'));
      final original = find.byKey(const ValueKey('room-plush'));
      final before = tester.getCenter(original);
      await tester.drag(copy, const Offset(40, 35));
      await tester.pumpAndSettle();
      expect(tester.getCenter(original), before);
      await tap('add-room-item');
      expect(find.text('3 / 3'), findsOneWidget);
      await tap('save-room');
      final pieces = saved!.pieces(RoomSlot.plush);
      expect(pieces.map((p) => p.item), ['teddy', 'bunny', 'bunny']);
      expect(pieces[1].x, greaterThan(pieces[0].x));

      await open(saved!);
      await tap('room-plush');
      await tester.tap(find.byTooltip('次の家具'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      await tap('choose-none');
      expect(find.text('2 / 2'), findsOneWidget);
      await tap('save-room');
      expect(saved!.pieces(RoomSlot.plush), [pieces.first, pieces.last]);
      expect(tester.takeException(), isNull);
    },
  );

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
