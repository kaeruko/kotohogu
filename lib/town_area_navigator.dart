import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dev_tools.dart';
import 'gacha_hud.dart';
import 'resident_collection.dart';
import 'oyasumi_club.dart';
import 'timed_events.dart';
import 'local_content_preview.dart';
import 'salon_room.dart';
import 'bakery_room.dart';
import 'herbal_pharmacy_room.dart';
import 'community_center_room.dart';
import 'night_cafe_room.dart';
import 'town.dart';
import 'shop_guide.dart';
import 'town_areas.dart';
import 'island_scene.dart';

/// Swipe or use arrows to move between independent town neighborhoods.
class TownAreaNavigator extends StatefulWidget {
  const TownAreaNavigator({
    super.key,
    required this.area,
    this.visit,
    this.sceneKey,
    required this.onAreaChanged,
    this.onExitFacility,
    required this.lifetimePoints,
    required this.residents,
    this.debugTownResidents,
    this.afterOyasumiClub = false,
    this.remoteVisitors = const [],
    this.remoteContentBaseUri,
    this.onRemoteVisitor,
    this.salonUnlockMode = SalonUnlockDebugMode.normal,
    this.onResident,
    this.oyasumi,
    this.clock,
    this.timedEvents,
    this.onSalonResident,
    this.onBakeryResident,
    this.onHerbalPharmacyResident,
    this.onCommunityCenterResident,
    this.onNightCafeResident,
    this.marcheOpen = false,
    this.onVisitMarche,
    this.roomSign,
    this.roomDiscovered = false,
    this.onEnterRoom,
    this.onEnterFurnitureShop,
  });

  final TownArea area;
  /// Shared across area changes and with town conversation conditions.
  final TownVisit? visit;
  /// Preserve the painted scene and its semantics when the long town page scrolls.
  final GlobalKey? sceneKey;
  final ValueChanged<TownArea> onAreaChanged;
  final VoidCallback? onExitFacility;
  final int lifetimePoints;
  final List<TownResident> residents;
  final List<TownResident>? debugTownResidents;
  final bool afterOyasumiClub;
  final List<RemoteResident> remoteVisitors;
  final Uri? remoteContentBaseUri;
  final Future<void> Function(RemoteResident)? onRemoteVisitor;
  final SalonUnlockDebugMode salonUnlockMode;
  final Future<void> Function(TownResident)? onResident;
  final OyasumiScene? oyasumi;
  final DateTime Function()? clock;
  final TownTimedEvents? timedEvents;
  final Future<void> Function(TownResident)? onSalonResident;
  final Future<void> Function(TownResident)? onBakeryResident;
  final Future<void> Function(TownResident)? onHerbalPharmacyResident;
  final Future<void> Function(TownResident)? onCommunityCenterResident;
  final Future<void> Function(TownResident)? onNightCafeResident;
  final bool marcheOpen;
  final VoidCallback? onVisitMarche;
  final String? roomSign;
  final bool roomDiscovered;
  final VoidCallback? onEnterRoom;
  final VoidCallback? onEnterFurnitureShop;

  @override
  State<TownAreaNavigator> createState() => _TownAreaNavigatorState();
}

class _TownAreaNavigatorState extends State<TownAreaNavigator> {
  late final _standaloneVisit = TownVisit();
  TownVisit get _visit => widget.visit ?? _standaloneVisit;
  int? _activePointer;
  Offset? _swipeStart;
  TownArea? _facilityReturnArea;

  /// Only unlocked neighborhoods are navigable in normal play. Debug town
  /// previews and the salon facility test may temporarily explore all areas.
  bool _canVisit(TownArea area) =>
      area.isUnlocked(widget.lifetimePoints, owned: widget.residents) ||
      widget.debugTownResidents != null ||
      (developerToolsAvailable &&
          widget.salonUnlockMode != SalonUnlockDebugMode.normal);

  TownArea? _destination(int direction) {
    if (widget.area.guideOnly) return null;
    for (var index = widget.area.index + direction;
        index >= 0 && index < TownArea.values.length; index += direction) {
      final candidate = TownArea.values[index];
      if (!candidate.guideOnly && _canVisit(candidate)) return candidate;
    }
    return null;
  }

  void _move(int direction) {
    final destination = _destination(direction);
    if (destination != null) _navigateTo(destination);
  }

  void _navigateTo(TownArea area) {
    if (!_canVisit(area)) return;
    if (area.guideOnly && !widget.area.guideOnly) {
      _facilityReturnArea = widget.area;
    }
    widget.onAreaChanged(area);
  }

  void _visitGuideArea(TownArea area) => _navigateTo(area);

