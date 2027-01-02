import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/community_center_room.dart';
import 'package:future_lift/community_center_second_floor.dart';
import 'package:future_lift/online_duel_page.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('second floor uses the renamed balcony artwork', () {
    expect(CommunityCenterSecondFloor.backgroundAsset,
        'assets/kotohogu/community_center_2f_background.png');
    expect(File(CommunityCenterSecondFloor.backgroundAsset).existsSync(), isTrue);
  });

  testWidgets('visit second floor, inspect rooms and return by stairs',
      (tester) async {
    tester.view.physicalSize = const Size(345, 742);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(const MaterialApp(home: CommunityCenterRoom()));
    Finder key(String value) => find.byKey(ValueKey(value));
    Future<void> tap(String value) async {
      await tester.tap(key(value));
      await tester.pumpAndSettle();
    }

    expect(tester.widget<TextButton>(key('community-center-return-village')),
        isA<TextButton>());
    expect(key('community-center-return-village').hitTestable(), findsOneWidget);
    for (final (id, asset) in [
      ('community-center-open-second-floor', CommunityCenterRoom.upstairsAsset),
    ]) {
      final image = tester.widget<Image>(
        find.descendant(of: key(id), matching: find.byType(Image)),
      );
      expect((image.image as AssetImage).assetName, asset);
      expect(File(asset).existsSync(), isTrue);
      expect(key(id).hitTestable(), findsOneWidget);
    }

    await tap('community-center-open-second-floor');
    expect(find.byType(CommunityCenterSecondFloor), findsOneWidget);
    expect(key('community-center-2f-background'), findsOneWidget);

    for (final resident in [
      TownResident.c055_traveler,
      TownResident.c032_miner,
      TownResident.c048_advicer,
      TownResident.c053_penguin_lady,
    ]) {
      expect(
        find.byWidgetPredicate((widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == resident.idleAsset),
        findsOneWidget,
      );
    }

    await tap('community-center-2f-meeting');
    expect(find.text('たびじろう'), findsOneWidget);
    await tap('community-center-2f-open-meeting');
    expect(find.text('待ち合わせ広場'), findsOneWidget);
    expect(find.byType(OnlineDuelPage), findsOneWidget);
    final back = find.byTooltip('もどる');
    expect(back.hitTestable(), findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(OnlineDuelPage), findsNothing);
    expect(find.byType(CommunityCenterSecondFloor), findsOneWidget);

    await tap('community-center-2f-battle');
    expect(find.text('げんばくん'), findsOneWidget);
    expect(key('community-center-2f-open-online'), findsOneWidget);
    expect(key('community-center-2f-open-dojo'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await tester.pumpAndSettle();

    await tap('community-center-2f-ranking');
    expect(find.text('しんだんし'), findsOneWidget);
    expect(find.textContaining('オンラインランキングは準備中'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await tester.pumpAndSettle();

    await tap('community-center-2f-rest');
    expect(find.text('はるまちさん'), findsOneWidget);
    await tester.tap(find.text('とじる'));
    await tester.pumpAndSettle();

    await tap('community-center-2f-stairs');
    expect(find.byType(CommunityCenterSecondFloor), findsNothing);
    expect(key('community-center-background'), findsOneWidget);
    await tap('community-center-open-second-floor');
    await tap('community-center-2f-return');
    expect(find.byType(CommunityCenterSecondFloor), findsNothing);
    expect(key('community-center-background'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
