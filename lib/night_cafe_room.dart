import 'dart:async';

import 'package:flutter/material.dart';

import 'timed_events.dart';
import 'resident_collection.dart';
import 'town_areas.dart';

/// A night-only indoor destination reached from the shopping street.
class NightCafeRoom extends StatefulWidget {
  const NightCafeRoom({
    super.key,
    required this.schedule,
    required this.clock,
    this.ownedResidents = const [],
    this.lifetimePoints = 180,
    this.onResident,
  });

  static const backgroundAsset = 'assets/kotohogu/night_cafe_background.png';
  final EventTimeWindow schedule;
  final DateTime Function() clock;
  final List<TownResident> ownedResidents;
  final int lifetimePoints;
  final Future<void> Function(TownResident)? onResident;

  @override
  State<NightCafeRoom> createState() => _NightCafeRoomState();
}

class _NightCafeRoomState extends State<NightCafeRoom>
    with WidgetsBindingObserver {
  Timer? _closingTimer;
  bool _leaving = false;
  bool _talking = false;

  // Anchored to the standardized 941x1672 cafe artwork.
  static const _positions = <TownResident, Offset>{
    TownResident.c017_barista: Offset(435, 951.14),
    TownResident.c008_professor: Offset(265, 365.44),
    TownResident.c020_yagi: Offset(665, 320.38),
    TownResident.c050_nailist: Offset(665, 600.72),
    TownResident.c043_senior_cat: Offset(265, 550.66),
    TownResident.c056_kakapo: Offset(265, 740.89),
    TownResident.c054_tanuki: Offset(90, 740.89),
  };

  List<TownResident> get _guests {
    final now = widget.clock();
    return nightCafeResidents(widget.ownedResidents, widget.lifetimePoints,
        nightAt: widget.schedule.includes(now) ? now.toLocal() : null);
  }

  Future<void> _talk(TownResident resident) async {
    final callback = widget.onResident;
    if (_talking || _leaving || callback == null || !_guests.contains(resident)) return;
    setState(() => _talking = true);
    try {
      await callback(resident);
    } finally {
      if (mounted) {
        setState(() => _talking = false);
        _checkClosing();
      }
    }
  }

  Widget _guest(TownResident resident) {
    final point = _positions[resident]!;
    return Positioned(
      left: point.dx, top: point.dy, width: 130, height: 130,
      child: Semantics(
        label: '${resident.label}のおはなし',
        button: widget.onResident != null,
        child: Tooltip(
          message: resident.label,
          child: InkWell(
            key: ValueKey('night-cafe-resident-${resident.id}'),
            onTap: _talking || widget.onResident == null ? null : () => _talk(resident),
            child: Image.asset(resident.idleAsset,
                fit: BoxFit.contain, excludeFromSemantics: true),
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkClosing());
    _closingTimer = Timer.periodic(
      const Duration(seconds: 30), (_) => _checkClosing(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClosing();
  }

  void _checkClosing() {
    if (!mounted || _leaving) return;
    if (widget.schedule.includes(widget.clock())) {
      setState(() {});
      return;
    }
    if (_talking) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _returnToShopping();
  }

  void _returnToShopping() {
    if (_leaving) return;
    _leaving = true;
    _closingTimer?.cancel();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _closingTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF231E2B),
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
                      NightCafeRoom.backgroundAsset,
                      key: const ValueKey('night-cafe-background'),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  for (final resident in _guests) _guest(resident),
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
                key: const ValueKey('night-cafe-return-shopping'),
                onPressed: _returnToShopping,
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
