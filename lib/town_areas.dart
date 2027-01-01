import 'dart:math' as math;

import 'facility_layout.dart';
import 'marche.dart';
import 'resident_collection.dart';

/// Each neighborhood owns its independently sourced artwork.
/// The user's selected area is UI-only; no progress save migration is required.
enum TownArea {
  // BEGIN CMS TOWN AREAS
  plaza("plaza", "中央ひろば", "みんなが集まるまちの中心。", 0, "assets/kotohogu/town_plaza_background.png", 937, 1679),
  park("park", "ふれあい公園", "お散歩やおしゃべりを楽しむ場所。", 90, "assets/kotohogu/park_background.png", 941, 1672),
  shopping("shopping", "ことほぎ商店街", "お店と仕事の話が聞こえてくる通り。", 180, "assets/kotohogu/street_background.png", 941, 1672),
  village("village", "のんびり里", "畑とおうちで、それぞれのペースで暮らす場所。", 240, "assets/kotohogu/village_background.webp", 756, 1344),
  library("library", "ことほぎ図書館", "本を読んだり、学んだり、静かに過ごせる場所。", 390, "assets/kotohogu/library_background.png", 941, 1672),
  hospital("hospital", "びょういん", "せんせいがみんなを迎える、花に囲まれた動物病院。", 0, "assets/kotohogu/hospital_background.png", 941, 1672);
  // END CMS TOWN AREAS

  const TownArea(this.id, this.label, this.description, this.unlockAt,
      this.backgroundAsset, this.sourceWidth, this.sourceHeight);

  final String id;
  final String label;
  final String description;
  /// Earned lifetime mission points, never the spendable currency balance.
  final int unlockAt;
  /// No fallback to another area's artwork when this is null.
  final String? backgroundAsset;
  /// Intrinsic pixels for the matching background asset.
  /// The artwork and its walkers must share this source coordinate system.
  final int? sourceWidth;
  final int? sourceHeight;

  /// Indoor destinations are reached from the destination guide, not
  /// through the ordinary town carousel.
  bool get guideOnly => this == library || this == hospital;

  /// Normal outdoor cast limit; the clinic keeps its dedicated placement.
  int? get residentLimit => switch (this) {
    TownArea.plaza => 6,
    TownArea.park => 5,
    TownArea.shopping => 5,
    TownArea.village => 4,
    TownArea.library => 3,
    TownArea.hospital => null,
  };

  bool isUnlocked(int lifetimePoints, {Iterable<TownResident> owned = const []}) =>
      this == TownArea.hospital
          ? owned.contains(TownResident.cat)
          : lifetimePoints >= unlockAt;

  static TownArea fromId(String id) => values.firstWhere(
    (area) => area.id == id,
    orElse: () => throw FormatException('Unknown town area ID: $id'),
  );
}

/// The house appears after the opening story, before the player discovers it.
String villageBackground({required bool hasRoom, required bool night}) =>
    switch ((hasRoom, night)) {
      (false, false) => 'assets/kotohogu/village_background_no_room.webp',
      (false, true) => 'assets/kotohogu/village_background_night_no_room.webp',
      (true, false) => 'assets/kotohogu/village_background.webp',
      (true, true) => 'assets/kotohogu/village_background_night.webp',
    };

/// Areas counted in the town-page indicator, based solely on actual
/// lifetime-point unlocks. Debug navigation must not increase the total.
List<TownArea> unlockedTownAreas(int lifetimePoints,
    {Iterable<TownResident> owned = const []}) =>
    List<TownArea>.unmodifiable(
      TownArea.values.where((area) => area.isUnlocked(lifetimePoints, owned: owned)),
    );

/// After the Oyasumi Club story, the daughter starts relying on her mother
/// and they sometimes go shopping together. No explicit breakup scene.
/// IDs and persisted gacha ownership remain unchanged.
const familyOutingMother = TownResident.c051_dog_aunt;
const familyOutingDaughter = TownResident.c050_nailist;

/// The cake shop welcomes only these owned residents as occasional customers.
const bakeryCustomerCandidates = [
  TownResident.c054_tanuki,
  TownResident.c051_dog_aunt,
  TownResident.c050_nailist,
  TownResident.c043_senior_cat,
  TownResident.c035_beaty,
];

