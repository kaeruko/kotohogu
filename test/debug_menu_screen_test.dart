import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/debug_menu_screen.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/oyasumi_club.dart';
import 'package:future_lift/oyasumi_config.g.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
  testWidgets('debug menu renders additional hosted club chapters', (tester) async {
    final config = <String, dynamic>{
      ...oyasumiConfig,
      'followupChapters': [
        ...oyasumiConfig['followupChapters'] as List,
        {'stage': 'extra_chapter'},
        {'stage': 'another_chapter'},
      ],
      'stages': {
        ...oyasumiConfig['stages'] as Map<String, dynamic>,
        'extra_chapter': {'label': '追加の章'},
        'another_chapter': {'label': '次の追加章'},
      },
    };
    final progress = Progress.empty(DateTime(2026, 12, 30)).withOyasumi(
      const OyasumiProgress(
        completed: 6,
        lastNight: '2026-12-30',
        lastKotohogi: 0,
        settlingAtKotohogi: 0,
        chapterKotohogi: {'settling': 0, 'koala': 0, 'extra_chapter': 0},
      ),
    );
    final dollars = DojoLedgerStore(
      read: (_) async => null,
      write: (_, _) async {},
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DebugMenuScreen(
          progress: progress,
          clubConfig: config,
          selectedMission: Mission.values.first,
          onMissionChanged: (_) {},
          onPreview: () {},
          onReplayTutorial: () {},
          onReplayRoomEvent: () {},
          onResetAll: () async => true,
          onAddTickets: (_) async => true,
          onAdvanceOyasumi: () async => true,
          onResetOyasumi: () async => true,
          onResidentOwnedChanged: (_, _) async {},
          salonUnlockMode: SalonUnlockDebugMode.normal,
          onSalonUnlockModeChanged: (_) {},
          busy: false,
          drawBackground: false,
          kotohodollarStore: dollars,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('開発用・お祝い演出の確認'), findsOneWidget);
    expect(find.text('読了した導入：6/7'), findsOneWidget);
    expect(find.text('進行段階：追加の章'), findsOneWidget);
    final reset = find.byKey(const ValueKey('debug-oyasumi-reset'));
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.textContaining('進行を0/7に戻します。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('debug menu can add test kotohodollar', (tester) async {
    final data = <String, String>{};
    final dollars = DojoLedgerStore(
      read: (key) async => data[key],
      write: (key, value) async {
        data[key] = value;
      },
    );
    final progress = Progress.empty(DateTime(2026, 12, 30));
    await tester.pumpWidget(
      MaterialApp(
        home: DebugMenuScreen(
          progress: progress,
          clubConfig: oyasumiConfig,
          selectedMission: Mission.values.first,
          onMissionChanged: (_) {},
          onPreview: () {},
          onReplayTutorial: () {},
          onReplayRoomEvent: () {},
          onResetAll: () async => true,
          onAddTickets: (_) async => true,
          onAdvanceOyasumi: () async => true,
          onResetOyasumi: () async => true,
          onResidentOwnedChanged: (_, _) async {},
          salonUnlockMode: SalonUnlockDebugMode.normal,
          onSalonUnlockModeChanged: (_) {},
          busy: false,
          drawBackground: false,
          kotohodollarStore: dollars,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('debug-kotohodollar-balance')),
      findsOneWidget,
    );
    expect(find.text('所持ことほドル：0'), findsOneWidget);

    final add30 = find.byKey(const ValueKey('debug-add-kotohodollar-30'));
    await tester.ensureVisible(add30);
    await tester.pumpAndSettle();
    await tester.tap(add30);
    await tester.pumpAndSettle();
    expect(find.text('所持ことほドル：30'), findsOneWidget);
    expect(find.text('テスト用ことほドルを30追加しました'), findsOneWidget);
    expect((await dollars.load()).balance, 30);

    // Let the SnackBar go away so it cannot cover the next button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final add300 = find.byKey(const ValueKey('debug-add-kotohodollar-300'));
    await tester.ensureVisible(add300);
    await tester.pumpAndSettle();
    await tester.tap(add300);
    await tester.pumpAndSettle();
    expect(find.text('所持ことほドル：330'), findsOneWidget);
    expect((await dollars.load()).balance, 330);
    expect(tester.takeException(), isNull);
  });
}
