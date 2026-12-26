enum RoomStyle {
  forest('夜の森'),
  sunlit('ひだまり');

  const RoomStyle(this.label);
  final String label;

  Iterable<RoomSlot> get slots => RoomSlot.values.where((s) => s.style == this);
}

/// Positions and sizes are fractions of the square scene, independent of the
/// screen size. The first choice is the initial decoration for each slot.
enum RoomSlot {
  house('おうち', .45, .39, .79, .40, {'tree_house': '大木の家', 'rock_house': '岩の家'}),
  floor('床', .5, .75, 1, .5, {
    'moss': '苔のじゅうたん',
    'fallen_leaves': '落ち葉',
    'stone_path': '石畳',
  }),
  bed('寝床', .31, .72, .48, .29, {
    'hammock': 'ハンモック',
    'log_bed': '丸太の寝床',
    'nest_bed': '巣のベッド',
  }),
  light('照明', .84, .59, .18, .28, {
    'standing_lamp': '森の街灯',
    'star_jar': '星のびん',
  }),
  seat('椅子', .71, .79, .29, .2, {
    'stump': '切り株',
    'leaf_seat': '葉の座布団',
    'check_cushion': 'クッション',
  }),
  plants('草花', .13, .56, .23, .2, {
    'mushrooms': '光るきのこ',
    'fern': 'シダ',
    'potted_plant': '鉢植え',
  }),
  ornament('小物', .46, .88, .17, .16, {
    'owl_statue': 'ふくろう',
    'moon_books': '月の本',
    'single_leaf': '一枚の葉',
  }),
  branch('枝飾り', .22, .115, .35, .22, {'hanging_lights': '枝の灯り'}),
  rocks('岩', .85, .92, .26, .16, {'moss_rocks': '苔むした岩'}),
  wall('壁紙', .5, .24, 1, .48, {
    'flower_wall': '小花柄',
    'panel_wall': '板張り',
    'brick_wall': '白れんが',
    'leaf_wall': '若葉柄',
  }, style: RoomStyle.sunlit),
  indoorFloor('床', .5, .74, 1, .52, {
    'pine_floor': '木の床',
    'herringbone_floor': '寄せ木',
    'stone_floor': '石の床',
    'tatami': 'たたみ',
  }, style: RoomStyle.sunlit),
  sofa('椅子', .325, .49, .46, .33, {
    'bear_sofa': 'くまのソファ',
    'gingham_chair': 'チェックの椅子',
  }, style: RoomStyle.sunlit),
  indoorBed('寝床', .755, .735, .47, .36, {
    'flower_bed': '花柄ベッド',
  }, style: RoomStyle.sunlit),
  table('テーブル', .405, .69, .27, .26, {
    'tea_table': 'お茶のテーブル',
  }, style: RoomStyle.sunlit),
  rug('ラグ', .49, .82, .55, .28, {
    'paw_rug': '肉球ラグ',
    'leaf_rug': '木の葉ラグ',
  }, style: RoomStyle.sunlit),
  storage('収納', .79, .421, .3, .39, {
    'ivy_bookcase': 'つたの本棚',
    'flower_chest': '花のたんす',
  }, style: RoomStyle.sunlit),
  window('窓', .39, .195, .33, .31, {
    'curtain_window': 'カーテンの窓',
  }, style: RoomStyle.sunlit),
  wallArt('壁飾り', .795, .135, .33, .215, {
    'bear_shelf': 'くまの飾り棚',
    'meadow_picture': '花畑の絵',
  }, style: RoomStyle.sunlit),
  lamp('照明', .1, .376, .15, .30, {
    'cream_lamp': '木のランプ',
  }, style: RoomStyle.sunlit),
  greenery('植物', .114, .72, .215, .29, {
    'monstera': 'モンステラ',
  }, style: RoomStyle.sunlit),
  plush('ぬいぐるみ', .536, .86, .17, .20, {
    'teddy': 'くま',
    'bunny': 'うさぎ',
    'penguin': 'ペンギン',
  }, style: RoomStyle.sunlit),
  pillow('クッション', .285, .87, .215, .18, {
    'flower_pillow': 'お花',
    'bear_pillow': 'くまの顔',
    'pink_pillow': '桃色チェック',
  }, style: RoomStyle.sunlit);

  const RoomSlot(
    this.label,
    this.x,
    this.y,
    this.width,
    this.height,
    this.items, {
    this.style = RoomStyle.forest,
  });
  final RoomStyle style;
  bool get fixed => this == floor || this == indoorFloor || this == wall;
  final String label;
  final double x, y, width, height;
  final Map<String, String> items;

  // Borrow compatible items while retaining the original asset folder and defaults.
  Map<String, String> get choices => switch (this) {
    RoomSlot.light => {...items, ...lamp.items},
    RoomSlot.lamp => {...items, ...light.items},
    RoomSlot.ornament => {...items, ...plush.items},
    RoomSlot.plush => {...items, ...ornament.items},
    _ => items,
  };
}

typedef RoomPiece = ({String? item, double x, double y});

class RoomLayout {
  const RoomLayout.initial() : style = RoomStyle.forest, _changes = const {};
  RoomLayout._(this.style, Map<RoomSlot, List<RoomPiece>> changes)
    : _changes = Map.unmodifiable(changes);

  final RoomStyle style;
  final Map<RoomSlot, List<RoomPiece>> _changes;
  bool get isInitial => style == RoomStyle.forest && _changes.isEmpty;

