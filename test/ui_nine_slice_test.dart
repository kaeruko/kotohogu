import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/room_unlock_event.dart';

void main() {
  testWidgets('room event header preserves the sakura end caps at both widths',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    final frame = find.descendant(
      of: find.byKey(const ValueKey('room-unlock-title-art')),
      matching: find.byType(DecoratedBox),
    );
    var previousWidth = 0.0;
    for (final size in [const Size(360, 800), const Size(834, 1194)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: RoomUnlockEvent()));
      await tester.pumpAndSettle();

      expect(frame, findsOneWidget);
      expect(find.text('ある日のこと……'), findsOneWidget);
      final box = tester.widget<DecoratedBox>(frame);
      final image = (box.decoration as BoxDecoration).image!;
      final provider = image.image as ExactAssetImage;
      final slice = image.centerSlice!;
      final paintedSize = tester.getSize(frame);

      expect(provider.assetName, 'assets/ui/story/title_sakura.png');
      expect(image.fit, BoxFit.fill);
      // Recover the exact original PNG coordinates from the logical slice.
      expect(slice.left * provider.scale, closeTo(370, 0.001));
      expect(slice.top * provider.scale, closeTo(112, 0.001));
      expect(slice.right * provider.scale, closeTo(1054, 0.001));
      expect(slice.bottom * provider.scale, closeTo(128, 0.001));
      expect(paintedSize.height * provider.scale, closeTo(224, 0.001));
      expect(paintedSize.width, greaterThan(740 / provider.scale));
      expect(paintedSize.width, greaterThan(previousWidth));
      previousWidth = paintedSize.width;
      expect(tester.takeException(), isNull);
    }
  });
}
