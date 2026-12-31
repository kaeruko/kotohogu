import 'dart:async';

import 'package:flutter/material.dart';

import 'facility_layout.dart';
import 'resident_collection.dart';

/// The two hosts are independent, tappable sprites over the shop artwork.
class HerbalPharmacyRoom extends StatefulWidget {
  const HerbalPharmacyRoom({super.key, this.onResident});

  static const backgroundAsset = 'assets/kotohogu/herbal_pharmacy_background.png';
  final Future<void> Function(TownResident)? onResident;

  @override
  State<HerbalPharmacyRoom> createState() => _HerbalPharmacyRoomState();
}

class _HerbalPharmacyRoomState extends State<HerbalPharmacyRoom> {
  Timer? _timer;
  int _ticks = 0;
  bool _talking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (enabled && _timer == null) {
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted && !_talking) setState(() => _ticks++);
      });
    } else if (!enabled) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _asset(TownResident resident, int index) {
    final phase = (_ticks + index * 5) % 32;
    if (_talking || _timer == null || phase < 24) return resident.idleAsset;
    return resident.walkAsset(WalkDirection.front, (phase - 24) % 4);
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

  Widget _resident(TownResident resident, int index) {
    final station = facilityPlacement('herbal_pharmacy', resident.id);
    return Positioned(
      left: station.x,
      top: station.y,
      width: station.size,
      height: station.size,
      child: Semantics(
        button: widget.onResident != null,
        label: '${resident.label}のおはなし',
        child: Tooltip(
          message: resident.label,
          child: InkWell(
            key: ValueKey('herbal-pharmacy-resident-${resident.id}'),
            onTap: _talking || widget.onResident == null
                ? null : () => _talk(resident),
            child: Image.asset(
              _asset(resident, index),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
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
              height: 1671,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      HerbalPharmacyRoom.backgroundAsset,
                      key: const ValueKey('herbal-pharmacy-background'),
                      fit: BoxFit.fill,
                      excludeFromSemantics: true,
                    ),
                  ),
                  for (final (index, resident) in herbalPharmacyResidents().indexed)
                    _resident(resident, index),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.tonalIcon(
                key: const ValueKey('herbal-pharmacy-return-shopping'),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('商店街に戻る'),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
