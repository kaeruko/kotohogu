import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'resident_collection.dart';
import 'facility_layout.dart';
import 'oyasumi_club.dart';
import 'timed_events.dart';
import 'marche.dart';
import 'local_content_preview.dart';
import 'town_walk.dart';
import 'park_bench.dart';
import 'town_areas.dart';
import 'town_rules.dart';

/// The tappable doorway of the right-hand house in the 756x1344 village artwork.
/// Keep this rect in source-image coordinates, not screen coordinates.
const villageSalonDoor = Rect.fromLTWH(625, 530, 70, 85);

/// Door beside the red parasol in the middle-right shopping-street house.
/// Legacy 768x1376 reference coordinates, projected proportionally.
const shoppingBakeryDoor = Rect.fromLTWH(606, 552, 65, 95);

/// Tonko's 540x474 image in legacy 768x1376 reference coordinates.
/// The scene projects this rectangle proportionally onto the current canvas.
const plazaMarcheRect = Rect.fromLTWH(509, 663, 214, 188);

/// Reserve the stall, Tonko's counter position and a generous buffer around
/// them. Ordinary residents and remote visitors use the left/central paths.
/// Coordinates are normalized foot anchors, not sprite top-left positions.
const plazaMarcheFootRect = Rect.fromLTRB(.46, .43, 1, .84);

/// Fixed position immediately in front of the tea counter.
const plazaMarcheStaffRoute = TownWalkRoute(.61, .59, stay: true);

/// Additional visual scale per neighborhood, independent of walking geometry.
double _townAreaResidentScale(TownArea area) => switch (area) {
  TownArea.plaza => 1.18,
  TownArea.park => 1.25,
  TownArea.shopping => 1.10,
  TownArea.village => 1.12,
  TownArea.library => 1.40,
  TownArea.hospital => 1.10,
};

/// Scale by a resident's fixed walking slot, so vertical motion does not
/// cause the sprite to pop between sizes. Foot positions stay unchanged.
double _townResidentScale(double homeY) {
  if (homeY < .55) return 1.2; // Farther from the viewer.
  if (homeY < .72) return 1.4; // Middle of the scene.
  return 1.5; // Foreground.
}



/// The owned residents wander gently around the illustrated plaza.
class TownScene extends StatefulWidget {
  const TownScene({
    super.key,
    required this.residents,
    this.area = TownArea.plaza,
    this.visit,
    required this.lifetimePoints,
    this.debugTownResidents,
    this.afterOyasumiClub = false,
    this.onResident,
    this.oyasumi,
    this.timedEvents,
    this.remoteVisitors = const [],
    this.remoteContentBaseUri,
    this.onRemoteVisitor,
    this.onEnterSalon,
    this.onEnterBakery,
    this.onEnterNightCafe,
    this.onEnterFurnitureShop,
    this.showBakeryEntranceMarker = false,
    this.showSalonEntranceMarker = false,
    this.marcheOpen = false,
    this.onVisitMarche,
    this.roomSign,
    this.roomDiscovered = false,
    this.onEnterRoom,
    this.onEnterCommunityCenter,
    this.onEnterIsland,
    this.fillViewport = false,
  });

  final List<TownResident> residents;
  final TownArea area;
  /// Main navigation supplies its shared visit. A standalone scene owns one.
  final TownVisit? visit;
  /// Lifetime mission points, not the spendable kotohogi balance.
  final int lifetimePoints;
  /// A temporary debug-only cast; null uses the owned residents.
  final List<TownResident>? debugTownResidents;
  /// Derived from the saved Oyasumi Club stage.
  final bool afterOyasumiClub;
  final Future<void> Function(TownResident)? onResident;
  final OyasumiScene? oyasumi;
  final TownTimedEvents? timedEvents;
  final List<RemoteResident> remoteVisitors;
  final Uri? remoteContentBaseUri;
  final Future<void> Function(RemoteResident)? onRemoteVisitor;
  final VoidCallback? onEnterSalon;
  final VoidCallback? onEnterBakery;
  final VoidCallback? onEnterNightCafe;
  final VoidCallback? onEnterFurnitureShop;
  final bool showBakeryEntranceMarker;
  /// Show the salon entrance sign only when entry is currently permitted.
  final bool showSalonEntranceMarker;
  final bool marcheOpen;
  final VoidCallback? onVisitMarche;
  final String? roomSign;
  final bool roomDiscovered;
  final VoidCallback? onEnterRoom;
  final VoidCallback? onEnterCommunityCenter;
  final VoidCallback? onEnterIsland;