  void _exitFacility() {
    final onExit = widget.onExitFacility;
    if (onExit != null) {
      onExit();
      return;
    }
    // A direct visit (e.g. after restoring the town page) has no entry area.
    // In that case the shopping guide is the usual return destination.
    final enteredFrom = _facilityReturnArea;
    final destination = enteredFrom != null && _canVisit(enteredFrom)
        ? enteredFrom
        : _canVisit(TownArea.shopping) ? TownArea.shopping : TownArea.plaza;
    _facilityReturnArea = null;
    widget.onAreaChanged(destination);
  }

  Widget _facilityExit(BoxConstraints constraints, TownArea area) {
    // Project the illustrated doormat through the same centered BoxFit.contain
    // transform as the facility's TownScene.
    final sourceWidth = area.sourceWidth!.toDouble();
    final sourceHeight = area.sourceHeight!.toDouble();
    final scale = math.min(constraints.maxWidth / sourceWidth,
        constraints.maxHeight / sourceHeight);
    final exitY = area == TownArea.hospital ? 1415.0 : 1505.0;
    final centerY = (constraints.maxHeight - sourceHeight * scale) / 2
        + exitY * scale;
    const buttonSize = 48.0;
    final bottom = (constraints.maxHeight - centerY - buttonSize / 2)
        .clamp(12.0, math.max(12.0, constraints.maxHeight - buttonSize - 12))
        .toDouble();
    return Positioned(
      left: 0, right: 0, bottom: bottom,
      child: Center(
        child: IconButton.filledTonal(
          key: const ValueKey('town-facility-exit'),
          tooltip: '外に出る',
          onPressed: _exitFacility,
          icon: const Icon(Icons.arrow_downward),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.area;
    final debugPreview = widget.debugTownResidents != null;
    final unlocked = area.isUnlocked(widget.lifetimePoints, owned: widget.residents);
    // Facility debug modes also allow traversing intermediate neighborhoods.
    final salonOverride = developerToolsAvailable &&
        widget.salonUnlockMode != SalonUnlockDebugMode.normal;
    final accessible = _canVisit(area);
    final clock = widget.clock ?? DateTime.now;
    final cafeSchedule = widget.oyasumi?.schedule;
    final nightCafeOpen = area == TownArea.shopping && unlocked &&
        cafeSchedule != null && cafeSchedule.includes(clock());
    final cafeGuests = nightCafeResidents(widget.residents, widget.lifetimePoints,
        nightAt: widget.oyasumi?.nightAt);
    final canGoPrevious = _destination(-1) != null;
    final canGoNext = _destination(1) != null;
    final showNavigation = canGoPrevious || canGoNext;
    final unlockedAreas = unlockedTownAreas(widget.lifetimePoints, owned: widget.residents)
        .where((area) => !area.guideOnly).toList();
    // The clinic can open before the shopping street. Keep its guide
    // accessible from the plaza without exposing unopened shops.
    final earlyClinicGuide = area == TownArea.plaza &&
        !_canVisit(TownArea.shopping) && _canVisit(TownArea.hospital);
    final unlockedIndex = unlockedAreas.indexOf(area);
    // Locked areas reached by debug navigation are deliberately not counted.
    final areaCounter = unlockedIndex < 0
        ? '未開放'
        : '${unlockedIndex + 1} / ${unlockedAreas.length}';
    Future<void> enterBakery() async {
      if (!isBakeryUnlocked(widget.residents)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(
            'パティシエをガチャでお迎えすると、洋菓子店に入れるよ')),
        );
        return;
      }
      final visit = _visit;
      final owned = List<TownResident>.unmodifiable(widget.residents);
      final customers = visit.enterBakery(owned, unavailable: [
        ...cafeGuests,
        if (widget.timedEvents?.nailistOyasumiAfterWork ?? false)
          TownResident.c050_nailist,
      ]);
      try {
        await Navigator.of(context).push<void>(MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/shopping/bakery'),
          builder: (_) => BakeryRoom(onResident: widget.onBakeryResident,
            ownedResidents: owned, customers: customers),
        ));
      } finally {
        visit.leaveBakery();
      }
    }
    final VoidCallback? enterCafe = nightCafeOpen ? () {
                  final schedule = cafeSchedule;
                  if (!schedule.includes(clock())) {
                    setState(() {});
                    return;
                  }
                  Navigator.of(context).push<void>(MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/shopping/night-cafe'),
                    builder: (_) => NightCafeRoom(
                      schedule: schedule, clock: clock,
                      ownedResidents: widget.residents,
                      lifetimePoints: widget.lifetimePoints,
                      onResident: widget.onNightCafeResident,
                    ),
                  ));
                } : null;
    return LayoutBuilder(
      builder: (context, constraints) => Listener(
      behavior: HitTestBehavior.translucent,
      // A passive pointer listener keeps taps and semantics with the resident
      // buttons and avoids an extra competing horizontal drag recognizer.
      onPointerDown: (event) {
        if (widget.area.guideOnly || _activePointer != null) return;
        _activePointer = event.pointer;
        _swipeStart = event.position;
      },
      onPointerCancel: (event) {
        if (event.pointer != _activePointer) return;
        _activePointer = null;
        _swipeStart = null;
      },
      onPointerUp: (event) {
        if (event.pointer != _activePointer) return;
        final start = _swipeStart;
        _activePointer = null;
        _swipeStart = null;
        if (start == null) return;
        final distance = event.position - start;
        if (distance.dx.abs() < 65 ||
            distance.dx.abs() <= distance.dy.abs() * 1.3) {
          return;
        }
        _move(distance.dx < 0 ? 1 : -1);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (accessible && area.backgroundAsset != null)
            TownScene(
              key: widget.sceneKey,
              area: area,
              visit: _visit,
              lifetimePoints: widget.lifetimePoints,
              residents: widget.residents,
              debugTownResidents: widget.debugTownResidents,
              afterOyasumiClub: widget.afterOyasumiClub,
              remoteVisitors: widget.remoteVisitors,
              remoteContentBaseUri: widget.remoteContentBaseUri,
              onRemoteVisitor: widget.onRemoteVisitor,
              onResident: widget.onResident,
              oyasumi: widget.oyasumi,
              timedEvents: widget.timedEvents,
              marcheOpen: widget.marcheOpen,
              onVisitMarche: widget.onVisitMarche,
              roomSign: widget.roomSign,
              roomDiscovered: widget.roomDiscovered,
              onEnterRoom: widget.onEnterRoom,
              onEnterIsland: area == TownArea.plaza &&
                      isIslandUnlocked(widget.lifetimePoints)
                  ? () => enterKotohoguIsland(context, widget.lifetimePoints)
                  : null,
              onEnterCommunityCenter: area == TownArea.village &&
                  isCommunityCenterUnlocked(widget.lifetimePoints)
                  ? () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: '/village/community-center'),
                        builder: (_) => CommunityCenterRoom(
                          onResident: widget.onCommunityCenterResident,
                          hideShoppingMother: widget.debugTownResidents == null &&
                              _visit.isFamilyOuting(
                                widget.residents, widget.lifetimePoints,
                                afterOyasumiClub: widget.afterOyasumiClub,
                                suspended: cafeGuests.contains(familyOutingDaughter)),
                        ),
                      ),
                    )
                  : null,
              showBakeryEntranceMarker: isBakeryUnlocked(widget.residents),
              onEnterBakery: enterBakery,
              showSalonEntranceMarker: isSalonAccessible(
                widget.residents,
                debugMode: widget.salonUnlockMode,
              ),
              onEnterSalon: () {
                if (!isSalonAccessible(
                  widget.residents,
                  debugMode: widget.salonUnlockMode,
                )) {
                  final forcedClosed = developerToolsAvailable &&
                      widget.salonUnlockMode ==
                          SalonUnlockDebugMode.forceClosed;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(forcedClosed
                          ? 'デバッグ設定で桜の美容室を未開放にしています'
                          : 'おしゃれさんをガチャでお迎えすると、桜の美容室が開放されるよ'),
                    ),
                  );
                  return;
                }
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/village/salon'),
                    builder: (_) => SalonRoom(
                      ownedResidents: widget.residents.where((resident) =>
                        resident != familyOutingDaughter ||
                        widget.debugTownResidents != null ||
                        (widget.timedEvents?.nailistOyasumiAfterWork != true &&
                         !cafeGuests.contains(resident) &&
                         !_visit.isFamilyOuting(
                           widget.residents, widget.lifetimePoints,
                           afterOyasumiClub: widget.afterOyasumiClub,
                         ))).toList(),
                      previewUnownedResidents: developerToolsAvailable &&
                          widget.salonUnlockMode == SalonUnlockDebugMode.forceOpen,
                      onResident: widget.onSalonResident,
                    ),
                  ),
                );
              },
              onEnterNightCafe: enterCafe,
              onEnterFurnitureShop: widget.onEnterFurnitureShop,
              fillViewport: true,
            )
          else
            _AreaPreparation(
              area: area,
              unlocked: unlocked,
              debugPreview: debugPreview || salonOverride,
              lifetimePoints: widget.lifetimePoints,
              residents: areaResidents(
                widget.residents,
                area,
                lifetimePoints: widget.lifetimePoints,
                visit: _visit,
                debugOverride: widget.debugTownResidents,
                afterOyasumiClub: widget.afterOyasumiClub,
                suspendFamilyOuting:
                    widget.timedEvents?.nailistOyasumiAfterWork ?? false,
                night: widget.oyasumi?.night ?? false,
                nightAt: widget.oyasumi?.nightAt,
              ),
              onResident: widget.onResident,
            ),
          if (accessible && (area == TownArea.shopping || earlyClinicGuide))
            Positioned(
              right: 14,
              bottom: 76,
              child: ShopGuide(
                facilitiesOnly: earlyClinicGuide,
                bakery: earlyClinicGuide ? null : enterBakery,
                bakeryUnlocked: isBakeryUnlocked(widget.residents),
                furniture: earlyClinicGuide ? null : widget.onEnterFurnitureShop,
                cafe: enterCafe,
                library: _canVisit(TownArea.library)
                    ? () => _visitGuideArea(TownArea.library) : null,
                hospital: _canVisit(TownArea.hospital)
                    ? () => _visitGuideArea(TownArea.hospital) : null,
                pharmacy: earlyClinicGuide ? null : () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: '/shopping/herbal-pharmacy'),
                    builder: (_) => HerbalPharmacyRoom(
                      onResident: widget.onHerbalPharmacyResident,
                    ),
                  ),
                ),
              ),
            ),
          if (area.guideOnly)
            _facilityExit(constraints, area),
          if (showNavigation)
            Positioned(
            top: math.max(
              92.0,
              PinnedGachaHud.reservedHeightForWidth(constraints.maxWidth) + 12,
            ),
            left: 12,
            right: 12,
            child: Row(
              key: const ValueKey('town-area-navigation-row'),
              children: [
                if (canGoPrevious)
                  IconButton.filledTonal(
                    key: const ValueKey('town-area-previous'),
                    tooltip: '前のエリア',
                    onPressed: () => _move(-1),
                    icon: const Icon(Icons.chevron_left),
                  )
                else
                  const SizedBox(width: 48),
                Expanded(
                  child: Center(
                    child: Text(
                      areaCounter,
                      semanticsLabel: '${area.label} $areaCounter',
                      style: const TextStyle(
                        color: Color(0xFF63351F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (canGoNext)
                  IconButton.filledTonal(
                    key: const ValueKey('town-area-next'),
                    tooltip: '次のエリア',
                    onPressed: () => _move(1),
                    icon: const Icon(Icons.chevron_right),
                  )
                else
                  const SizedBox(width: 48),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Unfinished background art stays explicit; residents can still chat in
/// unlocked areas, while a locked area reveals neither its roster nor chats.
class _AreaPreparation extends StatelessWidget {
  const _AreaPreparation({
    required this.area,
    required this.unlocked,
    required this.debugPreview,
    required this.lifetimePoints,
    required this.residents,
    required this.onResident,
  });

  final TownArea area;
  final bool unlocked;
  final bool debugPreview;
  final int lifetimePoints;
  final List<TownResident> residents;
  final Future<void> Function(TownResident)? onResident;

  @override
  Widget build(BuildContext context) {
    final accessible = unlocked || debugPreview;
    return ColoredBox(
      color: const Color(0xFFFFF1DE),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 172, 24, 84),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                accessible ? Icons.home_work_outlined : Icons.lock_outline,
                size: 56, color: const Color(0xFF906B55)),
              const SizedBox(height: 14),
              Text(
                accessible ? '景色を準備中だよ' : 'まだ行けないエリアだよ',
                key: const ValueKey('town-area-status'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF63351F),
                  fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                accessible ? area.description
                    : area == TownArea.hospital
                        ? 'せんせいをガチャでお迎えすると開放されるよ'
                        : '累計${area.unlockAt}ことほぎで開放\n'
                      'あと${area.unlockAt - lifetimePoints}ことほぎ',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF6E5B4A), height: 1.7),
              ),
              if (debugPreview && !unlocked) ...[
                const SizedBox(height: 6),
                const Text('デバッグ用プレビュー',
                    style: TextStyle(fontSize: 12)),
              ],
              if (accessible) ...[
                const SizedBox(height: 22),
                if (residents.isEmpty)
                  const Text('住民が引っ越してくるのを待っているよ。')
                else ...[
                  const Text('このエリアの住民',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final resident in residents)
                        Semantics(
                          button: onResident != null,
                          label: '${resident.label}のおはなし',
                          child: InkWell(
                            key: ValueKey('area-resident-${resident.id}'),
                            onTap: onResident == null ? null
                                : () => onResident!(resident),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 88,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF9EA),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFE7CBA0)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    resident.idleAsset,
                                    width: 58, height: 58,
                                    excludeFromSemantics: true),
                                  Text(
                                    resident.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
