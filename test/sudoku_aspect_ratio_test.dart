import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/sudoku_ui.dart';

void main() {
  test('paper keeps its natural aspect ratio', () {
    expect(sudokuBackground.image!.fit, BoxFit.contain);
  });

  testWidgets('wood and frame preserve their edges on phone and tablet',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in [const Size(360, 800), const Size(834, 1194)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => Scaffold(
          appBar: sudokuAppBar(context, '道場・入門'),
          body: const SudokuPaperBackground(
            child: Center(
              child: SizedBox(
                width: 280,
                height: 280,
                child: SudokuBoardFrame(child: SizedBox.expand()),
              ),
            ),
          ),
        )),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final decorations = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((widget) => widget.decoration)
          .whereType<BoxDecoration>();
      expect(decorations.where((d) => d.image?.centerSlice != null).length,
          greaterThanOrEqualTo(2));
      expect(tester.getSize(find.byType(SudokuBoardFrame)), const Size(280, 280));
    }
  });
}
