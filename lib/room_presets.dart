import 'room_inventory.dart';
import 'room_layout.dart';

/// A showroom layout uses the same furniture, positions and floor as MyRoom.
class RoomPreset {
  const RoomPreset({
    required this.id,
    required this.name,
    required this.theme,
    required this.description,
    required this.layout,
  });

  final String id;
  final String name;
  final String theme;
  final String description;
  final RoomLayout layout;
}

class RoomPresetQuote {
  RoomPresetQuote._(this.requiredCounts, this.missingCounts, this.total);

  factory RoomPresetQuote.forLayout(RoomLayout layout, RoomInventory inventory) {
    final requiredCounts = RoomInventory.placedCounts(layout);
    RoomLayout.validateSavedFurniture(layout, const []);
    final missing = <String, int>{};
    var total = 0;
    for (final entry in requiredCounts.entries) {
      final price = RoomInventory.buyPrice(entry.key);
      final quantity = entry.value - inventory.owned(entry.key);
      if (quantity <= 0) continue;
      missing[entry.key] = quantity;
      total += price * quantity;
    }
    return RoomPresetQuote._(
      Map.unmodifiable(requiredCounts), Map.unmodifiable(missing), total,
    );
  }

  final Map<String, int> requiredCounts;
  final Map<String, int> missingCounts;
  final int total;
}

typedef _Furniture = (RoomSlot, String, double, double);

RoomLayout _forestLayout(List<_Furniture> furniture) {
  var layout = const RoomLayout.initial().clearAll();
  layout = layout.choose(RoomSlot.floor, 'moss');
  for (final (slot, item, x, y) in furniture) {
    if (slot.fixed || slot.category != slot ||
        !slot.choices.containsKey(item)) {
      throw ArgumentError('Invalid showroom furniture: ${slot.name}/$item');
    }
    final pieces = layout.pieces(slot);
    final index = pieces.first.item == null ? 0 : pieces.length;
    if (index > 0) {
      layout = layout.duplicate(slot, index: index - 1);
    }
    layout = layout.choose(slot, item, index: index)
        .move(slot, x, y, index: index);
    final placed = layout.pieces(slot)[index];
    if (placed.x != x || placed.y != y) {
      throw ArgumentError('Showroom furniture outside scene: $item ($x, $y)');
    }
  }
  return layout;
}

final owlReadingRoom = RoomPreset(
  id: 'night_forest_owl_reading',
  name: 'ふくろうの読書室',
  theme: '夜の森',
  description: '月明かりの下で、ゆっくり本を読む夜の森。',
  layout: _forestLayout(const [
    (RoomSlot.trees, 'woodland_twisted_tree', .20, .27),
    (RoomSlot.trees, 'woodland_lantern_tree', .78, .36),
    (RoomSlot.branch, 'hanging_lights', .50, .17),
    (RoomSlot.ornament, 'owl_statue', .27, .48),
    (RoomSlot.ornament, 'woodland_owl_rock', .69, .56),
    (RoomSlot.seat, 'stump', .35, .65),
    (RoomSlot.ornament, 'moon_books', .50, .66),
    (RoomSlot.ornament, 'moon_books', .59, .77),
    (RoomSlot.shrubs, 'woodland_hydrangea', .14, .80),
    (RoomSlot.shrubs, 'woodland_hydrangea', .85, .78),
    (RoomSlot.light, 'woodland_firefly_jar', .62, .86),
    (RoomSlot.rocks, 'woodland_mossy_boulders', .80, .91),
    (RoomSlot.plants, 'woodland_glowing_mushrooms', .16, .93),
  ]),
);

final roomPresets = List<RoomPreset>.unmodifiable([owlReadingRoom]);