  /// Fit the *selected area's* own source dimensions to the phone.
  /// Walkers and background share a transform, without image distortion.
  final bool fillViewport;

  @override
  State<TownScene> createState() => _TownSceneState();
}

class _TownSceneState extends State<TownScene> {
  late final _standaloneVisit = TownVisit();
  static const _frameDuration = Duration(milliseconds: 150);
  Timer? _ticker;
  int _ticks = 0;
  final _pauseStarted = <TownResident, int>{};
  final _pausedMillis = <TownResident, int>{};
  final _benchWokenAt = <TownResident, int>{};
  final _remotePauseStarted = <String, int>{};
  final _remotePausedMillis = <String, int>{};

  // This encounter is local to the visit; there is no persisted story flag.
  TownVisit? _farmerScareVisit;
  TownArea? _farmerScareArea;
  int? _farmerScareStartTick;
  TownWalkPose? _farmerScareStartPose;
  bool _farmerScareRight = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (enabled && _ticker == null) {
      _ticker = Timer.periodic(_frameDuration, (_) {
        if (mounted) setState(() => _ticks++);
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

  int _elapsedMillis(TownResident resident) {
    final now = _ticks * _frameDuration.inMilliseconds;
    final pauseStart = _pauseStarted[resident];
    final currentPause = pauseStart == null ? 0 : now - pauseStart;
    return now - (_pausedMillis[resident] ?? 0) - currentPause;
  }

  Future<void> _talk(TownResident resident) async {
    final callback = widget.onResident;
    if (callback == null || _pauseStarted.containsKey(resident)) return;
    setState(() {
      _benchWokenAt[resident] = _elapsedMillis(resident);
      _pauseStarted[resident] = _ticks * _frameDuration.inMilliseconds;
    });
    try {
      await callback(resident);
    } finally {
      if (mounted) {
        setState(() {
          final start = _pauseStarted.remove(resident)!;
          _pausedMillis[resident] = (_pausedMillis[resident] ?? 0) +
              _ticks * _frameDuration.inMilliseconds - start;
        });
      }
    }
  }

  Future<void> _talkToVisitor(RemoteResident resident) async {
    final callback = widget.onRemoteVisitor;
    if (callback == null || _remotePauseStarted.containsKey(resident.id)) return;
    setState(() {
      _remotePauseStarted[resident.id] = _ticks * _frameDuration.inMilliseconds;
    });
    try {
      await callback(resident);
    } finally {
      if (mounted) {
        setState(() {
          final started = _remotePauseStarted.remove(resident.id)!;
          _remotePausedMillis[resident.id] =
              (_remotePausedMillis[resident.id] ?? 0) +
              _ticks * _frameDuration.inMilliseconds - started;
        });
      }
    }
  }

  int _visitorElapsed(RemoteResident resident) {
    final now = _ticks * _frameDuration.inMilliseconds;
    final started = _remotePauseStarted[resident.id];
    final ongoingPause = started == null ? 0 : now - started;
    return now - (_remotePausedMillis[resident.id] ?? 0) - ongoingPause;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.fillViewport) {
      final nightBackground = widget.oyasumi?.background(widget.area);
      final (sourceWidth, sourceHeight) = switch (nightBackground) {
        null => (widget.area.sourceWidth, widget.area.sourceHeight),
        'assets/kotohogu/town_background_night.png' => (941, 1672),
        'assets/kotohogu/park_background_night.png' => (941, 1672),
        'assets/kotohogu/street_background_night.png' => (941, 1672),
        'assets/kotohogu/village_background_night.webp' => (756, 1344),
        _ => throw StateError('Unknown night background: $nightBackground'),
      };
      if (sourceWidth == null || sourceHeight == null ||
          sourceWidth <= 0 || sourceHeight <= 0) {
        throw StateError('No source image dimensions for ${widget.area.id}');
      }
      // Background and residents share the original artwork coordinates.
      // Indoor facilities show the whole room, like the community center;
      // outdoor neighborhoods retain their full-bleed, cropped presentation.
      return ClipRect(
        child: FittedBox(
          fit: widget.area.guideOnly ? BoxFit.contain : BoxFit.cover,
          child: SizedBox(
            width: sourceWidth.toDouble(),
            height: sourceHeight.toDouble(),
            child: _scene(
              context, sourceWidth.toDouble(), sourceHeight.toDouble()),
          ),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 1.22,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _scene(context, constraints.maxWidth, constraints.maxHeight),
        ),
      ),
    );
  }

  /// Walking regions follow the actual artwork, not just the neighborhood.
  String get _walkRegionId =>
      widget.area == TownArea.park &&
          widget.oyasumi?.background(widget.area) ==
              'assets/kotohogu/park_background_night.png'
      ? 'park_night' : widget.area.id;

  Widget _scene(BuildContext context, double width, double height) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final visit = widget.visit ?? _standaloneVisit;
    final ordinaryResidents = areaResidents(
      widget.residents,
      widget.area,
      lifetimePoints: widget.lifetimePoints,
      visit: widget.visit ?? _standaloneVisit,
      debugOverride: widget.debugTownResidents,
      marcheOpen: widget.marcheOpen,
      afterOyasumiClub: widget.afterOyasumiClub,
      suspendFamilyOuting: widget.timedEvents?.nailistOyasumiAfterWork ?? false,
      night: widget.oyasumi?.night ?? false,
      nightAt: widget.oyasumi?.nightAt,
      applyLimit: false,
    );
    final eventTakesOver = (widget.oyasumi?.takesOver(widget.area) ?? false) ||
        (widget.timedEvents?.takesOver(widget.area) ?? false);
    if (widget.remoteVisitors.isNotEmpty && widget.remoteContentBaseUri == null) {
      throw StateError('Remote visitors require a local content base URI');
    }
    if (widget.remoteVisitors.map((r) => r.id).toSet().length !=
        widget.remoteVisitors.length) {
      throw StateError('Duplicate remote visitor IDs');
    }
    if (widget.remoteVisitors.any(
        (visitor) => ordinaryResidents.any((owned) => owned.id == visitor.id))) {
      throw StateError('A remote visitor duplicates an existing walker');
    }
    visit.setRemoteCandidates(widget.area, widget.remoteVisitors.map((r) => r.id));
    final cast = townSceneCast(widget.area, ordinaryResidents, visit: visit,
        oyasumi: widget.oyasumi, timedEvents: widget.timedEvents,
        debugPreview: widget.debugTownResidents != null,
        marcheOpen: widget.marcheOpen);
    final visibleResidents = cast.residents;
    // Keep the tea stall artwork visible, but it is unattended during exercises.
    final tonkoAtExercises = widget.timedEvents?.exclusiveDialogueIds(
        TownArea.park, tonkoMarcheOwner) != null;
    final exerciseEnd = tonkoAtExercises
        ? widget.timedEvents!.eventFor(TownArea.park)!.schedule.endMinute
        : null;
    final visibleVisitors = widget.remoteVisitors
        .where((r) => cast.remoteIds.contains(r.id)).toList();
    if (visibleVisitors.any(
        (visitor) => visibleResidents.any((owned) => owned.id == visitor.id))) {
      throw StateError('A remote visitor duplicates an event walker');
    }
    // Paint Tonko in front of the stall, not behind its transparent sprite.
    final stallVisible = widget.area == TownArea.plaza &&
        widget.marcheOpen && !eventTakesOver;
    final excludedFootRect = stallVisible ? plazaMarcheFootRect : null;
    final shopkeeperIndex = stallVisible && widget.debugTownResidents == null
        ? visibleResidents.indexOf(tonkoMarcheOwner)
        : -1;
    final reserved = shopkeeperIndex < 0
        ? null : (shopkeeperIndex, plazaMarcheStaffRoute);
    final count = visibleResidents.length + visibleVisitors.length;
    final size = (width * (count <= townWalkSlots.length
        ? .14
        : math.min(.14, .64 / math.sqrt(count * 1.3).ceil())))
        .clamp(22.0, 76.0);

    // The full conversation dialog requests this animation when closed.
    // Co-location is enough; no proximity polling or additional save flag.
    if (!reduced && !eventTakesOver &&
        visibleResidents.contains(TownResident.c026_farmer) &&
        visibleResidents.contains(TownResident.c027_daydreamer) &&
        visit.claimFarmerScare()) {
      final sloth = TownResident.c027_daydreamer;
      final farmer = TownResident.c026_farmer;
      final slothIndex = visibleResidents.indexOf(sloth);
      final farmerIndex = visibleResidents.indexOf(farmer);
      TownWalkPose currentPose(TownResident resident, int index) =>
          townWalkPose(
            index,
            Duration(milliseconds: _elapsedMillis(resident)),
            totalSlots: count,
            route: boundedTownWalkRoute(_walkRegionId, resident.id, index,
                totalSlots: count, footOffsetX: size / 2 / width,
                footOffsetY: size / height, reserved: reserved,
                excludedFootRect: excludedFootRect),
          );
      _farmerScareStartPose = currentPose(sloth, slothIndex);
      _farmerScareRight =
          _farmerScareStartPose!.x >= currentPose(farmer, farmerIndex).x;
      _farmerScareVisit = visit;
      _farmerScareArea = widget.area;
      _farmerScareStartTick = _ticks;
    }

    // Paint all walkers in foot-depth order, with stable element identity.
    final walkers = <(double, int, Positioned)>[
      for (var index = 0; index < visibleResidents.length; index++)
        _resident(visibleResidents[index], index, count, width, height,
            size, reduced, reserved, excludedFootRect),
      for (var index = 0; index < visibleVisitors.length; index++)
        _visitor(visibleVisitors[index], visibleResidents.length + index,
            count, width, height, size, reduced, reserved, excludedFootRect),
    ]..sort((a, b) {
        final depth = a.$1.compareTo(b.$1);
        return depth != 0 ? depth : a.$2.compareTo(b.$2);
      });

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            widget.area == TownArea.village
                ? villageBackground(
                    // A room sign is supplied once the opening story is seen.
                    hasRoom: widget.roomSign != null,
                    night: widget.oyasumi?.night ?? false,
                  )
                : widget.oyasumi?.background(widget.area) ?? widget.area.backgroundAsset ??
                    (throw StateError('Missing background for ${widget.area.id}')),
            key: const ValueKey('town-background'),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        if (stallVisible)
          Positioned(
            left: width * plazaMarcheRect.left / 768,
            top: height * plazaMarcheRect.top / 1376,
            width: width * plazaMarcheRect.width / 768,
            height: height * plazaMarcheRect.height / 1376,
            child: Semantics(
              button: !tonkoAtExercises && widget.onVisitMarche != null,
              label: 'とんこの薬草茶房',
              child: Tooltip(
                message: 'とんこの薬草茶房',
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: const ValueKey('plaza-marche-entrance'),
                    onTap: tonkoAtExercises ? null : widget.onVisitMarche,
                    child: Image.asset(
                      'assets/kotohogu/marche.png',
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.village && widget.roomSign != null)
          Positioned(
            left: width * 305 / 756,
            top: height * 485 / 1344,
            width: width * 145 / 756,
            height: height * 125 / 1344,
            child: Semantics(
              button: true,
              label: 'マイルームの入口',
              child: GestureDetector(
                key: const ValueKey('village-room-entrance'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterRoom,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        if (widget.area == TownArea.village && widget.onEnterCommunityCenter != null)
          Positioned(
            left: width * 100 / 756,
            top: height * 535 / 1344,
            width: width * 195 / 756,
            height: height * 85 / 1344,
            child: Semantics(
              button: true,
              label: '公民館の入口',
              child: GestureDetector(
                key: const ValueKey('village-community-center-door'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterCommunityCenter,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        for (final walker in walkers) walker.$3,
        if (widget.area == TownArea.plaza && widget.onEnterIsland != null)
          Positioned(
            left: width * .80,
            top: height * .66,
            width: width * .13,
            height: height * .09,
            child: Semantics(
              button: true,
              label: 'コトホグ島への旅行かばん',
              child: Tooltip(
                message: 'コトホグ島へ',
                child: GestureDetector(
                  key: const ValueKey('plaza-island-suitcase'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onEnterIsland,
                  child: Image.asset(
                    'assets/kotohogu/parts/travel_suitcase.webp',
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        if (stallVisible && exerciseEnd != null)
          Positioned(
            left: width * 509 / 768,
            top: height * 793 / 1376,
            width: width * 214 / 768,
            height: height * 68 / 1376,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('marche-exercise-sign'),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0D2),
                  border: Border.all(
                    color: const Color(0xFF926745),
                    width: width * 3 / 768,
                  ),
                  borderRadius: BorderRadius.circular(width * 9 / 768),
                ),
                child: Padding(
                  padding: EdgeInsets.all(width * 5 / 768),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'あさのたいそうにいってきます。\n'
                      '${exerciseEnd ~/ 60}じ'
                      '${exerciseEnd % 60 == 0 ? '' : '${exerciseEnd % 60}ふん'}'
                      'にもどります♡',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF785039),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.village && widget.onEnterCommunityCenter != null)
          Positioned(
            left: width * 155 / 756,
            top: height * 507 / 1344,
            width: width * 132 / 756,
            height: height * 62 / 1344,
            child: Semantics(
              button: true,
              label: '公民館に入る',
              child: GestureDetector(
                key: const ValueKey('village-community-center-entrance'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterCommunityCenter,
                child: Image.asset(
                  'assets/ui/village_signs/community_center_sign.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.village && widget.roomSign != null)
          Positioned(
            left: width * (widget.roomDiscovered ? 365 : 335) / 756,
            top: height * (widget.roomDiscovered ? 550 : 495) / 1344,
            width: width * (widget.roomDiscovered ? 76 : 122) / 756,
            height: height * (widget.roomDiscovered ? 32 : 96) / 1344,
            child: Semantics(
              button: true,
              label: widget.roomDiscovered
                  ? '${widget.roomSign}さんのおうち'
                  : widget.roomSign,
              child: GestureDetector(
                key: const ValueKey('village-room-sign'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterRoom,
                child: LayoutBuilder(
                  builder: (context, constraints) => Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        widget.roomDiscovered
                            ? 'assets/ui/village_signs/room_nameplate.png'
                            : 'assets/ui/village_signs/room_discovery_note.png',
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          constraints.maxWidth * .20,
                          constraints.maxHeight * (widget.roomDiscovered ? .18 : .27),
                          constraints.maxWidth * .20,
                          constraints.maxHeight * .18,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.roomSign!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: widget.roomDiscovered
                                  ? const Color(0xFFFFF2D6)
                                  : const Color(0xFF785039),
                              fontSize: widget.roomDiscovered ? 20 : 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.village &&
            widget.showSalonEntranceMarker && widget.onEnterSalon != null)
          Positioned(
            left: width * 574 / 756,
            top: height * 475 / 1344,
            width: width * 164 / 756,
            height: height * 54 / 1344,
            child: Semantics(
              button: true,
              label: '桜の美容室に入る',
              child: GestureDetector(
                key: const ValueKey('village-salon-open-marker'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterSalon,
                child: Image.asset(
                  'assets/ui/village_signs/salon_sign.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.shopping && widget.onEnterNightCafe != null)
          Positioned(
            left: width * 70 / 768,
            top: height * 645 / 1376,
            width: width * 175 / 768,
            height: height * 130 / 1376,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onEnterNightCafe,
              child: const SizedBox.expand(),
            ),
          ),
        if (widget.area == TownArea.shopping && widget.onEnterNightCafe != null)
          Positioned(
            left: width * 70 / 768,
            top: height * 555 / 1376,
            width: width * 180 / 768,
            height: height * 90 / 1376,
            child: Semantics(
              button: true,
              label: '夜カフェへ',
              child: GestureDetector(
                key: const ValueKey('shopping-night-cafe-entrance'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterNightCafe,
                child: Image.asset(
                  'assets/ui/shopping_signs/night_cafe_sign.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.shopping && widget.onEnterFurnitureShop != null)
          Positioned(
            left: width * 660 / 768,
            top: height * 635 / 1376,
            width: width * 108 / 768,
            height: height * 155 / 1376,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onEnterFurnitureShop,
              child: const SizedBox.expand(),
            ),
          ),
        if (widget.area == TownArea.shopping && widget.onEnterFurnitureShop != null)
          Positioned(
            left: width * 615 / 768,
            top: height * 545 / 1376,
            width: width * 150 / 768,
            height: height * 90 / 1376,
            child: Semantics(
              button: true,
              label: 'だいくさんの家具屋',
              child: GestureDetector(
                key: const ValueKey('shopping-daiku-shop-entrance'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterFurnitureShop,
                child: Image.asset(
                  'assets/ui/shopping_signs/furniture_shop_sign.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.shopping && widget.onEnterBakery != null)
          Positioned(
            left: width * shoppingBakeryDoor.left / 768,
            top: height * shoppingBakeryDoor.top / 1376,
            width: width * shoppingBakeryDoor.width / 768,
            height: height * shoppingBakeryDoor.height / 1376,
            child: Semantics(
              button: true,
              label: '洋菓子店に入る',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('shopping-bakery-entrance'),
                  onTap: widget.onEnterBakery,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.shopping &&
            widget.showBakeryEntranceMarker && widget.onEnterBakery != null)
          Positioned(
            left: width * 460 / 768,
            top: height * 470 / 1376,
            width: width * 205 / 768,
            height: height * 80 / 1376,
            child: Semantics(
              button: true,
              label: '洋菓子店に入る',
              child: GestureDetector(
                key: const ValueKey('shopping-bakery-open-marker'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onEnterBakery,
                child: Image.asset(
                  'assets/ui/shopping_signs/bakery_sign.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        if (widget.area == TownArea.village && widget.onEnterSalon != null)
          Positioned(
            left: width * villageSalonDoor.left / 756,
            top: height * villageSalonDoor.top / 1344,
            width: width * villageSalonDoor.width / 756,
            height: height * villageSalonDoor.height / 1344,
            child: Semantics(
              button: true,
              label: '桜の美容室に入る',
              child: Tooltip(
                message: '桜の美容室',
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: const ValueKey('village-salon-entrance'),
                    onTap: widget.onEnterSalon,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  (double, int, Positioned) _resident(
    TownResident resident,
    int index,
    int totalSlots,
    double width,
    double height,
    double size,
    bool reduced,
    (int, TownWalkRoute)? reserved,
    Rect? excludedFootRect,
  ) {
    // At night Tonko is a club guest; tapping her must not open the stall.
    final isShopkeeper = widget.area == TownArea.plaza &&
        widget.marcheOpen && widget.debugTownResidents == null &&
        !(widget.oyasumi?.takesOver(widget.area) ?? false) &&
        !(widget.timedEvents?.takesOver(widget.area) ?? false) &&
        resident == tonkoMarcheOwner;
    final familyOuting = widget.area == TownArea.shopping &&
        widget.debugTownResidents == null &&
        (widget.visit ?? _standaloneVisit).isFamilyOuting(
          widget.residents, widget.lifetimePoints,
          afterOyasumiClub: widget.afterOyasumiClub,
          suspended: widget.timedEvents?.nailistOyasumiAfterWork ?? false);
    // The CMS is the single source of base sprite size and top-left coordinates
    // for the clinic. An unknown staff member must fail instead of silently
    // falling back to a random town position.
    final clinicPlacement = widget.area == TownArea.hospital
        ? facilityPlacement('hospital', resident.id)
        : null;
    // Bench behavior is only for ordinary daytime visits, never an event.
    final bench = widget.area == TownArea.park &&
            widget.debugTownResidents == null &&
            !(widget.oyasumi?.night ?? false) &&
            widget.oyasumi?.background(widget.area) == null &&
            !(widget.oyasumi?.takesOver(widget.area) ?? false) &&
            !(widget.timedEvents?.takesOver(widget.area) ?? false) &&
            widget.timedEvents?.route(widget.area, resident) == null
        ? parkBenches[resident] : null;
    final benchPose = bench == null || reduced ? null : bench.pose(
      elapsed: _elapsedMillis(resident), slot: index, totalSlots: totalSlots,
      footOffsetX: size / 2 / width, footOffsetY: size / height,
      talking: _pauseStarted.containsKey(resident),
      wokenCycle: _benchWokenAt.containsKey(resident)
          ? bench.cycleAt(_benchWokenAt[resident]!) : null,
    );
    final route = familyOuting && resident == familyOutingMother
        ? const TownWalkRoute(.36, .67, stay: true)
        : familyOuting && resident == familyOutingDaughter
            ? const TownWalkRoute(.49, .67, stay: true)
            : widget.timedEvents?.route(widget.area, resident) ??
                widget.oyasumi?.route(widget.area, resident) ?? (isShopkeeper
        ? plazaMarcheStaffRoute
        : clinicPlacement != null ? null : boundedTownWalkRoute(
            _walkRegionId, resident.id, index, totalSlots: totalSlots,
            footOffsetX: size / 2 / width, footOffsetY: size / height,
            reserved: reserved, excludedFootRect: excludedFootRect));
    final origin = route == null
        ? townWalkOrigin(index, totalSlots: totalSlots)
        : (route.x, route.y);
    final scareAge = _farmerScareStartTick != null &&
            identical(_farmerScareVisit, widget.visit ?? _standaloneVisit) &&
            _farmerScareArea == widget.area && !reduced &&
            (excludedFootRect == null ||
                _farmerScareStartPose!.x + size / 2 / width <
                    excludedFootRect.left)
        ? (_ticks - _farmerScareStartTick!) * _frameDuration.inMilliseconds
        : null;
    final pose = benchPose?.walk ?? (clinicPlacement != null
        ? const TownWalkPose(x: 0, y: 0, direction: null, frame: 0)
        : resident == TownResident.c027_daydreamer &&
            scareAge != null
        ? farmerScarePose(
            _farmerScareStartPose!,
            Duration(milliseconds: scareAge),
            fleeRight: _farmerScareRight,
          )
        : reduced
            ? TownWalkPose(
                x: origin.$1,
                y: origin.$2,
                direction: null,
                frame: 0,
              )
            : townWalkPose(
                index,
                Duration(milliseconds: _elapsedMillis(resident)),
                totalSlots: totalSlots,
                route: route,
              ));
    // The scripted sprint must not cross into the stall's reserved space.
    final maxScareX = excludedFootRect == null ? null
        : excludedFootRect.left - size / 2 / width - .001;
    final stoppedAtStall = resident == TownResident.c027_daydreamer &&
        scareAge != null && maxScareX != null && pose.x > maxScareX;
    final direction = stoppedAtStall ? null : pose.direction;
    final walking = direction != null &&
        !_pauseStarted.containsKey(resident) && !reduced;
    // Event exercises have their own poses. Clinic residents step in place
    // without changing their fixed foot anchors; the shopkeeper occasionally
    // uses ordinary walking frames too.
    final eventExercise =
        widget.timedEvents?.stepsInPlace(widget.area, resident) ?? false;
    final canAnimate = !reduced && !_pauseStarted.containsKey(resident);
    final stepping = canAnimate && isShopkeeper && _ticks % 56 < 12;
    final clinicStepping = canAnimate && clinicPlacement != null;
    final clinicFrame = (_elapsedMillis(resident) ~/ 450 + index) % 4;
    final asset = benchPose?.asset ?? (eventExercise
        ? resident.exerciseFrontAsset(canAnimate ? (_ticks ~/ 3) % 4 : null)
        : clinicStepping
            ? resident.walkAsset(WalkDirection.front, clinicFrame)
            : stepping
                ? resident.walkAsset(WalkDirection.front, (_ticks ~/ 3) % 4)
                : walking
                    ? resident.walkAsset(direction, pose.frame)
                    : resident.idleAsset);
    // Keep the original bottom-center of the walking sprite as its foot
    // anchor while increasing visual size and its matching tap target.
    final clinicWidthScale = width / (widget.area.sourceWidth ?? width);
    final baseVisualSize = clinicPlacement == null
        ? size * _townResidentScale(benchPose == null
            ? origin.$2 : bench!.approachY - size / height)
        : clinicPlacement.size * clinicWidthScale;
    // Seated art can have a smaller head even on an identical canvas.
    // Scale around the existing seat anchor; never move the seat itself.
    final scaledSize = baseVisualSize * _townAreaResidentScale(widget.area) *
        (benchPose?.visualScale ?? 1.0);
    final footX = clinicPlacement == null
        ? width * (stoppedAtStall ? maxScareX : pose.x) + size / 2
        : (clinicPlacement.x + clinicPlacement.size / 2) * clinicWidthScale;
    final footY = clinicPlacement == null
        ? height * pose.y + size
        : clinicPlacement.y *
                height / (widget.area.sourceHeight ?? height) + baseVisualSize;
    final sprite = Image.asset(
      asset,
      key: isShopkeeper
          ? const ValueKey('marche-shopkeeper-sprite')
          : ValueKey('resident-sprite-$index'),
      width: scaledSize,
      height: scaledSize,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    // The invitation and 'いやもふ～～' are shown in the normal dialog.
    // Only the sweat emoji follows Oyasumi-kun while he scurries away.
    final sweating = resident == TownResident.c027_daydreamer &&
        scareAge != null && scareAge >= 450 && scareAge < 1800;
    return (footY, index, Positioned(
      key: ValueKey('town-resident-${resident.id}'),
      left: footX - scaledSize * (benchPose?.asset != null ? bench!.spriteAnchorX : .5),
      top: footY - scaledSize * (benchPose?.asset != null ? bench!.spriteAnchorY : 1),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: isShopkeeper
                ? widget.onVisitMarche != null
                : widget.onResident != null,
            label: isShopkeeper
                ? 'とんこの薬草茶房でおはなし'
                : '${resident.label}のおはなし',
            child: Tooltip(
              message: isShopkeeper ? 'とんこ（店番中）' : resident.label,
              child: InkWell(
                key: isShopkeeper
                    ? const ValueKey('marche-shopkeeper')
                    : ValueKey('resident-$index'),
                borderRadius: BorderRadius.circular(20),
                onTap: isShopkeeper
                    ? widget.onVisitMarche
                    : widget.onResident == null ? null : () => _talk(resident),
                child: walking && resident.mirrorWalk(direction)
                    ? Transform.flip(flipX: true, child: sprite)
                    : sprite,
              ),
            ),
          ),
          if (sweating)
            Positioned(
              left: scaledSize * .35,
              bottom: scaledSize * .88,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const ValueKey('farmer-scare-sweat'),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: Colors.brown, width: 1),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    child: Text('💦', style: TextStyle(fontSize: 22)),
                  ),
                ),
              ),
            ),
        ],
      ),
    ));
  }

  (double, int, Positioned) _visitor(
    RemoteResident resident,
    int index,
    int totalSlots,
    double width,
    double height,
    double size,
    bool reduced,
    (int, TownWalkRoute)? reserved,
    Rect? excludedFootRect,
  ) {
    final baseUri = widget.remoteContentBaseUri;
    if (baseUri == null) {
      throw StateError('Missing remote sprite base URI for ${resident.id}');
    }
    final regionRoute = boundedTownWalkRoute(_walkRegionId, resident.id, index,
        totalSlots: totalSlots, footOffsetX: size / 2 / width,
        footOffsetY: size / height, reserved: reserved,
        excludedFootRect: excludedFootRect);
    final origin = (regionRoute.x, regionRoute.y);
    final pose = reduced
        ? TownWalkPose(x: origin.$1, y: origin.$2, direction: null, frame: 0)
        : townWalkPose(
            index,
            Duration(milliseconds: _visitorElapsed(resident)),
            totalSlots: totalSlots,
            route: regionRoute,
          );
    final walking = pose.direction != null &&
        !_remotePauseStarted.containsKey(resident.id) && !reduced;
    final filename = walking
        ? 'walk_${pose.direction!.name}_0${pose.frame + 1}.webp'
        : 'idle_front_01.webp';
    final uri = remoteSpriteUri(baseUri, resident, filename);
    final scale = size * _townResidentScale(origin.$2) *
        _townAreaResidentScale(widget.area);
    final footX = width * pose.x + size / 2;
    final footY = height * pose.y + size;
    final sprite = Image.network(
      uri.toString(),
      key: ValueKey('remote-visitor-sprite-${resident.id}'),
      width: scale,
      height: scale,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stackTrace) => SizedBox(
        width: scale,
        height: scale,
        child: Tooltip(
          message: 'スプライト取得エラー $uri: $error',
          child: const Icon(Icons.broken_image_outlined, color: Colors.red),
        ),
      ),
    );
    return (footY, index, Positioned(
      key: ValueKey('town-visitor-${resident.id}'),
      left: footX - scale / 2,
      top: footY - scale,
      child: Semantics(
        button: widget.onRemoteVisitor != null,
        label: '${resident.label}のおはなし',
        child: Tooltip(
          message: resident.label,
          child: InkWell(
            key: ValueKey('remote-visitor-${resident.id}'),
            borderRadius: BorderRadius.circular(20),
            onTap: widget.onRemoteVisitor == null
                ? null : () => _talkToVisitor(resident),
            child: sprite,
          ),
        ),
      ),
    ));
  }

}
