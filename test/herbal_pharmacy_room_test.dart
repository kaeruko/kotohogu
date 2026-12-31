import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/facility_layout.dart';
import 'package:future_lift/herbal_pharmacy_room.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
  test('both hosts have separate positions and Megapome is collectible', () {
    expect(herbalPharmacyResidents(),
        [TownResident.c007_hitsuji, TownResident.c059_megapome]);
    expect(TownResident.gachaPool, contains(TownResident.c059_megapome));
    expect(TownResident.c059_megapome.walkInTown, isFalse);
    final placements = facilityPlacements('herbal_pharmacy');
    for (final p in placements) {
      expect(p.x, greaterThanOrEqualTo(0));
      expect(p.y, greaterThanOrEqualTo(0));
      expect(p.x + p.size, lessThanOrEqualTo(941));
      expect(p.y + p.size, lessThanOrEqualTo(1671));
    }
    expect(placements.first.x + placements.first.size,
        lessThan(placements.last.x));
  });

  testWidgets('both hosts render and can be tapped', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tapped = <TownResident>[];
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: HerbalPharmacyRoom(
          onResident: (resident) async => tapped.add(resident),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('herbal-pharmacy-background')),
        findsOneWidget);
    for (final resident in herbalPharmacyResidents()) {
      final sprite = find.byKey(
          ValueKey('herbal-pharmacy-resident-${resident.id}'));
      expect(sprite, findsOneWidget);
      await tester.tap(sprite);
      await tester.pump();
    }
    expect(tapped, herbalPharmacyResidents());
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
