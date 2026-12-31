import 'remote_furniture.dart';
import 'room_layout.dart';

/// Owned furniture counts, independent of the current room arrangement.
class RoomInventory {
  RoomInventory(Map<String, int> counts)
      : counts = Map.unmodifiable(counts) {
    for (final entry in this.counts.entries) {
      // Membership is not checked here: a save may hold a remote id from a
      // release that has not loaded yet, and it is validated against the
      // published catalog once it arrives (see validateSavedFurniture).
      if (entry.value <= 0) {
        throw ArgumentError.value(entry, 'counts', 'Invalid room inventory');
      }
    }
  }

  final Map<String, int> counts;

  /// Initial ownership matches the starting room plus both theme presets,
  /// so 初期配置 always has everything it needs from the start, on either
  /// background. Rooms furnished before the starting room changed still load.
  factory RoomInventory.initial() {
    final counts = <String, int>{};
    for (final layout in [
      const RoomLayout.initial(),
      const RoomLayout.starting(),
      RoomLayout.preset(RoomStyle.sunlit),
    ]) {
      for (final entry in placedCounts(layout).entries) {
        counts.update(
          entry.key,
          (owned) => owned > entry.value ? owned : entry.value,
          ifAbsent: () => entry.value,
        );
      }
    }
    return RoomInventory(counts);
  }

  int owned(String item) => counts[item] ?? 0;

  static bool isSurface(String item) =>
      RoomSlot.shared.any((slot) => slot.fixed && slot.choices.containsKey(item));

  /// One catalog entry per item, even if several categories share it.
  static Map<String, RoomSlot> get catalog => {
    for (final slot in RoomSlot.shared.toList().reversed)
      for (final item in slot.choices.keys) item: slot,
  };

  static int buyPrice(String item) {
    final remote = RemoteFurnitureCatalog.current?.item(item);
    if (remote != null) return remote.price;
    final slot = catalog[item];
    if (slot == null) throw ArgumentError.value(item, 'item');
    if (isSurface(item)) return 20;
    if (slot == RoomSlot.house || slot == RoomSlot.bed) return 60;
    if (slot == RoomSlot.seat || slot == RoomSlot.light) return 40;
    return 30;
  }

  static int sellPrice(String item) => buyPrice(item) ~/ 2;

  /// Surface patterns are reusable once owned; furniture consumes one copy
  /// per placement, including items shared by multiple categories.
  static Map<String, int> placedCounts(RoomLayout layout) {
    final result = <String, int>{};
    for (final slot in RoomSlot.shared) {
      for (final piece in layout.pieces(slot)) {
        final item = piece.item;
        if (item == null) continue;
        result[item] = slot.fixed ? 1 : (result[item] ?? 0) + 1;
      }
    }
    for (final item in layout.floorCells.values) {
      result[item] = 1;
    }
    return result;
  }

  bool allows(RoomLayout layout) => placedCounts(layout).entries.every(
        (entry) => owned(entry.key) >= entry.value,
      );

  RoomInventory acquire(String item, {int quantity = 1}) {
    if (quantity <= 0) throw ArgumentError.value(quantity, 'quantity');
    return RoomInventory({...counts, item: owned(item) + quantity});
  }

  RoomInventory remove(String item, RoomLayout layout, {int quantity = 1}) {
    if (quantity <= 0) throw ArgumentError.value(quantity, 'quantity');
    final remaining = owned(item) - quantity;
    if (remaining < (placedCounts(layout)[item] ?? 0)) {
      throw StateError('Not enough unplaced copies of $item');
    }
    final next = {...counts};
    if (remaining == 0) {
      next.remove(item);
    } else {
      next[item] = remaining;
    }
    return RoomInventory(next);
  }

  Map<String, int> toJson() => Map.of(counts);

  factory RoomInventory.fromJson(Object? data) {
    if (data is! Map) {
      throw const FormatException('Invalid room inventory');
    }
    final counts = <String, int>{};
    for (final entry in data.entries) {
      final key = entry.key;
      final value = entry.value;
      // Membership is not checked here: a save may hold a remote id from a
      // release that has not loaded yet, and it is validated against the
      // published catalog once it arrives (see validateSavedFurniture).
      if (key is! String || value is! int || value <= 0) {
        throw FormatException('Invalid inventory entry: ${entry.key}');
      }
      final item = RoomSlot.migrateRetiredIslandItem(key);
      counts.update(item, (count) => count + value, ifAbsent: () => value);
    }
    return RoomInventory(counts);
  }
}