/// One in-memory outing, shared by rendering and conversation conditions.
/// Each walker draws once from eligible unlocked areas. New walkers can
/// join without redrawing existing destinations. Re-entering town creates a
/// new visit; area navigation, rebuilds and conversations keep this instance.
class TownVisit {
  TownVisit({math.Random? random, math.Random? appearanceRandom,
      this.familyOutingOverride})
      : _random = random ?? math.Random(),
        _appearanceRandom = appearanceRandom ?? math.Random();

  final math.Random _random;
  final math.Random _appearanceRandom;
  final _appearanceOrder = <TownArea, List<String>>{};
  final _remoteCandidates = <TownArea, List<String>>{};
  List<TownResident>? _bakeryCustomers;

  List<TownResident> get bakeryCustomers => _bakeryCustomers ?? const [];

  /// Draw once per shop entry, not per frame or conversation.
  List<TownResident> enterBakery(Iterable<TownResident> owned,
      {Iterable<TownResident> unavailable = const []}) {
    if (_bakeryCustomers != null) {
      throw StateError('Bakery visit already active');
    }
    if (!isBakeryUnlocked(owned)) throw StateError('Bakery is locked');
    final candidates = bakeryCustomerCandidates.where((r) =>
        owned.contains(r) && !unavailable.contains(r) &&
        !bakeryResidents(owned).contains(r)).toList()
      ..shuffle(_appearanceRandom);
    final max = math.min(3, candidates.length);
    final count = max == 0 ? 0 : 1 + _appearanceRandom.nextInt(max);
    return _bakeryCustomers = List.unmodifiable(candidates.take(count));
  }

  void leaveBakery() {
    if (_bakeryCustomers == null) throw StateError('No active bakery visit');
    _bakeryCustomers = null;
  }

  /// Keep the randomized order for this visit. New candidates join the end
  /// rather than displacing residents already selected in ordinary play.
  Set<String> limitAppearance(TownArea area, Iterable<String> candidates,
      {Iterable<String> priority = const []}) {
    final ids = candidates.toSet();
    final limit = area.residentLimit;
    if (limit == null) return ids;
    final order = _appearanceOrder.putIfAbsent(area, () => <String>[]);
    final newcomers = ids.where((id) => !order.contains(id)).toList()
      ..shuffle(_appearanceRandom);
    order.addAll(newcomers);
    final selected = priority.where(ids.contains).toSet();
    // A scripted cast is never split, even if it exceeds the ordinary cap.
    for (final id in order) {
      if (selected.length >= limit) break;
      if (ids.contains(id)) selected.add(id);
    }
    return selected;
  }

  void setRemoteCandidates(TownArea area, Iterable<String> ids) {
    _remoteCandidates[area] = List.unmodifiable(ids);
  }

  List<String> remoteCandidates(TownArea area) =>
      _remoteCandidates[area] ?? const [];
  /// Deterministic override for tests. Production draws once per eligible visit.
  final bool? familyOutingOverride;
  final Map<String, TownArea> _destinations = {};
  bool? _familyOuting;
  int _afterWorkDialogueTurns = 0;
  final Map<String, int> _familyConversations = {};

  bool _farmerScarePlayed = false;
  bool _farmerScareRequested = false;

  /// The normal farm-invitation dialogue comes first. A completed dialogue
  /// requests the sprint, which the visible town scene consumes next frame.
  bool get canOfferFarmerScare =>
      !_farmerScarePlayed && !_farmerScareRequested;

  void requestFarmerScare() {
    if (canOfferFarmerScare) _farmerScareRequested = true;
  }

  /// The escape is shown once per town visit and needs no saved progress.
  bool claimFarmerScare() {
    if (!_farmerScareRequested || _farmerScarePlayed) return false;
    _farmerScareRequested = false;
    _farmerScarePlayed = true;
    return true;
  }

  /// Each eligible visit has a 1-in-4 chance of a shopping outing after
  /// the existing club progress reaches 3. No new save data is needed.
  bool isFamilyOuting(
    Iterable<TownResident> owned,
    int lifetimePoints, {
    bool afterOyasumiClub = false,
    bool suspended = false,
  }) {
    // Leave the visit's existing draw intact during the after-work encounter.
    if (suspended || !afterOyasumiClub) return false;
    if (_familyOuting != null) return _familyOuting!;
    final family = owned.toSet();
    if (!TownArea.shopping.isUnlocked(lifetimePoints) ||
        !family.contains(familyOutingMother) ||
        !family.contains(familyOutingDaughter)) {
      return false;
    }
    return _familyOuting = familyOutingOverride ?? _random.nextInt(4) == 0;
  }

