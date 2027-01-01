import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/facility_layout.dart';
import 'package:future_lift/town_areas.dart';
import 'package:future_lift/town_area_navigator.dart';
import 'package:future_lift/town.dart';
import 'support/town_random.dart';

void main() {
  test('clinic CMS positions and size match its source artwork', () {
    final doctor = facilityPlacement('hospital', TownResident.cat.id);
    final nurse = facilityPlacement('hospital', TownResident.c024_nurse.id);
    expect(facilityPlacements('hospital').map((p) => p.residentId),
        [TownResident.cat.id, TownResident.c024_nurse.id,
         TownResident.c007_hitsuji.id, TownResident.c043_senior_cat.id,
         TownResident.c055_traveler.id, TownResident.c030_pig_nurse.id]);
    expect(doctor.size, 125);
    expect(nurse.size, doctor.size);
    expect(doctor.x + doctor.size, lessThan(nurse.x));
    final reception = facilityPlacement('hospital', TownResident.c030_pig_nurse.id);
    expect(reception.x, greaterThan(550));
    expect(reception.y, inInclusiveRange(700, 850));
    for (final resident in [TownResident.c007_hitsuji,
        TownResident.c043_senior_cat, TownResident.c055_traveler]) {
      final patient = facilityPlacement('hospital', resident.id);
      expect(patient.x, greaterThan(100));
      expect(patient.x + patient.size, lessThanOrEqualTo(380));
      expect(patient.y, greaterThan(700));
      expect(patient.y + patient.size, lessThan(1160));
    }
    for (final staff in facilityPlacements('hospital')) {
      expect(staff.x, greaterThanOrEqualTo(0));
      expect(staff.y, greaterThanOrEqualTo(0));
      expect(staff.x + staff.size, lessThanOrEqualTo(
          TownArea.hospital.sourceWidth!));
      expect(staff.y + staff.size, lessThanOrEqualTo(
          TownArea.hospital.sourceHeight!));
    }
  });

  test('hospital requires the teacher regardless of points', () {
    expect(TownArea.hospital.isUnlocked(100000), isFalse);
    expect(TownArea.hospital.isUnlocked(0, owned: [TownResident.cat]), isTrue);
    expect(unlockedTownAreas(0, owned: [TownResident.cat]),
        [TownArea.plaza, TownArea.hospital]);
    expect(areaResidents([TownResident.cat], TownArea.hospital,
        lifetimePoints: 0, visit: TownVisit()),
        [TownResident.cat, TownResident.c030_pig_nurse]);
    expect(areaResidents([], TownArea.hospital,
        lifetimePoints: 300, visit: TownVisit()), isEmpty);
  });


  test('doctor opens the clinic; the nurse joins only when owned', () {
    const doctor = TownResident.cat;
    const nurse = TownResident.c024_nurse;
    expect(TownArea.hospital.isUnlocked(300, owned: [nurse]), isFalse);
    expect(TownArea.hospital.isUnlocked(0, owned: [doctor]), isTrue);

    final beforeOpening = TownVisit(
        random: ScriptedTownRandom([0]));
    expect(areaResidents([nurse], TownArea.hospital,
        lifetimePoints: 0, visit: beforeOpening), isEmpty);
    expect(areaResidents([nurse], TownArea.plaza,
        lifetimePoints: 0, visit: beforeOpening), [nurse]);

    final open = TownVisit(random: ScriptedTownRandom([]));
    expect(areaResidents([doctor], TownArea.hospital,
        lifetimePoints: 0, visit: open), [doctor, TownResident.c030_pig_nurse]);
    expect(areaResidents([doctor, nurse], TownArea.hospital,
        lifetimePoints: 0, visit: open),
        [doctor, nurse, TownResident.c030_pig_nurse]);
    for (final area in [TownArea.plaza, TownArea.park,
        TownArea.shopping, TownArea.village]) {
      expect(areaResidents([doctor, nurse], area,
          lifetimePoints: 300, visit: open), isEmpty);
    }
  });

  test('owned patients visit the clinic once it opens, without duplication', () {
    const patients = [TownResident.c007_hitsuji, TownResident.c043_senior_cat,
        TownResident.c055_traveler];
    final visit = TownVisit(random: ScriptedTownRandom([0, 0, 0, 0]));
    expect(areaResidents(patients, TownArea.plaza,
        lifetimePoints: 0, visit: visit), patients);
    expect(areaResidents(patients, TownArea.hospital,
        lifetimePoints: 0, visit: visit), isEmpty);
    final owned = [TownResident.cat, ...patients, TownResident.shiba];
    expect(areaResidents(owned, TownArea.hospital,
        lifetimePoints: 0, visit: visit),
        [TownResident.cat, ...patients, TownResident.c030_pig_nurse]);
    expect(areaResidents(owned, TownArea.plaza,
        lifetimePoints: 0, visit: visit), [TownResident.shiba]);
    expect(areaResidents([TownResident.cat, patients.first], TownArea.hospital,
        lifetimePoints: 0, visit: visit),
        [TownResident.cat, patients.first, TownResident.c030_pig_nurse]);
  });

  test('new nurse is available without gacha and never duplicated', () {
    const nurse = TownResident.c030_pig_nurse;
    expect(TownResident.gachaPool, contains(nurse));
    for (final owned in [
      [TownResident.cat], [TownResident.cat, nurse],
    ]) {
      final visit = TownVisit(random: ScriptedTownRandom([]));
      expect(areaResidents(owned, TownArea.hospital,
          lifetimePoints: 0, visit: visit).where((r) => r == nurse), [nurse]);
      expect(areaResidents(owned, TownArea.plaza,
          lifetimePoints: 0, visit: visit), isEmpty);
    }
    expect(areaResidents([nurse], TownArea.hospital,
        lifetimePoints: 0, visit: TownVisit()), isEmpty);
  });

  testWidgets('clinic staff stand in separate rooms and can be tapped',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tapped = <TownResident>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: TownScene(
          area: TownArea.hospital,
          residents: const [TownResident.cat, TownResident.c024_nurse],
          lifetimePoints: 0,
          visit: TownVisit(random: ScriptedTownRandom([])),
          fillViewport: true,
          onResident: (resident) async => tapped.add(resident),
        ),
      ),
    )));
    final doctor = find.byKey(const ValueKey('resident-0'));
    final nurse = find.byKey(const ValueKey('resident-1'));
    expect(doctor, findsOneWidget);
    expect(nurse, findsOneWidget);
    expect(tester.widget<Image>(
        find.byKey(const ValueKey('resident-sprite-0'))).width,
        closeTo(facilityPlacement('hospital', TownResident.cat.id).size * 1.10, .01));
    expect(tester.widget<Image>(
        find.byKey(const ValueKey('resident-sprite-1'))).width,
        closeTo(facilityPlacement('hospital', TownResident.c024_nurse.id).size * 1.10, .01));
    expect(tester.getRect(doctor).center.dx,
        lessThan(tester.getRect(nurse).center.dx));
    expect(tester.getRect(doctor).bottom,
        lessThan(tester.view.physicalSize.height / 2));
    expect(tester.getRect(nurse).bottom,
        lessThan(tester.view.physicalSize.height / 2));

    await tester.tap(doctor);
    await tester.pump();
    await tester.tap(nurse);
    await tester.pump();
    expect(tapped, [TownResident.cat, TownResident.c024_nurse]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('clinic residents step in place without moving their anchors',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const residents = [
      TownResident.cat, TownResident.c024_nurse, TownResident.c007_hitsuji,
      TownResident.c043_senior_cat, TownResident.c055_traveler,
    ];
    final cast = [...residents, TownResident.c030_pig_nurse];
    Widget scene({required bool reduced}) => MaterialApp(
      home: Scaffold(body: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: TownScene(
          area: TownArea.hospital,
          residents: residents,
          lifetimePoints: 0,
          visit: TownVisit(random: ScriptedTownRandom([])),
          fillViewport: true,
        ),
      )),
    );
    Finder sprite(int index) =>
        find.byKey(ValueKey('resident-sprite-$index'));
    String asset(int index) =>
        (tester.widget<Image>(sprite(index)).image as AssetImage).assetName;

    await tester.pumpWidget(scene(reduced: false));
    final anchors = [
      for (var i = 0; i < cast.length; i++) tester.getRect(sprite(i)),
    ];
    for (var i = 0; i < cast.length; i++) {
      expect(asset(i), cast[i].walkAsset(WalkDirection.front, i % 4));
    }
    await tester.pump(const Duration(milliseconds: 450));
    for (var i = 0; i < cast.length; i++) {
      expect(asset(i), cast[i].walkAsset(WalkDirection.front, (i + 1) % 4));
      expect(tester.getRect(sprite(i)), anchors[i]);
    }
    await tester.pumpWidget(scene(reduced: true));
    for (var i = 0; i < cast.length; i++) {
      expect(asset(i), cast[i].idleAsset);
      expect(tester.getRect(sprite(i)), anchors[i]);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('clinic uses its exit instead of area arrows or swipes',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var area = TownArea.hospital;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: StatefulBuilder(builder: (context, setState) {
        return TownAreaNavigator(area: area,
          onAreaChanged: (next) => setState(() => area = next),
          lifetimePoints: 180, residents: const [TownResident.cat]);
      }),
    )));
    final exit = find.byKey(const ValueKey('town-facility-exit'));
    expect(exit, findsOneWidget);
    expect(find.byKey(const ValueKey('town-area-navigation-row')), findsNothing);
    final viewport = tester.getRect(find.byType(TownAreaNavigator));
    expect(tester.getCenter(exit).dx, closeTo(viewport.center.dx, .01));
    expect(tester.getCenter(exit).dy, greaterThan(viewport.top + viewport.height * .7));
    await tester.drag(find.byType(TownAreaNavigator), const Offset(170, 0));
    await tester.pump();
    expect(area, TownArea.hospital);
    await tester.tap(exit);
    await tester.pump();
    expect(area, TownArea.shopping);
    expect(exit, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('newly acquired teacher opens the hospital guide before shopping unlocks', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var area = TownArea.plaza;
    var owned = <TownResident>[];
    late StateSetter change;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: StatefulBuilder(builder: (context, setState) {
        change = setState;
        return TownAreaNavigator(area: area,
          onAreaChanged: (next) => setState(() => area = next),
          lifetimePoints: 0, residents: owned);
      }),
    )));
    expect(find.byKey(const ValueKey('town-area-next')), findsNothing);
    expect(find.byKey(const ValueKey('town-shop-guide')), findsNothing);
    change(() => owned = [TownResident.cat]);
    await tester.pump();
    expect(find.byKey(const ValueKey('town-area-next')), findsNothing);
    await tester.drag(find.byType(TownAreaNavigator), const Offset(-170, 0));
    await tester.pump();
    expect(area, TownArea.plaza);
    await tester.tap(find.byKey(const ValueKey('town-shop-guide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guide-bakery')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('guide-hospital')));
    await tester.pumpAndSettle();
    expect(area, TownArea.hospital);
    expect(find.byKey(const ValueKey('town-area-navigation-row')), findsNothing);
    final background = tester.widget<Image>(find.byKey(const ValueKey('town-background')));
    expect((background.image as AssetImage).assetName,
        'assets/kotohogu/hospital_background.png');
    await tester.tap(find.byKey(const ValueKey('town-facility-exit')));
    await tester.pump();
    expect(area, TownArea.plaza);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
