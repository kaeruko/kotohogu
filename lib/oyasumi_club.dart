import 'resident_collection.dart';
import 'town_areas.dart';
import 'town_walk.dart';
import 'timed_events.dart';
import 'oyasumi_config.g.dart';

// Three mission completions (10 kotohogi each) advance one story day.
// This is lifetime earned kotohogi, not the spendable gacha balance.
const int kotohogiPerStoryDay = 30;

/// One selectable event conversation may contain multiple speaking residents.
/// The CMS stores a plain string for a single voice, or a list of speaker turns.
class OyasumiDialogueTurn {
  const OyasumiDialogueTurn(this.resident, this.text);
  final TownResident resident;
  final String text;
}

class OyasumiDialogue {
  const OyasumiDialogue(this.id, this.turns);
  final String id;
  final List<OyasumiDialogueTurn> turns;
  String get text => turns.first.text;
}

/// Only completed story beats are saved. The visible stage is derived.
class OyasumiProgress {
  const OyasumiProgress({
    this.completed = 0,
    this.lastNight,
    this.lastKotohogi,
    this.resignationAtKotohogi,
    this.settlingAtKotohogi,
    this.chapterKotohogi = const {},
  });
  final int completed;
  // Kept for saved-game compatibility and the date of the last conversation;
  // calendar days no longer unlock the next story beat.
  final String? lastNight;
  // Lifetime kotohogi when the last story introduction was read.
  // null in an older save, whose already-earned progress stays unlocked.
  final int? lastKotohogi;
  // Set when the resignation chapter is read. A further 30 kotohogi
  // must be earned before the frog can announce his new job.
  final int? resignationAtKotohogi;
  // The point total when the new routine chapter was read; the joining
  // milestone remains unchanged for resignation, rumor, wish and tea visits.
  final int? settlingAtKotohogi;
  /// Generic checkpoints for additional cloud-defined story chapters.
  final Map<String, int> chapterKotohogi;

  /// A pre-cloud save did not record the Koala completion points. Pin that
  /// chapter to the earned total at upgrade instead of guessing its date.
  OyasumiProgress migrateLegacy(int earnedKotohogi) {
    if (completed < 5 || chapterKotohogi.containsKey('koala')) return this;
    return OyasumiProgress(
      completed: completed,
      lastNight: lastNight,
      lastKotohogi: lastKotohogi,
      resignationAtKotohogi: resignationAtKotohogi,
      settlingAtKotohogi: settlingAtKotohogi,
      chapterKotohogi: {...chapterKotohogi, 'koala': earnedKotohogi},
    );
  }

