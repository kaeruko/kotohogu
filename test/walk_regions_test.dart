import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/town.dart' show plazaMarcheFootRect;
import 'package:future_lift/town_walk.dart';

void main() {
  test('ordinary walks stay inside configured foot regions', () {
    for (final area in ['plaza','park','park_night','shopping','village','library']) {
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
  test('open tea stall excludes complete walking loops, even when unattended', () {
    const count = 6;
    const owner = TownWalkRoute(.61, .59, stay: true);
    final obstacle = plazaMarcheFootRect;
    // The counter and the right-hand path stay clear, not only the artwork.
    expect(obstacle.contains(const Offset(.65, .64)), isTrue);
    expect(obstacle.contains(const Offset(.80, .60)), isTrue);
    expect(obstacle.contains(const Offset(.52, .70)), isTrue);
    for (final offset in [(76 / 2 / 941, 76 / 1672), (.07, .18)]) {
      TownWalkRoute route(int slot, {Rect? excluded, (int, TownWalkRoute)? reserved}) =>
          boundedTownWalkRoute('plaza', '057_kamo', slot,
              totalSlots: count, footOffsetX: offset.$1,
              footOffsetY: offset.$2, reserved: reserved,
              excludedFootRect: excluded);
      bool overlaps(TownWalkRoute r) => Rect.fromLTWH(
          r.x + offset.$1, r.y + offset.$2, r.width, r.height).overlaps(obstacle);
      // The ordinary right-hand path is available when the stall is closed.
      final closed = [for (var slot = 0; slot < count; slot++) route(slot)];
      expect(closed.any(overlaps), isTrue);
      for (final reserved in <(int, TownWalkRoute)?>[null, (2, owner)]) {
        for (var slot = 0; slot < count; slot++) {
          final r = route(slot, excluded: obstacle, reserved: reserved);
          if (slot == reserved?.$1) {
            expect(r, same(owner));
            continue;
          }
          expect(overlaps(r), isFalse);
          for (var ms = 0; ms < 12800; ms += 150) {
            final pose = townWalkPose(slot, Duration(milliseconds: ms),
                totalSlots: count, route: r);
            final x = pose.x + offset.$1;
            final y = pose.y + offset.$2;
            expect(walkRegionContains('plaza', x, y), isTrue);
            expect(x < obstacle.left || x > obstacle.right ||
                y < obstacle.top || y > obstacle.bottom, isTrue);
          }
        }
      }
      // Opening the stall must not poison the cached closed-stall layout.
      for (var slot = 0; slot < count; slot++) {
        expect(route(slot), same(closed[slot]));
      }
    }
  });
  test('night park excludes the old flowerbed route and painted obstacles', () {
    // Points measured against the 941x1672 night illustration.
    for (final (x, y) in [(0.55, 0.47), (0.48, 0.49),
        (0.68, 0.61), (0.85, 0.54), (0.25, 0.67), (0.85, 0.70)]) {
      expect(walkRegionContains('park_night', x, y), isFalse);
    }
    expect(walkRegionContains('park', .55, .47), isTrue);
    for (final (x, y) in [(.55, .54), (.46, .61), (.50, .70), (.50, .77)]) {
      expect(walkRegionContains('park_night', x, y), isTrue);
    }
    // Favorite spots belong to the daytime playground, not the night artwork.
    for (final id in ['002_usagi', '005_risu', '026_farmer',
        '027_daydreamer', '057_kamo']) {
      for (var slot = 0; slot < 5; slot++) {
        final route = boundedTownWalkRoute('park_night', id, slot,
            totalSlots: 5, footOffsetX: .04, footOffsetY: .045);
        for (var ms = 0; ms < 12800; ms += 150) {
          final pose = townWalkPose(slot, Duration(milliseconds: ms),
              totalSlots: 5, route: route);
          expect(walkRegionContains('park_night', pose.x + .04,
              pose.y + .045), isTrue);
        }
      }
    }
  });
  test('village walkers stay off the salon house roof', () {
    // The road in front of the right house runs below its roof and door;
    // a walker at the old top edge stood on the roof with its whole body.
    // Points measured against the 756x1344 village illustration.
    for (final (x, y) in [(0.75, 0.44), (0.85, 0.44), (0.90, 0.44),
        (0.85, 0.46)]) {
      expect(walkRegionContains('village', x, y), isFalse);
    }
    for (final (x, y) in [(0.85, 0.50), (0.80, 0.52)]) {
      expect(walkRegionContains('village', x, y), isTrue);
    }
  });
  test('invalid region or slots fail', () {
    expect(() => boundedTownWalkRoute('hospital', 'visitor', 0,
        totalSlots: 1, footOffsetX: .04, footOffsetY: .045), throwsArgumentError);
    expect(() => boundedTownWalkRoute('plaza', 'visitor', 2,
        totalSlots: 1, footOffsetX: .04, footOffsetY: .045), throwsRangeError);
  });
}
