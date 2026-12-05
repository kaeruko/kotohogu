import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/night_cafe_room.dart';
import 'package:future_lift/oyasumi_club.dart';
import 'package:future_lift/town_area_navigator.dart';
import 'package:future_lift/town_areas.dart';

void main() {
  test('night cafe uses the bundled background', () {
    expect(File(NightCafeRoom.backgroundAsset).existsSync(), isTrue);
  });

  testWidgets('night cafe opens only in the unlocked shopping street at night',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var now = DateTime(2026, 12, 5, 17, 59);
    Widget app({int points = 180, TownArea area = TownArea.shopping}) =>
        MaterialApp(home: Scaffold(body: TownAreaNavigator(
          area: area,
          onAreaChanged: (_) {},
          lifetimePoints: points,
          residents: const [],
          clock: () => now,
          oyasumi: OyasumiScene(
            saved: const OyasumiProgress(),
            owned: const [],
            now: now,
          ),
        )));
    final entry = find.byKey(const ValueKey('shopping-night-cafe-entrance'));

    await tester.pumpWidget(app());
    expect(entry, findsNothing);
    now = DateTime(2026, 12, 5, 18);
    await tester.pumpWidget(app(points: 179));
    expect(entry, findsNothing);
    await tester.pumpWidget(app(area: TownArea.park));
    expect(entry, findsNothing);
    await tester.pumpWidget(app());
    expect(entry, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(NightCafeRoom), findsOneWidget);
    expect(find.byKey(const ValueKey('night-cafe-background')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('night-cafe-return-shopping')));
    await tester.pumpAndSettle();
    expect(find.byType(NightCafeRoom), findsNothing);
    expect(entry, findsOneWidget);

    now = DateTime(2026, 12, 6, 5, 59);
    await tester.pumpWidget(app());
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(NightCafeRoom), findsOneWidget);
    now = DateTime(2026, 12, 6, 6);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.byType(NightCafeRoom), findsNothing);
    await tester.pumpWidget(app());
    expect(entry, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
