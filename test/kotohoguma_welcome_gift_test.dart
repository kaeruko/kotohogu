import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/main.dart';
import 'package:future_lift/my_room.dart';
import 'package:future_lift/progress.dart';

import 'progress_test.dart' show MemoryStore;
import 'support/town_random.dart';

void main() {
  testWidgets(
    'first room discovery grants 200 kotohodollar from Kotohoguma once',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final progress = Progress(
        day: '2026-10-18',
        lastCompletedDay: '2026-10-18',
        playerName: 'ねんね',
        points: 300,
        completed: {},
        seenDialogues: {Progress.roomUnlockEventId},
      );
      final store = MemoryStore()..raw = progress.encode();
      final controller = ProgressController(
        store,
        clock: () => DateTime(2026, 10, 18, 12),
      );
      final walletData = <String, String>{};
      final ledgerStore = DojoLedgerStore(
        read: (key) async => walletData[key],
        write: (key, value) async {
          walletData[key] = value;
        },
      );
      final random = ScriptedTownRandom(List.filled(40, 0));
      await tester.pumpWidget(
        FutureLiftApp(
          controller: controller,
          enableTutorial: false,
          townRandom: random,
          dojoLedgerStore: ledgerStore,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('footer-town')));
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 6 &&
            find
                .byKey(const ValueKey('village-room-entrance'))
                .evaluate()
                .isEmpty;
        i++
      ) {
        await tester.tap(find.byKey(const ValueKey('town-area-next')));
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const ValueKey('village-room-entrance')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('village-room-entrance')));
      await tester.pumpAndSettle();
      expect(find.text('ねんねさんへって、はりがみがある！'), findsOneWidget);
      await tester.tap(find.text('つぎへ'));
      await tester.pumpAndSettle();

      expect(find.text('コトホグマ'), findsOneWidget);
      expect(find.textContaining('ことほドルを200あげるね'), findsOneWidget);
      expect((await ledgerStore.load()).balance, 200);
      expect(
        controller.progress!.seenDialogues.contains(
          'kotohoguma_welcome_gift',
        ),
        isTrue,
      );
      await tester.tap(find.text('ありがとう'));
      await tester.pumpAndSettle();

      expect(find.text('マイルームが開放されました！'), findsOneWidget);
      await tester.tap(find.text('おうちに入る'));
      await tester.pumpAndSettle();
      expect(find.byType(MyRoom), findsOneWidget);
      expect(
        controller.progress!.seenDialogues.contains('room_discovered'),
        isTrue,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('village-room-entrance')));
      await tester.pumpAndSettle();
      expect(find.text('コトホグマ'), findsNothing);
      expect(find.byType(MyRoom), findsOneWidget);
      expect((await ledgerStore.load()).balance, 200);
    },
  );
}
