import 'facility_layout.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'resident_collection.dart';

/// The pastry shop interior, reached from the shopping-street doorway.
class BakeryRoom extends StatefulWidget {
  const BakeryRoom({super.key, this.onResident, this.ownedResidents = const [],
    this.customers = const []});

  final List<TownResident> ownedResidents;
  final List<TownResident> customers;

  static const backgroundAsset = 'assets/kotohogu/bakery_background.png';
  final Future<void> Function(TownResident)? onResident;

  @override
  State<BakeryRoom> createState() => _BakeryRoomState();
}

class _BakeryRoomState extends State<BakeryRoom> {
  // Same stepping rhythm as the salon: a short idle pause, then the
  // front walk frames in place, offset per resident so they don't march
  // in sync. No clapping here; the bakery staff just keep stepping.
  static const _frameDuration = Duration(milliseconds: 200);
  static const _cycleFrames = 32;
  Timer? _ticker;
  int _ticks = 0;
  bool _talking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (enabled && _ticker == null) {
      _ticker = Timer.periodic(_frameDuration, (_) {
        if (mounted && !_talking) setState(() => _ticks++);
      });
    } else if (!enabled) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _spriteAsset(BuildContext context, TownResident resident, int index) {
    if (_talking ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      return resident.idleAsset;
    }
    final frame = (_ticks + index * 5) % _cycleFrames;
    if (frame < 4) return resident.idleAsset;
    return resident.walkAsset(WalkDirection.front, (frame - 4) % 4);
  }

  Future<void> _talk(TownResident resident) async {
    if (_talking || widget.onResident == null) return;
    setState(() => _talking = true);
    try {
      await widget.onResident!(resident);
    } finally {
      if (mounted) setState(() => _talking = false);
    }
  }

  // Three clear floor positions next to tables and the display counter.
  // Coordinates follow the same 941 x 1672 artwork as the shopkeeper.
  static const _customerSlots = [
    (285.0, 360.0), (285.0, 565.0), (375.0, 995.0),
  ];
  Widget _customer(int index, int staffCount) {
    final resident = widget.customers[index];
    final (x, y) = _customerSlots[index];
    return _resident(resident,
        index: staffCount + index,
        placement: FacilityPlacement(resident.id, x, y, 170));
  }

  Widget _resident(TownResident resident,
      {required int index, FacilityPlacement? placement}) {
    final station = placement ?? facilityPlacement('bakery', resident.id);
    return Positioned(
      left: station.x, top: station.y,
      width: station.size, height: station.size,
      child: Semantics(
        button: widget.onResident != null,
        label: '${resident.label}のおはなし',
        child: Tooltip(
          message: resident.label,
          child: InkWell(
            key: ValueKey(resident == TownResident.c047_patisie
                ? 'bakery-patissier' : 'bakery-resident-${resident.id}'),
            onTap: _talking || widget.onResident == null ? null : () => _talk(resident),
            child: Image.asset(_spriteAsset(context, resident, index),
              key: ValueKey('bakery-sprite-${resident.id}'),
              fit: BoxFit.contain, gaplessPlayback: true,
              excludeFromSemantics: true),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final staff = bakeryResidents(widget.ownedResidents);
    return Scaffold(
    backgroundColor: const Color(0xFFFFF3DC),
    appBar: AppBar(title: const Text('洋菓子店')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: 941,
              height: 1672,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      BakeryRoom.backgroundAsset,
                      key: const ValueKey('bakery-background'),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  for (final (index, resident) in staff.indexed)
                    _resident(resident, index: index),
                  for (var index = 0; index < widget.customers.length; index++)
                    _customer(index, staff.length),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton.tonalIcon(
                key: const ValueKey('bakery-return-shopping'),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('商店街にもどる'),
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }
}