  Map<String, dynamic> toJson() => {
    'completed': completed,
    'lastNight': lastNight,
    'lastKotohogi': lastKotohogi,
    'resignationAtKotohogi': resignationAtKotohogi,
    'settlingAtKotohogi': settlingAtKotohogi,
    'chapterKotohogi': chapterKotohogi,
  };
  factory OyasumiProgress.fromJson(dynamic data) {
    if (data is! Map ||
        (data.length < 2 || data.length > 6) ||
        !data.containsKey("completed") ||
        !data.containsKey("lastNight") ||
        data.keys.any((key) =>
            key != 'completed' && key != 'lastNight' &&
            key != 'lastKotohogi' && key != 'resignationAtKotohogi' &&
            key != 'settlingAtKotohogi' && key != 'chapterKotohogi') ||
        data['completed'] is! int ||
        data['completed'] < 0 ||
        data['completed'] > 35) {
      throw const FormatException('Invalid club progress');
    }
    final date = data['lastNight'];
    if ((data['completed'] == 0) != (date == null) ||
        (date != null &&
            (date is! String ||
                !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
                DateTime.tryParse(date)?.toIso8601String().substring(0, 10) !=
                    date))) {
      throw const FormatException('Invalid club night');
    }
    final atKotohogi = data['lastKotohogi'];
    if (atKotohogi != null &&
        (atKotohogi is! int || atKotohogi < 0 ||
            atKotohogi % 10 != 0 || data['completed'] == 0)) {
      throw const FormatException('Invalid club kotohogi milestone');
    }
    final resignationAt = data['resignationAtKotohogi'];
    if (resignationAt != null &&
        (resignationAt is! int || resignationAt < 0 ||
            resignationAt % 10 != 0 || data['completed'] < 3 ||
            (atKotohogi != null && resignationAt < atKotohogi))) {
      throw const FormatException('Invalid resignation milestone');
    }
    final settlingAt = data['settlingAtKotohogi'];
    if ((data['completed'] >= 4 && settlingAt == null) ||
        (settlingAt != null &&
         (settlingAt is! int || settlingAt < 0 || settlingAt % 10 != 0 ||
          data['completed'] < 4 ||
          (atKotohogi != null && settlingAt < atKotohogi) ||
          (resignationAt != null && settlingAt < resignationAt)))) {
      throw const FormatException('Invalid settling chapter milestone');
    }
    final checkpoints = data['chapterKotohogi'] ?? <String, dynamic>{};
    if (checkpoints is! Map || checkpoints.length > 32 ||
        checkpoints.entries.any((entry) =>
            entry.key is! String ||
            !RegExp(r'^[a-z][a-z0-9_]{0,49}$').hasMatch(entry.key as String) ||
            entry.value is! int || (entry.value as int) < 0 ||
            (entry.value as int) % 10 != 0)) {
      throw const FormatException('Invalid chapter checkpoints');
    }
    final checked = Map<String, int>.from(checkpoints);
    if (checked.containsKey('settling') &&
        checked['settling'] != settlingAt) {
      throw const FormatException('Settling chapter checkpoint mismatch');
    }
    return OyasumiProgress(
      completed: data['completed'],
      lastNight: date,
      lastKotohogi: atKotohogi,
      resignationAtKotohogi: resignationAt,
      settlingAtKotohogi: settlingAt,
      chapterKotohogi: Map.unmodifiable(checked),
    );
  }
}

