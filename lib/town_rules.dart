import 'marche.dart';
import 'oyasumi_club.dart';
import 'timed_events.dart';
import 'progress.dart';
import 'resident_collection.dart';
import 'town_areas.dart';

/// Where a conversation was started. This determines which residents may
/// satisfy a `townTogether` dialogue condition.
enum ConversationSite { town, salon, bakery, communityCenter, nightCafe, roster }

/// One view of the saved game state shared by town rendering and dialogue.
///
/// Facilities are derived from Progress; event snapshots and the in-memory
/// town visit are shared by the painted scene and conversation conditions.
/// A debug cast affects previews only, not the permanent facility unlock.
class TownRules {
  const TownRules(this.progress, {
    required this.visit,
    this.debugTownResidents,
    this.oyasumi,
    this.timedEvents,
  });

  final OyasumiScene? oyasumi;
  final TownTimedEvents? timedEvents;
  final Progress progress;
  final TownVisit visit;
  final List<TownResident>? debugTownResidents;

  bool get marcheOpen => isMarcheOpen(progress);
  bool get salonUnlocked => isSalonUnlocked(progress.residents.owned);

  List<TownResident> get cafeGuests => nightCafeResidents(
    progress.residents.owned, progress.points, nightAt: oyasumi?.nightAt,
  );

  List<TownResident> outdoors(TownArea area) {
    final ordinary = areaResidents(
      progress.residents.owned,
      area,
      lifetimePoints: progress.points,
      visit: visit,
      debugOverride: debugTownResidents,
      marcheOpen: marcheOpen,
      afterOyasumiClub: progress.oyasumi.completed >= 3,
      suspendFamilyOuting: timedEvents?.nailistOyasumiAfterWork ?? false,
      night: oyasumi?.night ?? false,
      nightAt: oyasumi?.nightAt,
    );
    final scripted = oyasumi?.residents(area, ordinary) ?? ordinary;
    return timedEvents?.residents(area, scripted,
        scriptedEventActive: oyasumi?.takesOver(area) ?? false) ?? scripted;
  }

  /// All speakers considered "together" for a particular conversation.
  ///
  /// The roster deliberately retains its original global semantics; only
  /// town conversations require co-location in the selected neighborhood.
  Set<String> conversationPeers(
    ConversationSite site, {
    TownArea? area,
    bool previewSalonUnowned = false,
  }) {
    if ((site == ConversationSite.town) != (area != null)) {
      throw ArgumentError('Town conversations require exactly one area');
    }
    if (previewSalonUnowned && site != ConversationSite.salon) {
      throw ArgumentError('Salon preview is only valid inside the salon');
    }
    final Iterable<TownResident> participants;
    switch (site) {
      case ConversationSite.town:
        participants = outdoors(area!);
      case ConversationSite.salon:
        final familyOuting = debugTownResidents == null &&
            visit.isFamilyOuting(
              progress.residents.owned, progress.points,
              afterOyasumiClub: progress.oyasumi.completed >= 3,
              suspended: (timedEvents?.nailistOyasumiAfterWork ?? false) ||
                  cafeGuests.contains(familyOutingDaughter));
        final afterWork = timedEvents?.nailistOyasumiAfterWork ?? false;
        participants = salonResidents(
          progress.residents.owned,
          previewUnowned: previewSalonUnowned,
        ).where((resident) => resident != familyOutingDaughter ||
            (!familyOuting && !afterWork && !cafeGuests.contains(resident)));
      case ConversationSite.bakery:
        participants = bakeryResidents(progress.residents.owned);
      case ConversationSite.communityCenter:
        final familyOuting = debugTownResidents == null &&
            visit.isFamilyOuting(
              progress.residents.owned, progress.points,
              afterOyasumiClub: progress.oyasumi.completed >= 3,
              suspended: (timedEvents?.nailistOyasumiAfterWork ?? false) ||
                  cafeGuests.contains(familyOutingDaughter));
        participants = communityCenterResidents().where((resident) =>
            !familyOuting || resident != familyOutingMother);
      case ConversationSite.nightCafe:
        participants = cafeGuests;
      case ConversationSite.roster:
        participants = visibleTownResidents(
          progress.residents.owned,
          debugOverride: debugTownResidents,
        );
    }
    return Set<String>.unmodifiable(participants.map((resident) => resident.id));
  }
}