  RoomLayout switchStyle(RoomStyle next) =>
      style == next ? this : RoomLayout._(next, _changes);

  RoomLayout resetCurrent() => RoomLayout._(style, {
    for (final entry in _changes.entries)
      if (entry.key.style != style) entry.key: entry.value,
  });

  // A single empty entry remembers the last position when a category is empty.
  // Index zero also represents the original single-item save format.
  List<RoomPiece> pieces(RoomSlot slot) =>
      _changes[slot] ??
      List.unmodifiable([(item: slot.items.keys.first, x: slot.x, y: slot.y)]);

  RoomPiece operator [](RoomSlot slot) => pieces(slot).first;

  RoomLayout choose(RoomSlot slot, String? item, {int index = 0}) {
    if (item != null && !slot.choices.containsKey(item)) {
      throw ArgumentError.value(item, slot.name);
    }
    final placed = pieces(slot);
    final current = placed[index];
    if (current.item == item) return this;
    final updated = placed.toList();
    if (item == null && updated.length > 1) {
      updated.removeAt(index);
    } else {
      updated[index] = (item: item, x: current.x, y: current.y);
    }
    return _replace(slot, updated);
  }

  static RoomPiece _position(RoomSlot slot, String? item, double x, double y) =>
      (
        item: item,
        x: x.clamp(slot.width / 2, 1 - slot.width / 2),
        y: y.clamp(slot.height / 2, 1 - slot.height / 2),
      );

  RoomLayout move(RoomSlot slot, double x, double y, {int index = 0}) {
    if (slot.fixed) return this;
    final current = pieces(slot);
    final moved = _position(slot, current[index].item, x, y);
    if (current[index] == moved) return this;
    return _replace(slot, current.toList()..[index] = moved);
  }

  RoomLayout duplicate(RoomSlot slot, {int index = 0}) {
    if (slot.fixed) return this;
    final current = pieces(slot);
    final source = current[index];
    if (source.item == null) return choose(slot, slot.items.keys.first);
    // Prefer an adjacent spot. For large furniture, try the other side or
    // above/below before falling back to a partially overlapping position.
    final dx = slot.width;
    final dy = slot.height;
    var next = source;
    var best = -1.0;
    for (final (x, y) in [
      (dx, 0.0),
      (-dx, 0.0),
      (0.0, -dy),
      (0.0, dy),
      (dx, -dy),
      (-dx, -dy),
      (dx, dy),
      (-dx, dy),
    ]) {
      final candidate = _position(
        slot,
        source.item,
        source.x + x,
        source.y + y,
      );
      var space = 1.0;
      for (final other in current) {
        final gapX = (other.x - candidate.x) / dx;
        final gapY = (other.y - candidate.y) / dy;
        final distance = gapX * gapX + gapY * gapY;
        if (distance < space) space = distance;
      }
      if (space > best) {
        next = candidate;
        best = space;
      }
      if (best == 1) break;
    }
    return _replace(slot, [...current, next]);
  }

  RoomLayout _replace(RoomSlot slot, List<RoomPiece> pieces) {
    final changes = {..._changes, slot: List<RoomPiece>.unmodifiable(pieces)};
    if (pieces.length == 1 &&
        pieces.first == const RoomLayout.initial()[slot]) {
      changes.remove(slot);
    }
    return RoomLayout._(style, changes);
  }

  static Map<String, Object?> _encode(RoomPiece piece) => {
    'item': piece.item,
    'x': piece.x,
    'y': piece.y,
  };

  Map<String, Object> toJson() => {
    if (style != RoomStyle.forest) 'style': style.name,
    for (final entry in _changes.entries)
      entry.key.name: {
        ..._encode(entry.value.first),
        if (entry.value.length > 1)
          'extra': entry.value.skip(1).map(_encode).toList(),
      },
  };

  factory RoomLayout.fromJson(Object? data) {
    if (data is! Map) throw const FormatException('Invalid room layout');
    var layout = const RoomLayout.initial();
    if (data['style'] == RoomStyle.sunlit.name) {
      layout = layout.switchStyle(RoomStyle.sunlit);
    }
    for (final slot in RoomSlot.values) {
      if (!data.containsKey(slot.name)) continue;
      final first = data[slot.name];
      if (first is! Map) {
        throw FormatException('Invalid placement: ${slot.name}');
      }
      final extra = first['extra'] ?? const [];
      if (extra is! List || (slot.fixed && extra.isNotEmpty)) {
        throw FormatException('Invalid placement: ${slot.name}');
      }
      final pieces = <RoomPiece>[];
      for (final value in [first, ...extra]) {
        if (value is! Map ||
            !value.containsKey('item') ||
            value['x'] is! num ||
            value['y'] is! num) {
          throw FormatException('Invalid placement: ${slot.name}');
        }
        final item = value['item'];
        if (item == null && extra.isNotEmpty) {
          throw FormatException('Empty placement: ${slot.name}');
        }
        if (item != null && item is! String) {
          throw FormatException('Invalid item: ${slot.name}');
        }
        if (item != null && !slot.choices.containsKey(item)) continue;
        pieces.add(
          slot.fixed
              ? (item: item as String?, x: slot.x, y: slot.y)
              : _position(
                  slot,
                  item as String?,
                  (value['x'] as num).toDouble(),
                  (value['y'] as num).toDouble(),
                ),
        );
      }
      if (pieces.isNotEmpty) layout = layout._replace(slot, pieces);
    }
    return layout;
  }
}
