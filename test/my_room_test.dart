import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/my_room.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_layout.dart';
import 'package:future_lift/room_inventory.dart';

import 'progress_test.dart' show MemoryStore;

RoomInventory _testInventory() => RoomInventory({
  for (final item in RoomInventory.catalog.keys) item: 10,
});

void main() {
  test('ten display groups cover all shared slots without changing the catalog', () {
    expect(RoomCategory.values, hasLength(10));
    final slots = RoomCategory.values.expand((group) => group.slots).toList();
    expect(slots, unorderedEquals(RoomSlot.shared));
    expect(slots.toSet(), hasLength(slots.length));
    for (final slot in RoomSlot.shared) {
      final group = RoomCategory.of(slot);
      expect(group.slots, contains(slot));
      final items = group.itemSlots(slot);
      expect(items.keys, unorderedEquals(
        group.slots.expand((member) => member.choices.keys).toSet(),
      ));
      for (final item in slot.choices.keys) {
        expect(items[item], slot);
      }
    }
    expect(RoomCategory.of(RoomSlot.trees), RoomCategory.plants);
    expect(RoomCategory.of(RoomSlot.shrubs), RoomCategory.plants);
    expect(RoomCategory.of(RoomSlot.rocks), RoomCategory.plants);
  });

  testWidgets('plants tab adds different trees and shrubs within ownership limits',
      (tester) async {
    RoomLayout? saved;
    await tester.pumpWidget(MaterialApp(
      home: MyRoom(
        playerName: 'アキ',
        initial: const RoomLayout.starting().clearAll(),
        inventory: RoomInventory({
          'woodland_sapling': 2,
          'woodland_twisted_tree': 1,
          'woodland_deciduous_tree': 1,
          'woodland_hydrangea': 1,
        }),
        onSave: (value) async {
          saved = value;
          return true;
        },
      ),
    ));
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap('edit-room');
    expect(find.byType(ChoiceChip), findsNWidgets(10));
    await tap('category-plants');
    expect(find.byKey(const ValueKey('category-trees')), findsNothing);
    expect(find.byKey(const ValueKey('category-shrubs')), findsNothing);
    await tap('choose-woodland_twisted_tree');
    final add = find.byKey(const ValueKey('add-room-item'));
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    await tap('choose-woodland_deciduous_tree');
    await tap('choose-woodland_hydrangea');
    await tap('choose-woodland_sapling');
    await tap('choose-woodland_sapling');
    await tap('choose-woodland_twisted_tree');
    expect(
      find.text('家具が足りないよ。だいくさんのお店で探してみよう。'),
      findsOneWidget,
    );
    await tap('save-room');
    expect(saved!.pieces(RoomSlot.trees).map((piece) => piece.item), [
      'woodland_twisted_tree',
      'woodland_deciduous_tree',
      'woodland_sapling',
      'woodland_sapling',
    ]);
    expect(saved![RoomSlot.shrubs].item, 'woodland_hydrangea');
    expect(RoomLayout.fromJson(saved!.toJson()).toJson(), saved!.toJson());
    expect(tester.takeException(), isNull);
  });

  test('all shared categories allow independent copies except surfaces', () {
    var layout = const RoomLayout.initial();
    for (final slot in RoomSlot.shared) {
      layout = layout.choose(slot, slot.choices.keys.first);
      final original = layout[slot];
      layout = layout.duplicate(slot);
      if (slot.fixed) {
        expect(layout.pieces(slot), [original]);
        continue;
      }
      expect(layout.pieces(slot), hasLength(2));
      final size = slot.placementSizeFor(original.item);
      layout = layout.move(slot, -1, 2, index: 1);
      expect(layout[slot], original);
      expect(layout.pieces(slot)[1].x, size.width / 2);
      expect(layout.pieces(slot)[1].y, 1 - size.height / 2);
    }
    final restored = Progress.decode(
      Progress(day: '2026-12-26', lastCompletedDay: null, points: 0,
          completed: {}, roomInventory: _testInventory()).withRoom(layout).encode(),
    ).room;
    expect(restored.toJson(), layout.toJson());
    expect(restored.resetCurrent().toJson(), const RoomLayout.initial().toJson());
    expect(
      () => RoomLayout.fromJson({
        'version': 2,
        'wall': {
          'item': 'flower_wall', 'x': .5, 'y': .24,
          'extra': [{'item': 'brick_wall', 'x': .5, 'y': .24}],
        },
      }),
      throwsFormatException,
    );
  });

  testWidgets(
    'add, move and remove individual plush toys on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      RoomLayout? saved;
      final initial = RoomLayout.preset(RoomStyle.sunlit);
      Future<void> open(RoomLayout room) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MyRoom(
              key: ObjectKey(room),
              playerName: 'アキ',
              initial: room,
              inventory: _testInventory(),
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
      await tap('category-floor');
      expect(find.byKey(const ValueKey('add-room-item')), findsNothing);
      expect(find.text('追加'), findsNothing);
      await tap('room-plush');
      await tap('choose-bunny');
      expect(find.text('2 / 2'), findsOneWidget);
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

  test('a new player starts in a small warm Japanese room', () {
    const room = RoomLayout.starting();
    expect(room.style, RoomStyle.sunlit);
    expect(room[RoomSlot.floor].item, 'tatami_02');
    expect(room[RoomSlot.wall].item, 'panel_wall');
    expect(room[RoomSlot.table].item, 'tea_table');
    expect(room[RoomSlot.pillow].item, 'flower_pillow');
    expect(room[RoomSlot.lamp].item, 'cream_lamp');
    for (final slot in [
      RoomSlot.house,
      RoomSlot.bed,
      RoomSlot.seat,
      RoomSlot.plants,
      RoomSlot.ornament,
      RoomSlot.branch,
      RoomSlot.rocks,
      RoomSlot.sofa,
      RoomSlot.indoorBed,
      RoomSlot.rug,
      RoomSlot.storage,
      RoomSlot.window,
      RoomSlot.wallArt,
      RoomSlot.greenery,
      RoomSlot.plush,
    ]) {
      expect(room[slot].item, isNull, reason: slot.name);
    }
    expect(RoomLayout.fromJson(room.toJson()).toJson(), room.toJson());
    expect(
      Progress.empty(DateTime(2026, 12, 26)).room.toJson(),
      room.toJson(),
    );
  });

  test('released starting-room lamp alias recovers existing progress', () {
    final original = Progress.empty(DateTime(2026, 12, 26))
        .complete(Mission.conversation);
    final saved = jsonDecode(original.encode()) as Map<String, dynamic>;
    final room = saved['room'] as Map<String, dynamic>;
    room['lamp'] = room['light'];
    room['light'] = {'item': null, 'x': .84, 'y': .59};
    final recovered = Progress.decode(jsonEncode(saved));
    expect(recovered.points, original.points);
    expect(recovered.room.toJson(), original.room.toJson());
    expect(Progress.decode(recovered.encode()).room.toJson(),
        original.room.toJson());

    // An edited canonical light wins over the invisible starting alias.
    room['light'] = {'item': 'star_jar', 'x': .5, 'y': .5};
    final edited = Progress.decode(jsonEncode(saved)).room;
    expect(edited[RoomSlot.light].item, 'star_jar');
    expect(edited.toJson().containsKey('lamp'), isFalse);

    room['lamp'] = {'item': 'cream_lamp', 'x': .2, 'y': .376};
    expect(() => RoomLayout.fromJson(room), throwsFormatException);
    room.remove('lamp');
    room['sofa'] = {'item': 'bear_sofa', 'x': .5, 'y': .5};
    expect(() => RoomLayout.fromJson(room), throwsFormatException);
  });

  testWidgets('the starting room shows tatami and almost no furniture', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: const RoomLayout.starting(),
          inventory: _testInventory(),
          onSave: (_) async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('room-house')), findsNothing);
    expect(find.byKey(const ValueKey('room-table')), findsOneWidget);
    expect(find.byKey(const ValueKey('room-floor')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'legacy progress opens a furnished room and later changes survive rollover',
    () {
      final today = DateTime(2026, 12, 26);
      final original = Progress.empty(today);
      // A save written before the room was stored carries no room data.
      final legacy = jsonDecode(original.encode()) as Map<String, dynamic>
        ..remove('room')
        ..remove('roomInventory');
      final room = Progress.decode(jsonEncode(legacy)).room;
      expect(room.style, RoomStyle.sunlit);
      expect(room[RoomSlot.floor].item, 'tatami_02');
      expect(room[RoomSlot.house].item, isNull);
      final updated = room
          .choose(RoomSlot.house, 'rock_house')
          .choose(RoomSlot.light, null)
          .move(RoomSlot.bed, -2, 4);
      final next = Progress(day: original.day, lastCompletedDay: null,
          points: 0, completed: {}, roomInventory: _testInventory())
          .withRoom(updated)
          .complete(Mission.conversation)
          .onDay(DateTime(2026, 12, 27))
          .clearHistory()
          .withPlayerName('アキ');
      final loaded = Progress.decode(next.encode());
      expect(loaded.room.toJson(), updated.toJson());
      expect(loaded.points, 10);
      final footprint = RoomSlot.bed.placementSizeFor(loaded.room[RoomSlot.bed].item);
      expect(loaded.room[RoomSlot.bed].x, footprint.width / 2);
      expect(loaded.room[RoomSlot.bed].y, 1 - footprint.height / 2);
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

  testWidgets('every shared furniture and surface asset is bundled', (tester) async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets();
    final items = RoomSlot.shared.expand((slot) => slot.choices.keys).toSet();
    expect(items, hasLength(311));
    expect(RoomSlot.floor.choices, hasLength(81));
    expect(items.where(RoomSlot.isTiledFloor), hasLength(81));
    for (final item in items) {
      expect(assets, contains(RoomSlot.assetPath(item)));
    }
    expect(assets, contains('assets/room/furniture/night_forest/clearing.png'));
    expect(assets, contains('assets/room/furniture/madoromi_forest/madoromi_grass.png'));
    expect(assets, contains('assets/room/furniture/moonlit_grove/moonlit_terraces.webp'));
  });

  testWidgets('moonlit tree door returns to the trunk on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final room = RoomLayout.preset(RoomStyle.moonlit)
        .choose(RoomSlot.house, 'moonlit_door');
    final moved = room.move(RoomSlot.house, .6, .5).flip(RoomSlot.house);
    RoomLayout? saved;
    await tester.pumpWidget(MaterialApp(home: MyRoom(
      playerName: 'アキ',
      initial: moved,
      inventory: RoomInventory({'moonlit_door': 1}),
      onSave: (layout) async {
        saved = layout;
        return true;
      },
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('moonlit-terraces')), findsOneWidget);
    for (final key in ['edit-room', 'moonlit-return', 'save-room']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    expect(saved!.toJson(), room.toJson());
    expect(tester.takeException(), isNull);
  });

  test('woodland decorations are compact, shared and saveable', () {
    const expected = <String, RoomSlot>{
      'woodland_twisted_tree': RoomSlot.trees,
      'woodland_deciduous_tree': RoomSlot.trees,
      'woodland_cherry_tree': RoomSlot.trees,
      'woodland_sapling': RoomSlot.trees,
      'woodland_conifer': RoomSlot.trees,
      'woodland_lantern_tree': RoomSlot.trees,
      'woodland_hydrangea': RoomSlot.shrubs,
      'woodland_camellia': RoomSlot.shrubs,
      'woodland_fern_shrub': RoomSlot.shrubs,
      'woodland_flowering_shrub': RoomSlot.shrubs,
      'woodland_bamboo': RoomSlot.shrubs,
      'woodland_hedge': RoomSlot.shrubs,
      'woodland_fern': RoomSlot.plants,
      'woodland_hosta': RoomSlot.plants,
      'woodland_lily_of_the_valley': RoomSlot.plants,
      'woodland_bellflower': RoomSlot.plants,
      'woodland_silver_grass': RoomSlot.plants,
      'woodland_cattails': RoomSlot.plants,
      'woodland_moss_tuft': RoomSlot.plants,
      'woodland_ivy': RoomSlot.plants,
      'woodland_glowing_mushrooms': RoomSlot.plants,
      'woodland_mossy_boulders': RoomSlot.rocks,
      'woodland_petal_rock': RoomSlot.rocks,
      'woodland_flower_rock': RoomSlot.rocks,
      'woodland_firefly_jar': RoomSlot.light,
      'woodland_post_lantern': RoomSlot.light,
      'woodland_rock_lantern': RoomSlot.light,
      'woodland_branch_lights': RoomSlot.branch,
      'woodland_bat_branch': RoomSlot.branch,
      'woodland_tree_stump': RoomSlot.seat,
      'woodland_hollow_log': RoomSlot.ornament,
      'woodland_owl_rock': RoomSlot.ornament,
      'woodland_wooden_perch': RoomSlot.ornament,
    };
    final catalog = RoomInventory.catalog;
    expect(catalog.keys.where((id) => id.startsWith('woodland_')),
        unorderedEquals(expected.keys));
    for (final entry in expected.entries) {
      final item = entry.key;
      final slot = entry.value;
      expect(catalog[item], slot);
      expect(RoomSlot.isBundledItem(item), isTrue);
      expect(RoomSlot.assetPath(item), 'assets/room/furniture/night_forest/$item.png');
      final size = slot.placementSizeFor(item);
      expect(size.width, greaterThan(0));
      expect(size.height, greaterThan(0));
      expect(size.width, lessThan(RoomSlot.house.placementSizeFor('tree_house').width));
      expect(RoomInventory.buyPrice(item), greaterThan(0));
      for (final style in RoomStyle.values) {
        final layout = RoomLayout.preset(style).choose(slot, item);
        final restored = RoomLayout.fromJson(layout.toJson());
        expect(restored[slot].item, item);
        expect(restored.switchStyle(RoomStyle.forest)[slot].item, item);
        expect(restored.switchStyle(RoomStyle.sunlit)[slot].item, item);
        expect(restored.duplicate(slot).pieces(slot), hasLength(2));
      }
    }
    for (final style in RoomStyle.values) {
      final preset = RoomLayout.preset(style);
      expect(preset[RoomSlot.trees].item, isNull);
      expect(preset[RoomSlot.shrubs].item, isNull);
    }
    expect(const RoomLayout.starting()[RoomSlot.trees].item, isNull);
    expect(const RoomLayout.starting()[RoomSlot.shrubs].item, isNull);
  });

  test('felt island assets are registered, priced and saveable', () {
    const expected = <String, (RoomSlot, String, String)>{
      'island_felt_bear_cushion': (RoomSlot.pillow, 'furniture/island', 'png'),
      'island_felt_blue_hammock': (RoomSlot.bed, 'furniture/island', 'png'),
      'island_felt_cat_cushion': (RoomSlot.pillow, 'furniture/island', 'png'),
      'island_felt_cloud_bookshelf': (RoomSlot.storage, 'furniture/island', 'png'),
      'island_felt_cloud_rug': (RoomSlot.rug, 'furniture/island', 'png'),
      'island_felt_color_drawers': (RoomSlot.storage, 'furniture/island', 'png'),
      'island_felt_director_chair': (RoomSlot.seat, 'furniture/island', 'png'),
      'island_felt_flower_bed': (RoomSlot.bed, 'furniture/island', 'png'),
      'island_felt_flower_table': (RoomSlot.table, 'furniture/island', 'png'),
      'island_felt_log_table': (RoomSlot.table, 'furniture/island', 'png'),
      'island_felt_mushroom_stool': (RoomSlot.seat, 'furniture/island', 'png'),
      'island_felt_patchwork_cushion': (RoomSlot.pillow, 'furniture/island', 'png'),
      'island_felt_puppet_stage': (RoomSlot.house, 'furniture/island', 'png'),
      'island_felt_rabbit_cushion': (RoomSlot.pillow, 'furniture/island', 'png'),
      'island_felt_round_house': (RoomSlot.house, 'furniture/island', 'png'),
      'island_felt_star_lamp': (RoomSlot.light, 'furniture/island', 'png'),
      'island_felt_striped_parasol': (RoomSlot.ornament, 'furniture/island', 'png'),
      'island_felt_striped_stool': (RoomSlot.seat, 'furniture/island', 'png'),
      'island_felt_stump_stage': (RoomSlot.house, 'furniture/island', 'png'),
      'island_felt_stump_stool': (RoomSlot.seat, 'furniture/island', 'png'),
      'island_felt_windmill': (RoomSlot.house, 'furniture/island', 'png'),
      'island_felt_yellow_bench': (RoomSlot.seat, 'furniture/island', 'png'),
      'island_felt_balloons': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_block_tower': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_blue_bird': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_book_stack': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_chalkboard': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_cloud_tv': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_flag_garland': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_flower_garland': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_gift_box': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_gumball_machine': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_hot_air_balloon': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_mole': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_moon_mobile': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_pinwheel': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_rainbow_cloud': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_red_radio': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_retro_tv': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_round_window': (RoomSlot.window, 'items/island', 'png'),
      'island_felt_sun_tapestry': (RoomSlot.wallArt, 'items/island', 'png'),
      'island_felt_telescope': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_toy_basket': (RoomSlot.storage, 'items/island', 'png'),
      'island_felt_toy_drum': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_toy_tambourine': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_toy_telescope': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_toy_train': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_white_rabbit': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_wood_sign': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_xylophone': (RoomSlot.hobby, 'items/island', 'png'),
      'island_felt_yellow_butterfly': (RoomSlot.ornament, 'items/island', 'png'),
      'island_felt_blue_felt_flower': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_flower_box': (RoomSlot.shrubs, 'nature/island', 'png'),
      'island_felt_flower_pot_leaves': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_grassy_stump': (RoomSlot.rocks, 'nature/island', 'png'),
      'island_felt_green_shrub': (RoomSlot.shrubs, 'nature/island', 'png'),
      'island_felt_pink_flower_pot': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_red_felt_flower': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_red_mushrooms': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_rounded_rocks': (RoomSlot.rocks, 'nature/island', 'png'),
      'island_felt_smiling_azalea': (RoomSlot.shrubs, 'nature/island', 'png'),
      'island_felt_smiling_daisies': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_smiling_tulip': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_storybook_tree': (RoomSlot.trees, 'nature/island', 'png'),
      'island_felt_tulip_pair': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_yellow_felt_flower': (RoomSlot.plants, 'nature/island', 'png'),
      'island_felt_autumn_leaves': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_blue_waves': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_clover': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_cobblestone': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_meadow': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_wood_planks': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_yellow_checker': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_yellow_sand': (RoomSlot.floor, 'patterns/island', 'webp'),
      'island_felt_smiling_tulips': (RoomSlot.wall, 'wallpapers', 'webp'),
      'island_felt_starry_island': (RoomSlot.wall, 'wallpapers', 'webp'),
      'island_felt_sunny_cabin': (RoomSlot.wall, 'wallpapers', 'webp'),
      'island_felt_tree_interior': (RoomSlot.wall, 'wallpapers', 'webp'),
      'island_felt_volcano_tulips': (RoomSlot.wall, 'wallpapers', 'webp'),
    };
    final catalog = RoomInventory.catalog;
    expect(catalog.keys.where((id) => id.startsWith('island_felt_')),
        unorderedEquals(expected.keys));
    for (final entry in expected.entries) {
      final item = entry.key;
      final (slot, folder, extension) = entry.value;
      expect(catalog[item], slot);
      expect(RoomSlot.isBundledItem(item), isTrue);
      expect(RoomSlot.assetPath(item), 'assets/room/$folder/$item.$extension');
      expect(RoomInventory.buyPrice(item), greaterThan(0));
      expect(RoomInventory.sellPrice(item), RoomInventory.buyPrice(item) ~/ 2);
      for (final style in RoomStyle.values) {
        final room = RoomLayout.preset(style).choose(slot, item);
        expect(RoomLayout.fromJson(room.toJson())[slot].item, item);
        if (slot == RoomSlot.floor) {
          expect(RoomSlot.isNativeFloorTile(item), isTrue);
          final stamped = room.choose(slot, null).stampFloor(0, 0, item);
          expect(RoomLayout.fromJson(stamped.toJson()).floorCells, {0: item});
        }
      }
    }
  });

  test('retired island saves migrate known IDs and keep ownership counts', () {
    const oldSlots = <String, RoomSlot>{
      'island_tree_house': RoomSlot.house,
      'palm_hammock': RoomSlot.bed,
      'bench': RoomSlot.seat,
      'island_tea_table': RoomSlot.table,
      'treasure_chest': RoomSlot.storage,
      'morning_glories': RoomSlot.plants,
      'island_mushrooms': RoomSlot.plants,
      'wise_tree': RoomSlot.trees,
      'palm_tree': RoomSlot.trees,
      'flower_rocks': RoomSlot.rocks,
      'mini_volcano': RoomSlot.rocks,
      'rainbow_volcano': RoomSlot.rocks,
      'hot_spring': RoomSlot.rocks,
      'stepping_stones': RoomSlot.rocks,
      'island_sign': RoomSlot.ornament,
      'mailbox': RoomSlot.ornament,
      'pirate_boat': RoomSlot.ornament,
      'starfish': RoomSlot.ornament,
      'rainbow_sun': RoomSlot.wallArt,
      'flower_rug': RoomSlot.rug,
      'rainbow_rug': RoomSlot.rug,
      'accordion': RoomSlot.hobby,
      'guitar': RoomSlot.hobby,
      'tambourine': RoomSlot.hobby,
      'bucket': RoomSlot.hobby,
      'watering_can': RoomSlot.hobby,
      'tile_leaves': RoomSlot.floor,
      'tile_morning_glory': RoomSlot.floor,
      'tile_ocean': RoomSlot.floor,
      'tile_patchwork': RoomSlot.floor,
      'tile_rainbow': RoomSlot.floor,
      'tile_stars': RoomSlot.floor,
      'tile_stripe': RoomSlot.floor,
      'tile_wood': RoomSlot.floor,
    };
    expect(RoomSlot.retiredIslandItems.keys, unorderedEquals(oldSlots.keys));
    for (final entry in oldSlots.entries) {
      final old = entry.key;
      final slot = entry.value;
      final item = RoomSlot.retiredIslandItems[old]!;
      expect(RoomInventory.catalog.containsKey(old), isFalse);
      expect(RoomSlot.isBundledItem(old), isFalse);
      expect(slot.choices.containsKey(item), isTrue);
      final saved = RoomLayout.fromJson({
        'version': 2,
        slot.name: {'item': old, 'x': .5, 'y': .6},
      });
      expect(saved[slot].item, item);
      final inventory = RoomInventory.fromJson({old: 2, item: 1});
      expect(inventory.owned(item), 3);
      expect(inventory.owned(old), 0);
    }
    final floor = RoomLayout.fromJson({
      'version': 2,
      'floor': {
        'item': 'tile_wood', 'x': .5, 'y': .75,
        'cells': {'0': 'tile_ocean'},
      },
    });
    expect(floor[RoomSlot.floor].item, 'island_felt_wood_planks');
    expect(floor.floorCells, {0: 'island_felt_blue_waves'});
  });

  test('water tiles are stampable surfaces costing 20 kotohodollar', () {
    for (final item in ['water_ripples_01', 'water_v1_moon_01']) {
      expect(RoomSlot.isTiledFloor(item), isTrue);
      expect(RoomSlot.assetPath(item), 'assets/room/floors/$item.webp');
      expect(RoomInventory.buyPrice(item), 20);
      expect(RoomInventory.sellPrice(item), 10);
    }
  });

  test('reset keeps owned preset pieces and drops sold ones', () {
    final preset = RoomLayout.preset(RoomStyle.forest);
    final owned = RoomInventory({'tree_house': 1, 'moss': 1});
    final kept = preset.withoutUnownedItems((item) => owned.owned(item) > 0);
    expect(kept[RoomSlot.house].item, 'tree_house');
    expect(kept[RoomSlot.floor].item, 'moss');
    expect(kept[RoomSlot.house].x, preset[RoomSlot.house].x);
    expect(kept[RoomSlot.house].y, preset[RoomSlot.house].y);
    expect(kept[RoomSlot.bed].item, isNull);
    expect(kept[RoomSlot.light].item, isNull);
    expect(kept[RoomSlot.seat].item, isNull);
    expect(kept[RoomSlot.plants].item, isNull);
    expect(kept[RoomSlot.ornament].item, isNull);
    expect(kept[RoomSlot.branch].item, isNull);
    expect(kept[RoomSlot.rocks].item, isNull);
    expect(owned.allows(kept), isTrue);
  });

  test('all floor choices are stampable and round-trip without changing presets', () {
    for (final item in RoomSlot.floor.choices.keys) {
      expect(RoomSlot.isTiledFloor(item), isTrue);
      final stamped = const RoomLayout.initial()
          .choose(RoomSlot.floor, null)
          .stampFloor(0, 0, item);
      expect(RoomLayout.fromJson(stamped.toJson()).floorCells, {0: item});
      final layout = const RoomLayout.initial().choose(RoomSlot.floor, item);
      expect(RoomLayout.fromJson(layout.toJson())[RoomSlot.floor].item, item);
      expect(layout.resetCurrent()[RoomSlot.floor].item, 'moss');
    }
    expect(RoomLayout.preset(RoomStyle.sunlit)[RoomSlot.floor].item, 'pine_floor');
  });

  testWidgets('new indoor and outdoor floors repeat square textures', (
    tester,
  ) async {
    for (final (style, item) in [
      (RoomStyle.sunlit, 'wood_floor_02'),
      (RoomStyle.forest, 'grass_flower_01'),
    ]) {
      final layout = RoomLayout.preset(style).choose(RoomSlot.floor, item);
      await tester.pumpWidget(
        MaterialApp(
          home: MyRoom(
            key: ValueKey(item),
            playerName: 'アキ',
            initial: layout,
            inventory: _testInventory(),
            onSave: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final texture = find.byKey(const ValueKey('room-floor-texture'));
      expect(texture, findsOneWidget);
      final image = tester.widget<Image>(texture);
      expect(image.repeat, ImageRepeat.repeat);
      expect(image.fit, BoxFit.none);
      expect(image.alignment, Alignment.topLeft);
      final provider = image.image as ExactAssetImage;
      expect(provider.assetName, RoomSlot.assetPath(item));
      expect(256 / provider.scale, closeTo(tester.getSize(texture).width / 4, .01));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('legacy forest swatches tile across the entire floor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final item in ['moss', 'fallen_leaves', 'stone_path']) {
      for (final wall in <String?>[null, 'flower_wall']) {
        final layout = RoomLayout.preset(RoomStyle.forest)
            .choose(RoomSlot.floor, item)
            .choose(RoomSlot.wall, wall);
        await tester.pumpWidget(
          MaterialApp(
            home: MyRoom(
              key: ValueKey((item, wall)),
              playerName: 'アキ',
              initial: layout,
              inventory: _testInventory(),
              onSave: (_) async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final floor = find.byKey(const ValueKey('room-floor'));
        final grid = find.byKey(const ValueKey('legacy-floor-tiles'));
        expect(grid, findsOneWidget);
        expect(tester.getRect(grid), tester.getRect(floor));
        final bounds = tester.getRect(grid);
        final tileSize = bounds.width / 4;
        final rows = (bounds.height / tileSize).ceil();
        final tiles = find.descendant(of: grid, matching: find.byType(Image));
        expect(tiles, findsNWidgets(rows * 4));
        for (final image in tester.widgetList<Image>(tiles)) {
          expect((image.image as AssetImage).assetName, RoomSlot.assetPath(item));
          expect(image.fit, BoxFit.cover);
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  test('tall room preserves legacy positions and artwork proportions', () {
    final old = {
      'version': 2,
      'bed': {'item': 'hammock', 'x': .31, 'y': .72},
    };
    final layout = RoomLayout.fromJson(old);
    expect(layout[RoomSlot.bed].x, .31);
    expect(layout[RoomSlot.bed].y, .72);
    final original = RoomSlot.bed.sizeFor('hammock');
    final footprint = RoomSlot.bed.placementSizeFor('hammock');
    expect(footprint.width, closeTo(original.width * .8, .0001));
    expect(footprint.height / RoomLayout.sceneAspectRatio,
        closeTo(original.height * .8, .0001));
    expect(RoomLayout.fromJson(layout.toJson()).toJson(), layout.toJson());
  });

  testWidgets('portrait room fills its tall viewport and camera resets before editing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final initial = RoomLayout.preset(RoomStyle.sunlit)
        .choose(RoomSlot.floor, 'wood_floor_03');
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: initial,
          inventory: _testInventory(),
          onSave: (_) async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scene = find.byKey(const ValueKey('room-scene'));
    final bounds = tester.getRect(scene);
    expect(bounds.width / bounds.height,
        closeTo(RoomLayout.sceneAspectRatio, .001));
    final floor = tester.getRect(find.byKey(const ValueKey('room-floor')));
    expect(floor.top - bounds.top,
        closeTo(bounds.height * RoomLayout.wallFraction, .01));
    expect(floor.bottom, closeTo(bounds.bottom, .01));
    final camera = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    ).transformationController!;
    camera.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('表示をリセット'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), 1);
    camera.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-room')));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(camera.value.getMaxScaleOnAxis(), 1);
    expect(tester.takeException(), isNull);
  });

  test('background, wall, floor and furniture are independent', () {
    final room = const RoomLayout.initial()
        .choose(RoomSlot.wall, 'flower_wall')
        .choose(RoomSlot.floor, 'pine_floor')
        .choose(RoomSlot.seat, 'rose_sofa')
        .choose(RoomSlot.light, 'cream_lamp')
        .move(RoomSlot.seat, .47, .54);
    final switched = room.switchStyle(RoomStyle.sunlit);
    for (final slot in RoomSlot.shared) {
      expect(switched.pieces(slot), room.pieces(slot));
    }
    final restored = RoomLayout.fromJson(switched.toJson());
    expect(restored.toJson(), switched.toJson());
    expect(restored[RoomSlot.seat].item, 'rose_sofa');
    expect(restored.choose(RoomSlot.wall, null)[RoomSlot.floor].item, 'pine_floor');
    expect(restored.resetCurrent()[RoomSlot.seat].item, 'bear_sofa');
  });

  test('flipping a piece mirrors it without moving it and survives save', () {
    final room = RoomLayout.preset(RoomStyle.forest)
        .choose(RoomSlot.plush, 'teddy');
    final before = room[RoomSlot.plush];
    final flipped = room.flip(RoomSlot.plush);
    final piece = flipped[RoomSlot.plush];
    expect(piece.flipped, isTrue);
    expect(piece.item, before.item);
    expect(piece.x, before.x);
    expect(piece.y, before.y);
    expect(flipped.flip(RoomSlot.plush).toJson(), room.toJson());
    expect(
      RoomLayout.fromJson(flipped.toJson())[RoomSlot.plush].flipped,
      isTrue,
    );
    // Flipping a surface or an empty piece changes nothing.
    expect(room.flip(RoomSlot.wall), same(room));
    final emptied = room.choose(RoomSlot.plush, null);
    expect(emptied.flip(RoomSlot.plush), same(emptied));
    // A flipped piece keeps its direction when its item or copy changes.
    expect(
      flipped.choose(RoomSlot.plush, 'bunny')[RoomSlot.plush].flipped,
      isTrue,
    );
    expect(
      flipped.duplicate(RoomSlot.plush).pieces(RoomSlot.plush).last.flipped,
      isTrue,
    );
    // Saves written before flipping still load unflipped.
    expect(
      RoomLayout.fromJson({
        'version': 2,
        'plush': {'item': 'teddy', 'x': .5, 'y': .8},
      })[RoomSlot.plush].flipped,
      isFalse,
    );
  });

  testWidgets('flipping a plush toy mirrors it and the flip survives save',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    RoomLayout? saved;
    final initial = RoomLayout.preset(RoomStyle.sunlit);
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: initial,
          inventory: _testInventory(),
          onSave: (value) async {
            saved = value;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Finder key(String name) => find.byKey(ValueKey(name));
    await tap(key('edit-room'));
    await tap(key('room-plush'));
    await tap(key('flip-room-item'));
    await tap(key('save-room'));
    final piece = saved!.pieces(RoomSlot.plush).first;
    expect(piece.flipped, isTrue);
    expect(piece.item, 'teddy');
    expect(
      RoomLayout.fromJson(saved!.toJson())[RoomSlot.plush].flipped,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  test('legacy active room and explicit inactive furniture survive migration', () {
    final room = RoomLayout.fromJson({
      'style': 'sunlit',
      'wall': {'item': 'leaf_wall', 'x': .5, 'y': .24},
      'indoorFloor': {'item': 'tatami', 'x': .5, 'y': .74},
      'sofa': {'item': 'gingham_chair', 'x': .47, 'y': .54},
      'house': {'item': 'rock_house', 'x': .5, 'y': .4},
      'light': {'item': 'star_jar', 'x': .8, 'y': .6},
    });
    expect(room.style, RoomStyle.sunlit);
    expect(room[RoomSlot.wall].item, 'leaf_wall');
    expect(room[RoomSlot.floor].item, 'tatami');
    expect(room[RoomSlot.seat].item, 'gingham_chair');
    expect(room[RoomSlot.house].item, 'rock_house');
    expect(room.pieces(RoomSlot.light).map((p) => p.item), ['cream_lamp', 'star_jar']);
    expect(RoomLayout.fromJson(room.toJson()).toJson(), room.toJson());
  });

  testWidgets('plush toys stay above overlapping furniture on every background', (
    tester,
  ) async {
    for (final style in RoomStyle.values) {
      final indoor = style == RoomStyle.sunlit;
      final slot = indoor ? RoomSlot.plush : RoomSlot.ornament;
      final furniture = indoor ? RoomSlot.seat : RoomSlot.house;
      final preset = style == RoomStyle.madoromi || style == RoomStyle.moonlit
          ? RoomLayout.preset(style).choose(RoomSlot.house, 'tree_house')
          : RoomLayout.preset(style);
      // Shared categories can use a different position in each room preset.
      final target = preset[furniture];
      for (final toy in RoomSlot.plush.items.keys) {
        // The normal depth sort would put the taller furniture in front.
        final layout = preset
            .choose(slot, toy)
            .move(slot, target.x, target.y);
        await tester.pumpWidget(
          MaterialApp(
            home: MyRoom(
              key: ValueKey((style, toy)),
              playerName: 'アキ',
              initial: RoomLayout.fromJson(layout.toJson()),
              inventory: _testInventory(),
              onSave: (_) async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byKey(ValueKey('room-${slot.name}'))),
          offsetMoreOrLessEquals(
            tester.getCenter(find.byKey(ValueKey('room-${furniture.name}'))),
          ),
        );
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
            inventory: _testInventory(),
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
      await tap(key('room-background-menu'));
      await tap(find.text('まどろみの森'));
      expect(key('madoromi-grass-background'), findsOneWidget);
      expect(key('room-house'), findsOneWidget);
      await tap(key('room-background-menu'));
      await tap(find.text('無地'));
      expect(key('room-house'), findsOneWidget);
      await tap(key('category-wall'));
      await tap(key('choose-brick_wall'));
      await tap(key('category-floor'));
      await tap(key('choose-tatami'));
      await tap(key('set-floor-base'));
      await tap(key('category-seat'));
      await tap(key('choose-rose_sofa'));
      await tap(key('room-background-menu'));
      await tap(find.text('夜の森'));
      expect(key('room-house'), findsOneWidget);
      expect(key('room-seat'), findsOneWidget);
      await tap(key('save-room'));
      expect(saved!.style, RoomStyle.forest);
      expect(saved![RoomSlot.wall].item, 'brick_wall');
      expect(saved![RoomSlot.floor].item, 'tatami');
      expect(saved!.pieces(RoomSlot.seat).map((p) => p.item),
          contains('rose_sofa'));
      expect(tester.takeException(), isNull);
    },
  );

  test('clear all removes every copy and surface and preserves the background', () {
    for (final style in RoomStyle.values) {
      final furnished = RoomLayout.preset(style)
          .choose(RoomSlot.plush, 'teddy')
          .duplicate(RoomSlot.plush)
          .choose(RoomSlot.floor, 'wood_floor_03')
          .choose(RoomSlot.wall, 'flower_wall');
      final empty = furnished.clearAll();
      expect(empty.style, style);
      final restored = RoomLayout.fromJson(empty.toJson());
      expect(restored.toJson(), empty.toJson());
      for (final slot in RoomSlot.shared) {
        expect(restored.pieces(slot), hasLength(1));
        expect(restored[slot].item, isNull);
      }
      expect(restored.clearAll().toJson(), empty.toJson());
      expect(restored.duplicate(RoomSlot.plush)[RoomSlot.plush].item, 'teddy');
      expect(restored.resetCurrent().toJson(), RoomLayout.preset(style).toJson());
      expect(furnished.pieces(RoomSlot.plush), hasLength(2));
    }
  });

  testWidgets('clear all can be canceled or saved on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final initial = RoomLayout.preset(RoomStyle.sunlit)
        .choose(RoomSlot.plush, 'teddy')
        .duplicate(RoomSlot.plush);
    RoomLayout? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: initial,
          inventory: _testInventory(),
          onSave: (value) async {
            saved = value;
            return true;
          },
        ),
      ),
    );
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    await tap(key('edit-room'));
    await tap(key('clear-room'));
    expect(key('room-plush'), findsNothing);
    expect(key('room-plush-1'), findsNothing);
    expect(key('room-floor'), findsNothing);
    expect(key('room-wall'), findsNothing);
    expect(saved, isNull);
    await tap(find.byTooltip('キャンセル'));
    expect(key('room-plush-1'), findsOneWidget);
    expect(key('room-floor'), findsOneWidget);
    await tap(key('edit-room'));
    await tap(key('clear-room'));
    await tap(key('save-room'));
    expect(saved!.toJson(), initial.clearAll().toJson());
    expect(key('room-floor'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('floor stamps override single cells and survive save', () {
    const base = RoomLayout.initial();
    expect(base[RoomSlot.floor].item, 'moss');
    final stamped = base
        .stampFloor(0, 0, 'wood_floor_01')
        .stampFloor(2, 3, 'tatami_01');
    expect(stamped.floorCells, {0: 'wood_floor_01', 11: 'tatami_01'});
    expect(stamped[RoomSlot.floor].item, 'moss');
    expect(stamped.isInitial, isFalse);
    final restored = RoomLayout.fromJson(stamped.toJson());
    expect(restored.floorCells, stamped.floorCells);
    expect(restored.toJson(), stamped.toJson());
    // Stamping the base pattern or lifting a cell stores nothing.
    final tiledBase = base.choose(RoomSlot.floor, 'wood_floor_01');
    expect(tiledBase.stampFloor(1, 1, 'wood_floor_01'), same(tiledBase));
    expect(stamped.stampFloor(0, 0, null).floorCells, {11: 'tatami_01'});
    expect(stamped.clearFloorCells().floorCells, isEmpty);
    expect(stamped.clearFloorCells().toJson(), base.toJson());
    // Stamps survive a background switch and vanish with a reset or clear.
    expect(
      stamped.switchStyle(RoomStyle.sunlit).floorCells,
      stamped.floorCells,
    );
    expect(stamped.resetCurrent().floorCells, isEmpty);
    expect(stamped.clearAll().floorCells, isEmpty);
    // Only tiled floors can be stamped, and only inside the grid.
    expect(base.stampFloor(0, 0, 'pine_floor').floorCells, {0: 'pine_floor'});
    expect(base.stampFloor(0, 0, 'moss'), same(base));
    expect(() => base.stampFloor(0, 0, 'tree_house'), throwsArgumentError);
    expect(() => base.stampFloor(8, 0, 'wood_floor_01'), throwsArgumentError);
    expect(() => base.stampFloor(0, 4, 'wood_floor_01'), throwsArgumentError);
    // Saves written before stamping load with no stamped cells.
    expect(
      RoomLayout.fromJson({
        'version': 2,
        'floor': {'item': 'moss', 'x': .5, 'y': .75},
      }).floorCells,
      isEmpty,
    );
    // Broken cell data is rejected instead of half-loaded.
    for (final cells in [
      {'99': 'wood_floor_01'},
      {'0': 'tree_house'},
      {'x': 'wood_floor_01'},
      'nope',
    ]) {
      expect(
        () => RoomLayout.fromJson({
          'version': 2,
          'floor': {'item': 'moss', 'x': .5, 'y': .75, 'cells': cells},
        }),
        throwsFormatException,
      );
    }
  });

  testWidgets('tapping the floor stamps one tile at a time', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    RoomLayout? saved;
    final initial = RoomLayout.preset(RoomStyle.forest)
        .clearAll()
        .choose(RoomSlot.floor, 'wood_floor_01');
    await tester.pumpWidget(
      MaterialApp(
        home: MyRoom(
          playerName: 'アキ',
          initial: initial,
          inventory: _testInventory(),
          onSave: (value) async {
            saved = value;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder key(String name) => find.byKey(ValueKey(name));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(key('edit-room'));
    await tap(key('category-floor'));
    // Picking a tile only arms the stamp; the base stays put.
    await tap(key('choose-grass_flower_01'));
    expect(saved, isNull);
    final floorRect = tester.getRect(key('room-floor'));
    final tileSize = floorRect.width / RoomLayout.floorColumns;
    final center = floorRect.center;
    final row = ((center.dy - floorRect.top) / tileSize).floor();
    final col = ((center.dx - floorRect.left) / tileSize).floor();
    final cellKey = 'room-floor-cell-${row * RoomLayout.floorColumns + col}';
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(key(cellKey), findsOneWidget);
    await tap(key('set-floor-base'));
    await tap(key('save-room'));
    expect(saved![RoomSlot.floor].item, 'grass_flower_01');
    expect(saved!.floorCells.length, 1);
    expect(saved!.floorCells.values.single, 'grass_flower_01');

    // Lifting the same cell with はずす clears it again.
    await tap(key('edit-room'));
    await tap(key('category-floor'));
    await tap(key('choose-none'));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(key(cellKey), findsNothing);
    await tap(key('save-room'));
    expect(saved![RoomSlot.floor].item, 'grass_flower_01');
    expect(saved!.floorCells, isEmpty);
    expect(tester.takeException(), isNull);
  });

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
          inventory: _testInventory(),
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

  testWidgets('reset restores owned pieces when preset pieces were sold', (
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
          inventory: RoomInventory({'tree_house': 1, 'moss': 1}),
          onSave: (_) async => true,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('edit-room')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('初期配置'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('大木の家'), findsWidgets);
    expect(find.bySemanticsLabel('ハンモック'), findsNothing);
    expect(
      find.text('家具が足りないよ。だいくさんのお店で探してみよう。'),
      findsNothing,
    );
    expect(
      find.text('持ってない家具は外したままにしたよ。だいくさんのお店で探してみよう。'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
