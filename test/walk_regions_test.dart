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
  test('plaza loops leave space for the tea stall owner throughout a walk', () {
    const count = 6;
    const owner = TownWalkRoute(.61, .59, stay: true);
    const reserved = (2, owner);
    const width = 941.0;
    const height = 1672.0;
    const size = 76.0;
    final routes = [
      for (var slot = 0; slot < count; slot++)
        boundedTownWalkRoute('plaza', 'visitor', slot,
            totalSlots: count, footOffsetX: size / 2 / width,
            footOffsetY: size / height, reserved: reserved),
    ];
    expect(routes[2], same(owner));
    for (var ms = 0; ms < 12800; ms += 150) {
      final poses = [
        for (var slot = 0; slot < count; slot++)
          townWalkPose(slot, Duration(milliseconds: ms),
              totalSlots: count, route: routes[slot]),
      ];
      for (var a = 0; a < count; a++) {
        if (a != reserved.$1) {
          expect(walkRegionContains('plaza', poses[a].x + size / 2 / width,
              poses[a].y + size / height), isTrue);
        }
        for (var b = a + 1; b < count; b++) {
          final dx = (poses[a].x - poses[b].x) * width;
          final dy = (poses[a].y - poses[b].y) * height;
          expect(dx * dx + dy * dy, greaterThanOrEqualTo(114 * 114),
              reason: 'slots $a/$b at ${ms}ms');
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
