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

RoomLayout _presetLayout(
  RoomStyle style,
  List<_Furniture> furniture, {
  String? floor,
}) {
  var layout = const RoomLayout.initial().clearAll().switchStyle(style);
  if (floor != null) layout = layout.choose(RoomSlot.floor, floor);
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
  layout: _presetLayout(RoomStyle.forest, const [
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
  ], floor: 'moss'),
);

// Positions are the centers in the original 1024 × 1536 layout.
final madoromiForestRoom = RoomPreset(
  id: 'madoromi_forest',
  name: 'おやすみくんのふるさと',
  theme: 'まどろみの森',
  description: 'おやすみくんが小さい頃に暮らした、のんびりお昼寝できる森。',
  layout: _presetLayout(RoomStyle.madoromi, const [
    (RoomSlot.trees, 'madoromi_sloth_tree', 258 / 1024, 265 / 1536),
    (RoomSlot.bed, 'madoromi_log_bed', 769 / 1024, 231 / 1536),
    (RoomSlot.plants, 'madoromi_daisies', 532 / 1024, 135 / 1536),
    (RoomSlot.light, 'madoromi_firefly_stump', 568 / 1024, 433 / 1536),
    (RoomSlot.pillow, 'madoromi_leaf_cushion', 828 / 1024, 464 / 1536),
    (RoomSlot.plants, 'madoromi_daisies', 128 / 1024, 550 / 1536),
    (RoomSlot.bed, 'madoromi_hammock', 266 / 1024, 712 / 1536),
    (RoomSlot.trees, 'madoromi_round_tree', 719 / 1024, 675 / 1536),
    (RoomSlot.plants, 'madoromi_daisies', 894 / 1024, 721 / 1536),
    (RoomSlot.shrubs, 'madoromi_hibiscus', 164 / 1024, 899 / 1536),
    (RoomSlot.shrubs, 'madoromi_hibiscus', 837 / 1024, 881 / 1536),
    (RoomSlot.trees, 'madoromi_round_tree', 189 / 1024, 1097 / 1536),
    (RoomSlot.rocks, 'madoromi_pond', 743 / 1024, 1112 / 1536),
    (RoomSlot.rocks, 'madoromi_fern_rock', 181 / 1024, 1348 / 1536),
    (RoomSlot.rocks, 'madoromi_fern_rock', 836 / 1024, 1348 / 1536),
    (RoomSlot.plants, 'madoromi_daisies', 493 / 1024, 1383 / 1536),
    (RoomSlot.rocks, 'madoromi_stepping_stone', 553 / 1024, 797 / 1536),
    (RoomSlot.rocks, 'madoromi_stepping_stone', 491 / 1024, 874 / 1536),
    (RoomSlot.rocks, 'madoromi_stepping_stone', 422 / 1024, 963 / 1536),
    (RoomSlot.rocks, 'madoromi_stepping_stone', 440 / 1024, 1077 / 1536),
    (RoomSlot.rocks, 'madoromi_stepping_stone', 408 / 1024, 1192 / 1536),
  ]),
);

final roomPresets = List<RoomPreset>.unmodifiable([
  owlReadingRoom,
  madoromiForestRoom,
]);
