import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/debug_menu_screen.dart';
import 'package:future_lift/google_drive_content_source.dart';
import 'package:future_lift/oyasumi_config.g.dart';
import 'package:future_lift/remote_furniture.dart';
import 'package:future_lift/timed_events.dart';
import 'package:future_lift/local_content_preview.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/game_home.dart';
import 'package:future_lift/main.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/story_data.dart';
import 'package:future_lift/town_area_navigator.dart';
import 'package:future_lift/town_areas.dart';

import 'progress_test.dart' show MemoryStore;

// The debug list contains large cards, whose descendants can be built even
// when they are outside the viewport. Bring the exact control into view.
Future<void> _tapOwnershipControl(WidgetTester tester, Finder control) async {
  final scrollable = find.descendant(
    of: find.byKey(const ValueKey('debug-menu-scroll')),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(control, 160, scrollable: scrollable);
  await Scrollable.ensureVisible(tester.element(control), alignment: .25);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
  await tester.pumpAndSettle();
}

void main() {
  test('debug override selects unowned residents without mutating ownership', () {
    final owned = [TownResident.shiba, TownResident.rabbit];
    expect(visibleTownResidents(owned), owned);
    final special = [TownResident.c027_daydreamer, TownResident.c026_farmer];
    expect(visibleTownResidents(owned, debugOverride: special), special);
    expect(visibleTownResidents(owned, debugOverride: []), isEmpty);
    expect(owned, [TownResident.shiba, TownResident.rabbit]);

    expect(
      () => visibleTownResidents(
        owned,
        debugOverride: [TownResident.shiba, TownResident.shiba],
      ),
      throwsArgumentError,
    );
    expect(
      visibleTownResidents(owned, debugOverride: TownResident.values.toList()),
      TownResident.values.toList(),
    );
    expect(
      visibleTownResidents(TownResident.values).length,
      TownResident.values.where(
          (resident) => resident.walkInTown &&
              resident.homeAreaId != 'salon').length,
    );
  });

  test('debug ownership preserves wallet, draw history and normal event rules', () async {
    final now = DateTime(2026, 10, 23, 7);
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    const gonsuke = TownResident.c042_senior_dog;
    const tonko = TownResident.c041_pig_middle;
    const salon = TownResident.c035_beaty;
    final before = controller.progress!;
    final wallet = before.residents.availableKotohogi(before.points);
    for (final resident in [gonsuke, tonko, salon]) {
      expect(await controller.setResidentOwnedForDebug(resident.id, true), isTrue);
    }
    final owned = controller.progress!.residents.owned;
    expect(isSalonUnlocked(owned), isTrue);
    final events = TownTimedEvents(now: now, owned: owned);
    expect(events.route(TownArea.park, tonko), isNotNull);
    expect(events.stepsInPlace(TownArea.park, tonko), isTrue);
    expect(controller.progress!.residents.availableKotohogi(before.points), wallet);
    final draws = controller.progress!.residents.draws;
    expect(await controller.setResidentOwnedForDebug(tonko.id, false), isTrue);
    expect(controller.progress!.residents.draws, draws);
    expect(controller.progress!.residents.availableKotohogi(before.points), wallet);
    expect(Progress.decode(store.raw!).residents.owned, isNot(contains(tonko)));
    expect(Progress.decode(store.raw!).residents.debugRemovedDraws, 1);
    expect(await controller.setResidentOwnedForDebug(tonko.id, true), isTrue);
    expect(Progress.decode(store.raw!).residents.owned, contains(tonko));
    expect(controller.progress!.residents.availableKotohogi(before.points), wallet);
    await expectLater(controller.setResidentOwnedForDebug('001_shiba', false),
        throwsArgumentError);
    expect(controller.progress!.points, before.points);
    expect(controller.progress!.seenDialogues, before.seenDialogues);
    controller.dispose();
  });

  test('ownership changes commit only after a successful save', () async {
    final store = MemoryStore();
    final controller = ProgressController(store,
        clock: () => DateTime(2026, 10, 23, 7));
    await controller.initialize();
    final original = controller.progress!;
    final error = StateError('write failed');
    store.saveError = error;
    expect(await controller.setResidentOwnedForDebug('041_pig_middle', true),
        isFalse);
    expect(controller.progress, same(original));
    expect(controller.failure!.error, same(error));
    controller.dispose();
  });

  testWidgets('debug ownership editor saves real ownership and normal dialogue history',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final catalog = DialogueCatalog.fromJson(jsonEncode({
      'version': 1,
      'dialogues': [
        for (final resident in TownResident.values)
          {'id': 'fallback_${resident.id}', 'residentId': resident.id,
           'text': 'こんにちは！', 'priority': 0, 'once': false,
           'logic': 'all', 'conditions': []},
        {'id': 'aunt_first', 'residentId': '051_dog_aunt',
         'text': 'はじめまして！', 'priority': 0, 'once': true,
         'firstGreeting': true, 'logic': 'all', 'conditions': []},
      ],
    }));
    final store = MemoryStore();
    final controller = ProgressController(store,
        clock: () => DateTime(2026, 10, 23, 12));
    await tester.pumpWidget(FutureLiftApp(controller: controller,
        dialogueCatalog: catalog, enableTutorial: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final editor = find.byKey(const ValueKey('debug-town-enable'));
    await _tapOwnershipControl(tester, editor);
    final aunt = find.byKey(const ValueKey('debug-town-resident-051_dog_aunt'));
    await _tapOwnershipControl(tester, aunt);
    expect(Progress.decode(store.raw!).residents.owned,
        contains(TownResident.c051_dog_aunt));
    await tester.tap(find.byKey(const ValueKey('footer-home')));
    await tester.pumpAndSettle();
    expect(tester.widget<GameHome>(find.byType(GameHome)).debugTownResidents, isNull);
    await tester.tap(find.byKey(const ValueKey('home-resident-sprite-051_dog_aunt')));
    await tester.pumpAndSettle();
    expect(find.text('はじめまして！'), findsOneWidget);
    await tester.tap(find.text('また話そう'));
    await tester.pumpAndSettle();
    expect(Progress.decode(store.raw!).seenDialogues, contains('aunt_first'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('salon debug mode is session only and keeps saves untouched',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final catalog = DialogueCatalog.fromJson(jsonEncode({
      'version': 1,
      'dialogues': [
        for (final resident in TownResident.values)
          {
            'id': 'debug_salon_${resident.id}',
            'residentId': resident.id,
            'text': 'こんにちは、${resident.label}です。',
            'priority': 0,
            'once': false,
            'logic': 'all',
            'conditions': [],
          },
      ],
    }));
    final controller = ProgressController(
      store, clock: () => DateTime(2026, 10, 16, 12));
    Future<void> start(ProgressController active) async {
      await tester.pumpWidget(FutureLiftApp(
        controller: active,
        dialogueCatalog: catalog,
        enableTutorial: false,
      ));
      await tester.pumpAndSettle();
    }

    await start(controller);
    final originalRaw = store.raw;
    final originalWrites = store.writes;
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final forceOpen = find.byKey(const ValueKey('debug-salon-mode-forceOpen'));
    await tester.scrollUntilVisible(forceOpen, 170);
    await tester.pumpAndSettle();
    await tester.tap(forceOpen);
    await tester.pumpAndSettle();
    expect(tester.widget<DebugMenuScreen>(find.byType(DebugMenuScreen))
        .salonUnlockMode, SalonUnlockDebugMode.forceOpen);
    expect(find.text('テスト中の状態：開放'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('town-area-next')));
      await tester.pumpAndSettle();
    }
    expect(tester.widget<TownAreaNavigator>(find.byType(TownAreaNavigator))
        .area, TownArea.village);
    await tester.tap(find.byKey(const ValueKey('village-salon-entrance')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('salon-resident-035_beaty')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('salon-fox-resident')),
        findsNothing);
    expect(find.byKey(const ValueKey('salon-resident-038_lion_lady')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('salon-resident-035_beaty')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('こんにちは、おしゃれさんです。'), findsOneWidget);
    await tester.tap(find.text('また話そう'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.progress!.seenDialogues, isEmpty);
    expect(controller.progress!.residents.owned,
        [TownResident.shiba, TownResident.rabbit]);
    expect(store.raw, originalRaw);
    expect(store.writes, originalWrites);

    await tester.tap(find.byKey(const ValueKey('salon-return-village')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final forceClosed = find.byKey(
        const ValueKey('debug-salon-mode-forceClosed'));
    await tester.scrollUntilVisible(forceClosed, 170);
    await tester.pumpAndSettle();
    await tester.tap(forceClosed);
    await tester.pumpAndSettle();
    expect(find.text('テスト中の状態：未開放'), findsOneWidget);

    // Switching facility preview off returns from the locked village.
    final resetMode = find.byKey(const ValueKey('debug-salon-mode-normal'));
    await tester.scrollUntilVisible(resetMode, 170);
    await tester.pumpAndSettle();
    await tester.tap(resetMode);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(tester.widget<TownAreaNavigator>(find.byType(TownAreaNavigator))
        .area, TownArea.plaza);
    expect(find.byKey(const ValueKey('town-area-next')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();

    // A fresh app session uses normal mode without any stored override.
    await tester.pumpWidget(const SizedBox());
    await start(ProgressController(
      store, clock: () => DateTime(2026, 10, 16, 12)));
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    expect(tester.widget<DebugMenuScreen>(find.byType(DebugMenuScreen))
        .salonUnlockMode, SalonUnlockDebugMode.normal);
    expect(store.raw, originalRaw);
    expect(store.writes, originalWrites);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });


  testWidgets('remote-only residents can be granted real ownership', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final progress = ProgressController(
      store, clock: () => DateTime(2026, 10, 18, 12),
    );
    final bundled = DialogueCatalog.fromJson(jsonEncode({
      'version': 1,
      'dialogues': [
        for (final resident in TownResident.values)
          {
            'id': 'fallback_remote_gate_${resident.id}',
            'residentId': resident.id,
            'text': 'こんにちは！',
            'priority': 0,
            'once': false,
            'logic': 'all',
            'conditions': [],
          }
      ],
    }));
    final remote = RemoteContentCatalog.fromJson(jsonEncode({
      'version': 1,
      'characters': [
        {
          'key': 'c038_owl',
          'id': '038_owl',
          'label': 'ふくろう',
          'artFolder': '038_owl',
          'homeAreaId': 'plaza',
          'nextDialogueNumber': 2,
          'walkInTown': true,
          'inGacha': true,
          'profile': '',
        },
      ],
      'dialogues': [
        {
          'id': '038_owl_001',
          'residentId': '038_owl',
          'text': 'こんにちは',
          'priority': 0,
          'once': false,
          'logic': 'all',
          'conditions': [],
        },
      ],
    }));
    await tester.pumpWidget(FutureLiftApp(
      controller: progress,
      dialogueCatalog: bundled,
      enableTutorial: false,
      remoteContentLoader: () async => HostedTownContent(
        baseUri: localServerUri('http://10.0.2.2:8765'),
        catalog: remote,
        clubConfig: oyasumiConfig,
        timedEvents: HostedTimedEvents({'version': 1, 'events': []},
            DialogueCatalog.fromEventRows([])),
        story: bundledStory,
        furniture: RemoteFurnitureCatalog.empty(
            localServerUri('http://10.0.2.2:8765')),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(tester.widget<TownAreaNavigator>(
        find.byType(TownAreaNavigator)).remoteVisitors, isEmpty);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final editor = find.byKey(const ValueKey('debug-town-enable'));
    await _tapOwnershipControl(tester, editor);
    final owl = find.byKey(const ValueKey('debug-town-resident-038_owl'));
    await _tapOwnershipControl(tester, owl);
    expect(Progress.decode(store.raw!).residents.remotelyOwnedIds, ['038_owl']);
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(tester.widget<TownAreaNavigator>(
        find.byType(TownAreaNavigator)).remoteVisitors.map((r) => r.id), ['038_owl']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

}
