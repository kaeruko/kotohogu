import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/checkup_encouragement.dart';
import 'package:future_lift/clap_characters.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
  test('every checkup has its own encouragement in the catalog', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final catalog = await DialogueCatalog.load();
    expect(checkupClosingIds.keys.toSet(), checkupOptions.values.toSet());
    expect(checkupClosingIds.values.toSet(), hasLength(6));
    final closingTexts = <String>{};
    for (final id in [...checkupOptions.values, ...checkupClosingIds.values]) {
      final line = catalog.entries.singleWhere((entry) => entry.id == id);
      expect(line.residentId, TownResident.c030_pig_nurse.id);
      expect(line.priority, -1000);
      expect(line.once, isFalse);
      expect(line.conditions, isEmpty);
      if (checkupClosingIds.containsValue(id)) {
        expect(line.text, isNotEmpty);
        closingTexts.add(line.text);
      }
    }
    expect(closingTexts, hasLength(6));
  });

  for (final option in checkupOptions.entries) {
    testWidgets('choosing ${option.key} gives its own encouragement',
        (tester) async {
      final selectedId = option.value;
      final closingId = checkupClosingIds[selectedId]!;
      final requested = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => CheckupEncouragementDialog(textFor: (id) {
                requested.add(id);
                if (id == selectedId) return '検査、おつかれさま。';
                if (id == closingId) return 'これからも応援しているわ。';
                throw StateError('Unexpected dialogue id: $id');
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
      await tester.tap(find.text(option.key));
      await tester.pumpAndSettle();
      expect(find.text('検査、おつかれさま。'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(ClapCharacters), findsNothing);
      await tester.tap(find.byKey(const ValueKey('dialogue-next-button')));
      await tester.pumpAndSettle();
      expect(find.text('これからも応援しているわ。'), findsOneWidget);
      expect(find.byType(ClapCharacters), findsNothing);
      expect(find.byType(TownResidentAvatar), findsOneWidget);
      expect(requested.toSet(), {selectedId, closingId});
      await tester.tap(find.byKey(const ValueKey('dialogue-next-button')));
      await tester.pumpAndSettle();
      expect(find.byType(CheckupEncouragementDialog), findsNothing);
    });
  }
}