  /// Dedicated two-voice CMS lines cycle independently for mother and daughter.
  String nextFamilyOutingDialogueId(TownResident speaker) {
    final options = switch (speaker) {
      familyOutingMother => const ['051_dog_aunt_020', '051_dog_aunt_021'],
      familyOutingDaughter => const ['050_nailist_028', '050_nailist_029'],
      _ => throw ArgumentError.value(speaker, 'speaker'),
    };
    final count = _familyConversations[speaker.id] ?? 0;
    _familyConversations[speaker.id] = count + 1;
    return options[count % options.length];
  }

  /// Either guest advances the same three-part after-work conversation.
  ({String id, TownResident speaker}) nextAfterWorkDialogue(TownResident tapped) {
    if (tapped != TownResident.c050_nailist &&
        tapped != TownResident.c027_daydreamer) {
      throw ArgumentError.value(tapped, 'tapped', 'Not an after-work guest');
    }
    const turns = <({String id, TownResident speaker})>[
      (id: '050_nailist_032', speaker: TownResident.c050_nailist),
      (id: '027_daydreamer_009', speaker: TownResident.c027_daydreamer),
      (id: '027_daydreamer_010', speaker: TownResident.c027_daydreamer),
    ];
    final turn = turns[_afterWorkDialogueTurns % turns.length];
    _afterWorkDialogueTurns++;
    return turn;
  }

  TownArea? destinationFor({
    required String residentId,
    required bool walkInTown,
    required String homeAreaId,
    required int lifetimePoints,
    bool marcheOpen = false,
    bool hospitalOpen = false,
    bool night = false,
  }) {
    if (residentId.isEmpty) throw ArgumentError('Resident ID must not be empty');
    if (lifetimePoints < 0) {
      throw RangeError.value(lifetimePoints, 'lifetimePoints', 'Must be >= 0');
    }
    if (residentId == TownResident.cat.id) return TownArea.hospital;
    if (residentId == TownResident.c030_pig_nurse.id) {
      return hospitalOpen ? TownArea.hospital : null;
    }
    // Configured clinic visitors join the doctor once the clinic opens.
    // Before opening, they can still visit ordinary unlocked neighborhoods.
    if (hospitalOpen && facilityPlacements('hospital')
        .any((placement) => placement.residentId == residentId)) {
      return TownArea.hospital;
    }
    if (homeAreaId == 'salon') return null;
    // Legacy outdoor home IDs are validated for compatibility, but do not
    // constrain or weight random outings. Only 'salon' means indoor-only.
    TownArea.fromId(homeAreaId);
    if (!walkInTown) return null;
    // Kakapo watches the stars in the park at night, once it is unlocked.
    // Daytime outings retain their original random destinations.
    if (night && residentId == TownResident.c056_kakapo.id &&
        TownArea.park.isUnlocked(lifetimePoints)) {
      return TownArea.park;
    }
    // Pochakun and Pasokon-kun meet at the library once it opens.
    // Before then, they still visit ordinary unlocked neighborhoods.
    if ((residentId == TownResident.c054_tanuki.id ||
         residentId == TownResident.c020_yagi.id) &&
        TownArea.library.isUnlocked(lifetimePoints)) {
      return TownArea.library;
    }
    if (marcheOpen && residentId == tonkoMarcheOwner.id) {
      return TownArea.plaza;
    }
    final destination = _destinations.putIfAbsent(residentId, () {
      // Keep the library quiet: its regulars are fixed above. Oyasumi-kun
      // and the book-loving professor may also drop in.
      final unlocked = unlockedTownAreas(lifetimePoints)
          .where((area) => area != TownArea.library ||
              residentId == TownResident.c027_daydreamer.id ||
              residentId == TownResident.c008_professor.id)
          .toList();
      if (unlocked.isEmpty) throw StateError('No eligible unlocked town area');
      return unlocked[_random.nextInt(unlocked.length)];
    });
    if (!destination.isUnlocked(lifetimePoints)) {
      throw StateError(
        'Town visit destination is locked: $residentId, '
        '${destination.id}, lifetimePoints=$lifetimePoints',
      );
    }
    return destination;
  }
}

