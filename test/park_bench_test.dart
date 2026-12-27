import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/park_bench.dart';
import 'package:future_lift/resident_collection.dart';

void main() {
  test('bench cycles walk, approach, sit, sleep, wake and return', () {
    final bear = parkBenches[TownResident.bear]!;
    ParkBenchPose pose(int ms, {bool talking = false, int? wake}) =>
        bear.pose(elapsed: ms, slot: 0, totalSlots: 2,
            footOffsetX: .04, footOffsetY: .045,
            talking: talking, wokenCycle: wake);
    expect(pose(0).asset, isNull);
    expect(pose(0).visualScale, 1.0);
    expect(pose(13700).walk.walking, isTrue);
    expect(pose(13700).visualScale, 1.0);
    final seated = pose(14600);
    expect(seated.asset, contains('006_kuma_sitting'));
    expect(seated.visualScale, 1.12);
    expect(seated.walk.x + .04, closeTo(bear.seatX, 1e-9));
    expect(seated.walk.y + .045, closeTo(bear.seatY, 1e-9));
    expect(pose(19599).sleeping, isFalse);
    expect(pose(19600).sleeping, isTrue);
    expect(pose(19600).asset, '${bear.folder}/sleep_front_01.webp');
    expect(pose(44599).sleeping, isTrue);
    expect(pose(44600).sleeping, isFalse);
    expect(pose(30000).sleeping, isTrue);
    expect(pose(30000).visualScale, 1.12);
    expect(pose(30000, talking: true).visualScale, 1.12);
    expect(pose(30000).walk.x, seated.walk.x);
    expect(pose(30000).walk.y, seated.walk.y);
    expect(pose(30000, talking: true).sleeping, isFalse);
    expect(pose(32000, wake: 0).sleeping, isFalse);
    expect(pose(45000).walk.walking, isTrue);
    expect(pose(45000).visualScale, 1.0);
    expect(pose(bear.cycleMillis).asset, isNull);
    expect(pose(bear.cycleMillis + 30000).sleeping, isFalse);
    expect(pose(bear.cycleMillis * 2 + 30000).sleeping, isFalse);
    expect(pose(bear.cycleMillis * 3 + 30000).sleeping, isTrue);
    expect(pose(bear.cycleMillis * 4 + 30000).sleeping, isFalse);
    expect(pose(bear.cycleMillis * 6 + 30000).sleeping, isTrue);
  });

  test('Kamo never sleeps, both seats have bundled sprites', () {
    final kamo = parkBenches[TownResident.c057_kamo]!;
    expect(kamo.seatX, isNot(parkBenches[TownResident.bear]!.seatX));
    for (var ms = 0; ms < kamo.cycleMillis * 2; ms += 150) {
      final pose = kamo.pose(elapsed: ms, slot: 1, totalSlots: 2,
          footOffsetX: .04, footOffsetY: .045, talking: false);
      expect(pose.sleeping, isFalse);
      expect(pose.visualScale, 1.0);
    }
    for (final bench in parkBenches.values) {
      for (var i = 1; i <= 4; i++) {
        final frame = i.toString().padLeft(2, '0');
        expect(File('${bench.folder}/walk_front_$frame.webp').existsSync(), isTrue);
      }
      if (bench.sleepEvery > 0) {
        expect(File('${bench.folder}/sleep_front_01.webp').existsSync(), isTrue);
      }
    }
  });
}