class OyasumiScene {
  OyasumiScene({
    required this.saved,
    required Iterable<TownResident> owned,
    required DateTime now,
    this.earnedKotohogi = 0,
    this.enabled = true,
    this.parkCleanerStarted = false,
    this.marcheOpen = false,
    Iterable<String> seenDialogues = const [],
    Map<String, dynamic>? config,
  }) : config = config ?? oyasumiConfig,
       owned = Set.of(owned),
       seenDialogues = Set.of(seenDialogues),
       now = now.toLocal();
  final Map<String, dynamic> config;
  final OyasumiProgress saved;
  final Set<TownResident> owned;
  final Set<String> seenDialogues;
  final DateTime now;
  final int earnedKotohogi;
  final bool enabled;
  /// Set only when the park-cleaning job announcement was read in full.
  final bool parkCleanerStarted;
  /// Set from the actual tea-stall unlock, not from debug resident previews.
  final bool marcheOpen;
  static const parkCleanerUnlockId = 'frog_park_cleaner_started';
  static const resignationId = 'oyasumi_joined_resignation_001';
  static const host = TownResident.c027_daydreamer;
  static const frog = TownResident.c029_office_worker;
  static const koala = TownResident.c049_koara;
  static const nightPatroller = TownResident.c036_mosa;
  static const teaVisitor = TownResident.c041_pig_middle;
  static const teaVisitGroup = 'teaVisit';
  Map<String, dynamic> get teaVisitDefinition =>
      config['teaVisit'] as Map<String, dynamic>;
  String get teaVisitLabel => teaVisitDefinition['label'] as String;
  Map<String, dynamic> get teaVisitExtraDialogue =>
      teaVisitDefinition['extraDialogue'] as Map<String, dynamic>;
  String teaVisitBadge(String dialogueId) =>
      dialogueId == teaVisitExtraDialogue['id']
          ? teaVisitExtraDialogue['label'] as String
          : teaVisitLabel;
  // The guest's visit count survives an app restart because it depends on
  // saved lifetime kotohogi, not on a transient local dialogue counter.
  int get teaVisitNumber {
    final days = saved.lastKotohogi == null
        ? earnedKotohogi ~/ kotohogiPerStoryDay
        : storyDaysSinceLastIntroduction;
    final interval = teaVisitDefinition['intervalNights'] as int;
    return days <= 0 ? 0 : (days - 1) ~/ interval;
  }
  int get startHour => config['night']['startHour'] as int;
  int get endHour => config['night']['endHour'] as int;
  EventTimeWindow get schedule => EventTimeWindow.fromHours(startHour, endHour);
  bool get night => schedule.includes(now);
  DateTime? get nightAt => night ? now : null;
  String get nightKey {
    final date = schedule.occurrenceDay(now);
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  bool get active => enabled && night && owned.contains(host);
  // Finished story progress stays true even when the developer tools
  // suppress live night events. Previewing residents must not resurrect
  // the frog's old office-worker conversations.
  bool get frogResting =>
      saved.completed >= 3 && owned.contains(frog);
  // A night passing by itself never advances the story. A completed
  // introduction starts a fresh 30-kotohogi interval. Old saves without a
  // recorded milestone keep the next chapter accessible (no progress loss).
  int get storyDaysSinceLastIntroduction {
    final at = saved.lastKotohogi;
    if (at == null) return 0;
    final earned = earnedKotohogi - at;
    return earned <= 0 ? 0 : earned ~/ kotohogiPerStoryDay;
  }
  bool get nextStoryDayReached =>
      saved.lastKotohogi == null || storyDaysSinceLastIntroduction >= 1;
  List<Map<String, dynamic>> get followupChapters => [
    for (final item in config['followupChapters'] as List)
      item as Map<String, dynamic>,
  ];

  bool _chapterReady(Map<String, dynamic> chapter, int checkpoint) {
    final requiredOwned = (chapter['requiredOwned'] as List)
        .cast<String>().map(TownResident.fromId).toSet();
    final requiredSeen = (chapter['requiredSeenDialogues'] as List)
        .cast<String>().toSet();
    final actualSeen = {...seenDialogues,
      if (parkCleanerStarted) parkCleanerUnlockId,
    };
    return owned.containsAll(requiredOwned) &&
        actualSeen.containsAll(requiredSeen) &&
        earnedKotohogi - checkpoint >=
            (chapter['kotohogiAfterPrevious'] as int);
  }

  int get step {
    if (!owned.contains(frog)) return 1;
    if (saved.completed == 2) return nextStoryDayReached ? 3 : 2;
    if (saved.completed == 1) return nextStoryDayReached ? 2 : 1;
    if (saved.completed < 3) return 1;
    final chapters = followupChapters;
    final extraCompleted = saved.completed - 3;
    if (extraCompleted > chapters.length) {
      throw StateError('Saved club chapter exceeds published content');
    }
    if (extraCompleted == chapters.length) return 4 + chapters.length;
    final next = chapters[extraCompleted];
    if (extraCompleted == 0) {
      return _chapterReady(next, saved.lastKotohogi ?? 0) ? 5 : 4;
    }
    final previous = chapters[extraCompleted - 1]['stage'] as String;
    final checkpoint = saved.chapterKotohogi[previous] ??
        (previous == 'settling' ? saved.settlingAtKotohogi : null);
    if (checkpoint == null) {
      throw StateError('Missing checkpoint for chapter: $previous');
    }
    return _chapterReady(next, checkpoint)
        ? 5 + extraCompleted : 4 + extraCompleted;
  }

  String get stage {
    const baseline = ['solo', 'watching', 'joining', 'joined'];
    final chapters = followupChapters.map((c) => c['stage'] as String);
    return [...baseline, ...chapters][step - 1];
  }

  // One-time chapter, unlocked by earned lifetime kotohogi since joining.
  // Older saves without a joining milestone use their lifetime total,
  // never a calendar-day estimate.
  Map<String, dynamic> get resignationDefinition =>
      config['stages']['joined']['resignationConversation'] as Map<String, dynamic>;
  Map<String, dynamic> get parkCleanerDefinition =>
      config['stages']['joined']['parkCleanerConversation'] as Map<String, dynamic>;
  Map<String, dynamic> get wishDefinition =>
      config['stages']['joined']['specialConversation'] as Map<String, dynamic>;
  String get wishDialogueId => wishDefinition['id'] as String;
  Map<String, dynamic> get rumorDefinition =>
      config['stages']['joined']['rumorConversation'] as Map<String, dynamic>;
  String get rumorDialogueId => rumorDefinition['id'] as String;

  int get earnedSinceJoining {
    final milestone = saved.lastKotohogi;
    final difference = milestone == null
        ? earnedKotohogi : earnedKotohogi - milestone;
    return difference < 0 ? 0 : difference;
  }
  bool get resignationDialogueAvailable =>
      active && saved.completed == 3 && owned.contains(frog) &&
      earnedSinceJoining >=
          (resignationDefinition['unlockAfterKotohogi'] as int) &&
      saved.resignationAtKotohogi == null &&
      !parkCleanerStarted;

  bool get parkCleanerDialogueAvailable =>
      active && saved.completed == 3 && owned.contains(frog) &&
      earnedSinceJoining >=
          (parkCleanerDefinition['unlockAfterKotohogi'] as int) &&
      saved.resignationAtKotohogi != null &&
      earnedKotohogi - saved.resignationAtKotohogi! >= kotohogiPerStoryDay &&
      !parkCleanerStarted &&
      !seenDialogues.contains(parkCleanerUnlockId);

  bool get rumorDialogueAvailable =>
      active && saved.completed >= 3 && owned.contains(frog) &&
      parkCleanerStarted &&
      earnedSinceJoining >= (rumorDefinition['unlockAfterKotohogi'] as int) &&
      !seenDialogues.contains(rumorDialogueId);

  bool get wishDialogueAvailable =>
      active && saved.completed >= 3 && owned.contains(frog) &&
      parkCleanerStarted &&
      earnedSinceJoining >= (wishDefinition['unlockAfterKotohogi'] as int) &&
      !seenDialogues.contains(wishDialogueId);

  Map<String, dynamic> get definition =>
      config['stages'][stage] as Map<String, dynamic>;
  List<TownResident> get cast => !active ? [] : [
    for (final id in (definition['positions'] as Map<String, dynamic>).keys)
      TownResident.fromId(id),
  ];

  // A passing night watchman is never part of the club story or its progress.
  bool get nightPatrolVisible => active && owned.contains(nightPatroller);
  /// The first delivery follows another 30 lifetime kotohogi earned after
  /// joining. Repeats every N *story* days; no calendar-night requirement.
  /// Tonko remains a guest, not a club member or saved story stage.
  bool get teaVisitorVisible {
    if (!active || step < 4 || saved.completed < 3 ||
        !owned.contains(frog) || !owned.contains(teaVisitor) ||
        !marcheOpen) {
      return false;
    }
    // Older saves did not record a kotohogi milestone. Use the lifetime
    // total as their origin rather than falling back to the calendar.
    final elapsed = saved.lastKotohogi == null
        ? earnedKotohogi ~/ kotohogiPerStoryDay
        : storyDaysSinceLastIntroduction;
    final interval = teaVisitDefinition['intervalNights'] as int;
    return elapsed >= 1 && (elapsed - 1) % interval == 0;
  }

  List<TownResident> get passersby => [
        if (nightPatrolVisible) nightPatroller,
        if (teaVisitorVisible) teaVisitor,
      ];

  /// During the event, the night plaza hosts the scripted cast and one
  /// optional passerby. Other neighborhoods continue their ordinary routines.
  bool takesOver(TownArea area) => active && area == TownArea.plaza;

  /// Night artwork follows the night schedule independently of club
  /// ownership and availability. Only an active club replaces the cast.
  String? background(TownArea area) {
    if (!night) return null;
    if (area == TownArea.park) {
      return 'assets/kotohogu/park_background_night.png';
    }
    if (area == TownArea.shopping) {
      return 'assets/kotohogu/street_background_night.png';
    }
    if (area == TownArea.village) {
      return 'assets/kotohogu/village_background_night.webp';
    }
    if (area != TownArea.plaza) return null;
    // The v1 remote event schema retains the legacy JPG identifier so older
    // app versions can still consume the same event data. New builds always
    // render the replacement PNG; this is a fixed mapping, not a fallback.
    if (config['background'] != 'assets/kotohogu/town_background_night.jpg') {
      throw StateError("Unsupported plaza night background: ${config['background']}");
    }
    return 'assets/kotohogu/town_background_night.png';
  }

  List<TownResident> residents(
    TownArea area,
    Iterable<TownResident> ordinary,
  ) {
    if (!active) return ordinary.toList();
    if (takesOver(area)) return [...cast, ...passersby];
    // A visiting resident cannot also walk in another neighborhood.
    return ordinary.where((r) => r != host && r != frog &&
        !cast.contains(r) &&
        !(nightPatrolVisible && r == nightPatroller) &&
        !(teaVisitorVisible && r == teaVisitor)).toList();
  }
  TownWalkRoute? route(TownArea area, TownResident resident) {
    if (takesOver(area) && teaVisitorVisible && resident == teaVisitor) {
      final point = teaVisitDefinition['position'] as List;
      return TownWalkRoute(
        (point[0] as num).toDouble(),
        (point[1] as num).toDouble(),
        stay: true,
      );
    }
    if (takesOver(area) && nightPatrolVisible && resident == nightPatroller) {
      final values = config['nightPatrol']['route'] as Map;
      return TownWalkRoute(
        (values['x'] as num).toDouble(), (values['y'] as num).toDouble(),
        width: (values['width'] as num).toDouble(),
        height: (values['height'] as num).toDouble(),
      );
    }
    if (frogResting && !active && resident == frog) {
      return const TownWalkRoute(.58, .64, stay: true);
    }
    if (!active || area != TownArea.plaza || !cast.contains(resident)) {
      return null;
    }
    final point = definition['positions'][resident.id] as List;
    return TownWalkRoute(
      (point[0] as num).toDouble(),
      (point[1] as num).toDouble(),
      stay: true,
    );
  }

  String? group(TownResident resident, {required bool inPlaza}) {
    if (inPlaza && teaVisitorVisible && resident == teaVisitor) {
      return teaVisitGroup;
    }
    if (active && inPlaza && nightPatrolVisible && resident == nightPatroller) {
      return 'patrol';
    }
    if (active && inPlaza && cast.contains(resident)) return stage;
    if (frogResting && resident == frog) return 'resting';
    return null;
  }

  bool introduction(TownResident resident, String group) {
    if (group != stage || !active ||
        resident != (step == 1 ? host : frog)) {
      return false;
    }
    if (step <= 3) {
      return saved.completed < step &&
          definition['intro']['speaker'] == resident.id;
    }
    return step >= 5 && saved.completed == step - 2;
  }
  List<OyasumiDialogueTurn> _dialogueTurns(dynamic item, TownResident speaker) {
    if (item is String) return [OyasumiDialogueTurn(speaker, item)];
    if (item is! Map || item['turns'] is! List) {
      throw StateError('Invalid oyasumi event dialogue');
    }
    return [
      for (final dynamic part in item['turns'] as List)
        OyasumiDialogueTurn(
          TownResident.fromId(part['speaker'] as String),
          part['text'] as String,
        ),
    ];
  }

  /// Partners in a post-club daytime exchange must actually be present in
  /// the conversation site. If absent, fall back to solo dialogue variants.
  OyasumiDialogue dialogue(
    TownResident resident,
    String group,
    int rotation, {
    Set<String>? availableResidentIds,
  }) {
    if (group == teaVisitGroup) {
      if (!teaVisitorVisible || resident != teaVisitor) {
        throw StateError('Tea visit is not available for ${resident.id}');
      }
      final foodFriends = (teaVisitNumber + rotation) % 2 == 1;
      final turns = foodFriends
          ? teaVisitExtraDialogue['turns'] as List
          : teaVisitDefinition['turns'] as List;
      return OyasumiDialogue(
        foodFriends
            ? teaVisitExtraDialogue['id'] as String
            : 'oyasumi_tea_visit_${resident.id}',
        [
          for (final turn in turns)
            OyasumiDialogueTurn(
              TownResident.fromId(turn['speaker'] as String),
              turn['text'] as String,
            ),
        ],
      );
    }
    // Resignation is a one-time chapter, never ordinary rotating chatter.
    // After reading it, a new 30-kotohogi interval must pass before work.
    if (group == 'joined' && resident == frog &&
        resignationDialogueAvailable) {
      return OyasumiDialogue(
        resignationId,
        [
          for (final turn in resignationDefinition['turns'] as List)
            OyasumiDialogueTurn(
              TownResident.fromId(turn['speaker'] as String),
              turn['text'] as String,
            ),
        ],
      );
    }
    if (group == 'joined' && resident == frog &&
        parkCleanerDialogueAvailable) {
      return OyasumiDialogue(
        parkCleanerUnlockId,
        [
          for (final turn in parkCleanerDefinition['turns'] as List)
            OyasumiDialogueTurn(
              TownResident.fromId(turn['speaker'] as String),
              turn['text'] as String,
            ),
        ],
      );
    }
    if ((group == 'joined' || (group == stage && step >= 4)) &&
        resident == frog && rumorDialogueAvailable) {
      return OyasumiDialogue(
        rumorDialogueId,
        [
          for (final turn in rumorDefinition['turns'] as List)
            OyasumiDialogueTurn(
              TownResident.fromId(turn['speaker'] as String),
              turn['text'] as String,
            ),
        ],
      );
    }
    if ((group == 'joined' || (group == stage && step >= 4)) &&
        resident == frog && wishDialogueAvailable) {
      return OyasumiDialogue(
        wishDialogueId,
        [
          for (final turn in wishDefinition['turns'] as List)
            OyasumiDialogueTurn(
              TownResident.fromId(turn['speaker'] as String),
              turn['text'] as String,
            ),
        ],
      );
    }
    final intro = introduction(resident, group);
    if (intro) {
      final definitionIntro = definition['intro'] as Map<String, dynamic>;
      final source = definitionIntro.containsKey('turns')
          ? {'turns': definitionIntro['turns']}
          : definitionIntro['text'];
      return OyasumiDialogue(
        'oyasumi_${group}_${resident.id}_intro',
        _dialogueTurns(source, resident),
      );
    }
    final options = group == 'resting'
        ? (parkCleanerStarted
            ? config['cleanerDialogue'] as List
            : config['restingDialogue'] as List)
        : group == 'patrol' && nightPatrolVisible && resident == nightPatroller
            ? config['nightPatrol']['dialogues'] as List
            : definition['chatter'][resident.id] as List;
    final peers = group == 'resting'
        ? (availableResidentIds ?? {resident.id})
        : group == 'patrol'
            ? {nightPatroller.id, host.id} // Patrol may address the club host.
            : cast.map((character) => character.id).toSet();
    final eligible = [
      for (final item in options)
        if ((item is! Map ||
                item['requires'] == null ||
                (item['requires'] == 'parkCleaner' && parkCleanerStarted)) &&
            _dialogueTurns(item, resident).every(
              (turn) => peers.contains(turn.resident.id),
            ))
          item,
    ];
    if (eligible.isEmpty) {
      throw StateError('No eligible oyasumi conversation: $group / ${resident.id}');
    }
    final slot = rotation % eligible.length;
    return OyasumiDialogue(
      'oyasumi_${group}_${resident.id}_$slot',
      _dialogueTurns(eligible[slot], resident),
    );
  }

  OyasumiProgress completeIntroduction(TownResident resident, String group) {
    if (!introduction(resident, group)) return saved;
    if (step <= 3) {
      return OyasumiProgress(
        completed: step,
        lastNight: nightKey,
        lastKotohogi: earnedKotohogi,
      );
    }
    final chapterId = stage;
    return OyasumiProgress(
      completed: step - 1,
      lastNight: nightKey,
      lastKotohogi: saved.lastKotohogi,
      resignationAtKotohogi: saved.resignationAtKotohogi,
      settlingAtKotohogi: chapterId == 'settling'
          ? earnedKotohogi : saved.settlingAtKotohogi,
      chapterKotohogi: Map.unmodifiable({
        ...saved.chapterKotohogi,
        chapterId: earnedKotohogi,
      }),
    );
  }
}
