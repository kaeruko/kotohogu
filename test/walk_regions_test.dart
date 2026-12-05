import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/town_walk.dart';

void main() {
  test('ordinary walks stay inside configured foot regions', () {
    for (final area in ['plaza','park','shopping','village','library']) {
      for (final count in [1, 8, 32, 128]) {
        for (final offset in [(0.04, 0.045), (0.07, 0.18)]) {
          for (var slot = 0; slot < count; slot++) {
            final route = boundedTownWalkRoute(area, 'visitor', slot,
                totalSlots: count, footOffsetX: offset.$1, footOffsetY: offset.$2);
            for (var ms = 0; ms < 12800; ms += 250) {
              final pose = townWalkPose(slot, Duration(milliseconds: ms),
                  totalSlots: count, route: route);
              expect(walkRegionContains(area, pose.x + offset.$1,
                  pose.y + offset.$2), isTrue, reason: '$area slot $slot');
            }
          }
        }
      }
    }
  });
  test('invalid region or slots fail', () {
    expect(() => boundedTownWalkRoute('hospital', 'visitor', 0,
        totalSlots: 1, footOffsetX: .04, footOffsetY: .045), throwsArgumentError);
    expect(() => boundedTownWalkRoute('plaza', 'visitor', 2,
        totalSlots: 1, footOffsetX: .04, footOffsetY: .045), throwsRangeError);
  });
}
