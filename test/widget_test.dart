import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/celebration.dart';
import 'package:future_lift/clap_characters.dart';
import 'package:future_lift/main.dart';
import 'package:future_lift/game_footer.dart';
import 'package:future_lift/room_layout.dart';
import 'package:future_lift/gacha_hud.dart';
import 'package:future_lift/home_skin.dart';
import 'package:future_lift/missions_screen.dart';
import 'package:future_lift/history_screen.dart';
import 'package:future_lift/kotohogisu_tutorial.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/residents.dart';
import 'package:future_lift/town.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'progress_test.dart' show MemoryStore;

void main() {
  test('all confetti particles fall completely past the screen by the end', () {
    // Use the same deterministic random stream and particle timing as the painter.
    final random = math.Random(31);
    const height = 900.0;
    for (var i = 0; i < 110; i++) {
      random.nextDouble(); // start X
      final delay = random.nextDouble() * .38;
      final exponent = .7 + random.nextDouble() * .65;
      random.nextDouble(); // horizontal drift

      expect(confettiFallFraction(0, delay, exponent), 0);
      expect(confettiFallY(0, delay, exponent, height), -30);
      var previous = -30.0;
      for (var step = 1; step <= 100; step++) {
        final y = confettiFallY(step / 100, delay, exponent, height);
        expect(
          y,
          greaterThanOrEqualTo(previous),
          reason: 'Particle $i at $step%',
        );
        previous = y;
      }
      expect(confettiFallFraction(.99, delay, exponent), lessThan(1));
      expect(confettiFallFraction(1, delay, exponent), 1);
      // The painter culls particles beyond height + 35.
      expect(
        confettiFallY(1, delay, exponent, height),
        greaterThan(height + 35),
        reason: 'Particle $i stayed visible',
      );
    }
  });

  testWidgets('researched cost illustration accompanies applause', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.reset());

    await tester.pumpWidget(
      const MaterialApp(
        home: Celebration(
          missionTitle: '筋力を使った',
          total: 10,
          residents: [],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      find.text('🎊 あなたの一歩に、ありがとう！ 🎊').hitTestable(),
      findsOneWidget,
    );
    expect(find.text('みんなの未来にも、うれしい一歩です！'), findsOneWidget);
    expect(
      find.text(
        '健康づくりや人とのつながりは、将来の医療・介護費を抑えることにもつながります。',
      ),
      findsOneWidget,
    );
    // Celebration uses the same full-screen wallpaper as the missions list.
    final celebrationBackground = tester.widget<Image>(
      find.byKey(const ValueKey('celebration-background')),
    );
    expect(
      (celebrationBackground.image as AssetImage).assetName,
      MissionsScreen.backgroundAsset,
    );
    expect(celebrationBackground.fit, BoxFit.cover);
    expect(find.byKey(const ValueKey('close-celebration')), findsOneWidget);
    expect(
      find.text('参考試算：研究集団の医療・介護費の差 年間約81,000円'),
      findsOneWidget,
    );
    expect(find.textContaining('研究2件の集団間費用差'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('up to eight sprites clap in sequence and respect reduced motion', (
    tester,
  ) async {
    Future<void> show(double phase, {bool reduced = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ClapCharacters(phase: phase, reduced: reduced),
            ),
          ),
        ),
      );
    }

    int frame() => tester
        .widget<IndexedStack>(find.byKey(const ValueKey('clap-001_shiba')))
        .index!;

    await show(0);
    expect(find.byType(IndexedStack), findsNWidgets(applauseResidentLimit));
    expect(frame(), 0);
    await show(.25);
    expect(frame(), 1);
    await show(.5);
    expect(frame(), 0);
    await show(.75);
    expect(frame(), 1);
    await show(0, reduced: true);
    expect(
      tester
          .widgetList<IndexedStack>(find.byType(IndexedStack))
          .every((sprite) => sprite.index == 1),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  Future<ProgressController> launch(
    WidgetTester tester,
    MemoryStore store, {
    bool showTutorial = false,
    DateTime Function()? clock,
  }) async {
    final controller = ProgressController(
      store,
      clock: clock ?? () => DateTime(2026, 10, 9, 12),
    );
    final catalog = await tester.runAsync(DialogueCatalog.load);
    if (catalog == null) throw StateError('Dialogue asset did not load');
    await tester.pumpWidget(FutureLiftApp(
      controller: controller,
      dialogueCatalog: catalog,
      enableTutorial: showTutorial,
    ));
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('home room edits persist and menu opens the same room', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saved = Progress.empty(DateTime(2026, 10, 9))
        .markDialogueSeen(Progress.roomUnlockEventId)
        .markDialogueSeen('room_discovered');
    final store = MemoryStore()..raw = saved.encode();
    final controller = await launch(tester, store);
    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    // The home screen no longer has a My Room button; the menu is the way in.
    expect(find.byKey(const ValueKey('open-room')), findsNothing);
    await tap('footer-menu');
    await tap('menu-room');
    await tap('edit-room');
    await tap('choose-rock_house');
    await tap('category-floor');
    await tap('choose-stone_path');
    await tap('set-floor-base');
    await tap('category-bed');
    await tap('choose-log_bed');
    final bed = find.byKey(const ValueKey('room-bed'));
    await tester.drag(bed, const Offset(60, 0));
    await tester.pumpAndSettle();
    await tap('category-light');
    await tap('choose-none');
    await tap('save-room');
    final room = (await store.load())!.room;
    expect(room[RoomSlot.house].item, 'rock_house');
    expect(room[RoomSlot.floor].item, 'stone_path');
    expect(room[RoomSlot.bed].item, 'log_bed');
    expect(room[RoomSlot.bed].x, greaterThan(RoomSlot.bed.x));
    expect(room[RoomSlot.light].item, isNull);
    expect(controller.progress!.room.toJson(), room.toJson());
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('footer-menu');
    await tap('menu-room');
    expect(find.bySemanticsLabel('岩の家'), findsOneWidget);
    expect(find.byKey(const ValueKey('room-light')), findsNothing);
    await tap('edit-room');
    await tap('choose-tree_house');
    await tester.tap(find.byTooltip('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('岩の家'), findsOneWidget);
    expect((await store.load())!.room.toJson(), room.toJson());
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('first room entry announces the furniture shop once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saved = Progress.empty(DateTime(2026, 10, 9))
        .markDialogueSeen(Progress.roomUnlockEventId)
        .markDialogueSeen('room_discovered');
    final store = MemoryStore()..raw = saved.encode();
    final controller = await launch(tester, store);
    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('footer-menu');
    await tap('menu-room');
    expect(find.text('だいくさんのお店がオープンしました！'), findsOneWidget);
    expect(find.text('……おれの店が開いた。家具が要るときは、声をかけな。'),
        findsOneWidget);
    await tester.tap(find.text('わかった'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-room')), findsOneWidget);
    expect(controller.progress!.seenDialogues.contains('daiku_shop_opened'),
        isTrue);
    expect((await store.load())!.seenDialogues.contains('daiku_shop_opened'),
        isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('footer-menu');
    await tap('menu-room');
    expect(find.text('だいくさんのお店がオープンしました！'), findsNothing);
    expect(find.byKey(const ValueKey('edit-room')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('furniture shop entrance shows without owning the bear', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The shop reads the kotohodollar wallet from SharedPreferences;
    // give it the in-memory platform like the other shop tests do.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final saved = Progress(
      day: '2026-10-09',
      lastCompletedDay: '2026-10-09',
      points: 180,
      completed: {},
      seenDialogues: {Progress.roomUnlockEventId, 'room_discovered'},
    );
    final store = MemoryStore()..raw = saved.encode();
    await launch(tester, store);
    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('footer-town');
    // The area buttons sit inside the town scene: tap them directly,
    // without ensureVisible, which would scroll the scene and miss.
    Future<void> tapArea(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await tapArea('town-area-next');
    await tapArea('town-area-next');
    expect(find.text('お店と仕事の話が聞こえてくる通り。'), findsOneWidget);
    expect(find.byKey(const ValueKey('shopping-daiku-shop-entrance')),
        findsOneWidget);
    await tapArea('shopping-daiku-shop-entrance');
    expect(find.text('だいくさんの家具屋'), findsOneWidget);
    expect(find.text('0 ことほドル'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home wallpaper follows the town night schedule while open',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var now = DateTime(2026, 10, 9, 17, 59);
    final controller = await launch(tester, MemoryStore(), clock: () => now);

    String background() => (tester.widget<Image>(
      find.byKey(const ValueKey('home-background')),
    ).image as AssetImage).assetName;

    expect(background(), 'assets/kotohogu/town_background.png');
    for (final (time, asset) in [
      (DateTime(2026, 10, 9, 18), 'town_background_night.png'),
      (DateTime(2026, 10, 9, 23, 59), 'town_background_night.png'),
      (DateTime(2026, 10, 10, 5, 59), 'town_background_night.png'),
      (DateTime(2026, 10, 10, 6), 'town_background.png'),
    ]) {
      now = time;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(background(), 'assets/kotohogu/$asset');
      expect(find.byKey(const ValueKey('open-town-scenery')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('menu can edit and persist the name across home and town', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-change-name')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('menu-change-name')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('player-name-input')), '');
    await tester.tap(find.byKey(const ValueKey('save-player-name')));
    await tester.pumpAndSettle();
    expect(find.text('名前を入力してください'), findsOneWidget);
    expect(store.writes, 0);

    await tester.enterText(find.byKey(const ValueKey('player-name-input')), 'もふ');
    await tester.tap(find.byKey(const ValueKey('save-player-name')));
    await tester.pumpAndSettle();
    expect(controller.progress!.playerName, 'もふ');
    expect(tester.widget<Text>(find.byKey(const ValueKey('player-display-name'))).data, 'もふ');

    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('player-display-name'))).data, 'もふ');
    await tester.tap(find.byKey(const ValueKey('footer-home')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('player-display-name'))).data, 'もふ');

    await tester.pumpWidget(const SizedBox());
    final restarted = await launch(tester, store);
    expect(restarted.progress!.playerName, 'もふ');
    expect(tester.widget<Text>(find.byKey(const ValueKey('player-display-name'))).data, 'もふ');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('bottom navigation shows new icons with native labels',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await launch(tester, MemoryStore());
    expect(tester.getSize(find.byType(GameFooter)).height, GameFooter.height);
    expect(GameFooter.destinations.map((destination) => destination.label).toList(),
      ['ホーム', 'セルフケア', '相談会', 'まち', 'メニュー'],
    );
    final background = tester.getRect(find.byKey(const ValueKey('footer-background')));
    for (final destination in GameFooter.destinations) {
      final finder = find.byKey(ValueKey('${destination.id}-icon'));
      final icon = tester.widget<Image>(finder);
      expect((icon.image as AssetImage).assetName,
          'assets/ui/footer/icons/${destination.asset}.png');
      expect(tester.widget<Text>(find.byKey(ValueKey('${destination.id}-label'))).data,
          destination.label);
      expect(icon.fit, BoxFit.contain);
      expect(tester.getRect(finder).top, lessThan(background.top));
      expect(tester.getRect(finder).bottom, greaterThan(background.top));
    }
    for (final id in [
      'footer-home', 'footer-missions', 'footer-consultation',
      'footer-town', 'footer-menu',
    ]) {
      expect(find.byKey(ValueKey(id)), findsOneWidget);
    }

    expect(find.image(const AssetImage('assets/ui/footer/footer_bg.webp')), findsOneWidget);
    expect(find.image(const AssetImage('assets/ui/footer/footer_selected.webp')), findsOneWidget);
    expect(find.byKey(const ValueKey('footer-home-glow')), findsOneWidget);
    final raisedIcon = tester.getRect(find.byKey(const ValueKey('footer-missions-icon')));
    await tester.tapAt(Offset(raisedIcon.center.dx, raisedIcon.top + 4));
    await tester.pumpAndSettle();
    expect(tester.widget<GameFooter>(find.byType(GameFooter))
        .selectedIndex, 1);
    expect(find.byType(MissionsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('footer-home-glow')), findsNothing);
    final glow = tester.widget<Image>(find.byKey(const ValueKey('footer-missions-glow')));
    expect(glow.color, const Color(0xFFFFF5A6));
    final homeIcon = tester.widget<Image>(find.byKey(const ValueKey('footer-home-icon')));
    expect((homeIcon.image as AssetImage).assetName, 'assets/ui/footer/icons/home.png');
    await tester.tap(find.byKey(const ValueKey('footer-consultation')));
    await tester.pumpAndSettle();
    expect(tester.widget<GameFooter>(find.byType(GameFooter))
        .selectedIndex, 2);
    expect(find.byKey(const ValueKey('consultation-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('draw-resident')), findsOneWidget);
    expect(find.text('まちの仲間 2人'), findsOneWidget);
    expect(find.textContaining('2/$ownedResidentLimit'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('footer-home')));
    await tester.pumpAndSettle();
    expect(tester.widget<GameFooter>(find.byType(GameFooter))
        .selectedIndex, 0);
    expect(tester.takeException(), isNull);
  });


  testWidgets('missions and history use park, consultation uses village, developer page retains its own',
      (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await launch(tester, MemoryStore());
    final wallpaper = find.byKey(const ValueKey('shared-page-background'));

    String displayedAsset() =>
        (tester.widget<Image>(wallpaper).image as AssetImage).assetName;

    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    expect(find.byType(MissionsScreen), findsOneWidget);
    expect(displayedAsset(), MissionsScreen.backgroundAsset);
    expect(tester.getRect(wallpaper).contains(
        tester.getCenter(find.byType(GachaHud))), isTrue);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-history')));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(displayedAsset(), MissionsScreen.backgroundAsset);
    expect(tester.getRect(wallpaper).contains(
        tester.getCenter(find.byType(GachaHud))), isTrue);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    expect(displayedAsset(), 'assets/kotohogu/town_background.png');
    await tester.tap(find.byKey(const ValueKey('footer-consultation')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('consultation-page')), findsOneWidget);
    expect(displayedAsset(), 'assets/kotohogu/village_background.webp');
    expect(tester.widget<Image>(wallpaper).fit, BoxFit.cover);
    expect(tester.getRect(wallpaper).contains(
        tester.getCenter(find.byType(GachaHud))), isTrue);
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    expect(displayedAsset(), MissionsScreen.backgroundAsset);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('standalone mission preview also uses the park artwork',
      (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MissionsScreen(
          progress: Progress.empty(DateTime(2026, 10, 16)),
          busy: false,
          onComplete: (_) {},
          period: MissionPeriod.daily,
          onPeriodChanged: (_) {},
        ),
      ),
    ));
    final background = tester.widget<Image>(
        find.byKey(const ValueKey('mission-background')));
    expect((background.image as AssetImage).assetName,
        MissionsScreen.backgroundAsset);
    expect(background.fit, BoxFit.cover);
    final title = tester.widget<Container>(
      find.byKey(const ValueKey('mission-label-strength')),
    );
    final artwork = (title.decoration! as BoxDecoration).image!;
    expect(artwork.centerSlice, const Rect.fromLTWH(56, 2, 191, 70));
    expect(artwork.fit, BoxFit.fill);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('standalone history also uses the mission park wallpaper',
      (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HistoryScreen(
          progress: Progress.empty(DateTime(2026, 10, 16)),
          busy: false,
          onClear: () async {},
        ),
      ),
    ));
    final background = tester.widget<Image>(
        find.byKey(const ValueKey('history-background')));
    expect((background.image as AssetImage).assetName,
        MissionsScreen.backgroundAsset);
    expect(background.fit, BoxFit.cover);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('all five main pages share one header size and position',
      (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await launch(tester, MemoryStore());

    expect(find.byType(GachaHud), findsOneWidget);
    expect(find.byType(PlayerNameplate), findsOneWidget);
    expect(find.byType(KotohogiBar), findsOneWidget);
    final initialHeader = tester.getRect(find.byType(GachaHud));
    final initialName = tester.getRect(find.byType(PlayerNameplate));
    final initialBalance = tester.getRect(find.byType(KotohogiBar));
    expect(find.text('ハル'), findsOneWidget);

    for (final tab in [
      'footer-missions', 'footer-consultation', 'footer-town',
      'footer-menu', 'footer-home',
    ]) {
      await tester.tap(find.byKey(ValueKey(tab)));
      await tester.pumpAndSettle();
      expect(find.byType(GachaHud), findsOneWidget, reason: tab);
      expect(find.byType(PlayerNameplate), findsOneWidget, reason: tab);
      expect(find.byType(KotohogiBar), findsOneWidget, reason: tab);
      final header = tester.getRect(find.byType(GachaHud));
      final name = tester.getRect(find.byType(PlayerNameplate));
      final amount = tester.getRect(find.byType(KotohogiBar));
      expect(header.left, closeTo(initialHeader.left, .01), reason: tab);
      expect(header.top, closeTo(initialHeader.top, .01), reason: tab);
      expect(header.width, closeTo(initialHeader.width, .01), reason: tab);
      expect(name, initialName, reason: tab);
      expect(amount, initialBalance, reason: tab);
      expect(find.byKey(const ValueKey('total-points')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('home, missions and town show one spendable balance',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 190 points earned, 60 spent on two draws, 130 available.
    final seed = Progress(
      day: '2026-10-09',
      lastCompletedDay: '2026-10-08',
      points: 190,
      residents: ResidentCollection(
        baselinePoints: 0,
        counts: const {'001_shiba': 2, '002_usagi': 2},
      ),
      completed: const {},
    );
    final store = MemoryStore()..raw = seed.encode();
    final controller = await launch(tester, store);
    final originalSave = store.raw;
    final originalWrites = store.writes;
    expect(controller.progress!.points, 190);
    expect(controller.progress!.residents.availableKotohogi(190), 130);

    void expectBalance() {
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('total-points'))).data,
        '130',
      );
    }

    expectBalance(); // Home
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    expectBalance(); // Mission header
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expectBalance(); // Town
    await tester.tap(find.byKey(const ValueKey('footer-home')));
    await tester.pumpAndSettle();
    expectBalance(); // Return home

    expect(store.raw, originalSave);
    expect(store.writes, originalWrites);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('celebration displays spendable 120, not lifetime 180',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Two past gacha draws spent 60 of the 170 lifetime points.
    final seed = Progress(
      day: '2026-10-09',
      lastCompletedDay: '2026-10-08',
      points: 170,
      residents: ResidentCollection(
        baselinePoints: 0,
        counts: const {'001_shiba': 2, '002_usagi': 2},
      ),
      completed: const {},
    );
    final store = MemoryStore()..raw = seed.encode();
    final controller = await launch(tester, store);
    expect(controller.progress!.residents.availableKotohogi(170), 110);

    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('complete-strength')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(controller.progress!.points, 180);
    expect(controller.progress!.residents.availableKotohogi(180), 120);
    expect(
      find.descendant(
        of: find.byType(Celebration),
        matching: find.text('ことほぎ +10'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('celebration-spendable-balance')),
        findsOneWidget);
    expect(find.text('所持ことほぎ  120'), findsOneWidget);
    expect(find.text('所持ことほぎ  180'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    expect(controller.progress!.residents.availableKotohogi(
        controller.progress!.points), 120);
    expect(Progress.decode(store.raw!).residents.availableKotohogi(180), 120);
    expect(tester.takeException(), isNull);
  });

  testWidgets('town companions speak one at a time', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final defaults = [
      for (final resident in TownResident.values)
        {
          'id': '${resident.id}_fallback',
          'residentId': resident.id,
          'text': 'ふつうのおはなし',
          'priority': 0,
          'once': false,
          'logic': 'all',
          'conditions': [],
        },
    ];
    final catalogue = DialogueCatalog.fromJson(jsonEncode({
      'version': 1,
      'dialogues': [
        ...defaults,
        {
          'id': '001_shiba_001',
          'residentId': '001_shiba',
          'text': '今日は雲を眺めようよ',
          'priority': 20,
          // Make this two-turn fixture a first-time event so the widget test
          // verifies dialogue advance, not the separate random draw behavior.
          'once': true,
          'logic': 'all',
          'conditions': [
            {'type': 'townTogether', 'otherResidentId': '002_usagi'},
          ],
          'reply': {
            'residentId': '002_usagi', 'text': 'あの雲、描いてみたい！',
          },
        },
      ],
    }));
    final controller = ProgressController(
      MemoryStore(), clock: () => DateTime(2026, 10, 15, 12));
    await tester.pumpWidget(FutureLiftApp(
      controller: controller,
      dialogueCatalog: catalogue,
      enableTutorial: false,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('resident-0')));
    await tester.pumpAndSettle();
    final dialogue = find.byType(AlertDialog);
    expect(find.descendant(of: dialogue, matching: find.text('しばいぬ')),
        findsOneWidget);
    expect(find.text('今日は雲を眺めようよ'), findsOneWidget);
    expect(find.text('あの雲、描いてみたい！'), findsNothing);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.text('つぎへ'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: dialogue, matching: find.text(TownResident.rabbit.label)),
        findsOneWidget);
    expect(find.text('今日は雲を眺めようよ'), findsNothing);
    expect(find.text('あの雲、描いてみたい！'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.text('また話そう'));
    await tester.pumpAndSettle();
    expect(dialogue, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('core journey: missions, celebration, +10, town, tip, restart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() => tester.view.reset());
    final store = MemoryStore();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    for (final mission in Mission.forPeriod(MissionPeriod.daily)) {
      await tester.scrollUntilVisible(find.text(mission.title), 200);
      expect(find.text(mission.title), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('complete-strength')),
      -250,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('complete-strength')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      find.text('🎊 あなたの一歩に、ありがとう！ 🎊').hitTestable(),
      findsOneWidget,
    );
    expect(find.text('みんなの未来にも、うれしい一歩です！'), findsOneWidget);
    expect(
      find.text(
        '健康づくりや人とのつながりは、将来の医療・介護費を抑えることにもつながります。',
      ),
      findsOneWidget,
    );
    expect(
      find.text('参考試算：研究集団の医療・介護費の差 年間約81,000円'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('ミッション達成！ あなたの一歩に、ありがとう！'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Celebration),
        matching: find.text('ことほぎ +10'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(Celebration),
        matching: find.byType(ClapCharacters),
      ),
      findsOneWidget,
    );
    expect(controller.progress!.points, 10);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('complete-strength')),
    );
    expect(button.onPressed, isNull);
    expect(find.text('できた！  達成済み'), findsOneWidget);
    final clearBadge = tester.widget<Image>(
      find.byKey(const ValueKey('mission-clear-strength')),
    );
    expect(clearBadge.width, 60);
    expect(clearBadge.height, 60);
    await tester.tap(find.byKey(const ValueKey('footer-home')));
    await tester.pumpAndSettle();
    // On shorter screens, the larger currency/ticket HUD reserves more
    // vertical space. The bottom home action remains reachable by scrolling.
    await tester.ensureVisible(find.byKey(const ValueKey('open-missions')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('open-missions')).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(find.textContaining('LEVEL '), findsNothing);
    final background = tester.widget<Image>(
      find.descendant(
        of: find.byType(TownScene),
        matching: find.byKey(const ValueKey('town-background')),
      ),
    );
    expect(background.image, isA<AssetImage>());
    expect(
      (background.image as AssetImage).assetName,
      'assets/kotohogu/town_plaza_background.png',
    );
    expect(background.fit, BoxFit.cover);
    await tester.tap(find.byKey(const ValueKey('resident-0')));
    await tester.pumpAndSettle();
    final catalog = await tester.runAsync(DialogueCatalog.load);
    if (catalog == null) throw StateError('Dialogue asset did not load');
    final greeting = catalog.entries.singleWhere(
      (entry) => entry.residentId == '001_shiba' && entry.firstGreeting,
    );
    expect(find.text(greeting.text), findsOneWidget);
    expect(controller.progress!.seenDialogues, contains(greeting.id));
    await tester.tap(find.text('また話そう'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('resident-0')));
    await tester.pumpAndSettle();
    final ordinaryLines = catalog.entries.where(
      (entry) => entry.residentId == '001_shiba' &&
          !entry.once && entry.conditions.isEmpty && entry.priority != -1000,
    );
    expect(
      ordinaryLines.any((entry) => find.text(entry.text).evaluate().isNotEmpty),
      isTrue,
    );
    expect(find.text(greeting.text), findsNothing);
    expect(
      ordinaryLines.any((entry) =>
          controller.progress!.seenDialogues.contains(entry.id)),
      isTrue,
    );
    await tester.tap(find.text('また話そう'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    final restarted = await launch(tester, store);
    expect(restarted.progress!.completed, {Mission.strength});
    expect(restarted.progress!.points, 10);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in <Size>[
    const Size(320, 720),
    const Size(360, 720),
    const Size(402, 874),
  ]) {
    testWidgets('town fills the first screen without duplicate titles at $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await launch(tester, MemoryStore());
      await tester.tap(find.byKey(const ValueKey('footer-town')));
      await tester.pumpAndSettle();

      // The footer is icon-only; selected destinations still have a label
      // for semantics and identification.
      expect(tester.widget<GameFooter>(find.byType(GameFooter))
          .selectedIndex, 3);
      // With only the first area unlocked, the removable lower panel
      // must not leave a redundant area label behind.
      expect(find.text('中央ひろば'), findsNothing);
      expect(find.textContaining('LEVEL '), findsNothing);
      expect(find.byKey(const ValueKey('town-page-title-panel')), findsNothing);
      expect(find.byKey(const ValueKey('town-page-shrine-background')),
          findsNothing);
      final art = find.byType(TownScene);
      expect(tester.widget<TownScene>(art).fillViewport, isTrue);
      final scene = tester.getRect(art);
      final fullScreen = tester.getRect(
        find.byKey(const ValueKey('town-page-fullscreen')),
      );
      final nav = tester.getRect(find.byKey(const ValueKey('footer-background')));
      expect(scene.left, closeTo(fullScreen.left, .1));
      expect(scene.top, closeTo(fullScreen.top, .1));
      expect(scene.width, closeTo(fullScreen.width, .1));
      expect(scene.height, closeTo(fullScreen.height, .1));
      expect(fullScreen.width, closeTo(size.width, .1));
      expect(fullScreen.bottom, lessThanOrEqualTo(nav.top + .1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'storage failure displays halt and original diagnostics, no celebration',
    (tester) async {
      await launch(tester, MemoryStore()..saveError = StateError('disk full'));
      await tester.ensureVisible(find.byKey(const ValueKey('open-missions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-missions')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('complete-strength')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('complete-strength')));
      await tester.pumpAndSettle();
      expect(find.text('記録を確認できないため、停止しました'), findsOneWidget);
      expect(find.byType(Celebration), findsNothing);
      await tester.tap(find.text('診断情報'));
      await tester.pumpAndSettle();
      expect(find.textContaining('disk full'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('compact screen, large text and reduced motion remain usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ProgressController(
      MemoryStore(),
      clock: () => DateTime(2026, 10, 9),
    );
    final catalog = await tester.runAsync(DialogueCatalog.load);
    if (catalog == null) throw StateError('Dialogue asset did not load');
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.5),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: FutureLiftHome(
          controller: controller,
          dialogueCatalog: catalog,
          enableTutorial: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('complete-strength')),
      150,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('complete-strength')));
    await tester.pumpAndSettle();
    expect(find.byType(Celebration), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('resident-0')),
      100,
    );
    // This page intentionally paints behind the pinned currency HUD.
    // Bring the sprite to the visible middle before tapping, not directly
    // underneath the overlay at the top of the scrollable.
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const ValueKey('resident-0'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('resident-0')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'journal shows only celebrations and deletion preserves progress',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final saved = Progress(
        day: '2026-10-09',
        lastCompletedDay: '2026-10-09',
        points: 30,
        completed: {Mission.strength},
        history: {
          '2026-09-30': {Mission.outside},
          '2026-10-09': {Mission.strength},
        },
      );
      final store = MemoryStore()..raw = saved.encode();
      final controller = await launch(tester, store);
      await tester.tap(find.byKey(const ValueKey('footer-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-history')));
      await tester.pumpAndSettle();
      expect(find.text('これまで言祝がれた日々'), findsOneWidget);
      expect(find.text('直近30日は 2日、2個の行動を言祝ぎました。'), findsOneWidget);
      expect(find.text('今月は1日、1個の行動を言祝ぎました。'), findsOneWidget);
      expect(find.text('祝'), findsOneWidget);
      expect(find.text('×'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('previous-history-month')));
      await tester.pumpAndSettle();
      expect(find.text('2026年9月'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('history-day-30')));
      await tester.pumpAndSettle();
      expect(find.text('外に出た・歩いた'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('next-history-month')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('clear-history')),
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('history-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('clear-history')));
      await tester.pumpAndSettle();
      expect(find.text('すべての履歴を削除しますか？'), findsOneWidget);
      await tester.tap(find.text('やめる'));
      await tester.pumpAndSettle();
      expect(controller.progress!.history.length, 2);

      await tester.tap(find.byKey(const ValueKey('clear-history')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-clear-history')));
      await tester.pumpAndSettle();
      expect(controller.progress!.history, isEmpty);
      expect(controller.progress!.points, 30);
      expect(controller.progress!.completed, {Mission.strength});
      expect(Progress.decode(store.raw!).history, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('three mission periods can be selected and celebrated', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    expect(find.text(Mission.movement.title), findsOneWidget);
    expect(find.text('いつもより身体を動かした'), findsNothing);
    expect(find.text('0/6 達成'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('mission-tab-weekly')));
    await tester.pumpAndSettle();
    expect(find.text('0/4 達成'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('complete-weeklyStrength')),
      160,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('complete-weeklyStrength')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(Celebration), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    expect(controller.progress!.weeklyCompleted, {Mission.weeklyStrength});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mission-period-progress')),
      -100,
    );
    await tester.pumpAndSettle();
    expect(find.text('1/4 達成'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mission-tab-monthly')),
      -180,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mission-tab-monthly')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('mission-period-progress')),
      -100,
    );
    await tester.pumpAndSettle();
    expect(find.text('0/4 達成'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(Mission.monthlyReview.title),
      160,
    );
    expect(find.text(Mission.monthlyReview.title), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('debug menu replays thanks without changing points or history', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = Progress.empty(DateTime(2026, 10, 9))
        .complete(Mission.strength);
    final store = MemoryStore()..raw = original.encode();
    final controller = await launch(tester, store);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('debug-replay-celebration')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('debug-current-points')),
        findsOneWidget);
    expect(
      tester.widget<Text>(
        find.byKey(const ValueKey('debug-current-points')),
      ).data,
      contains('所持ことほぎ：10'),
    );
    final saved = store.raw;
    final writes = store.writes;

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('debug-replay-celebration')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      final celebration = tester.widget<Celebration>(find.byType(Celebration));
      expect(celebration.preview, isTrue);
      expect(celebration.total, 10);
      expect(celebration.missionTitle, Mission.strength.title);
      expect(find.byKey(const ValueKey('debug-preview-label')), findsOneWidget);
      expect(find.byKey(const ValueKey('close-celebration')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('close-celebration')));
      await tester.pumpAndSettle();
      expect(controller.progress!.points, 10);
      expect(controller.progress!.completed, {Mission.strength});
      expect(controller.progress!.history['2026-10-09'], {Mission.strength});
      expect(store.writes, writes);
      expect(store.raw, saved);
    }

    await tester.tap(find.byKey(const ValueKey('debug-preview-mission')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Mission.outside.title).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('debug-replay-celebration')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final different = tester.widget<Celebration>(find.byType(Celebration));
    expect(different.missionTitle, Mission.outside.title);
    expect(different.total, 10);
    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    expect(store.writes, writes);
    expect(store.raw, saved);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('town HUD shows only the spendable kotohogi on small phones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();

    final nameplate = find.byKey(const ValueKey('gacha-player-nameplate'));
    final art = find.byKey(const ValueKey('kotohogi-bar-art'));
    final amount = find.byKey(const ValueKey('total-points'));
    expect(find.byKey(const ValueKey('town-page-fullscreen')), findsOneWidget);
    expect(find.byKey(const ValueKey('town-background')), findsOneWidget);
    expect(nameplate, findsOneWidget);
    expect(art, findsOneWidget);
    expect(find.byKey(const ValueKey('kotohogi-bar-label')), findsNothing);
    expect(tester.widget<Text>(amount).data, '0');
    expect(find.textContaining('ガチャ券'), findsNothing);
    expect(tester.getRect(nameplate).right,
        lessThan(tester.getRect(art).left));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    final debugEntry = find.byKey(const ValueKey('menu-debug'));
    await tester.scrollUntilVisible(debugEntry, 160,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('main-menu-page')),
          matching: find.byType(Scrollable),
        ));
    await tester.pumpAndSettle();
    await tester.tap(debugEntry);
    await tester.pumpAndSettle();
    final addCurrency = find.byKey(const ValueKey('debug-add-ticket-10'));
    await tester.ensureVisible(addCurrency);
    await tester.pumpAndSettle();
    await tester.tap(addCurrency);
    await tester.pumpAndSettle();
    expect(controller.progress!.residents.availableKotohogi(0), 300);
    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(amount).data, '300');
    expect(find.textContaining('ガチャ券'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('debug currency buttons update and persist balance without lifetime points', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();

    final plusOne = find.byKey(const ValueKey('debug-add-ticket-1'));
    final plusTen = find.byKey(const ValueKey('debug-add-ticket-10'));
    await tester.ensureVisible(plusOne);
    await tester.pumpAndSettle();
    await tester.tap(plusOne);
    await tester.pumpAndSettle();
    expect(controller.progress!.residents.tickets(0), 1);
    expect(find.text('所持ことほぎ：30'), findsOneWidget);
    expect(find.text('ガチャ券 +1枚'), findsNothing);
    await tester.ensureVisible(plusTen);
    await tester.tap(plusTen);
    await tester.pumpAndSettle();
    expect(controller.progress!.residents.tickets(0), 11);
    expect(controller.progress!.residents.availableKotohogi(0), 330);
    expect(controller.progress!.points, 0);
    expect(controller.progress!.history, isEmpty);
    expect(store.writes, 2);
    expect(Progress.decode(store.raw!).residents.tickets(0), 11);
    expect(Progress.decode(store.raw!).residents.availableKotohogi(0), 330);

    await tester.tap(find.byKey(const ValueKey('footer-town')));
    await tester.pumpAndSettle();
    expect(
      controller.progress!.residents.tickets(controller.progress!.points),
      11,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('debug menu reset confirms and clears mission flags only', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = Progress.empty(DateTime(2026, 10, 9))
        .complete(Mission.strength)
        .complete(Mission.weeklyStrength)
        .complete(Mission.monthlyReview);
    final store = MemoryStore()..raw = original.encode();
    final controller = await launch(tester, store);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final reset = find.byKey(const ValueKey('debug-reset-all-missions'));
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text('全ミッションをリセットしますか？'), findsOneWidget);
    expect(find.textContaining('ことほぎが再び加算'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(controller.progress!.completed, {Mission.strength});
    expect(controller.progress!.weeklyCompleted, {Mission.weeklyStrength});
    expect(controller.progress!.monthlyCompleted, {Mission.monthlyReview});
    expect(store.writes, 0);

    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('debug-confirm-reset-missions')),
    );
    await tester.pumpAndSettle();
    expect(find.text('全ミッションの達成状態をリセットしました'), findsOneWidget);
    expect(controller.progress!.completed, isEmpty);
    expect(controller.progress!.weeklyCompleted, isEmpty);
    expect(controller.progress!.monthlyCompleted, isEmpty);
    expect(controller.progress!.points, 30);
    expect(controller.progress!.history, original.history);
    expect(store.writes, 1);
    final restored = Progress.decode(store.raw!);
    expect(restored.completed, isEmpty);
    expect(restored.weeklyCompleted, isEmpty);
    expect(restored.monthlyCompleted, isEmpty);
    expect(restored.history, original.history);

    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('complete-strength')),
      160,
    );
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('complete-strength')),
    );
    expect(button.onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('complete-strength')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(Celebration), findsOneWidget);
    expect(controller.progress!.points, 40);
    await tester.tap(find.byKey(const ValueKey('close-celebration')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('sixteen non-duplicate fixed tips are available', () {
    expect(Resident.values.expand((r) => r.tips).toSet().length, 16);
  });
  testWidgets('first care guide records a real activity and celebrates once', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final controller = await launch(tester, store, showTutorial: true);
    expect(find.byKey(const ValueKey('first-care-guide')), findsOneWidget);
    expect(controller.progress!.points, 0);
    await tester.tap(find.byKey(const ValueKey('first-care-start')));
    await tester.pumpAndSettle();
    expect(controller.progress!.points, 0);
    await tester.tap(find.byKey(const ValueKey('first-care-strength')));
    // Celebration applauds continuously until dismissed; settle afterwards.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));
    expect(find.byType(Celebration), findsOneWidget);
    expect(controller.progress!.points, 10);
    expect(controller.progress!.completed, contains(Mission.strength));
    expect(controller.progress!.seenDialogues, contains('tutorial_kotohogisu_v2'));
    expect(find.byKey(const ValueKey('first-care-points-explanation')), findsOneWidget);
    final close = find.byKey(const ValueKey('close-celebration'));
    await tester.ensureVisible(close);
    await tester.pump();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-care-guide')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await launch(tester, store, showTutorial: true);
    expect(find.byKey(const ValueKey('first-care-guide')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('first care guide can be skipped without earning points', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final initial = Progress.empty(DateTime(2026, 10, 9))
        .markDialogueSeen('tutorial_kotohogisu_v1');
    final store = MemoryStore()..raw = initial.encode();
    final controller = await launch(tester, store, showTutorial: true);
    expect(find.byKey(const ValueKey('first-care-guide')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('first-care-later')));
    await tester.pumpAndSettle();
    expect(controller.progress!.seenDialogues, contains('tutorial_kotohogisu_v2'));
    expect(controller.progress!.points, 0);
    expect(controller.progress!.completed, isEmpty);
    expect(find.byKey(const ValueKey('first-care-guide')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-care-guide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-care-guide')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('debug tutorial replay is repeatable and never writes progress', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final initial = Progress.empty(DateTime(2026, 10, 9))
        .complete(Mission.strength)
        .markDialogueSeen('tutorial_kotohogisu_v1');
    final original = initial.encode();
    final store = MemoryStore()..raw = original;
    final controller = await launch(tester, store, showTutorial: true);
    expect(find.byKey(const ValueKey('kotohogisu-tutorial')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    final replay = find.byKey(const ValueKey('debug-replay-tutorial'));
    await tester.ensureVisible(replay);
    await tester.pumpAndSettle();
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('kotohogisu-tutorial')), findsOneWidget);
    expect(find.textContaining('ぼくはコトホギス'), findsOneWidget);

    // Navigation cannot leave the replay before the user finishes or skips.
    await tester.tap(find.byKey(const ValueKey('footer-missions')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('kotohogisu-tutorial')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('kotohogisu-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('kotohogisu-tutorial')), findsNothing);
    expect(find.byKey(const ValueKey('open-missions')), findsOneWidget);
    expect(store.writes, 0);
    expect(store.raw, original);

    await tester.tap(find.byKey(const ValueKey('footer-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-debug')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(replay);
    await tester.pumpAndSettle();
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.textContaining('ぼくはコトホギス'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('kotohogisu-next')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('kotohogisu-tutorial')), findsNothing);
    expect(find.byKey(const ValueKey('complete-strength')), findsOneWidget);
    expect(controller.progress!.points, initial.points);
    expect(controller.progress!.seenDialogues, initial.seenDialogues);
    expect(controller.progress!.completed, initial.completed);
    expect(store.writes, 0);
    expect(store.raw, original);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Kotohogisu sprite walks in, faces forward, and waves', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KotohogisuTutorial(
            onSkip: () {},
            onFinish: () {},
          ),
        ),
      ),
    );

    String displayedAsset() {
      final sprite = tester.widget<Image>(
        find.byKey(const ValueKey('kotohogisu-sprite')),
      );
      return (sprite.image as AssetImage).assetName;
    }

    expect(
      displayedAsset(),
      'assets/characters/013_kotohogisu/walk_left_01.webp',
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(displayedAsset(), startsWith('assets/characters/013_kotohogisu/walk_left_'));
    await tester.pumpAndSettle();
    expect(
      displayedAsset(),
      'assets/characters/013_kotohogisu/idle_front_01.webp',
    );
    await tester.tap(find.byKey(const ValueKey('kotohogisu-next')));
    await tester.pumpAndSettle();
    expect(
      displayedAsset(),
      'assets/characters/013_kotohogisu/clap_front_01.webp',
    );
    await tester.tap(find.byKey(const ValueKey('kotohogisu-next')));
    await tester.pumpAndSettle();
    expect(
      displayedAsset(),
      'assets/characters/013_kotohogisu/clap_front_02.webp',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Kotohogisu respects reduced motion with a still image', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: KotohogisuTutorial(onSkip: () {}, onFinish: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(
      find.byKey(const ValueKey('kotohogisu-sprite')),
    );
    expect(
      (image.image as AssetImage).assetName,
      'assets/characters/013_kotohogisu/idle_front_01.webp',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

}
