import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/community_center_room.dart';
import 'package:future_lift/bakery_room.dart';
import 'package:future_lift/night_cafe_room.dart';
import 'package:future_lift/salon_room.dart';
import 'package:future_lift/timed_events.dart';
import 'package:future_lift/community_center_second_floor.dart';
import 'package:future_lift/facility_layout.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/town_area_navigator.dart';
import 'package:future_lift/town_areas.dart';

void main() {
  test('community center opens at 240 earned points, not gacha ownership', () {
    expect(isCommunityCenterUnlocked(239), isFalse);
    expect(isCommunityCenterUnlocked(240), isTrue);
    expect(isCommunityCenterUnlocked(300), isTrue);
    expect(communityCenterResidents(),
        [TownResident.c031_kimono_fox, TownResident.c057_kamo,
         TownResident.c051_dog_aunt, TownResident.shiba,
         TownResident.c042_senior_dog]);
    final flower = facilityPlacement('community_center', '031_kimono_fox');
    final exercise = facilityPlacement('community_center', '057_kamo');
    final attendee = facilityPlacement('community_center', '051_dog_aunt');
    expect(attendee.y, greaterThan(exercise.y));
    expect(attendee.x + attendee.size, lessThanOrEqualTo(941));
    expect(facilityPlacement('community_center', '001_shiba').y,
        lessThan(flower.y));
    expect(facilityPlacement('community_center', '042_senior_dog').y,
        lessThan(exercise.y));
    expect(flower.x + flower.size, lessThan(exercise.x));
    expect(flower.y + flower.size, lessThan(1000));
    expect(exercise.y + exercise.size, lessThan(1000));
    expect(CommunityCenterRoom.backgroundAsset,
        'assets/kotohogu/community_center_background.png');
    expect(File(CommunityCenterRoom.backgroundAsset).existsSync(), isTrue);
  });

  testWidgets('both community center floors fit the full artwork on phone and tablet',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const firstKey = ValueKey('community-center-background');
    const secondKey = ValueKey('community-center-2f-background');
    for (final size in [const Size(430, 930), const Size(768, 1024)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: CommunityCenterRoom()));
      final first = tester.getRect(find.byKey(firstKey));
      final appBar = tester.getRect(find.byType(AppBar));
      expect(first.top, greaterThanOrEqualTo(appBar.bottom - .01));
      expect(first.bottom, lessThanOrEqualTo(size.height + .01));
      expect(first.left, greaterThanOrEqualTo(-.01));
      expect(first.right, lessThanOrEqualTo(size.width + .01));
      expect(first.width / first.height, closeTo(941 / 1672, .001));
      final stairs = tester.getRect(find.byKey(
          const ValueKey('community-center-open-second-floor')));
      expect(first.contains(stairs.center), isTrue);
      await tester.tap(find.byKey(
          const ValueKey('community-center-open-second-floor')));
      await tester.pumpAndSettle();
      expect(find.byType(CommunityCenterSecondFloor), findsOneWidget);
      final second = tester.getRect(find.byKey(secondKey));
      expect(second.left, closeTo(first.left, .01));
      expect(second.top, closeTo(first.top, .01));
      expect(second.width, closeTo(first.width, .01));
      expect(second.height, closeTo(first.height, .01));
      await tester.tap(find.byKey(const ValueKey('community-center-2f-return')));
      await tester.pumpAndSettle();
      expect(find.byKey(firstKey), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('shop interiors use the same full artwork layout as the community center',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rooms = <(Widget, String)>[
      (const SalonRoom(ownedResidents: [TownResident.c035_beaty]), 'salon-background'),
      (const BakeryRoom(ownedResidents: [TownResident.c047_patisie]), 'bakery-background'),
      (NightCafeRoom(schedule: EventTimeWindow.fromHours(18, 6),
          clock: () => DateTime(2027, 1, 2, 20)), 'night-cafe-background'),
    ];
    for (final size in [const Size(430, 930), const Size(768, 1024)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: CommunityCenterRoom()));
      final expected = tester.getRect(find.byKey(
          const ValueKey('community-center-background')));
      for (final (room, key) in rooms) {
        await tester.pumpWidget(MaterialApp(home: room));
        final actual = tester.getRect(find.byKey(ValueKey(key)));
        expect(actual.left, closeTo(expected.left, .01), reason: key);
        expect(actual.top, closeTo(expected.top, .01), reason: key);
        expect(actual.width, closeTo(expected.width, .01), reason: key);
        expect(actual.height, closeTo(expected.height, .01), reason: key);
        expect(find.byType(AppBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('village only reveals community center when opened',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget app(int points) => MaterialApp(
      home: Scaffold(body: TownAreaNavigator(
        area: TownArea.village,
        onAreaChanged: (_) {},
        lifetimePoints: points,
        residents: const [],
      )),
    );
    const entry = ValueKey('village-community-center-entrance');
    await tester.pumpWidget(app(239));
    expect(find.byKey(entry), findsNothing);
    await tester.pumpWidget(app(240));
    expect(find.byKey(entry), findsOneWidget);
    await tester.tap(find.byKey(entry));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CommunityCenterRoom), findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-background')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-resident-031_kimono_fox')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-resident-057_kamo')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-resident-051_dog_aunt')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-resident-001_shiba')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-resident-042_senior_dog')),
        findsOneWidget);
    await tester.tap(find.byKey(
        const ValueKey('community-center-return-village')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    expect(find.byType(CommunityCenterRoom), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('instructors and attendees can be spoken to regardless of ownership',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final spoken = <TownResident>[];
    await tester.pumpWidget(MaterialApp(
      home: CommunityCenterRoom(onResident: (resident) async {
        spoken.add(resident);
      }),
    ));
    final flower = find.byKey(
        const ValueKey('community-center-resident-031_kimono_fox'));
    final exercise = find.byKey(
        const ValueKey('community-center-resident-057_kamo'));
    expect(flower, findsOneWidget);
    final attendee = find.byKey(
        const ValueKey('community-center-resident-051_dog_aunt'));
    expect(exercise, findsOneWidget);
    expect(attendee, findsOneWidget);
    expect(tester.getRect(flower).overlaps(tester.getRect(exercise)), isFalse);
    expect(tester.getRect(exercise).center.dy,
        lessThan(tester.getRect(attendee).center.dy));
    await tester.tap(flower);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('community-center-master-talk')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(exercise);
    await tester.pump();
    await tester.tap(attendee);
    await tester.pump();
    expect(spoken, [TownResident.c031_kimono_fox, TownResident.c057_kamo,
      TownResident.c051_dog_aunt]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Oshisho offers the dojo even without a conversation callback',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CommunityCenterRoom()));
    await tester.tap(find.byKey(
      const ValueKey('community-center-resident-031_kimono_fox')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('community-center-open-dojo')), findsOneWidget);
    expect(find.byKey(const ValueKey('community-center-master-talk')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('community center animates only the exercise class',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String displayedAsset(TownResident resident) {
      final image = tester.widget<Image>(find.descendant(
        of: find.byKey(
            ValueKey('community-center-resident-${resident.id}')),
        matching: find.byType(Image),
      ));
      return (image.image as AssetImage).assetName;
    }

    expect(File('assets/characters/057_kamo_taisou/idle_front_01.webp').existsSync(), isTrue);
    for (var frame = 1; frame <= 4; frame++) {
      final number = frame.toString().padLeft(2, '0');
      expect(File('assets/characters/057_kamo_taisou/walk_front_$number.webp').existsSync(), isTrue);
      expect(
        File(
          '${CommunityCenterRoom.kneeExerciseSpriteFolder}/walk_front_$number.webp',
        ).existsSync(),
        isTrue,
      );
    }

    await tester.pumpWidget(const MaterialApp(home: CommunityCenterRoom()));
    expect(
      displayedAsset(TownResident.c051_dog_aunt),
      '${CommunityCenterRoom.kneeExerciseSpriteFolder}/walk_front_01.webp',
    );
    expect(
      displayedAsset(TownResident.c057_kamo),
      'assets/characters/057_kamo_taisou/walk_front_01.webp',
    );
    expect(
      displayedAsset(TownResident.c031_kimono_fox),
      TownResident.c031_kimono_fox.idleAsset,
    );
    expect(
      displayedAsset(TownResident.shiba),
      TownResident.shiba.idleAsset,
    );
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      displayedAsset(TownResident.c051_dog_aunt),
      '${CommunityCenterRoom.kneeExerciseSpriteFolder}/walk_front_02.webp',
    );
    expect(
      displayedAsset(TownResident.c057_kamo),
      'assets/characters/057_kamo_taisou/walk_front_02.webp',
    );

    // The system's reduced-motion preference disables both animations.
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(
          disableAnimations: true,
        ),
        child: const CommunityCenterRoom(),
      ),
    ));
    expect(
      displayedAsset(TownResident.c051_dog_aunt),
      '${CommunityCenterRoom.kneeExerciseSpriteFolder}/idle_front_01.webp',
    );
    expect(
      displayedAsset(TownResident.c057_kamo),
      'assets/characters/057_kamo_taisou/idle_front_01.webp',
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      displayedAsset(TownResident.c051_dog_aunt),
      '${CommunityCenterRoom.kneeExerciseSpriteFolder}/idle_front_01.webp',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('exercise animation pauses during a resident conversation',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final conversation = Completer<void>();
    await tester.pumpWidget(MaterialApp(
      home: CommunityCenterRoom(onResident: (resident) {
        expect(resident, TownResident.c051_dog_aunt);
        return conversation.future;
      }),
    ));
    final attendee = find.byKey(
      const ValueKey('community-center-resident-051_dog_aunt'),
    );
    String displayedAsset() {
      final image = tester.widget<Image>(find.descendant(
        of: attendee,
        matching: find.byType(Image),
      ));
      return (image.image as AssetImage).assetName;
    }

    String kamoAsset() {
      final image = tester.widget<Image>(find.descendant(
        of: find.byKey(const ValueKey('community-center-resident-057_kamo')),
        matching: find.byType(Image),
      ));
      return (image.image as AssetImage).assetName;
    }

    expect(kamoAsset(), 'assets/characters/057_kamo_taisou/walk_front_01.webp');
    expect(displayedAsset(), contains('walk_front_01.webp'));
    await tester.tap(attendee);
    await tester.pump();
    expect(displayedAsset(), contains('idle_front_01.webp'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(displayedAsset(), contains('idle_front_01.webp'));
    expect(kamoAsset(), 'assets/characters/057_kamo_taisou/idle_front_01.webp');

    conversation.complete();
    await tester.pump();
    expect(displayedAsset(), contains('/walk_front_'));
    expect(kamoAsset(), contains('057_kamo_taisou/walk_front_'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
