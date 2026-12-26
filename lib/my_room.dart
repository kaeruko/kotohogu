import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'home_skin.dart';
import 'room_layout.dart';

const _assets = 'assets/room/night_forest';
final _indoorItems = RoomStyle.sunlit.slots
    .expand((slot) => slot.items.keys)
    .toSet();
String _asset(String id) => _indoorItems.contains(id)
    ? 'assets/room/sunlit/$id.png'
    : '$_assets/$id.png';
const _night = Color(0xff0a273a);
const _cream = Color(0xfffff3d2);

class MyRoom extends StatefulWidget {
  const MyRoom({
    super.key,
    required this.playerName,
    required this.initial,
    required this.onSave,
  });

  final String playerName;
  final RoomLayout initial;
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
  final categories = {for (final slot in RoomSlot.values) slot: GlobalKey()};

  void _switchStyle(RoomStyle style) {
    if (saving || style == draft.style) return;
    setState(() {
      draft = draft.switchStyle(style);
      selected = null;
    });
    _select(draft.style.slots.first);
  }

  void _select(RoomSlot slot, [int index = 0]) {
    if (saving || (selected == slot && selectedIndex == index)) return;
    if (selected == null) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final sameCategory = selected == slot;
    setState(() {
      selected = slot;
      selectedIndex = index;
    });
    if (sameCategory) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tab = categories[slot]!.currentContext;
      if (tab == null) return;
      Scrollable.ensureVisible(
        tab,
        alignment: .5,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  void _duplicate(RoomSlot slot) {
    setState(() {
      draft = draft.duplicate(slot, index: selectedIndex);
      selectedIndex = draft.pieces(slot).length - 1;
    });
  }

  void _choose(RoomSlot slot, String? item) {
    setState(() {
      draft = draft.choose(slot, item, index: selectedIndex);
      if (selectedIndex >= draft.pieces(slot).length) selectedIndex--;
    });
  }

  void _cancel() => setState(() {
    draft = saved;
    selected = null;
  });

  Future<void> _save() async {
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
              ? SegmentedButton<RoomStyle>(
                  segments: [
                    for (final style in RoomStyle.values)
                      ButtonSegment(
                        value: style,
                        label: FittedBox(child: Text(style.label)),
                      ),
                  ],
                  showSelectedIcon: false,
                  selected: {draft.style},
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: _cream,
                    selectedForegroundColor: wood,
                    foregroundColor: _cream,
                    side: const BorderSide(color: gold),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onSelectionChanged: (choice) => _switchStyle(choice.single),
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
                            onPressed: () => _select(draft.style.slots.first),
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
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Container(
                                margin: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(color: gold, width: 2),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black38,
                                      blurRadius: 14,
                                      offset: Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(22),
                                  child: scene,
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
                              maxHeight: limits.maxHeight * .55,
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
    final items = slot.choices;
    final pieces = draft.pieces(slot);
    final current = pieces[selectedIndex].item;
    final choices = [
      ...items.keys,
      if (slot != RoomSlot.wall && slot != RoomSlot.indoorFloor) null,
    ];
    return DecoratedBox(
      decoration: parchment(),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in draft.style.slots)
                    Padding(
                      key: categories[category],
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ChoiceChip(
                        key: ValueKey('category-${category.name}'),
                        label: Text(category.label),
                        showCheckmark: false,
                        selected: category == slot,
                        selectedColor: gold,
                        backgroundColor: Colors.transparent,
                        labelStyle: const TextStyle(
                          color: wood,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) {
                          if (category != selected) _select(category);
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
                  key: ValueKey(slot),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in choices)
                        SizedBox(
                          width: width,
                          child: _Choice(
                            item: item,
                            label: items[item] ?? 'はずす',
                            active: current == item,
                            onTap: () => _choose(slot, item),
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
                    child: Text(
                      slot.fixed ? '${slot.label}の柄を選んでね' : 'ドラッグで移動',
                      style: const TextStyle(fontSize: 12, color: wood),
                    ),
                  ),
                if (!slot.fixed)
                  FilledButton.icon(
                    key: const ValueKey('add-room-item'),
                    onPressed: () => _duplicate(slot),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('追加'),
                    style: FilledButton.styleFrom(
                      backgroundColor: wood,
                      foregroundColor: _cream,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    draft = draft.resetCurrent();
                    selectedIndex = 0;
                  }),
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('初期配置'),
                  style: TextButton.styleFrom(foregroundColor: wood),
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
                  : Image.asset(_asset(item!), excludeFromSemantics: true),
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

class _Interior extends StatelessWidget {
  const _Interior({
    required this.layout,
    required this.selected,
    required this.onSelect,
  });
  final RoomLayout layout;
  final RoomSlot? selected;
  final ValueChanged<RoomSlot> onSelect;

  Widget _surface(RoomSlot slot) {
    final item = layout[slot].item;
    final wall = slot == RoomSlot.wall;
    return Expanded(
      flex: wall ? 48 : 52,
      child: GestureDetector(
        key: ValueKey('room-${slot.name}'),
        onTap: () => onSelect(slot),
        child: Container(
          color: wall ? const Color(0xffffebcd) : const Color(0xffdfa970),
          foregroundDecoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: wall
                  ? const [
                      Color(0x44fff8dc),
                      Color(0x08fff8dc),
                      Color(0x42774a2b),
                    ]
                  : const [
                      Color(0x84744725),
                      Color(0x14ffdfac),
                      Color(0x20734522),
                    ],
              stops: wall ? const [0, .72, 1] : const [0, .25, 1],
            ),
            border: selected == slot ? Border.all(color: gold, width: 3) : null,
          ),
          child: Semantics(
            label: slot.items[item] ?? slot.label,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Mirror adjoining swatches so their edges line up.
                if (item != null)
                  for (final flipped in [false, true])
                    Expanded(
                      child: Transform.flip(
                        flipX: flipped,
                        child: Image.asset(
                          _asset(item),
                          fit: BoxFit.fill,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Column(
        children: [_surface(RoomSlot.wall), _surface(RoomSlot.indoorFloor)],
      ),
      const Positioned.fill(
        child: IgnorePointer(
          child: Align(
            alignment: Alignment(0, -.04),
            child: FractionallySizedBox(
              heightFactor: .026,
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xffac6937),
                      Color(0xffffdaa4),
                      Color(0xffa66234),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

typedef _Placement = ({RoomSlot slot, int index, RoomPiece piece});

class _RoomScene extends StatelessWidget {
  const _RoomScene({
    required this.layout,
    required this.selected,
    required this.selectedIndex,
    required this.onSelect,
    required this.onMove,
  });
  final RoomLayout layout;
  final RoomSlot? selected;
  final int selectedIndex;
  final void Function(RoomSlot, int) onSelect;
  final void Function(RoomSlot, int, Offset) onMove;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.maxWidth;
      final floor = layout[RoomSlot.floor].item;
      final placements = [
        for (final slot in layout.style.slots)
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
        return active ? 2 : p.piece.y + p.slot.height / 2;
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
          if (layout.style == RoomStyle.sunlit)
            _Interior(
              layout: layout,
              selected: selected,
              onSelect: (slot) => onSelect(slot, 0),
            )
          else
            Image.asset(
              '$_assets/clearing.png',
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          if (layout.style == RoomStyle.forest && floor != null)
            Positioned.fill(
              top: size * .44,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                // Fade the rectangular swatch into the clearing on all sides.
                shaderCallback: (rect) => ui.Gradient.radial(
                  Offset.zero,
                  1,
                  const [Colors.white, Color(0xddffffff), Colors.transparent],
                  const [0, .58, 1],
                  TileMode.clamp,
                  (Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
                        ..scaleByDouble(rect.width / 2, rect.height / 2, 1, 1))
                      .storage,
                ),
                child: Image.asset(
                  '$_assets/$floor.png',
                  key: const ValueKey('room-floor'),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  semanticLabel: RoomSlot.floor.items[floor],
                ),
              ),
            ),
          for (final (:slot, :index, :piece) in placements)
            Positioned(
              key: ValueKey(
                index == 0 ? 'room-${slot.name}' : 'room-${slot.name}-$index',
              ),
              left: (piece.x - slot.width / 2) * size,
              top: (piece.y - slot.height / 2) * size,
              width: slot.width * size,
              height: slot.height * size,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(slot, index),
                onPanStart: selected == null
                    ? null
                    : (_) => onSelect(slot, index),
                onPanUpdate: selected == null
                    ? null
                    : (details) => onMove(slot, index, details.delta / size),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: selected == slot && selectedIndex == index
                        ? Border.all(color: gold, width: 2)
                        : null,
                  ),
                  child: Image.asset(
                    _asset(piece.item!),
                    semanticLabel: slot.choices[piece.item],
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
