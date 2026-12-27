import 'resident_collection.dart';
import 'town_walk.dart';

/// A seat is expressed in normalized coordinates of the daytime park artwork.
/// The two residents have distinct seats; no ownership or story flag is saved.
class ParkBench {
  const ParkBench({
    required this.resident,
    required this.seatX,
    required this.seatY,
    required this.approachX,
    required this.approachY,
    required this.sitMillis,
    required this.sleepEvery,
    required this.sleepDelayMillis,
    required this.seatedScale,
  });

  final TownResident resident;
  final double seatX, seatY, approachX, approachY;
  final int sitMillis;
  /// Zero means no sleep sprite. One in every N visits to the bench otherwise.
  final int sleepEvery;
  /// Time spent awake after sitting, before a scheduled nap.
  final int sleepDelayMillis;
  /// Compensates for the head size in the seated artwork, not its shorter body.
  final double seatedScale;

  static const walkMillis = 12800;
  static const approachMillis = 1800;
  int get cycleMillis => walkMillis + 2 * approachMillis + sitMillis;

  int cycleAt(int elapsed) => elapsed ~/ cycleMillis;

  String get folder => 'assets/characters/${resident.artFolder}_sitting';

  // Kamo's existing sheet was split before automatic alignment was added.
  // Use its measured first frame only, so detached effects cannot move him.
  double get spriteAnchorX => resident == TownResident.c057_kamo ? 164.5 / 288 : .5;
  double get spriteAnchorY => resident == TownResident.c057_kamo ? 268 / 288 : 264 / 288;

  /// Loop on the open path beside the bench, never on the seat itself.
  TownWalkRoute route(double footOffsetX, double footOffsetY) =>
      TownWalkRoute(approachX - footOffsetX, approachY - footOffsetY,
          width: .02, height: .01);

  ParkBenchPose pose({
    required int elapsed,
    required int slot,
    required int totalSlots,
    required double footOffsetX,
    required double footOffsetY,
    required bool talking,
    int? wokenCycle,
  }) {
    if (elapsed < 0) throw ArgumentError.value(elapsed, 'elapsed');
    final phase = elapsed % cycleMillis;
    final walkRoute = route(footOffsetX, footOffsetY);
    TownWalkPose stroll(int millis) => townWalkPose(slot,
        Duration(milliseconds: millis), totalSlots: totalSlots, route: walkRoute);
    if (phase < walkMillis) {
      return ParkBenchPose(stroll(phase));
    }
    final start = stroll(0);
    final targetX = seatX - footOffsetX;
    final targetY = seatY - footOffsetY;
    final sitStart = walkMillis + approachMillis;
    final sitEnd = sitStart + sitMillis;
    if (phase >= sitStart && phase < sitEnd) {
      final cycle = cycleAt(elapsed);
      final sleep = sleepEvery > 0 && cycle % sleepEvery == 0 &&
          phase - sitStart >= sleepDelayMillis &&
          wokenCycle != cycle && !talking;
      // Subtle expressions, not a continuous walking animation on the bench.
      final frame = resident == TownResident.c057_kamo ? 1
          : talking ? 2 : ((phase - sitStart) ~/ 2400) % 4 + 1;
      final number = frame.toString().padLeft(2, '0');
      final asset = sleep ? '$folder/sleep_front_01.webp'
          : '$folder/walk_front_$number.webp';
      return ParkBenchPose(TownWalkPose(x: targetX, y: targetY,
          direction: null, frame: 0), asset: asset, sleeping: sleep,
          visualScale: seatedScale);
    }
    final arriving = phase < sitStart;
    final fraction = arriving
        ? (phase - walkMillis) / approachMillis
        : 1 - (phase - sitEnd) / approachMillis;
    final direction = (targetX > start.x) == arriving
        ? WalkDirection.right : WalkDirection.left;
    return ParkBenchPose(TownWalkPose(
        x: start.x + (targetX - start.x) * fraction,
        y: start.y + (targetY - start.y) * fraction,
        direction: direction, frame: (phase ~/ 150) % 4));
  }
}

class ParkBenchPose {
  const ParkBenchPose(this.walk, {
    this.asset, this.sleeping = false, this.visualScale = 1.0,
  });
  final TownWalkPose walk;
  final String? asset;
  final bool sleeping;
  final double visualScale;
}

/// The seat coordinates are provisional, measured against the 941x1672
/// daytime park illustration. Each seat is dedicated to a different resident.
const parkBenches = <TownResident, ParkBench>{
  TownResident.bear: ParkBench(
    resident: TownResident.bear,
    seatX: .836, seatY: .716, approachX: .65, approachY: .718,
    sitMillis: 30000, sleepEvery: 3, sleepDelayMillis: 5000,
    seatedScale: 1.12,
  ),
  TownResident.c057_kamo: ParkBench(
    resident: TownResident.c057_kamo,
    seatX: .286, seatY: .677, approachX: .39, approachY: .672,
    sitMillis: 15000, sleepEvery: 0, sleepDelayMillis: 0,
    seatedScale: 1.0,
  ),
};
