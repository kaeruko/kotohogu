import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The room art lives in two-level category/theme folders. Flutter bundles
/// only the files directly inside a directory listed in pubspec.yaml, so a
/// missing leaf folder silently leaves its furniture without an image in
/// the shop and the room editor. One asset per leaf folder pins that.
void main() {
  testWidgets('bundled room furniture assets load', (tester) async {
    for (final asset in [
      'assets/room/furniture/rose_cottage/rose_blanket.png',
      'assets/room/furniture/sunlit/flower_wall.png',
      'assets/room/furniture/night_forest/log_bed.png',
      'assets/room/furniture/madoromi_forest/madoromi_grass.png',
      'assets/room/furniture/island/island_felt_round_house.png',
      'assets/room/nature/island/island_felt_storybook_tree.png',
      'assets/room/items/island/island_felt_block_tower.png',
      'assets/room/patterns/island/island_felt_clover.webp',
    ]) {
      final data = await rootBundle.load(asset);
      expect(data.lengthInBytes, greaterThan(0), reason: asset);
    }
  });
}
