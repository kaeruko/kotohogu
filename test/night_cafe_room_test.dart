import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/night_cafe_room.dart';
import 'package:future_lift/oyasumi_club.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/timed_events.dart';
import 'package:future_lift/town_area_navigator.dart';
import 'package:future_lift/town_areas.dart';

void main() {
  test('night cafe uses the bundled background', () {
    expect(File(NightCafeRoom.backgroundAsset).existsSync(), isTrue);
  });

  test('cafe regulars are gated by street, time and ownership', () {
    const owned = [TownResident.c020_yagi, TownResident.c050_nailist,
      TownResident.c043_senior_cat, TownResident.c056_kakapo];
    final evening = DateTime(2026, 12, 5, 20);
    final breakTime = DateTime(2026, 12, 5, 22);
    expect(nightCafeResidents(owned, 179, nightAt: evening), isEmpty);
    expect(nightCafeResidents(owned, 180), isEmpty);
    expect(nightCafeResidents([], 180, nightAt: evening),
        [TownResident.c017_barista, TownResident.c008_professor]);
    expect(nightCafeResidents(owned, 180, nightAt: evening),
        isNot(contains(TownResident.c056_kakapo)));
    expect(nightCafeResidents(owned, 180, nightAt: breakTime).length, 6);
    final visit = TownVisit(familyOutingOverride: false);
    for (final area in TownArea.values) {
      expect(areaResidents(owned, area, lifetimePoints: 390, visit: visit,
          night: true, nightAt: breakTime), isEmpty);
    }
  });

  test('Pochakun visits at 22:00 only when owned and leaves the library', () {
    const owned = [TownResident.c054_tanuki, TownResident.c056_kakapo];
    final breakTime = DateTime(2026, 12, 5, 22);
    final late = DateTime(2026, 12, 5, 23);
    expect(nightCafeResidents(owned, 180, nightAt: breakTime),
        containsAll(owned));
    expect(nightCafeResidents([], 180, nightAt: breakTime),
        isNot(contains(TownResident.c054_tanuki)));
    expect(nightCafeResidents(owned, 180, nightAt: late),
        isNot(contains(TownResident.c054_tanuki)));
    expect(areaResidents(owned, TownArea.library, lifetimePoints: 390,
        visit: TownVisit(familyOutingOverride: false), night: true,
        nightAt: breakTime), isNot(contains(TownResident.c054_tanuki)));
  });

  testWidgets('cafe sprites can be tapped and Kakapo visits at 22:00', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var now = DateTime(2026, 12, 5, 21, 59);
    final spoken = <TownResident>[];
    await tester.pumpWidget(MaterialApp(home: NightCafeRoom(
      schedule: EventTimeWindow.fromHours(18, 6), clock: () => now,
      ownedResidents: const [TownResident.c020_yagi, TownResident.c050_nailist,
        TownResident.c043_senior_cat, TownResident.c056_kakapo,
        TownResident.c054_tanuki],
      onResident: (resident) async { spoken.add(resident); },
    )));
    final staff = find.byKey(const ValueKey('night-cafe-resident-017_barista'));
    final kakapo = find.byKey(const ValueKey('night-cafe-resident-056_kakapo'));
    expect(staff, findsOneWidget);
    expect(kakapo, findsNothing);
    Finder food(String id) => find.byKey(ValueKey('night-cafe-food-$id'));
    void expectFood(String id, String name) {
      final image = tester.widget<Image>(food(id));
      expect((image.image as AssetImage).assetName,
          'assets/kotohogu/parts/$name.png');
    }
    expectFood('008_professor', 'coffee');
    expectFood('020_yagi', 'spaghetti');
    expectFood('050_nailist', 'fruit_jelly');
    expectFood('043_senior_cat', 'pudding');
    expect(food('017_barista'), findsNothing);
    expect(food('056_kakapo'), findsNothing);
    expect(food('054_tanuki'), findsNothing);
    final pocha = find.byKey(const ValueKey('night-cafe-resident-054_tanuki'));
    expect(pocha, findsNothing);
    await tester.tap(staff);
    await tester.pump();
    expect(spoken, [TownResident.c017_barista]);
    now = DateTime(2026, 12, 5, 22);
    await tester.pump(const Duration(seconds: 30));
    expect(kakapo, findsOneWidget);
    expect(pocha, findsOneWidget);
    expectFood('056_kakapo', 'zai_curry');
    expectFood('054_tanuki', 'spaghetti');
    await tester.tap(pocha);
    await tester.pump();
    expect(spoken, [TownResident.c017_barista, TownResident.c054_tanuki]);
    now = DateTime(2026, 12, 5, 23);
    await tester.pump(const Duration(seconds: 30));
    expect(food('056_kakapo'), findsNothing);
    expect(food('054_tanuki'), findsNothing);
    expectFood('050_nailist', 'fruit_jelly');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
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
