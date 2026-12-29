import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_skin.dart';
import 'gacha_hud.dart';
import 'progress.dart';
import 'resident_collection.dart';

/// The town lobby links to the daily mission board.
class GameHome extends StatefulWidget {
  const GameHome({
    super.key,
    required this.progress,
    required this.onMissions,
    required this.onTown,
    this.onRoom,
    required this.onResident,
    this.debugTownResidents,
    this.night = false,
  });
  final Progress progress;
  final VoidCallback onMissions;

  final VoidCallback onTown;
  final VoidCallback? onRoom;
  final ValueChanged<TownResident> onResident;
  /// A temporary debug-only selection; null uses owned residents.
  final List<TownResident>? debugTownResidents;
  final bool night;

  @override
  State<GameHome> createState() => _GameHomeState();
}

class _GameHomeState extends State<GameHome> {
  static const _stepInterval = Duration(milliseconds: 170);

  final _scroll = ScrollController();
  final _stepFrame = ValueNotifier<int>(0);
  Timer? _stepTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldAnimate = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (shouldAnimate && _stepTimer == null) {
      // A timer avoids continuously scheduling animation frames while allowing
      // the existing widget tests to pumpAndSettle normally.
      _stepTimer = Timer.periodic(_stepInterval, (_) {
        if (mounted) _stepFrame.value = (_stepFrame.value + 1) % 4;
      });
    } else if (!shouldAnimate) {
      _stepTimer?.cancel();
      _stepTimer = null;
    }
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _stepFrame.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      // Shrink the resident slots when many residents are owned, so the
      // fifth resident (and later ones) are not clipped at the right edge
      // with only a hammer peeking in. Fewer residents keep the current size.
      final residents = visibleTownResidents(
        widget.progress.residents.owned,
        debugOverride: widget.debugTownResidents,
      );
      // The row sits inside a horizontal scroll view whose viewport is
      // narrower than the screen: the Column is inset 22px on each side
      // and the Padding takes another 10% on each side, so the visible
      // width is maxWidth * .80 - 44. Shrinking to maxWidth * .80 alone
      // would still leave the last resident clipped by the scroll view.
      final availableWidth = constraints.maxWidth * .80 - 44;
      final defaultSlotWidth =
          (constraints.maxWidth * .15).clamp(44.0, 80.0).toDouble() + 6;
      final slotWidth = residents.isEmpty
          ? defaultSlotWidth
          : math.min(
              defaultSlotWidth,
              math.max(38.0, availableWidth / residents.length),
            );
      final imageSize = slotWidth - 6;
      // When shrinking, the Row must not be spread back out to the old
      // minWidth, or the last resident would be pushed off-screen again.
      // With the default size, keep the old minWidth (2-resident look).
      final rowMinWidth = slotWidth < defaultSlotWidth
          ? residents.length * slotWidth
          : constraints.maxWidth * .80;
      // The app's centered wrapper supplies loose constraints. Explicitly
      // fill the viewport rather than letting the Stack choose zero width.
      return SizedBox.expand(
        child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              widget.night
                  ? 'assets/kotohogu/town_background_night.png'
                  : 'assets/kotohogu/town_background.png',
              key: const ValueKey('home-background'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          PinnedGachaHud(
            displayName: widget.progress.playerName,
            points: widget.progress.residents.availableKotohogi(widget.progress.points),
            contentBuilder: (context, availableHeight) {
              // Fit the scene to the actual space below the pinned HUD and
              // above the bottom navigation. Only short displays / enlarged
              // text need the scrollable minimum height.
              final sceneHeight =
                  math.max(availableHeight, 440.0) +
                  math.max(0, scale - 1) * 300;
              return ListView(
        controller: _scroll,
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: sceneHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Keep the town, room and resident tap targets independent.
                Positioned(
                  top: sceneHeight * .05,
                  left: 0,
                  right: 0,
                  height: sceneHeight * .33,
                  child: Semantics(
                    key: const ValueKey('open-town-scenery'),
                    button: true,
                    label: 'まちの景色をタップして、みんなのまちへ',
                    onTap: widget.onTown,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: widget.onTown,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                if (widget.onRoom != null)
                  Positioned(
                    left: 12,
                    top: 4,
                    child: FilledButton.icon(
                      key: const ValueKey('open-room'),
                      onPressed: widget.onRoom,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFFF4D5),
                        foregroundColor: const Color(0xFF623518),
                        side: const BorderSide(color: gold, width: 2),
                        elevation: 3,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: const Icon(Icons.cottage_rounded, size: 20),
                      label: const Text('マイルーム'),
                    ),
                  ),
                Positioned(
                  top: sceneHeight * .31,
                  left: 22,
                  right: 22,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xF5FFF5DA),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: gold, width: 2),
                        ),
                        child: const Text(
                          '今日の小さな行動を、みんなで祝おう。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: wood,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: constraints.maxWidth * .10,
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: rowMinWidth,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                            for (final (index, resident)
                                in residents.indexed)
                              SizedBox(
                                width: slotWidth,
                                child: Semantics(
                                  button: true,
                                  label: '${resident.label}のおはなし',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(30),
                                    onTap: () => widget.onResident(resident),
                                    child: Padding(
                                      padding: const EdgeInsets.all(3),
                                      child: ValueListenableBuilder<int>(
                                        valueListenable: _stepFrame,
                                        builder: (context, frame, _) {
                                          final still = MediaQuery.disableAnimationsOf(
                                                context,
                                              ) ||
                                              !TickerMode.valuesOf(context).enabled;
                                          final asset = still
                                              ? resident.idleAsset
                                              : resident.walkAsset(
                                                  WalkDirection.front,
                                                  (frame + (index.isOdd ? 2 : 0)) % 4,
                                                );
                                          return Image.asset(
                                            asset,
                                            key: ValueKey(
                                              'home-resident-sprite-${resident.id}',
                                            ),
                                            width: imageSize,
                                            height: imageSize,
                                            fit: BoxFit.contain,
                                            gaplessPlayback: true,
                                            excludeFromSemantics: true,
                                          );
                                        },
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
                ),
                Positioned(
                  bottom: 18,
                  left: 14,
                  right: 14,
                  child: Column(
                    children: [
                      // Match both cards to the taller label and share width.
                      // The previous Align wrappers shrink-wrapped each card,
                      // so the town sign grew when its detail wrapped.
                      Align(
                        alignment: Alignment.bottomCenter,
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _LobbySign(
                                    key: const ValueKey('open-missions'),
                                    asset: '10_nav_quest',
                                    title: '今日のセルフケア',
                                    detail:
                                        '${widget.progress.activeCompletedCount(MissionPeriod.daily)} / ${Mission.forPeriod(MissionPeriod.daily).length} 達成',
                                    onTap: widget.onMissions,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _LobbySign(
                                    key: const ValueKey('open-town'),
                                    asset: '11_nav_town',
                                    title: 'みんなのまち',
                                    detail: 'あいにいく',
                                    onTap: widget.onTown,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        key: const ValueKey('home-footer-message'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xF5FFF4DA),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'あなたのペースで、できたことをひとつずつ。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: wood,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
            },
          ),
        ],
        ),
      );
    },
  );
}

class _LobbySign extends StatelessWidget {
  const _LobbySign({
    super.key,
    required this.asset,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final String asset;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        child: Ink(
          decoration: parchment(),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              uiPart(asset, height: 52),
              const SizedBox(height: 5),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: wood,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: wood,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFFFE6AD),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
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
