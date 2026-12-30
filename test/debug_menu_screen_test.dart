import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/debug_menu_screen.dart';
import 'package:future_lift/dojo_ledger.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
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
          selectedMission: Mission.values.first,
          onMissionChanged: (_) {},
          onPreview: () {},
          onReplayTutorial: () {},
          onReplayRoomEvent: () {},
          onResetAll: () async => true,
          onAddTickets: (_) async => true,
          onAdvanceOyasumi: () async => true,
          onResetOyasumi: () async => true,
          onResidentOwnedChanged: (_, __) async {},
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
