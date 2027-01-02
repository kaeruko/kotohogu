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

  testWidgets('locked destinations are disabled and house can be entered',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: IslandScene(lifetimePoints: 540),
    ));
    expect(find.byKey(const ValueKey(
        'island-background-island_harbor_background.png')), findsOneWidget);
    final hill = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey('island-area-hill')));
    expect(hill.onSelected, isNull);
    await tester.tap(find.byKey(const ValueKey('island-area-house')));
    await tester.pump();
    expect(find.byKey(const ValueKey(
        'island-background-island_house_background.png')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('island-interior-toggle')));
    await tester.pump();
    expect(find.byKey(const ValueKey(
        'island-background-island_house_interior.png')), findsOneWidget);
  });
}
