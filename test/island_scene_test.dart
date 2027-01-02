import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/island_scene.dart';

void main() {
  test('island unlocks depend on earned points at exact boundaries', () {
    expect(isIslandUnlocked(479), isFalse);
    expect(isIslandUnlocked(480), isTrue);
    for (final area in IslandArea.values) {
      expect(area.isUnlocked(area.unlockAt - 1), isFalse);
      expect(area.isUnlocked(area.unlockAt), isTrue);
    }
  });

  Finder key(String name) => find.byKey(ValueKey(name));

  testWidgets('island artwork starts behind the header on tall screens',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
      home: IslandScene(lifetimePoints: 540),
    ));
    final harbor = key('island-background-island_harbor_background.png');
    expect(tester.getTopLeft(harbor).dy, closeTo(0, 0.01));
    await tester.tap(key('island-header-back'));
    await tester.pump();
    expect(tester.getTopLeft(key('island-map')).dy, closeTo(0, 0.01));
  });

  testWidgets('harbor opens the map and locked spots explain the threshold',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: IslandScene(lifetimePoints: 540),
    ));
    expect(key('island-background-island_harbor_background.png'), findsOneWidget);
    await tester.tap(key('island-header-back'));
    await tester.pump();
    await tester.tap(key('island-area-hill'));
    await tester.pump();
    expect(find.textContaining('あと120ことほぎ'), findsOneWidget);
    expect(key('island-map'), findsOneWidget);
  });

  testWidgets('header exits directly to map from every area and interior',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: IslandScene(lifetimePoints: 780),
    ));
    await tester.tap(find.text('島のマップをひらく'));
    await tester.pump();
    for (final area in IslandArea.values) {
      await tester.tap(key('island-area-${area.name}'));
      await tester.pump();
      expect(key('island-map'), findsNothing);
      expect(find.text('コトホグ島・${area.label}'), findsOneWidget);
      if (area == IslandArea.house || area == IslandArea.stars) {
        await tester.tap(key('island-interior-toggle'));
        await tester.pump();
        expect(find.byTooltip('そとにでる'), findsOneWidget);
        expect(key('island-interior-toggle'), findsNothing);
      }
      await tester.tap(key('island-header-back'));
      await tester.pump();
      expect(key('island-map'), findsOneWidget);
    }
  });

  testWidgets('system back goes to map before leaving island', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const IslandScene(lifetimePoints: 780),
          ),
        ),
        child: const Text('島へ'),
      )),
    ));
    await tester.tap(find.text('島へ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key('island-map'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('島へ'), findsOneWidget);
  });
}
