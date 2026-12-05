import 'dart:async';

import 'package:flutter/material.dart';

import 'timed_events.dart';

/// A night-only indoor destination reached from the shopping street.
class NightCafeRoom extends StatefulWidget {
  const NightCafeRoom({
    super.key,
    required this.schedule,
    required this.clock,
  });

  static const backgroundAsset = 'assets/kotohogu/night_cafe_background.png';
  final EventTimeWindow schedule;
  final DateTime Function() clock;

  @override
  State<NightCafeRoom> createState() => _NightCafeRoomState();
}

class _NightCafeRoomState extends State<NightCafeRoom>
    with WidgetsBindingObserver {
  Timer? _closingTimer;
  bool _leaving = false;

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
    if (!mounted || _leaving || widget.schedule.includes(widget.clock())) {
      return;
    }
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
        Image.asset(
          NightCafeRoom.backgroundAsset,
          key: const ValueKey('night-cafe-background'),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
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
