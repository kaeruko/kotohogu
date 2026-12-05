import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/checkup_encouragement.dart';
import 'package:future_lift/clap_characters.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
  test('every checkup and the common encouragement exist in the catalog', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final catalog = await DialogueCatalog.load();
    for (final id in [...checkupOptions.values, checkupClosingId]) {
      final line = catalog.entries.singleWhere((entry) => entry.id == id);
      expect(line.residentId, TownResident.c030_pig_nurse.id);
      expect(line.priority, -1000);
      expect(line.once, isFalse);
      expect(line.conditions, isEmpty);
      if (id == checkupClosingId) {
        expect(line.text, endsWith('ほんとうに、おつかれさま。'));
        expect(line.text, contains('どんな結果だったとしても'));
      }
    }
  });

  testWidgets('choosing a checkup gives specific praise and a common message',
      (tester) async {
    final requested = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => CheckupEncouragementDialog(textFor: (id) {
              requested.add(id);
              return id == checkupClosingId ? 'ほんとうに、おつかれさま。' : '下剤、大変だったね！';
            }),
          ),
          child: const Text('話す'),
        ),
      )),
    ));
    await tester.tap(find.text('話す'));
    await tester.pumpAndSettle();
    expect(find.text('最近、何か検査を受けたの？'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNWidgets(6));
    for (final label in [
      '大腸カメラ',
      '胃カメラ',
      '子宮頸がん検診',
      '子宮体がん検査',
      'マンモグラフィ',
      'その他の検査',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    for (final label in ['血液検査', 'MRI', 'CT', '健康診断']) {
      expect(find.text(label), findsNothing);
    }
    await tester.tap(find.text('大腸カメラ'));
    await tester.pumpAndSettle();
    expect(find.text('下剤、大変だったね！'), findsOneWidget);
    expect(find.byType(ClapCharacters), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dialogue-next-button')));
    await tester.pumpAndSettle();
    expect(find.text('ほんとうに、おつかれさま。'), findsOneWidget);
    expect(find.byType(ClapCharacters), findsNothing);
    expect(find.byType(TownResidentAvatar), findsOneWidget);
    expect(requested.toSet(), {checkupOptions['大腸カメラ'], checkupClosingId});
    await tester.tap(find.byKey(const ValueKey('dialogue-next-button')));
    await tester.pumpAndSettle();
    expect(find.byType(CheckupEncouragementDialog), findsNothing);
  });
}
