import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/daiku_shop.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/dojo_puzzle.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/room_inventory.dart';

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

  testWidgets('buying furniture spends kotohodollar, not kotohogi', (tester) async {
    final (controller, dollars) = await openShop(tester);
    expect(_kotohogi(controller), 0);
    expect(find.text('80 ことほドル'), findsOneWidget);
    expect(find.text('ことほぎ'), findsNothing);
    expect(find.byWidgetPredicate(_isKotohodollarIcon), findsWidgets);

    await tapTrade(tester, 'shop-buy-teddy', '買う');

    expect(controller.progress!.roomInventory.owned('teddy'), 1);
    expect((await dollars.load()).balance, 50);
    expect(find.text('50 ことほドル'), findsOneWidget);
    expect(find.text('まいど！ おうちに飾ってみてくれよな。'), findsOneWidget);
    expect(_kotohogi(controller), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selling furniture returns half the buy price in kotohodollar', (tester) async {
    final (controller, dollars) = await openShop(
      tester,
      seed: (controller) async {
        expect(await controller.buyFurniture('teddy'), isTrue);
      },
    );
    expect(controller.progress!.roomInventory.owned('teddy'), 1);
    expect(find.text('80 ことほドル'), findsOneWidget);

    await tester.tap(find.text('売る'));
    await tester.pumpAndSettle();
    await tapTrade(tester, 'shop-sell-teddy', '売る');

    expect(controller.progress!.roomInventory.owned('teddy'), 0);
    expect((await dollars.load()).balance, 95);
    expect(find.text('95 ことほドル'), findsOneWidget);
    expect(find.text('また必要になったら来てくれよな。'), findsOneWidget);
    expect(_kotohogi(controller), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buy button stays disabled when kotohodollar is short', (tester) async {
    final (controller, dollars) = await openShop(tester, fundLevel: DojoLevel.entry);
    expect((await dollars.load()).balance, 5);
    expect(find.text('5 ことほドル'), findsOneWidget);
    final button = find.byKey(const ValueKey('shop-buy-teddy'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(controller.progress!.roomInventory.owned('teddy'), 0);
    expect(tester.takeException(), isNull);
  });
}
