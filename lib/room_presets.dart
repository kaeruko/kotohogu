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
  List<_Furniture> furniture,
) {
  var layout = const RoomLayout.initial().clearAll().switchStyle(style);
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
  description: '大木の家の前で、ふくろうと一緒に月の本を読もう。',
  // Leave the clearing visible. The night forest already has a moonlit floor.
  layout: _presetLayout(RoomStyle.forest, const [
    (RoomSlot.house, 'tree_house', 0.36, 0.35),
    (RoomSlot.trees, 'woodland_lantern_tree', 0.831, 0.347),
    (RoomSlot.shrubs, 'woodland_fern_shrub', 0.872, 0.435),
    (RoomSlot.shrubs, 'woodland_hydrangea', 0.744, 0.442),
    (RoomSlot.rocks, 'moss_rocks', 0.11, 0.45),
    (RoomSlot.plants, 'fern', 0.219, 0.45),
    (RoomSlot.seat, 'stump', 0.539, 0.603),
    (RoomSlot.ornament, 'moon_books', 0.539, 0.547),
    (RoomSlot.ornament, 'owl_statue', 0.664, 0.604),
    (RoomSlot.light, 'standing_lamp', 0.393, 0.565),
    (RoomSlot.shrubs, 'woodland_fern_shrub', 0.761, 0.595),
    (RoomSlot.seat, 'leaf_seat', 0.516, 0.691),
    (RoomSlot.ornament, 'woodland_hollow_log', 0.147, 0.837),
    (RoomSlot.plants, 'mushrooms', 0.26, 0.863),
    (RoomSlot.shrubs, 'woodland_fern_shrub', 0.109, 0.88),
    (RoomSlot.bed, 'log_bed', 0.746, 0.825),
    (RoomSlot.plants, 'fern', 0.883, 0.872),
    (RoomSlot.light, 'woodland_firefly_jar', 0.547, 0.854),
    (RoomSlot.shrubs, 'woodland_hydrangea', 0.107, 0.768),
    (RoomSlot.plants, 'woodland_glowing_mushrooms', 0.852, 0.475),
    (RoomSlot.rocks, 'woodland_mossy_boulders', 0.186, 0.755),
  ]),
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

final moonlitOwlRoom = RoomPreset(
  id: 'moonlit_owl',
  name: 'ふくろうの隠れ家',
  theme: '月夜の段々森',
  description: '石段をのぼると、ふくろうが本を読んでいるよ。読み終えたら、木のうろでおやすみ。',
  layout: _presetLayout(RoomStyle.moonlit, [
    for (final entry in moonlitFurniture.entries)
      (entry.value.slot, entry.key, entry.value.x, entry.value.y),
    (RoomSlot.plants, 'moonlit_mushrooms', 830 / 1024, 1348 / 1536),
  ]),
);

final roomPresets = List<RoomPreset>.unmodifiable([
  moonlitOwlRoom,
  owlReadingRoom,
  madoromiForestRoom,
]);
