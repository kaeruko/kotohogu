import 'facility_layout.dart';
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
  bool _talking = false;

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
  Widget _customer(int index) {
    final resident = widget.customers[index];
    final (x, y) = _customerSlots[index];
    return _resident(resident, placement: FacilityPlacement(resident.id, x, y, 170));
  }

  Widget _resident(TownResident resident, {FacilityPlacement? placement}) {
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
            child: Image.asset(resident.idleAsset,
              fit: BoxFit.contain, excludeFromSemantics: true),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFFF3DC),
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
                  for (final resident in bakeryResidents(widget.ownedResidents))
                    _resident(resident),
                  for (var index = 0; index < widget.customers.length; index++)
                    _customer(index),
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
