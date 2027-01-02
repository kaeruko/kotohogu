import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/daiku_shop.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/dojo_puzzle.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_presets.dart';

import 'progress_test.dart' show MemoryStore;

final _today = DateTime(2026, 12, 29);

int _kotohogi(ProgressController controller) {
  final progress = controller.progress!;
  return progress.residents.availableKotohogi(progress.points);
}

bool _isKotohodollarIcon(Widget widget) =>
    widget is Image &&
    widget.image is AssetImage &&
    (widget.image as AssetImage).assetName ==
        'assets/ui/kotohodollar.webp';

void main() {
  Future<(ProgressController, DojoLedgerStore)> openShop(
    WidgetTester tester, {
    DojoLevel fundLevel = DojoLevel.oni,
    Future<void> Function(ProgressController)? seed,
  }) async {
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => _today);
    addTearDown(controller.dispose);
    await controller.initialize();
    if (seed != null) await seed(controller);
    final data = <String, String>{};
    final dollars = DojoLedgerStore(
      read: (key) async => data[key],
      write: (key, value) async { data[key] = value; },
    );
    await dollars.recordClear(DojoMode.solo, fundLevel, 90);
    await tester.pumpWidget(
      MaterialApp(home: DaikuShop(controller: controller, store: dollars)),
    );
    await tester.pumpAndSettle();
    return (controller, dollars);
  }

  Future<void> tapTrade(
    WidgetTester tester, String key, String confirmLabel,
  ) async {
    final button = find.byKey(ValueKey(key));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    await tester.tap(find.descendant(
      of: dialog,
      matching: find.widgetWithText(FilledButton, confirmLabel),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('shop frame and icons keep their proportions on phone and tablet',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    await openShop(tester);

    Finder frame(String name) => find.descendant(
      of: find.byKey(ValueKey('daiku-shop-$name-art')),
      matching: find.byType(DecoratedBox),
    );
    DecorationImage artwork(String name) =>
        (tester.widget<DecoratedBox>(frame(name)).decoration as BoxDecoration).image!;
    Image tabIcon(String name) => tester.widget<Image>(find.descendant(
      of: find.byKey(ValueKey('daiku-shop-$name-art')),
      matching: find.byType(Image),
    ));

    void checkFrame(String name, String asset, Size sourceSize, Rect sourceCenter) {
      final art = artwork(name);
      final provider = art.image as ExactAssetImage;
      final slice = art.centerSlice!;
      expect(provider.assetName, 'assets/ui/daiku_shop/$asset.png');
      expect(art.fit, BoxFit.fill);
      expect(slice.left * provider.scale, closeTo(sourceCenter.left, 0.001));
      expect(slice.top * provider.scale, closeTo(sourceCenter.top, 0.001));
      expect(slice.right * provider.scale, closeTo(sourceCenter.right, 0.001));
      expect(slice.bottom * provider.scale, closeTo(sourceCenter.bottom, 0.001));
      final size = tester.getSize(frame(name));
      expect(size.height * provider.scale, closeTo(sourceSize.height, 0.001));
      expect(size.width, greaterThan(
        (sourceSize.width - sourceCenter.width) / provider.scale,
      ));
    }

    const tabSize = Size(1440, 216);
    const tabCenter = Rect.fromLTRB(128, 96, 1312, 184);
    var previousWidth = 0.0;
    double? tabScale;
    for (final size in [const Size(360, 800), const Size(834, 1194)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();

      checkFrame('title', 'title_wood', const Size(1440, 176),
        const Rect.fromLTRB(210, 80, 1230, 96));
      checkFrame('buy', 'tab_selected', tabSize, tabCenter);
      checkFrame('sell', 'tab_normal', tabSize, tabCenter);
      checkFrame('showroom', 'tab_normal', tabSize, tabCenter);
      final width = tester.getSize(frame('buy')).width;
      expect(width, greaterThan(previousWidth));
      previousWidth = width;
      final scale = (artwork('buy').image as ExactAssetImage).scale;
      tabScale ??= scale;
      expect(scale, closeTo(tabScale, 0.001));
      for (final (name, asset) in [('buy', 'icon_basket'), ('sell', 'icon_coin')]) {
        final icon = tabIcon(name);
        expect((icon.image as AssetImage).assetName, 'assets/ui/daiku_shop/$asset.png');
        expect(icon.fit, BoxFit.contain);
        expect(icon.width, 34);
        expect(icon.height, 34);
      }
      expect(tester.takeException(), isNull);
    }

    await tester.tap(find.byKey(const ValueKey('daiku-shop-sell-art')));
    await tester.pumpAndSettle();
    checkFrame('buy', 'tab_normal', tabSize, tabCenter);
    checkFrame('sell', 'tab_selected', tabSize, tabCenter);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shop list shows a vertical scrollbar on the right', (tester) async {
    await openShop(tester);
    final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
    expect(scrollbar.thumbVisibility, isTrue);
    expect(scrollbar.controller, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buying furniture spends kotohodollar, not kotohogi', (tester) async {
    final (controller, dollars) = await openShop(tester);
    expect(_kotohogi(controller), 0);
    expect(tester.widget<Text>(find.byKey(const ValueKey('kotohodollar-balance'))).data, '80');
    expect(find.text('ことほぎ'), findsNothing);
    expect(find.byWidgetPredicate(_isKotohodollarIcon), findsWidgets);

    await tapTrade(tester, 'shop-buy-bunny', '買う');

    expect(controller.progress!.roomInventory.owned('bunny'), 1);
    expect((await dollars.load()).balance, 50);
    expect(tester.widget<Text>(find.byKey(const ValueKey('kotohodollar-balance'))).data, '50');
    expect(find.text('まいど！ おうちに飾ってみてくれよな。'), findsOneWidget);
    expect(_kotohogi(controller), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selling furniture returns half the buy price in kotohodollar', (tester) async {
    final (controller, dollars) = await openShop(
      tester,
      seed: (controller) async {
        expect(await controller.buyFurniture('bunny'), isTrue);
      },
    );
    expect(controller.progress!.roomInventory.owned('bunny'), 1);
    expect(tester.widget<Text>(find.byKey(const ValueKey('kotohodollar-balance'))).data, '80');

    await tester.tap(find.text('売る'));
    await tester.pumpAndSettle();
    await tapTrade(tester, 'shop-sell-bunny', '売る');

    expect(controller.progress!.roomInventory.owned('bunny'), 0);
    expect((await dollars.load()).balance, 95);
    expect(tester.widget<Text>(find.byKey(const ValueKey('kotohodollar-balance'))).data, '95');
    expect(find.text('また必要になったら来てくれよな。'), findsOneWidget);
    expect(_kotohogi(controller), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buy button stays disabled when kotohodollar is short', (tester) async {
    final (controller, dollars) = await openShop(tester, fundLevel: DojoLevel.entry);
    expect((await dollars.load()).balance, 5);
    expect(tester.widget<Text>(find.byKey(const ValueKey('kotohodollar-balance'))).data, '5');
    final button = find.byKey(const ValueKey('shop-buy-bunny'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(controller.progress!.roomInventory.owned('bunny'), 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('theme filter narrows the shop to one theme', (tester) async {
    await openShop(tester);
    expect(find.text('テーマ'), findsNothing);
    expect(find.byKey(const ValueKey('shop-buy-rose_blanket')), findsOneWidget);

    Future<void> pickTheme(String id) async {
      await tester.tap(find.byKey(const ValueKey('daiku-shop-theme-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('daiku-shop-theme-$id')));
      await tester.pumpAndSettle();
    }

    await pickTheme('rose_cottage');
    expect(find.byKey(const ValueKey('shop-buy-rose_blanket')), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-buy-bunny')), findsNothing);

    // Back to すべて shows the other themes again.
    await pickTheme('all');
    for (var i = 0;
        i < 20 &&
            find.byKey(const ValueKey('shop-buy-bunny')).evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('shop-buy-bunny')), findsOneWidget);

    // Scroll back to the top so the theme selector is visible again.
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 1000));
      await tester.pumpAndSettle();
    }

    // The category filter still applies on top of the theme filter.
    await pickTheme('rose_cottage');
    final fabric = find.widgetWithText(ChoiceChip, '布もの');
    await tester.ensureVisible(fabric);
    await tester.pumpAndSettle();
    await tester.tap(fabric);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shop-buy-rose_blanket')), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-buy-bunny')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('showroom viewing is free and insufficient balance disables apply',
      (tester) async {
    final (controller, dollars) = await openShop(tester);
    final before = controller.progress!;
    await tester.tap(find.byKey(const ValueKey('daiku-shop-showroom-art')));
    await tester.pumpAndSettle();
    expect(find.text('ふくろうの読書室'), findsOneWidget);
    final view = find.byKey(const ValueKey('showroom-view-night_forest_owl_reading'));
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('不足分：500 ことほドル'), findsOneWidget);
    expect(find.byKey(const ValueKey('room-house')), findsOneWidget);
    expect(find.byKey(const ValueKey('room-floor')), findsNothing);
    expect(find.text('月の本'), findsOneWidget);
    final apply = find.byKey(const ValueKey('showroom-apply'));
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    expect(controller.progress, same(before));
    expect((await dollars.load()).balance, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moonlit showroom is free to visit and quotes the actual furnishings',
      (tester) async {
    final (controller, dollars) = await openShop(tester);
    final before = controller.progress!;
    await tester.tap(find.byKey(const ValueKey('daiku-shop-showroom-art')));
    await tester.pumpAndSettle();
    final view = find.byKey(const ValueKey('showroom-view-moonlit_owl'));
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('ふくろうの隠れ家'), findsOneWidget);
    expect(find.byKey(const ValueKey('moonlit-terraces')), findsOneWidget);
    expect(find.text('不足分：400 ことほドル'), findsOneWidget);
    expect(find.text('ふくろうの読書机'), findsOneWidget);
    expect(controller.progress, same(before));
    expect((await dollars.load()).balance, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('madoromi showroom uses the real grass background and keeps viewing free',
      (tester) async {
    final (controller, dollars) = await openShop(tester);
    final before = controller.progress!;
    await tester.tap(find.byKey(const ValueKey('daiku-shop-showroom-art')));
    await tester.pumpAndSettle();
    final view = find.byKey(const ValueKey('showroom-view-madoromi_forest'));
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('おやすみくんのふるさと'), findsOneWidget);
    expect(find.byKey(const ValueKey('madoromi-grass-background')), findsOneWidget);
    expect(find.text('不足分：700 ことほドル'), findsOneWidget);
    expect(controller.progress, same(before));
    expect((await dollars.load()).balance, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fully owned showroom requires confirmation and applies for free',
      (tester) async {
    final (controller, dollars) = await openShop(tester, seed: (controller) async {
      final quote = RoomPresetQuote.forLayout(
        owlReadingRoom.layout, controller.progress!.roomInventory,
      );
      for (final entry in quote.missingCounts.entries) {
        for (var i = 0; i < entry.value; i++) {
          expect(await controller.buyFurniture(entry.key), isTrue);
        }
      }
    });
    final before = controller.progress!;
    await tester.tap(find.byKey(const ValueKey('daiku-shop-showroom-art')));
    await tester.pumpAndSettle();
    final view = find.byKey(const ValueKey('showroom-view-night_forest_owl_reading'));
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view);
    await tester.pumpAndSettle();
    final apply = find.byKey(const ValueKey('showroom-apply'));
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('やめる'));
    await tester.pumpAndSettle();
    expect(controller.progress, same(before));
    await tapTrade(tester, 'showroom-apply', 'もようがえする');
    expect(controller.progress!.room.toJson(), owlReadingRoom.layout.toJson());
    expect((await dollars.load()).balance, 80);
    expect(tester.takeException(), isNull);
  });

}
