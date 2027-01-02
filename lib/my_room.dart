import 'package:flutter/material.dart';

import 'home_skin.dart';
import 'remote_furniture.dart';
import 'room_item_image.dart';
import 'room_layout.dart';
import 'room_inventory.dart';

const _assets = 'assets/room/furniture/night_forest';
const _night = Color(0xff0a273a);
const _cream = Color(0xfffff3d2);

class MyRoom extends StatefulWidget {
  const MyRoom({
    super.key,
    required this.playerName,
    required this.initial,
    required this.inventory,
    required this.onSave,
  });

  final String playerName;
  final RoomLayout initial;
  final RoomInventory inventory;
  final Future<bool> Function(RoomLayout) onSave;

  @override
  State<MyRoom> createState() => _MyRoomState();
}

class _MyRoomState extends State<MyRoom> {
  late RoomLayout saved = widget.initial;
  late RoomLayout draft = saved;
  RoomSlot? selected;
  int selectedIndex = 0;
  bool saving = false;
  // The tile pasted onto floor cells. Null means tapping a cell lifts it.
  String? floorStamp;
  final _camera = TransformationController();

  void _resetCamera() => _camera.value = Matrix4.identity();

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }
  final categories = {for (final group in RoomCategory.values) group: GlobalKey()};

  void _switchStyle(RoomStyle style) {
    if (saving || style == draft.style) return;
    setState(() => draft = draft.switchStyle(style));
  }

  void _select(RoomSlot slot, [int index = 0]) {
    if (saving || (selected == slot && selectedIndex == index)) return;
    if (selected == null) {
      _resetCamera();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
    final group = RoomCategory.of(slot);
    final sameCategory = selected != null && RoomCategory.of(selected!) == group;
    setState(() {
      selected = slot;
      selectedIndex = index;
    });
    if (sameCategory) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = categories[group]!.currentContext;
      if (tab == null) return;
      Scrollable.ensureVisible(
        tab,
        alignment: .5,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  bool _canPlace(RoomLayout next) {
    if (widget.inventory.allows(next)) return true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('家具が足りないよ。だいくさんのお店で探してみよう。'),
      ));
    return false;
  }

  void _duplicate(RoomSlot slot) {
    if (saving || draft.pieces(slot)[selectedIndex].item == null) return;
    final next = draft.duplicate(slot, index: selectedIndex);
    if (!_canPlace(next)) return;
    setState(() {
      draft = next;
      selectedIndex = draft.pieces(slot).length - 1;
    });
  }

  void _flip(RoomSlot slot) {
    setState(() {
      draft = draft.flip(slot, index: selectedIndex);
    });
  }

  void _choose(RoomSlot slot, String? item) {
    if (saving) return;
    if (item != null && widget.inventory.owned(item) == 0) return;
    if (slot.category == RoomSlot.floor) {
      // Every floor pattern becomes the stamp; tap the floor to paste it.
      setState(() => floorStamp = item);
      return;
    }
    final next = draft.choose(slot, item, index: selectedIndex);
    if (!_canPlace(next)) return;
    setState(() {
      draft = next;
      if (selectedIndex >= draft.pieces(slot).length) selectedIndex--;
    });
  }

  // The catalog adds a new piece; only surfaces and removal replace the
  // selected entry. Ownership is checked against the final layout, so a
  // different item can be added even when every copy of the old one is placed.
  void _chooseGrouped(RoomSlot slot, RoomSlot target, String? item) {
    if (item == null || target.fixed) {
      _choose(slot, item);
      return;
    }
    if (saving || widget.inventory.owned(item) == 0) return;
    final pieces = draft.pieces(target);
    final next = pieces.first.item == null
        ? draft.choose(target, item)
        : draft.duplicate(target, index: slot == target
            ? selectedIndex : pieces.length - 1)
            .choose(target, item, index: pieces.length);
    if (!_canPlace(next)) return;
    setState(() {
      draft = next;
      selected = target;
      selectedIndex = next.pieces(target).length - 1;
    });
  }

  void _setFloorBase() {
    final next = draft.choose(RoomSlot.floor, floorStamp);
    if (_canPlace(next)) setState(() => draft = next);
  }

  void _clearFloorCells() {
    setState(() {
      draft = draft.clearFloorCells();
    });
  }

  void _stampFloor(int row, int col) {
    if (saving) return;
    final next = draft.stampFloor(row, col, floorStamp);
    if (_canPlace(next)) setState(() => draft = next);
  }

  void _cancel() => setState(() {
    draft = saved;
    floorStamp = null;
    selected = null;
  });

  Future<void> _save() async {
    if (!_canPlace(draft)) return;
    setState(() => saving = true);
    final success = identical(draft, saved) || await widget.onSave(draft);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (success) {
        saved = draft;
        selected = null;
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(success ? 'もようがえを保存しました' : '保存できませんでした。'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final slot = selected;
    final editing = slot != null;
    return PopScope(
      canPop: !editing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !saving) _cancel();
      },
      child: Scaffold(
        backgroundColor: _night,
        appBar: AppBar(
          backgroundColor: _night,
          foregroundColor: _cream,
          leading: editing
              ? IconButton(
                  tooltip: 'キャンセル',
                  onPressed: saving ? null : _cancel,
                  icon: const Icon(Icons.close_rounded),
                )
              : const BackButton(),
          title: editing
              ? PopupMenuButton<RoomStyle>(
                  key: const ValueKey('room-background-menu'),
                  tooltip: '背景を選ぶ',
                  enabled: !saving,
                  initialValue: draft.style,
                  onSelected: _switchStyle,
                  itemBuilder: (context) => [
                    for (final style in RoomStyle.values)
                      PopupMenuItem(value: style, child: Text(style.label)),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(
                        '背景：${draft.style.label}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16),
                      )),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                )
              : Text(
                  '${widget.playerName}の部屋',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
          centerTitle: true,
          actions: [
            if (editing)
              TextButton(
                key: const ValueKey('save-room'),
                onPressed: saving ? null : _save,
                style: TextButton.styleFrom(foregroundColor: _cream),
                child: Text(saving ? '保存中' : '保存'),
              )
            else
              IconButton(
                tooltip: '表示をリセット',
                onPressed: _resetCamera,
                icon: const Icon(Icons.fit_screen_rounded),
              ),
          ],
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_night, Color(0xff184955), _night],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: LayoutBuilder(
                  builder: (context, limits) {
                    final landscape =
                        limits.maxWidth > limits.maxHeight &&
                        limits.maxWidth > 520;
                    final scene = _RoomScene(
                      layout: draft,
                      selected: selected,
                      selectedIndex: selectedIndex,
                      onSelect: _select,
                      onStampFloor: _stampFloor,
                      onMove: (slot, index, delta) {
                        if (!saving) {
                          final piece = draft.pieces(slot)[index];
                          setState(
                            () => draft = draft.move(
                              slot,
                              piece.x + delta.dx,
                              piece.y + delta.dy,
                              index: index,
                            ),
                          );
                        }
                      },
                    );
                    final controls = editing
                        ? IgnorePointer(ignoring: saving, child: _editor(slot))
                        : FilledButton.icon(
                            key: const ValueKey('edit-room'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _cream,
                              foregroundColor: wood,
                              side: const BorderSide(color: gold, width: 2),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 13,
                              ),
                            ),
                            onPressed: () => _select(RoomSlot.shared.first),
                            icon: const Icon(Icons.chair_rounded),
                            label: const Text(
                              'もようがえ',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 17,
                              ),
                            ),
                          );
                    return Flex(
                      direction: landscape ? Axis.horizontal : Axis.vertical,
                      children: [
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: AspectRatio(
                                aspectRatio: RoomLayout.sceneAspectRatio,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black38,
                                        blurRadius: 14,
                                        offset: Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  foregroundDecoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(color: gold, width: 2),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(22),
                                    child: SizedBox.expand(
                                      key: const ValueKey('room-scene'),
                                      child: editing
                                          ? scene
                                          : InteractiveViewer(
                                              transformationController: _camera,
                                              minScale: 1,
                                              maxScale: 2.5,
                                              child: scene,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (landscape)
                          SizedBox(
                            width: limits.maxWidth * .49,
                            child: SingleChildScrollView(
                              child: Center(child: controls),
                            ),
                          )
                        else
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: limits.maxHeight * .45,
                            ),
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: controls,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _editor(RoomSlot slot) {
    final group = RoomCategory.of(slot);
    final itemSlots = group.itemSlots(slot);
    final pieces = draft.pieces(slot);
    final current = pieces[selectedIndex].item;
    final spot = draft.style == RoomStyle.moonlit
        ? moonlitFurniture[current] : null;
    final choices = [
      ...itemSlots.keys.where((item) => widget.inventory.owned(item) > 0),
      null,
    ];
    return DecoratedBox(
      decoration: parchment(),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (spot != null && pieces.indexWhere((p) => p.item == current) == selectedIndex) ...[
                  IconButton(
                    key: const ValueKey('moonlit-return'),
                    tooltip: '定位置に戻す',
                    icon: const Icon(Icons.my_location, color: wood),
                    onPressed: () => setState(() {
                      draft = draft.move(slot, spot.x, spot.y, index: selectedIndex);
                      if (draft.pieces(slot)[selectedIndex].flipped) {
                        draft = draft.flip(slot, index: selectedIndex);
                      }
                    }),
                  ),
                  const Spacer(),
                ],
                TextButton.icon(
                  key: const ValueKey('clear-room'),
                  onPressed: () => setState(() {
                    draft = draft.clearAll();
                    selectedIndex = 0;
                  }),
                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                  label: const Text('全部外す'),
                  style: TextButton.styleFrom(
                    foregroundColor: wood,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    final next = draft.resetCurrent();
                    final skipped = RoomInventory.placedCounts(next).keys
                        .where((item) => widget.inventory.owned(item) == 0);
                    setState(() {
                      draft = next.withoutUnownedItems(
                        (item) => widget.inventory.owned(item) > 0,
                      );
                      floorStamp = null;
                      selectedIndex = 0;
                    });
                    if (skipped.isNotEmpty) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(
                          content: Text(
                            '持ってない家具は外したままにしたよ。だいくさんのお店で探してみよう。',
                          ),
                        ));
                    }
                  },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('初期配置'),
                  style: TextButton.styleFrom(
                    foregroundColor: wood,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in RoomCategory.values)
                    Padding(
                      key: categories[category],
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ChoiceChip(
                        key: ValueKey('category-${category.name}'),
                        label: Text(category.label),
                        showCheckmark: false,
                        selected: category == group,
                        selectedColor: gold,
                        backgroundColor: Colors.transparent,
                        labelStyle: const TextStyle(
                          color: wood,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) {
                          if (category != group) _select(category.slots.first);
                        },
                      ),
                    ),
                ],
              ),
            ),
            LayoutBuilder(
              builder: (context, limits) {
                final width = (limits.maxWidth / choices.length).clamp(
                  78.0,
                  118.0,
                );
                return SingleChildScrollView(
                  key: ValueKey(group),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in choices)
                        SizedBox(
                          width: width,
                          child: _Choice(
                            item: item,
                            label: item == null
                                ? 'はずす'
                                : itemSlots[item]!.choices[item]!,
                            active: slot.category == RoomSlot.floor
                                ? item == floorStamp
                                : current == item,
                            onTap: () => _chooseGrouped(
                              slot, item == null ? slot : itemSlots[item]!, item,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            Row(
              children: [
                if (pieces.length > 1)
                  Expanded(
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: '前の家具',
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => _select(
                            slot,
                            (selectedIndex - 1) % pieces.length,
                          ),
                        ),
                        Flexible(
                          child: FittedBox(
                            child: Text(
                              '${selectedIndex + 1} / ${pieces.length}',
                              style: const TextStyle(
                                color: wood,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '次の家具',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _select(
                            slot,
                            (selectedIndex + 1) % pieces.length,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Expanded(
                    child: slot.category == RoomSlot.floor
                        ? const SizedBox.shrink()
                        : Text(
                            slot.fixed
                                ? '${slot.label}の柄を選んでね'
                                : 'ドラッグで移動',
                            style: const TextStyle(fontSize: 12, color: wood),
                          ),
                  ),
                if (slot.category == RoomSlot.floor) ...[
                  OutlinedButton(
                    key: const ValueKey('set-floor-base'),
                    onPressed: saving ? null : _setFloorBase,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: wood,
                      side: const BorderSide(color: gold, width: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(floorStamp == null ? '土台をはずす' : '土台にする'),
                  ),
                  if (draft.floorCells.isNotEmpty)
                    TextButton(
                      key: const ValueKey('clear-floor-cells'),
                      onPressed: saving ? null : _clearFloorCells,
                      style: TextButton.styleFrom(
                        foregroundColor: wood,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('貼った分を消す'),
                    ),
                ],
                if (!slot.fixed && current != null)
                  OutlinedButton.icon(
                    key: const ValueKey('flip-room-item'),
                    onPressed: () => _flip(slot),
                    icon: const Icon(Icons.flip, size: 18),
                    label: const Text('反転'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: pieces[selectedIndex].flipped
                          ? _cream
                          : wood,
                      backgroundColor:
                          pieces[selectedIndex].flipped ? wood : null,
                      side: const BorderSide(color: gold, width: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
                if (!slot.fixed)
                  FilledButton.icon(
                    key: const ValueKey('add-room-item'),
                    onPressed: saving || current == null ||
                        !widget.inventory.allows(draft.duplicate(slot, index: selectedIndex))
                        ? null : () => _duplicate(slot),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('追加'),
                    style: FilledButton.styleFrom(
                      backgroundColor: wood,
                      foregroundColor: _cream,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),

              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.item,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String? item;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    button: true,
    child: GestureDetector(
      key: ValueKey('choose-${item ?? 'none'}'),
      onTap: onTap,
      child: Container(
        width: 112,
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: active ? const Color(0xffffe5a5) : const Color(0xfffff9eb),
          border: Border.all(color: active ? wood : gold, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 54,
              child: item == null
                  ? const Center(child: Icon(Icons.block_outlined, color: wood))
                  : Image(
                      image: roomItemImageProvider(item!),
                      excludeFromSemantics: true,
                      errorBuilder: roomItemImageError,
                    ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(
                  color: wood,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// New 256px square floor textures repeat without stretching or mirroring.
class _TiledFloor extends StatelessWidget {
  const _TiledFloor({super.key, required this.item, this.semanticLabel});

  final String item;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tileSize = constraints.maxWidth / 4;
      if (tileSize <= 0 || constraints.maxHeight <= 0) {
        return const SizedBox.shrink();
      }
      // The generic Image constructor has no `scale`, so the tile size is
      // set through the asset/network constructor instead.
      final remote = RemoteFurnitureCatalog.current?.item(item);
      if (remote == null) {
        return Image.asset(
          RoomSlot.assetPath(item),
          key: const ValueKey('room-floor-texture'),
          scale: 256 / tileSize,
          fit: BoxFit.none,
          repeat: ImageRepeat.repeat,
          alignment: Alignment.topLeft,
          gaplessPlayback: true,
          semanticLabel: semanticLabel,
          excludeFromSemantics: semanticLabel == null,
        );
      }
      return Image.network(
        remoteFurnitureSpriteUri(
          RemoteFurnitureCatalog.current!.baseUri,
          remote,
        ).toString(),
        key: const ValueKey('room-floor-texture'),
        scale: 256 / tileSize,
        fit: BoxFit.none,
        repeat: ImageRepeat.repeat,
        alignment: Alignment.topLeft,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
        // A failed tile stays blank instead of repeating an error icon.
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    },
  );
}

// Older floor images are rendered as square cells too. Forest swatches
// have transparent margins, so crop their centers and mirror adjacent cells.
class _LegacyForestFloor extends StatelessWidget {
  const _LegacyForestFloor({required this.item});

  final String item;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tileSize = constraints.maxWidth / 4;
      if (tileSize <= 0 || constraints.maxHeight <= 0) {
        return const SizedBox.shrink();
      }
      final rows = (constraints.maxHeight / tileSize).ceil();
      return Stack(
        key: const ValueKey('legacy-floor-tiles'),
        clipBehavior: Clip.hardEdge,
        children: [
          for (var row = 0; row < rows; row++)
            for (var column = 0; column < 4; column++)
              Positioned(
                left: column * tileSize,
                top: row * tileSize,
                width: tileSize,
                height: tileSize,
                child: _SquareFloorCell(item: item, row: row, column: column),
              ),
        ],
      );
    },
  );
}

class _SquareFloorCell extends StatelessWidget {
  const _SquareFloorCell({
    required this.item,
    required this.row,
    required this.column,
  });

  final String item;
  final int row;
  final int column;

  @override
  Widget build(BuildContext context) {
    final forestSwatch = RoomSlot.isLegacyForestFloor(item);
    return ClipRect(
      child: Transform.flip(
        flipX: forestSwatch && column.isOdd,
        flipY: forestSwatch && row.isOdd,
        child: Transform.scale(
          scale: forestSwatch ? 1.4 : 1.0,
          child: Image(
            image: roomItemImageProvider(item),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({
    required this.slot,
    required this.item,
    required this.active,
    required this.onTap,
  });
  final RoomSlot slot;
  final String item;
  final bool active;
  // Null when the parent handles taps, as the floor does for stamping.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: ValueKey('room-${slot.name}'),
    onTap: onTap,
    child: Container(
      foregroundDecoration: BoxDecoration(
        border: active ? Border.all(color: gold, width: 3) : null,
      ),
      child: Semantics(
        label: slot.choices[item],
        child: slot == RoomSlot.floor
            ? (RoomSlot.isNativeFloorTile(item)
                ? _TiledFloor(item: item)
                : _LegacyForestFloor(item: item))
                : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final flipped in [false, true])
                    Expanded(
                      child: Transform.flip(
                        flipX: flipped,
                        child: Image(
                          image: roomItemImageProvider(item),
                          fit: slot == RoomSlot.floor
                              ? BoxFit.cover
                              : BoxFit.fill,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    ),
  );
}

typedef _Placement = ({RoomSlot slot, int index, RoomPiece piece});

// Stamped tiles sit on top of the base floor, one per grid cell.
class _FloorCellOverlay extends StatelessWidget {
  const _FloorCellOverlay({required this.cells, required this.tileSize});

  final Map<int, String> cells;
  final double tileSize;

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty || tileSize <= 0) return const SizedBox.shrink();
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final cell in cells.entries)
          Positioned(
            key: ValueKey('room-floor-cell-${cell.key}'),
            left: (cell.key % RoomLayout.floorColumns) * tileSize,
            top: (cell.key ~/ RoomLayout.floorColumns) * tileSize,
            width: tileSize,
            height: tileSize,
            child: _SquareFloorCell(
              item: cell.value,
              row: cell.key ~/ RoomLayout.floorColumns,
              column: cell.key % RoomLayout.floorColumns,
            ),
          ),
      ],
    );
  }
}

/// Read-only rendering of a showroom using exactly the MyRoom scene.
class RoomPreview extends StatelessWidget {
  const RoomPreview({super.key, required this.layout});
  final RoomLayout layout;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: RoomLayout.sceneAspectRatio,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: IgnorePointer(
        child: _RoomScene(
          layout: layout,
          selected: null,
          selectedIndex: 0,
          onSelect: (_, _) {},
          onMove: (_, _, _) {},
          onStampFloor: (_, _) {},
        ),
      ),
    ),
  );
}

class _RoomScene extends StatelessWidget {
  const _RoomScene({
    required this.layout,
    required this.selected,
    required this.selectedIndex,
    required this.onSelect,
    required this.onMove,
    required this.onStampFloor,
  });
  final RoomLayout layout;
  final RoomSlot? selected;
  final int selectedIndex;
  final void Function(RoomSlot, int) onSelect;
  final void Function(RoomSlot, int, Offset) onMove;
  final void Function(int row, int col) onStampFloor;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      final floor = layout[RoomSlot.floor].item;
      final wall = layout[RoomSlot.wall].item;
      final naturalFloor = RoomSlot.floor.items.containsKey(floor);
      final placements = [
        for (final slot in RoomSlot.shared)
          if (!slot.fixed)
            for (final (index, piece) in layout.pieces(slot).indexed)
              if (piece.item != null) (slot: slot, index: index, piece: piece),
      ];
      // Promote the selected copy within its layer so a covered piece can be dragged.
      double depth(_Placement p) {
        final active = p.slot == selected && p.index == selectedIndex;
        if (p.slot == RoomSlot.rug) return active ? -1 : -2;
        if (RoomSlot.plush.items.containsKey(p.piece.item)) {
          return active ? 4 : 3;
        }
        return active ? 2 : p.piece.y + p.slot.placementSizeFor(p.piece.item).height / 2;
      }

      placements.sort((a, b) {
        final order = depth(a).compareTo(depth(b));
        if (order != 0) return order;
        final category = a.slot.index.compareTo(b.slot.index);
        return category == 0 ? a.index.compareTo(b.index) : category;
      });
      return Stack(
        fit: StackFit.expand,
        children: [
          if (layout.style == RoomStyle.forest)
            Image.asset(
              '$_assets/clearing.png',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            )
          else if (layout.style == RoomStyle.moonlit)
            Image.asset(
              'assets/room/furniture/moonlit_grove/moonlit_terraces.webp',
              key: const ValueKey('moonlit-terraces'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            )
          else if (layout.style == RoomStyle.madoromi)
            Image.asset(
              'assets/room/furniture/madoromi_forest/madoromi_grass.png',
              key: const ValueKey('madoromi-grass-background'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            )
          else
            const ColoredBox(color: Color(0xffffebcd)),
          if (wall != null)
            Positioned.fill(
              bottom: height * (1 - RoomLayout.wallFraction),
              child: _Surface(
                slot: RoomSlot.wall,
                item: wall,
                active: selected == RoomSlot.wall,
                onTap: () => onSelect(RoomSlot.wall, 0),
              ),
            ),
          if (floor != null)
            Positioned.fill(
              top: height * (naturalFloor && wall == null
                  ? .26
                  : RoomLayout.wallFraction),
              child: LayoutBuilder(
                builder: (context, floorLimits) {
                  final tileSize =
                      floorLimits.maxWidth / RoomLayout.floorColumns;
                  final rows = tileSize <= 0
                      ? 1
                      : (floorLimits.maxHeight / tileSize).ceil();
                  final overlay = _FloorCellOverlay(
                    cells: layout.floorCells,
                    tileSize: tileSize,
                  );
                  final base = naturalFloor && wall == null
                      ? (RoomSlot.isNativeFloorTile(floor)
                          ? _TiledFloor(
                              key: const ValueKey('room-floor'),
                              item: floor,
                              semanticLabel: RoomSlot.floor.choices[floor],
                            )
                          : Semantics(
                              key: const ValueKey('room-floor'),
                              label: RoomSlot.floor.choices[floor],
                              child: _LegacyForestFloor(item: floor),
                            ))
                      : _Surface(
                          slot: RoomSlot.floor,
                          item: floor,
                          active: selected == RoomSlot.floor,
                          onTap: null,
                        );
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: tileSize <= 0
                        ? null
                        : (details) {
                            final position = details.localPosition;
                            final col = (position.dx / tileSize)
                                .floor()
                                .clamp(0, RoomLayout.floorColumns - 1);
                            final row = (position.dy / tileSize)
                                .floor()
                                .clamp(0, rows - 1);
                            if (selected == RoomSlot.floor) {
                              onStampFloor(row, col);
                            } else {
                              onSelect(RoomSlot.floor, 0);
                            }
                          },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (naturalFloor && wall == null)
                          ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (rect) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.white,
                                Colors.white,
                              ],
                              stops: [0, .16, 1],
                            ).createShader(rect),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [base, overlay],
                            ),
                          )
                        else
                          Stack(
                            fit: StackFit.expand,
                            children: [base, overlay],
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          if (placements.any((p) => moonlitFurniture.containsKey(p.piece.item)))
            IgnorePointer(child: CustomPaint(painter: _GroveLighting(layout))),
          for (final (:slot, :index, :piece) in placements)
            Positioned(
              key: ValueKey(
                index == 0 ? 'room-${slot.name}' : 'room-${slot.name}-$index',
              ),
              left: (piece.x - slot.placementSizeFor(piece.item).width / 2) * width,
              top: (piece.y - slot.placementSizeFor(piece.item).height / 2) * height,
              width: slot.placementSizeFor(piece.item).width * width,
              height: slot.placementSizeFor(piece.item).height * height,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(slot, index),
                onPanStart: selected == null
                    ? null
                    : (_) => onSelect(slot, index),
                onPanUpdate: selected == null
                    ? null
                    : (details) => onMove(
                        slot,
                        index,
                        Offset(details.delta.dx / width, details.delta.dy / height),
                      ),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: selected == slot && selectedIndex == index
                        ? Border.all(color: gold, width: 2)
                        : null,
                  ),
                  child: Transform.flip(
                    flipX: piece.flipped,
                    child: Image(
                      image: roomItemImageProvider(piece.item!),
                      semanticLabel: slot.choices[piece.item],
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: roomItemImageError,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

// Cast the light on the ground behind the movable sprites, including when
// mirrored. The overlay does not intercept taps or change the hit boxes.
class _GroveLighting extends CustomPainter {
  const _GroveLighting(this.layout);
  final RoomLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    const amber = Color(0x99ffb42b);
    const blue = Color(0x882fddff);
    final paint = Paint();
    for (final slot in RoomSlot.shared) {
      for (final piece in layout.pieces(slot)) {
        final item = piece.item;
        if (!moonlitFurniture.containsKey(item)) continue;
        final bounds = slot.placementSizeFor(item);
        final w = bounds.width * size.width;
        final h = bounds.height * size.height;
        canvas.save();
        canvas.translate(piece.x * size.width, piece.y * size.height);
        if (piece.flipped) canvas.scale(-1, 1);

        void glow(double x, double y, double radius, Color color) {
          final rect = Rect.fromCircle(
            center: Offset((x - .5) * w, (y - .5) * h),
            radius: radius * w,
          );
          paint.shader = RadialGradient(
            colors: [color, color.withAlpha(0)],
          ).createShader(rect);
          canvas.drawOval(rect, paint);
        }

        if (item != 'moonlit_hammock') {
          canvas.save();
          canvas.translate(0, h * .43);
          canvas.scale(1, .18);
          glow(.5, .5, .59, const Color(0xc0091612));
          canvas.restore();
        }
        switch (item) {
          case 'moonlit_hammock':
            glow(.12, .52, .124, amber);
            glow(.88, .52, .124, amber);
          case 'moonlit_desk':
            glow(.39, .32, .30, amber);
          case 'moonlit_door':
            glow(.85, .30, .43, amber);
          case 'moonlit_nook':
            glow(.61, .95, .42, const Color(0x66ffbe54));
          case 'moonlit_jar':
            glow(.50, .63, 1.22, amber);
          case 'moonlit_mushrooms':
            glow(.45, .55, .89, blue);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_GroveLighting oldDelegate) => oldDelegate.layout != layout;
}
