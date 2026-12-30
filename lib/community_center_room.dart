import 'dart:async';

import 'package:flutter/material.dart';

import 'community_center_second_floor.dart';
import 'facility_layout.dart';
import 'kotohoguru_dojo.dart';
import 'resident_collection.dart';
import 'town_areas.dart';

/// The public community center, reached from the village after
/// earning 240 lifetime kotohogi points. The resident placements follow the
/// uploaded 941x1672 artwork, not the screen's pixel coordinates.
class CommunityCenterRoom extends StatefulWidget {
  const CommunityCenterRoom({
    super.key,
    this.onResident,
    this.hideShoppingMother = false,
  });

  static const backgroundAsset =
      'assets/kotohogu/community_center_background.png';

  static const backAsset = 'assets/kotohogu/community_center_back.webp';
  static const upstairsAsset = 'assets/kotohogu/community_center_upstairs.webp';

  /// A room-only animation variant of the existing 051_dog_aunt resident.
  static const kneeExerciseSpriteFolder =
      'assets/characters/051_dog_aunt_knee_exercise';

  final Future<void> Function(TownResident)? onResident;
  final bool hideShoppingMother;

  @override
  State<CommunityCenterRoom> createState() => _CommunityCenterRoomState();
}

class _CommunityCenterRoomState extends State<CommunityCenterRoom> {
  static const _frameDuration = Duration(milliseconds: 150);
  Timer? _exerciseTicker;
  int _exerciseTicks = 0;
  bool _animationsEnabled = false;
  bool _talking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsEnabled = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (_animationsEnabled && _exerciseTicker == null) {
      _exerciseTicker = Timer.periodic(_frameDuration, (_) {
        if (mounted) {
          setState(() => _exerciseTicks++);
        }
      });
    } else if (!_animationsEnabled) {
      _exerciseTicker?.cancel();
      _exerciseTicker = null;
    }
  }

  @override
  void dispose() {
    _exerciseTicker?.cancel();
    super.dispose();
  }

  String _spriteAsset(TownResident resident) {
    final isAttendee = resident == TownResident.c051_dog_aunt;
    final isCoach = resident == TownResident.c057_kamo;
    if (!isAttendee && !isCoach) {
      return resident.idleAsset;
    }

    // A conversation or reduced-motion setting keeps everyone still.
    if (!_animationsEnabled || _talking) {
      return isAttendee
          ? '${CommunityCenterRoom.kneeExerciseSpriteFolder}/idle_front_01.webp'
          : resident.exerciseFrontAsset(null);
    }

    // Four gentle exercise poses, with feet anchored at the CMS placement.
    final frame = (_exerciseTicks ~/ 3) % 4;
    if (isAttendee) {
      final number = (frame + 1).toString().padLeft(2, '0');
      return '${CommunityCenterRoom.kneeExerciseSpriteFolder}/walk_front_$number.webp';
    }
    return resident.exerciseFrontAsset(frame);
  }

  Future<void> _talk(TownResident resident) async {
    final callback = widget.onResident;
    final isMaster = resident == TownResident.c031_kimono_fox;
    if (_talking || (callback == null && !isMaster)) return;
    setState(() => _talking = true);
    try {
      if (isMaster) {
        final dojo = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('おししょう'),
            content: const Text('ほほほ。今日はお話どすか？ それともコトホグルの稽古にしまひょか？'),
            actions: [
              if (callback != null)
                TextButton(
                  key: const ValueKey('community-center-master-talk'),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('おはなし'),
                ),
              FilledButton(
                key: const ValueKey('community-center-open-dojo'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('コトホグル道場'),
              ),
            ],
          ),
        );
        if (!mounted || dojo == null) return;
        if (dojo) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/village/community-center/dojo'),
              builder: (_) => const KotohoguruDojo(),
            ),
          );
        } else if (callback != null) {
          await callback(resident);
        }
      } else {
        await callback!(resident);
      }
    } finally {
      if (mounted) setState(() => _talking = false);
    }
  }

  Widget _instructor(TownResident resident) {
    final station = facilityPlacement('community_center', resident.id);
    final enabled = widget.onResident != null || resident == TownResident.c031_kimono_fox;
    return Positioned(
      left: station.x,
      top: station.y,
      width: station.size,
      height: station.size,
      child: Semantics(
        button: enabled,
        label: '${resident.label}のおはなし',
        child: Tooltip(
          message: resident.label,
          child: InkWell(
            key: ValueKey('community-center-resident-${resident.id}'),
            onTap: _talking || !enabled
                ? null : () => _talk(resident),
            child: Image.asset(
              _spriteAsset(resident),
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
    appBar: AppBar(title: const Text('公民館')),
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
                      CommunityCenterRoom.backgroundAsset,
                      key: const ValueKey('community-center-background'),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  for (final resident in communityCenterResidents())
                    if (!widget.hideShoppingMother ||
                        resident != familyOutingMother)
                      _instructor(resident),
                  // The entrance is part of the background artwork.
                  // Include the doormat so the exit stays reachable when cropped.
                  Positioned(
                    left: 290,
                    top: 1130,
                    width: 360,
                    height: 542,
                    child: Semantics(
                      label: '玄関・のんびり里にもどる',
                      button: true,
                      child: Tooltip(
                        message: 'のんびり里にもどる',
                        child: GestureDetector(
                          key: const ValueKey('community-center-return-village'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).pop(),
                          child: const Align(
                            alignment: Alignment(0, -.85),
                            child: SizedBox(
                              width: 96,
                              height: 96,
                              child: CustomPaint(painter: _ExitArrowPainter()),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Keep the stair sign anchored to the artwork, including
                  // when BoxFit.cover crops the sides on tall phones.
                  Positioned(
                    left: 335,
                    top: 190,
                    width: 170,
                    height: 140,
                    child: Semantics(
                      label: '2階へ',
                      button: true,
                      enabled: !_talking,
                      child: GestureDetector(
                        key: const ValueKey('community-center-open-second-floor'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _talking ? null : () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(
                              name: '/village/community-center/2f',
                            ),
                            builder: (_) => const CommunityCenterSecondFloor(),
                          ),
                        ),
                        child: Opacity(
                          opacity: _talking ? .45 : 1,
                          child: Image.asset(
                            CommunityCenterRoom.upstairsAsset,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}


/// A transparent, resolution-independent exit arrow.
class _ExitArrowPainter extends CustomPainter {
  const _ExitArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final arrow = Path()
      ..moveTo(24, 44)
      ..lineTo(44, 24)
      ..lineTo(33, 24)
      ..lineTo(33, 4)
      ..lineTo(15, 4)
      ..lineTo(15, 24)
      ..lineTo(4, 24)
      ..close();
    canvas.drawPath(arrow, Paint()..color = const Color(0xFF3999E5));
    canvas.drawPath(
      arrow,
      Paint()
        ..color = const Color(0xFF2268A5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ExitArrowPainter oldDelegate) => false;
}
