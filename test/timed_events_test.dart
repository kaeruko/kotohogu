import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/town.dart';
import 'package:future_lift/timed_events.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/town_areas.dart';

void main() {
  final gonsuke = TownResident.c042_senior_dog;
  final shiba = TownResident.shiba;
  final pome = TownResident.c052_pome;
  final tonko = TownResident.c041_pig_middle;

  test('morning exercises: Gonsuke hosts owned friends only', () {
    final unowned = TownTimedEvents(
        now: DateTime(2026, 10, 23, 6), owned: [shiba, pome]);
    expect(unowned.eventFor(TownArea.park), isNotNull);
    expect(unowned.takesOver(TownArea.park), true);
    expect(unowned.residents(TownArea.park, [shiba, pome]), isEmpty);
    expect(unowned.route(TownArea.park, shiba), isNull);
    expect(unowned.stepsInPlace(TownArea.park, shiba), false);

    for (final (owned, expected) in [
      ([gonsuke], [gonsuke]),
      ([gonsuke, shiba], [gonsuke, shiba]),
      ([gonsuke, pome], [gonsuke, pome]),
      ([gonsuke, shiba, pome], [gonsuke, shiba, pome]),
      ([gonsuke, tonko], [gonsuke, tonko]),
      ([gonsuke, shiba, pome, tonko], [gonsuke, shiba, pome, tonko]),
    ]) {
      final morning = TownTimedEvents(
          now: DateTime(2026, 10, 23, 7), owned: owned);
      expect(morning.residents(TownArea.park, [shiba, pome]), expected);
      expect(morning.residents(TownArea.plaza, owned), isEmpty);
      for (final resident in expected) {
        final route = morning.route(TownArea.park, resident)!;
        expect(route.stay, true);
        expect(morning.stepsInPlace(TownArea.park, resident), true);
      }
    }
    final all = TownTimedEvents(now: DateTime(2026, 10, 23, 8, 59),
        owned: [gonsuke, shiba, pome, tonko]);
    expect(all.route(TownArea.park, gonsuke)!.x, .51);
    expect(all.route(TownArea.park, gonsuke)!.y, .73);
    expect(all.route(TownArea.park, shiba)!.x, .38);
    expect(all.route(TownArea.park, shiba)!.y, .73);
    expect(all.route(TownArea.park, pome)!.x, .64);
    expect(all.route(TownArea.park, pome)!.y, .73);
    expect(all.route(TownArea.park, tonko)!.x, .25);
    expect(all.route(TownArea.park, tonko)!.y, .73);
    expect(all.residents(TownArea.plaza, [tonko]), isEmpty);
    expect(unowned.route(TownArea.park, tonko), isNull);
    final withoutHost = TownTimedEvents(
        now: DateTime(2026, 10, 23, 7), owned: [tonko]);
    expect(withoutHost.residents(TownArea.park, [tonko]), isEmpty);
    expect(withoutHost.residents(TownArea.plaza, [tonko]), [tonko]);

    for (final date in [
      DateTime(2026, 10, 23, 5, 59),
      DateTime(2026, 10, 23, 9),
    ]) {
      final daytime = TownTimedEvents(now: date,
          owned: [gonsuke, shiba, pome, tonko]);
      expect(daytime.residents(TownArea.plaza, [tonko]), [tonko]);
      expect(daytime.route(TownArea.park, tonko), isNull);
      expect(daytime.eventFor(TownArea.park), isNull);
      expect(daytime.residents(TownArea.park, [shiba]), [shiba]);
      expect(daytime.stepsInPlace(TownArea.park, shiba), false);
    }
  });

  testWidgets('morning participants step in place, reduced motion stays still',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final morning = TownTimedEvents(now: DateTime(2026, 10, 23, 7),
        owned: [gonsuke, shiba, pome]);

    Widget scene({bool reduced = false}) => MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: SizedBox(width: 360, child: TownScene(
            area: TownArea.park, lifetimePoints: 90,
            residents: [gonsuke, shiba, pome], timedEvents: morning,
          )),
        ),
      ),
    );
    await tester.pumpWidget(scene());
    final initial = <Rect>[];
    for (var i = 0; i < 3; i++) {
      final finder = find.byKey(ValueKey('resident-sprite-$i'));
      expect(finder, findsOneWidget);
      initial.add(tester.getRect(finder));
      final image = tester.widget<Image>(finder).image as AssetImage;
      expect(image.assetName, contains('/walk_front_'));
    }
    await tester.pump(const Duration(milliseconds: 450));
    for (var i = 0; i < 3; i++) {
      final finder = find.byKey(ValueKey('resident-sprite-$i'));
      expect(tester.getRect(finder), initial[i]);
      final image = tester.widget<Image>(finder).image as AssetImage;
      expect(image.assetName, contains('/walk_front_'));
    }

    await tester.pumpWidget(scene(reduced: true));
    for (var i = 0; i < 3; i++) {
      final image = tester.widget<Image>(
          find.byKey(ValueKey('resident-sprite-$i'))).image as AssetImage;
      expect(image.assetName, [gonsuke, shiba, pome][i].idleAsset);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Kamo uses exercise poses only during a configured exercise',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const kamo = TownResident.c057_kamo;
    final config = {
      'version': 1,
      'events': [{
        'id': 'morning_exercises', 'label': '朝の体操', 'areaId': 'park',
        'schedule': {'start': '06:00', 'end': '09:00', 'weekdays': []},
        'mode': 'replace', 'requiresOwned': true,
        'residents': [
          {'residentId': kamo.id, 'x': .48, 'y': .66,
            'stay': true, 'stepInPlace': true},
        ],
        'dialogueRules': {
          kamo.id: [
            {'id': 'test_kamo_exercise', 'withResidents': <String>[],
              'withoutResidents': <String>[]},
          ],
        },
      }],
    };
    final event = TownTimedEvents(now: DateTime(2026, 10, 23, 7),
        owned: [kamo], config: config);
    Widget scene(bool reduced) => MaterialApp(
      home: Scaffold(body: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: SizedBox(width: 360, child: TownScene(
          area: TownArea.park, lifetimePoints: 90,
          residents: [kamo], timedEvents: event,
        )),
      )),
    );
    String asset() => (tester.widget<Image>(find.byKey(
      const ValueKey('resident-sprite-0'))).image as AssetImage).assetName;
    await tester.pumpWidget(scene(false));
    expect(asset(), contains('057_kamo_taisou/walk_front_'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(asset(), contains('057_kamo_taisou/walk_front_'));
    await tester.pumpWidget(scene(true));
    expect(asset(), 'assets/characters/057_kamo_taisou/idle_front_01.webp');
    expect(kamo.idleAsset, 'assets/characters/057_kamo/idle_front_01.webp');
    expect(kamo.walkAsset(WalkDirection.front, 0),
        'assets/characters/057_kamo/walk_front_01.webp');
    expect(kamo.clapAssets.every((path) => path.startsWith('assets/characters/057_kamo/')), isTrue);
    expect(() => kamo.exerciseFrontAsset(4), throwsRangeError);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('only active, owned morning participants have exclusive exercise dialogue', () {
    final everyone = TownTimedEvents(
      now: DateTime(2026, 10, 23, 7),
      owned: [gonsuke, shiba, pome, tonko],
    );
    for (final (resident, expected) in [
      (gonsuke, ['042_senior_dog_025', '042_senior_dog_026']),
      (shiba, ['001_shiba_009', '001_shiba_008', '001_shiba_010']),
      (pome, ['052_pome_033', '052_pome_004', '052_pome_034']),
      (tonko, ['041_pig_middle_055', '041_pig_middle_056', '041_pig_middle_057']),
    ]) {
      expect(everyone.exclusiveDialogueIds(TownArea.park, resident), expected);
      expect(everyone.exclusiveDialogueIds(TownArea.plaza, resident), isNull);
    }
    expect(everyone.exclusiveDialogueIds(TownArea.park, TownResident.rabbit),
        isNull);

    final withoutHost = TownTimedEvents(
      now: DateTime(2026, 10, 23, 7), owned: [shiba, pome]);
    expect(withoutHost.exclusiveDialogueIds(TownArea.park, shiba), isNull);
    expect(withoutHost.exclusiveDialogueIds(TownArea.park, pome), isNull);
    final withoutPome = TownTimedEvents(
      now: DateTime(2026, 10, 23, 7), owned: [gonsuke, shiba]);
    expect(withoutPome.exclusiveDialogueIds(TownArea.park, pome), isNull);
    expect(withoutPome.exclusiveDialogueIds(TownArea.park, tonko), isNull);
    expect(withoutPome.exclusiveDialogueIds(TownArea.park, shiba),
        ['001_shiba_007', '001_shiba_008']);
    final withoutTonko = TownTimedEvents(
      now: DateTime(2026, 10, 23, 7), owned: [gonsuke, shiba, pome]);
    expect(withoutTonko.exclusiveDialogueIds(TownArea.park, shiba),
        ['001_shiba_007', '001_shiba_008']);
    expect(withoutTonko.exclusiveDialogueIds(TownArea.park, pome),
        ['052_pome_003', '052_pome_004']);

    for (final missing in [shiba, pome]) {
      final partial = TownTimedEvents(now: DateTime(2026, 10, 23, 7),
          owned: [gonsuke, tonko, if (missing != shiba) shiba,
            if (missing != pome) pome]);
      expect(partial.exclusiveDialogueIds(TownArea.park, tonko),
          ['041_pig_middle_055', '041_pig_middle_056']);
      final present = missing == shiba ? pome : shiba;
      expect(partial.exclusiveDialogueIds(TownArea.park, present),
          hasLength(2));
      expect(partial.exclusiveDialogueIds(TownArea.park, missing), isNull);
    }

    for (final hour in [5, 9, 15]) {
      final normal = TownTimedEvents(
        now: DateTime(2026, 10, 23, hour),
        owned: [gonsuke, shiba, pome],
      );
      for (final resident in [gonsuke, shiba, pome]) {
        expect(normal.exclusiveDialogueIds(TownArea.park, resident), isNull);
      }
    }
    final disabled = TownTimedEvents(
      now: DateTime(2026, 10, 23, 7),
      owned: [gonsuke, shiba, pome], enabled: false,
    );
    expect(disabled.exclusiveDialogueIds(TownArea.park, gonsuke), isNull);
  });

  test('a new exercise participant without dedicated lines fails fast', () {
    expect(() => TownTimedEvents(
      now: DateTime(2026, 10, 23, 7),
      owned: [gonsuke, TownResident.rabbit],
      config: {
        'version': 1,
        'events': [{
          'id': 'morning_exercises', 'label': '朝の体操',
          'areaId': 'park',
          'schedule': {'start': '06:00', 'end': '09:00', 'weekdays': []},
          'mode': 'replace', 'requiresOwned': false,
          'hostResidentId': gonsuke.id,
          'residents': [
            {'residentId': gonsuke.id, 'x': .48, 'y': .66, 'stay': true},
            {'residentId': TownResident.rabbit.id,
             'x': .34, 'y': .66, 'stay': true},
          ],
        }],
      },
    ), throwsFormatException);
  });

  test('overnight start-day weekdays and boundaries', () {
    final w = EventTimeWindow(startMinute: 1080, endMinute: 300, weekdays: [5]);
    expect(w.includes(DateTime(2026, 10, 23, 18)), true);
    expect(w.includes(DateTime(2026, 10, 24, 4, 59)), true);
    expect(w.includes(DateTime(2026, 10, 24, 5)), false);
    expect(w.includes(DateTime(2026, 10, 24, 18)), false);
    expect(w.occurrenceDay(DateTime(2026, 10, 24, 4)).day, 23);
    expect(() => EventTimeWindow(startMinute: 0, endMinute: 0, weekdays: []),
        throwsFormatException);
  });
  test('rejects invalid host and stepping configuration', () {
    Map<String, dynamic> event() => {
      'id': 'test', 'label': 'test', 'areaId': 'park',
      'schedule': {'start': '06:00', 'end': '09:00', 'weekdays': []},
      'mode': 'replace', 'requiresOwned': false,
      'hostResidentId': gonsuke.id,
      'residents': [
        {'residentId': shiba.id, 'x': .4, 'y': .6, 'stay': true,
          'stepInPlace': true},
      ],
    };
    expect(() => TownTimedEvents(now: DateTime(2026, 10, 23, 7),
        owned: [shiba], config: {'version': 1, 'events': [event()]}),
        throwsFormatException);
    final bad = event();
    bad.remove('hostResidentId');
    (bad['residents'] as List).first['stay'] = false;
    expect(() => TownTimedEvents(now: DateTime(2026, 10, 23, 7),
        owned: [shiba], config: {'version': 1, 'events': [bad]}),
        throwsFormatException);
  });

  test('add, exclude, debug bypass, conflicting events', () {
    Map<String, dynamic> event(String id, String mode) => {
      'id': id, 'label': id, 'areaId': 'park',
      'schedule': {'start': '06:00', 'end': '09:00', 'weekdays': []},
      'mode': mode, 'requiresOwned': false,
      'residents': [
        {'residentId': gonsuke.id, 'x': .4, 'y': .6, 'stay': true}
      ],
    };
    TownTimedEvents fixture(String mode, {bool enabled = true,
        bool ownsGonsuke = true}) =>
        TownTimedEvents(now: DateTime(2026, 10, 23, 7),
            owned: [if (ownsGonsuke) gonsuke, TownResident.shiba],
            enabled: enabled, config: {'version': 1,
              'events': [event('first', mode)]});
    expect(fixture('add').residents(TownArea.park, [TownResident.shiba]),
        [TownResident.shiba, gonsuke]);
    expect(fixture('add', ownsGonsuke: false).residents(
        TownArea.park, [TownResident.shiba]), [TownResident.shiba]);
    expect(fixture('exclude').residents(TownArea.park,
        [TownResident.shiba, gonsuke]), [TownResident.shiba]);
    expect(fixture('replace', enabled: false).residents(
        TownArea.park, [TownResident.shiba]), [TownResident.shiba]);
    expect(fixture('replace', ownsGonsuke: false).residents(
        TownArea.park, [TownResident.shiba]), isEmpty);
    final conflict = TownTimedEvents(now: DateTime(2026, 10, 23, 7),
        owned: [], config: {'version': 1,
        'events': [event('one', 'replace'), event('two', 'add')]});
    expect(() => conflict.eventFor(TownArea.park), throwsStateError);
    expect(() => fixture('replace').residents(
        TownArea.park, [], scriptedEventActive: true), throwsStateError);
  });
  test('after-work pair appears only 17:00-18:00 when both are owned', () {
    final nailist = TownResident.c050_nailist;
    final sloth = TownResident.c027_daydreamer;
    final together = TownTimedEvents(
        now: DateTime(2026, 11, 8, 17, 30), owned: [nailist, sloth]);
    expect(together.nailistOyasumiAfterWork, true);
    expect(together.takesOver(TownArea.park), false);
    expect(together.residents(TownArea.park, [shiba, sloth]),
        [shiba, sloth, nailist]);
    expect(together.route(TownArea.park, nailist)!.x, .37);
    expect(together.route(TownArea.park, sloth)!.x, .60);
    expect(together.residents(TownArea.shopping, [nailist, shiba]),
        [shiba]);
    for (final time in [DateTime(2026, 11, 8, 16, 59),
                        DateTime(2026, 11, 8, 18)]) {
      final outside = TownTimedEvents(now: time, owned: [nailist, sloth]);
      expect(outside.nailistOyasumiAfterWork, false);
      expect(outside.residents(TownArea.park, [sloth]), [sloth]);
    }
    final missing = TownTimedEvents(
        now: DateTime(2026, 11, 8, 17, 30), owned: [sloth]);
    expect(missing.nailistOyasumiAfterWork, false);
    expect(missing.residents(TownArea.park, [sloth]), [sloth]);
    final disabled = TownTimedEvents(
        now: DateTime(2026, 11, 8, 17, 30),
        owned: [nailist, sloth], enabled: false);
    expect(disabled.nailistOyasumiAfterWork, false);
  });

}
