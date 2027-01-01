import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/my_room.dart';
import 'package:future_lift/remote_furniture.dart';
import 'package:future_lift/room_inventory.dart';
import 'package:future_lift/room_layout.dart';

const _catalogJson = '''
{
  "version": 1,
  "furniture": [
    {"id": "paper_lantern", "label": "ちょうちん", "slot": "light",
     "price": 40, "file": "paper_lantern.webp", "tiled": false},
    {"id": "sakura_tile", "label": "桜のタイル", "slot": "floor",
     "price": 20, "file": "sakura_tile.webp", "tiled": true},
    {"id": "moon_wall", "label": "月の壁紙", "slot": "wall",
     "price": 20, "file": "moon_wall.webp", "tiled": false}
  ]
}
''';

RemoteFurnitureCatalog _catalog(Uri base) =>
    RemoteFurnitureCatalog.fromJson(_catalogJson, base);

void main() {
  group('remote furniture catalog', () {
    final base = Uri.parse('https://content.example.test/releases/${'7' * 64}/');

    test('parses items with slot, price and tile flag', () {
      final catalog = _catalog(base);
      expect(catalog.items, hasLength(3));
      final lantern = catalog.item('paper_lantern')!;
      expect(lantern.label, 'ちょうちん');
      expect(lantern.slot, RoomSlot.light);
      expect(lantern.price, 40);
      expect(lantern.tiled, isFalse);
      expect(catalog.item('sakura_tile')!.tiled, isTrue);
      expect(catalog.forSlot(RoomSlot.floor).map((item) => item.id),
          ['sakura_tile']);
      expect(
        remoteFurnitureSpriteUri(base, lantern).toString(),
        '${base}api/runtime/sprites/furniture/paper_lantern.webp',
      );
    });

    test('rejects bad documents', () {
      for (final raw in [
        '{"version": 2, "furniture": []}',
        '{"version": 1}',
        '{"version": 1, "furniture": [{"id": "x"}]}',
        // An alias slot, not a category: lamp belongs to light.
        '{"version": 1, "furniture": [{"id": "lamp_a", "label": "ランプ", '
            '"slot": "lamp", "price": 40, "file": "lamp_a.webp", '
            '"tiled": false}]}',
        // A bundled id must not be shadowed by a remote one.
        '{"version": 1, "furniture": [{"id": "tea_table", "label": "机", '
            '"slot": "table", "price": 30, "file": "tea_table.webp", '
            '"tiled": false}]}',
        // A bad price or a sprite outside the furniture folder.
        '{"version": 1, "furniture": [{"id": "bad_price", "label": "x", '
            '"slot": "table", "price": 0, "file": "bad_price.webp", '
            '"tiled": false}]}',
        '{"version": 1, "furniture": [{"id": "bad_file", "label": "x", '
            '"slot": "table", "price": 30, "file": "../bad_file.webp", '
            '"tiled": false}]}',
        // A duplicate id.
        '{"version": 1, "furniture": ['
            '{"id": "dup", "label": "a", "slot": "table", "price": 30, '
            '"file": "dup.webp", "tiled": false}, '
            '{"id": "dup", "label": "b", "slot": "table", "price": 30, '
            '"file": "dup.webp", "tiled": false}]}',
      ]) {
        expect(() => RemoteFurnitureCatalog.fromJson(raw, base),
            throwsFormatException, reason: raw);
      }
    });

    test('registry merges remote items into choices and prices', () {
      addTearDown(RemoteFurnitureCatalog.clear);
      expect(RoomSlot.light.choices.containsKey('paper_lantern'), isFalse);
      expect(
        () => RoomInventory.buyPrice('paper_lantern'),
        throwsArgumentError,
      );
      RemoteFurnitureCatalog.install(_catalog(base));
      expect(RoomSlot.light.choices['paper_lantern'], 'ちょうちん');
      expect(RoomSlot.floor.choices['sakura_tile'], '桜のタイル');
      expect(RoomSlot.wall.choices['moon_wall'], '月の壁紙');
      expect(RoomSlot.isTiledFloor('sakura_tile'), isTrue);
      expect(RoomSlot.isNightWallpaper('moon_wall'), isTrue);
      expect(RoomInventory.catalog['paper_lantern'], RoomSlot.light);
      expect(RoomInventory.buyPrice('paper_lantern'), 40);
      expect(RoomInventory.sellPrice('paper_lantern'), 20);
      expect(RoomInventory.buyPrice('sakura_tile'), 20);
      expect(RoomInventory.isSurface('sakura_tile'), isTrue);
      expect(RoomInventory.isSurface('moon_wall'), isTrue);
      expect(RoomInventory.isSurface('paper_lantern'), isFalse);
      expect(
        RoomSlot.light.sizeFor('paper_lantern'),
        (width: RoomSlot.light.width, height: RoomSlot.light.height),
      );
    });

    test('unknown ids load but fail validation once the catalog arrives',
        () {
      addTearDown(RemoteFurnitureCatalog.clear);
      // A save holding a remote id decodes before the catalog loads.
      final room = RoomLayout.fromJson({
        'version': 2,
        'light': {'item': 'paper_lantern', 'x': .1, 'y': .376},
        'floor': {
          'item': 'moss',
          'x': .5,
          'y': .75,
          'cells': {'0': 'sakura_tile'},
        },
      });
      expect(room[RoomSlot.light].item, 'paper_lantern');
      expect(room.floorCells[0], 'sakura_tile');
      expect(
        () => RoomLayout.validateSavedFurniture(room, const []),
        throwsFormatException,
      );
      RemoteFurnitureCatalog.install(_catalog(base));
      RoomLayout.validateSavedFurniture(room, const ['paper_lantern']);
      // A bundled non-tile in a cell is still corrupt at decode time.
      expect(
        () => RoomLayout.fromJson({
          'version': 2,
          'floor': {
            'item': 'moss',
            'x': .5,
            'y': .75,
            'cells': {'0': 'pine_floor'},
          },
        }),
        throwsFormatException,
      );
      // And a non-tile remote id in a cell fails validation, not decode.
      final badTile = RoomLayout.fromJson({
        'version': 2,
        'floor': {
          'item': 'moss',
          'x': .5,
          'y': .75,
          'cells': {'0': 'paper_lantern'},
        },
      });
      expect(
        () => RoomLayout.validateSavedFurniture(badTile, const []),
        throwsFormatException,
      );
    });

    test('inventory accepts a remote id and the room stays ownable', () {
      addTearDown(RemoteFurnitureCatalog.clear);
      RemoteFurnitureCatalog.install(_catalog(base));
      final inventory = RoomInventory({
        for (final item in RoomInventory.catalog.keys) item: 10,
      });
      final room = const RoomLayout.starting().choose(
        RoomSlot.light,
        'paper_lantern',
      );
      expect(inventory.allows(room), isTrue);
      expect(inventory.owned('paper_lantern'), 10);
    });
  });

  group('fetchRemoteFurniture', () {
    final base = Uri.parse('https://content.example.test/releases/${'7' * 64}/');

    test('loads the catalog from the pinned release', () async {
      final catalog = await fetchRemoteFurniture(
        base,
        fetchText: (_) async => _catalogJson,
      );
      expect(catalog.items, hasLength(3));
      expect(catalog.baseUri, base);
    });

    test('a missing document is an empty catalog, not an error', () async {
      final catalog = await fetchRemoteFurniture(
        base,
        fetchText: (_) async => null,
      );
      expect(catalog.items, isEmpty);
    });

    test('a malformed document is rejected, not silently emptied', () async {
      expect(
        () => fetchRemoteFurniture(base, fetchText: (_) async => 'not json{'),
        throwsFormatException,
      );
    });

    testWidgets('a remote lamp can be chosen in My Room and saved',
        (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      RemoteFurnitureCatalog.install(_catalog(base));
      final inventory = RoomInventory({
        for (final item in RoomInventory.catalog.keys) item: 10,
      });
      RoomLayout? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: MyRoom(
            playerName: 'アキ',
            initial: const RoomLayout.starting(),
            inventory: inventory,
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
      await tap(key('category-light'));
      await tap(key('choose-paper_lantern'));
      await tap(key('save-room'));
      expect(saved!.pieces(RoomSlot.light).map((p) => p.item), [
        'cream_lamp',
        'paper_lantern',
      ]);
      expect(
        RoomLayout.fromJson(saved!.toJson()).toJson(),
        saved!.toJson(),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