/// Indoor residents never move outdoors; an open stall fixes Tonko at work.
TownArea? residentCurrentArea(
  TownResident resident,
  int lifetimePoints, {
  required TownVisit visit,
  bool marcheOpen = false,
  bool hospitalOpen = false,
  bool night = false,
}) => visit.destinationFor(
  residentId: resident.id,
  walkInTown: resident.walkInTown,
  homeAreaId: resident.homeAreaId,
  lifetimePoints: lifetimePoints,
  marcheOpen: marcheOpen,
  hospitalOpen: hospitalOpen,
  night: night,
);

/// The cafe owner and professor welcome everyone after the street opens.
List<TownResident> nightCafeResidents(
  Iterable<TownResident> owned, int lifetimePoints, {DateTime? nightAt}
) {
  if (nightAt == null || !TownArea.shopping.isUnlocked(lifetimePoints)) {
    return const [];
  }
  final members = owned.toSet();
  return List.unmodifiable([
    TownResident.c017_barista,
    TownResident.c008_professor,
    if (members.contains(TownResident.c020_yagi)) TownResident.c020_yagi,
    if (members.contains(TownResident.c050_nailist)) TownResident.c050_nailist,
    if (members.contains(TownResident.c043_senior_cat)) TownResident.c043_senior_cat,
    if (nightAt.hour == 22 && members.contains(TownResident.c056_kakapo))
      TownResident.c056_kakapo,
    if (nightAt.hour == 22 && members.contains(TownResident.c054_tanuki))
      TownResident.c054_tanuki,
  ]);
}

/// Ordinary special placements take precedence over the random cast.
Set<TownResident> priorityTownResidents(TownArea area,
    Iterable<TownResident> candidates, {bool marcheOpen = false,
    bool night = false}) => {
  if (area == TownArea.plaza && marcheOpen) tonkoMarcheOwner,
  if (area == TownArea.park && night) TownResident.c056_kakapo,
  if (area == TownArea.library) ...[
    TownResident.c054_tanuki, TownResident.c020_yagi,
  ],
  if (area == TownArea.shopping &&
      candidates.contains(familyOutingDaughter)) ...[
    familyOutingMother, familyOutingDaughter,
  ],
};

/// Allocate walkers to eligible destinations, then select the visit's cast.
/// The debug cast is deliberately different: it previews residents in their
/// legacy catalog area for deterministic manual preview, even when locked.
List<TownResident> areaResidents(
  Iterable<TownResident> owned,
  TownArea area, {
  required int lifetimePoints,
  required TownVisit visit,
  List<TownResident>? debugOverride,
  bool marcheOpen = false,
  bool afterOyasumiClub = false,
  bool suspendFamilyOuting = false,
  bool night = false,
  DateTime? nightAt,
  bool applyLimit = true,
}) {
  final cafeGuests = debugOverride == null
      ? nightCafeResidents(owned, lifetimePoints, nightAt: nightAt)
      : const <TownResident>[];
  final candidates = visibleTownResidents(owned, debugOverride: debugOverride);
  final familyOuting = debugOverride == null &&
      visit.isFamilyOuting(
        owned, lifetimePoints, afterOyasumiClub: afterOyasumiClub,
        suspended: suspendFamilyOuting || cafeGuests.contains(familyOutingDaughter));
  final placed = <TownResident>[
    for (final resident in candidates)
      if (!cafeGuests.contains(resident) &&
          !(familyOuting && resident == familyOutingMother) &&
          (debugOverride != null
              // Debug-only selections retain legacy area assignments.
              ? (resident == TownResident.c030_pig_nurse
                  ? area == TownArea.hospital
                  : resident.walkInTown && resident.homeAreaId == area.id)
              : residentCurrentArea(
                  resident, lifetimePoints, visit: visit,
                  marcheOpen: marcheOpen,
                  hospitalOpen: owned.contains(TownResident.cat),
                  night: night) == area))
        resident,
    // The clinic's encouragement service is available without drawing its nurse.
    if (debugOverride == null && area == TownArea.hospital &&
        owned.contains(TownResident.cat))
      TownResident.c030_pig_nurse,
    if (familyOuting && area == TownArea.shopping)
      familyOutingMother,
    if (familyOuting && area == TownArea.shopping)
      familyOutingDaughter,
  ];
  if (!applyLimit || debugOverride != null) return List.unmodifiable(placed);
  final selected = visit.limitAppearance(area, placed.map((r) => r.id),
      priority: priorityTownResidents(area, placed,
          marcheOpen: marcheOpen, night: night).map((r) => r.id));
  return List.unmodifiable(placed.where((r) => selected.contains(r.id)));
}
