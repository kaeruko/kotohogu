import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/marche.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/town.dart';
import 'package:future_lift/town_areas.dart';
import 'package:future_lift/timed_events.dart';

import 'support/town_random.dart';

Progress tonkoProgress({bool owned = true, int points = 300}) => Progress(
  day: '2026-10-17',
  lastCompletedDay: '2026-10-16',
  points: points,
  residents: ResidentCollection(
    baselinePoints: 0,
    counts: {
      '001_shiba': 1,
      '002_usagi': 1,
      if (owned) '041_pig_middle': 1,
    },
  ),
  completed: {},
);

void main() {
  test('opening the stall requires owning Tonko and her saved dialogue', () {
    final owned = tonkoProgress();
    final unowned = tonkoProgress(owned: false);
    expect(isMarcheOpen(owned), isFalse);
    expect(isMarcheOpen(owned.markDialogueSeen('041_pig_middle_032')), isFalse);
    expect(isMarcheOpen(unowned.markDialogueSeen(tonkoMarcheOpeningDialogueId)),
        isFalse);
    final open = owned.markDialogueSeen(tonkoMarcheOpeningDialogueId);
    expect(isMarcheOpen(open), isTrue);
    expect(isMarcheOpen(Progress.decode(open.encode(), expectedVersion: 5)),
        isTrue);
    expect(isMarcheOpen(open.onDay(DateTime(2026, 10, 18))), isTrue);
  });

  test('marche story persists across days, then rotates daily remarks', () {
    final catalog = DialogueCatalog.fromJson(
        File('assets/dialogues/dialogues.json').readAsStringSync());
    var progress = tonkoProgress().markDialogueSeen(
        tonkoMarcheOpeningDialogueId);
    expect(isMarcheStoryComplete(progress), isFalse);
    for (final id in tonkoMarcheStoryDialogueIds) {
      final line = selectMarcheDialogue(
        catalog: catalog, progress: progress,
        now: DateTime.utc(2026, 10, 17));
      expect(line.id, id);
      expect(line.once, id != tonkoMarcheGreetingDialogueId);
      progress = progress.markDialogueSeen(line.id);
      // Save/reload mid-story and roll over into a new calendar day.
      progress = Progress.decode(progress.encode(), expectedVersion: 5)
          .onDay(DateTime(2026, 10, 18));
    }
    expect(isMarcheStoryComplete(progress), isTrue);
    for (var i = 0; i < tonkoMarcheDailyDialogueIds.length * 2; i++) {
      final line = selectMarcheDialogue(
        catalog: catalog, progress: progress,
        now: DateTime.utc(2026, 10, 20), dailyRotation: i);
      expect(line.id, tonkoMarcheDailyDialogueIds[
          i % tonkoMarcheDailyDialogueIds.length]);
      expect(line.once, isFalse);
      progress = progress.markDialogueSeen(line.id);
    }
    expect(isMarcheStoryComplete(
        Progress.decode(progress.encode(), expectedVersion: 5)), isTrue);
    expect(() => selectMarcheDialogue(
        catalog: catalog, progress: progress,
        now: DateTime.utc(2026, 10, 20), dailyRotation: -1),
        throwsRangeError);
    expect(() => selectMarcheDialogue(
        catalog: catalog, progress: tonkoProgress(),
        now: DateTime.utc(2026, 10, 20)),
        throwsStateError);
  });

  test('supermarket and market chapters unlock at lifetime kotohogi milestones', () {
    final catalog = DialogueCatalog.fromJson(
        File('assets/dialogues/dialogues.json').readAsStringSync());
    final milestones = [
      ('041_pig_middle_050', 400, 'スーパーでは週3日'),
      ('041_pig_middle_051', 550, 'お給料が苗になっちゃった'),
      ('041_pig_middle_052', 700, '売上と手元に残るお金'),
      ('041_pig_middle_053', 850, '月に2回しか'),
      ('041_pig_middle_054', 1000, 'すぐにパートを辞めるのは難しい'),
    ];
    final read = <String>{
      tonkoMarcheOpeningDialogueId,
      ...tonkoMarcheStoryDialogueIds,
    };
    Progress withPoints(int points) {
      var current = tonkoProgress(points: points);
      for (final id in read) {
        current = current.markDialogueSeen(id);
      }
      return current;
    }
    DialogueEntry chat(int points, {int rotation = 0}) =>
        selectMarcheDialogue(catalog: catalog,
          progress: withPoints(points),
          now: DateTime.utc(2026, 10, 27), dailyRotation: rotation);
    expect(chat(300).id, tonkoMarcheDailyDialogueIds.first);
    for (final (id, min, snippet) in milestones) {
      // The next chapter waits for cumulative earned points. Ordinary
      // dialogue is available while the next threshold is not met.
      expect(chat(min - 10, rotation: 1).id,
          tonkoMarcheDailyDialogueIds[1], reason: id);
      final line = chat(min);
      expect(line.id, id);
      expect(line.text, contains(snippet));
      expect(line.once, isTrue);
      expect(line.priority, -1000);
      expect(line.conditions.any((c) =>
          c.fields['type'] == 'kotohogi' && c.fields['min'] == min), isTrue);
      read.add(id);
      expect(chat(min).id, tonkoMarcheDailyDialogueIds.first,
          reason: 'A story must not replay after being read');
    }
    expect(chat(1200).id, tonkoMarcheDailyDialogueIds.first);

    // Even with every milestone already reached, new stories are revealed
    // in author order, one story per shop visit, and survive restarts.
    var backlog = tonkoProgress(points: 1500);
    for (final id in [tonkoMarcheOpeningDialogueId,
                      ...tonkoMarcheStoryDialogueIds]) {
      backlog = backlog.markDialogueSeen(id);
    }
    for (final (id, _, _) in milestones) {
      expect(selectMarcheDialogue(catalog: catalog,
          progress: backlog, now: DateTime.utc(2026, 10, 27)).id, id);
      backlog = Progress.decode(
          backlog.markDialogueSeen(id).encode(), expectedVersion: 5)
          .onDay(DateTime(2026, 10, 28));
    }
    expect(selectMarcheDialogue(catalog: catalog,
        progress: backlog, now: DateTime.utc(2026, 10, 28)).id,
        tonkoMarcheDailyDialogueIds.first);
  });

  test('marche exclusive conversation IDs stay out of normal rotation', () {
    final catalog = DialogueCatalog.fromJson(
        File('assets/dialogues/dialogues.json').readAsStringSync());
    var progress = tonkoProgress().markDialogueSeen(
        tonkoMarcheOpeningDialogueId);
    for (final id in tonkoMarcheStoryDialogueIds) {
      progress = progress.markDialogueSeen(id);
    }
    final exclusive = {
      ...tonkoMarcheStoryDialogueIds,
      ...tonkoMarcheDailyDialogueIds,
      ...tonkoMarcheMilestoneDialogueIds,
    };
    for (var rotation = 0; rotation < 30; rotation++) {
      expect(catalog.select(
        resident: tonkoMarcheOwner,
        progress: progress,
        now: DateTime.utc(2026, 10, 17),
      ).id, isNot(isIn(exclusive)));
    }
  });

  test('shopkeeper moves to plaza without ever being duplicated', () {
    const owner = TownResident.c041_pig_middle;
    const residents = [TownResident.shiba, owner, TownResident.rabbit];
    final visit = TownVisit(random: ScriptedTownRandom([0, 3, 1]));
    expect(areaResidents(residents, TownArea.village,
        lifetimePoints: 300, visit: visit), [owner]);
    expect(areaResidents(residents, TownArea.plaza,
        lifetimePoints: 300, visit: visit), [TownResident.shiba]);

    expect(areaResidents(residents, TownArea.plaza,
        lifetimePoints: 300, visit: visit, marcheOpen: true),
        [TownResident.shiba, owner]);
    expect(areaResidents(residents, TownArea.village,
        lifetimePoints: 300, visit: visit, marcheOpen: true), isEmpty);
    final all = [
      for (final area in TownArea.values)
        ...areaResidents(residents, area,
            lifetimePoints: 300, visit: visit, marcheOpen: true),
    ];
    expect(all.length, residents.length);
    expect(all.toSet().length, residents.length);

    // Debug-only cast residents stay in their assigned neighborhood.
    expect(areaResidents(residents, TownArea.plaza,
        lifetimePoints: 300, visit: visit, marcheOpen: true,
        debugOverride: [owner]), isEmpty);
    expect(areaResidents(residents, TownArea.village,
        lifetimePoints: 300, visit: visit, marcheOpen: true,
        debugOverride: [owner]), [owner]);

    // Before any other area opens, every outing destination is the plaza.
    expect(areaResidents(residents, TownArea.plaza,
        lifetimePoints: 0,
        visit: TownVisit(random: ScriptedTownRandom([0, 0, 0]))), contains(owner));
  });

  test('the checked-in story progresses into the opening in six chats', () {
    final catalog = DialogueCatalog.fromJson(
        File('assets/dialogues/dialogues.json').readAsStringSync());
    // The initial hello appears before the six-step market story.
    var progress = tonkoProgress().markDialogueSeen('041_pig_middle_046');
    final milestones = [
      '041_pig_middle_011', '041_pig_middle_012',
      '041_pig_middle_021', '041_pig_middle_022',
      '041_pig_middle_032',
      tonkoMarcheOpeningDialogueId,
    ];
    for (final id in milestones) {
      final entry = catalog.select(
        resident: tonkoMarcheOwner,
        progress: progress,
        now: DateTime.utc(2026, 10, 17),
      );
      expect(entry.id, id);
      expect(isMarcheOpen(progress), isFalse);
      progress = progress.markDialogueSeen(entry.id);
    }
    expect(isMarcheOpen(progress), isTrue);
    final greeting = catalog.entries.singleWhere(
        (entry) => entry.id == tonkoMarcheGreetingDialogueId);
    expect(greeting.residentId, tonkoMarcheOwner.id);
    expect(greeting.once, isFalse);
    expect(greeting.matches(progress, DateTime.utc(2026, 10, 17), {}),
        isTrue);
    for (var rotation = 0; rotation < 30; rotation++) {
      expect(catalog.select(
        resident: tonkoMarcheOwner,
        progress: progress,
        now: DateTime.utc(2026, 10, 17),
      ).id, isNot(tonkoMarcheGreetingDialogueId));
    }
  });

  testWidgets('stall is shown only in the opened plaza and can be tapped',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var visits = 0;
    Widget scene(TownArea area, bool open) => MaterialApp(
      home: Scaffold(
        body: TownScene(
          area: area, lifetimePoints: 300,
          residents: const [], fillViewport: true,
          marcheOpen: open,
          onVisitMarche: () { visits++; },
        ),
      ),
    );
    const key = ValueKey('plaza-marche-entrance');
    await tester.pumpWidget(scene(TownArea.plaza, false));
    expect(find.byKey(key), findsNothing);
    await tester.pumpWidget(scene(TownArea.park, true));
    expect(find.byKey(key), findsNothing);
    await tester.pumpWidget(scene(TownArea.plaza, true));
    expect(find.byKey(key), findsOneWidget);
    final rect = tester.getRect(find.byKey(key));
    expect(rect.width, greaterThan(60));
    expect(rect.height, greaterThan(60));
    await tester.tap(find.byKey(key));
    await tester.pump();
    expect(visits, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Tonko tends her stall and responds with the market greeting',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var marketGreetings = 0;
    var ordinaryConversations = 0;
    final visit = TownVisit(random: ScriptedTownRandom([3]));
    Widget town(TownArea area, bool open, {
      List<TownResident>? preview,
    }) => MaterialApp(
      home: Scaffold(
        body: TownScene(
          area: area,
          lifetimePoints: 300,
          visit: visit,
          residents: const [TownResident.c041_pig_middle],
          debugTownResidents: preview,
          fillViewport: true,
          marcheOpen: open,
          onVisitMarche: () { marketGreetings++; },
          onResident: (resident) async { ordinaryConversations++; },
        ),
      ),
    );
    const staff = ValueKey('marche-shopkeeper');
    const stall = ValueKey('plaza-marche-entrance');

    await tester.pumpWidget(town(TownArea.plaza, false));
    expect(find.byKey(staff), findsNothing);
    await tester.pumpWidget(town(TownArea.village, false));
    expect(find.byKey(staff), findsNothing);
    expect(find.byKey(const ValueKey('resident-0')), findsOneWidget);
    await tester.pumpWidget(town(TownArea.village, true));
    expect(find.byKey(staff), findsNothing);
    expect(find.byKey(const ValueKey('resident-0')), findsNothing);

    await tester.pumpWidget(town(TownArea.plaza, true));
    expect(find.byKey(staff), findsOneWidget);
    expect(find.byKey(const ValueKey('marche-shopkeeper-sprite')),
        findsOneWidget);
    expect(find.byKey(stall), findsOneWidget);
    expect(find.byKey(const ValueKey('resident-0')), findsNothing);

    final actorRect = tester.getRect(find.byKey(staff));
    final stallRect = tester.getRect(find.byKey(stall));
    expect(actorRect.center.dx, lessThan(stallRect.center.dx),
        reason: 'The shopkeeper stands by the left side of the stall');
    expect(actorRect.bottom, greaterThan(stallRect.top));
    expect(actorRect.top, lessThan(stallRect.bottom));
    expect(plazaMarcheStaffRoute.stay, isTrue);

    await tester.tap(find.byKey(staff));
    await tester.pump();
    expect(marketGreetings, 1);
    expect(ordinaryConversations, 0);

    await tester.tap(find.byKey(stall));
    await tester.pump();
    expect(marketGreetings, 2);

    await tester.pumpWidget(town(TownArea.plaza, true,
        preview: const [TownResident.c041_pig_middle]));
    expect(find.byKey(staff), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('exercise sign appears only while Tonko is away',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const owned = [TownResident.c041_pig_middle, TownResident.c042_senior_dog];
    final visit = TownVisit();
    var visits = 0;
    Widget scene(int hour, {bool open = true, bool host = true}) =>
        MaterialApp(
          home: Scaffold(
            body: TownScene(
              area: TownArea.plaza, lifetimePoints: 300,
              residents: owned, visit: visit, fillViewport: true,
              marcheOpen: open,
              timedEvents: TownTimedEvents(
                now: DateTime(2026, 10, 23, hour),
                owned: host ? owned : [owned.first],
              ),
              onVisitMarche: () { visits++; },
            ),
          ),
        );
    const sign = ValueKey('marche-exercise-sign');
    const stall = ValueKey('plaza-marche-entrance');
    const staff = ValueKey('marche-shopkeeper');
    await tester.pumpWidget(scene(6, open: false));
    expect(find.byKey(sign), findsNothing);
    await tester.pumpWidget(scene(6, host: false));
    expect(find.byKey(sign), findsNothing);
    expect(find.byKey(staff), findsOneWidget);
    await tester.pumpWidget(scene(6));
    expect(find.byKey(sign), findsOneWidget);
    expect(find.text('あさのたいそうにいってきます。\n9じにもどります♡'),
        findsOneWidget);
    expect(find.byKey(staff), findsNothing);
    await tester.tap(find.byKey(stall));
    await tester.pump();
    expect(visits, 0);
    await tester.pumpWidget(scene(9));
    expect(find.byKey(sign), findsNothing);
    expect(find.byKey(staff), findsOneWidget);
    await tester.tap(find.byKey(stall));
    await tester.pump();
    expect(visits, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('the transparent market image fits the plaza source canvas', () {
    final bytes = File('assets/kotohogu/marche.png').readAsBytesSync();
    expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = bytes.buffer.asByteData();
    expect(header.getUint32(16), 540);
    expect(header.getUint32(20), 474);
    expect(bytes[25], 6);
    expect(plazaMarcheRect.right, lessThan(768));
    expect(plazaMarcheRect.bottom, lessThan(1376));
  });
}
