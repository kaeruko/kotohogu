import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/dialogue_engine.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/town_areas.dart';
import 'package:future_lift/town_rules.dart';

import 'support/town_random.dart';

void main() {
  test('ordinary cast respects area limits with no redraw or duplicates', () {
    final owned = TownResident.values;
    final walkers = visibleTownResidents(owned);
    for (final points in [0, 89, 90, 179, 180, 299, 300]) {
      final unlocked = unlockedTownAreas(points);
      final random = ScriptedTownRandom([
        for (var i = 0; i < walkers.length; i++) i % unlocked.length,
      ]);
      // The separate mother/daughter outing is tested explicitly elsewhere.
      final visit = TownVisit(random: random, familyOutingOverride: false);
      final placements = {
        for (final area in TownArea.values)
          area: areaResidents(owned, area,
              lifetimePoints: points, visit: visit),
      };
      final appeared = placements.values.expand((r) => r).toList();
      expect(appeared.toSet().difference(
          {...walkers, TownResident.c030_pig_nurse}), isEmpty);
      expect(appeared.toSet().length, appeared.length);
      expect(appeared.length, lessThan(walkers.length + 1));
      expect(random.calls, walkers.length - 5,
          reason: 'Clinic staff and three patients use fixed clinic positions');
      for (final area in TownArea.values) {
        if (!unlocked.contains(area) && area != TownArea.hospital) expect(placements[area], isEmpty);
        if (area.residentLimit != null) {
          expect(placements[area]!.length, lessThanOrEqualTo(area.residentLimit!));
        }
        expect(areaResidents(owned, area,
            lifetimePoints: points, visit: visit), placements[area]);
      }
      expect(random.calls, walkers.length - 5, reason: 'No redraw during a visit');
    }
  });

  test('appearance order is stable, admits new residents only into free slots, and protects priority', () {
    final visit = TownVisit(
        appearanceRandom: ScriptedTownRandom([0, 0, 0, 0, 0, 0, 0]));
    const area = TownArea.village;
    const candidates = ['a', 'b', 'c', 'd', 'e', 'f'];
    final first = visit.limitAppearance(area, candidates);
    expect(first.length, 4);
    expect(visit.limitAppearance(area, candidates.reversed), first);
    expect(visit.limitAppearance(area, [...candidates, 'g']), first);
    final priority = visit.limitAppearance(area, candidates, priority: ['a', 'f']);
    expect(priority, containsAll(['a', 'f']));
    expect(priority.length, 4);
    expect(visit.limitAppearance(area, candidates), first);
  });

  test('remote residents share the limit and priority is retained', () {
    final visit = TownVisit(
        appearanceRandom: ScriptedTownRandom([0, 0, 0, 0, 0]));
    const area = TownArea.library;
    const ordinary = [TownResident.c054_tanuki, TownResident.c020_yagi,
      TownResident.c027_daydreamer, TownResident.c008_professor];
    visit.setRemoteCandidates(area, ['remote']);
    final cast = townSceneCast(area, ordinary, visit: visit);
    expect(cast.residents, containsAll(ordinary.take(2)));
    expect(cast.residents.length + cast.remoteIds.length, 3);
    expect(townSceneCast(area, ordinary, visit: visit).residents, cast.residents);
  });

  test('farmer scare starts only when conversation has finished', () {
    final visit = TownVisit();
    expect(visit.canOfferFarmerScare, true);
    expect(visit.claimFarmerScare(), false,
        reason: 'Just meeting in town must not trigger the animation');
    visit.requestFarmerScare();
    expect(visit.canOfferFarmerScare, false);
    expect(visit.claimFarmerScare(), true);
    expect(visit.claimFarmerScare(), false);
    visit.requestFarmerScare();
    expect(visit.claimFarmerScare(), false);
    expect(TownVisit().canOfferFarmerScare, true);
  });

  test('miner and daydreamer can meet after park unlock, using the painted visit', () {
    const miner = TownResident.c032_miner;
    const daydreamer = TownResident.c027_daydreamer;
    final random = ScriptedTownRandom([1, 1]);
    final visit = TownVisit(random: random);
    final progress = Progress(
      day: '2026-10-18', lastCompletedDay: '2026-10-18',
      points: 90, completed: {},
      residents: ResidentCollection(baselinePoints: 0, counts: {
        '001_shiba': 1, '002_usagi': 1,
        miner.id: 1, daydreamer.id: 1,
      }),
    );
    // Assign these two before the other residents to control their outing.
    expect(residentCurrentArea(miner, 90, visit: visit), TownArea.park);
    expect(residentCurrentArea(daydreamer, 90, visit: visit), TownArea.park);
    final extended = TownVisit(random: ScriptedTownRandom([0, 0, 1, 1]));
    final rules = TownRules(progress, visit: extended);
    expect(rules.outdoors(TownArea.park), [miner, daydreamer]);
    final line = DialogueEntry.parse({
      'id': 'miner_outing_pair', 'residentId': miner.id,
      'text': 'また一緒におしゃべりできたね。',
      'priority': 10, 'once': false, 'logic': 'all',
      'conditions': [{'type': 'townTogether', 'otherResidentId': daydreamer.id}],
    });
    expect(line.matches(progress, DateTime.utc(2026, 10, 18),
        rules.conversationPeers(ConversationSite.town, area: TownArea.park)), isTrue);
    expect(line.matches(progress, DateTime.utc(2026, 10, 18),
        rules.conversationPeers(ConversationSite.town, area: TownArea.plaza)), isFalse);
    expect(random.calls, 2);
  });

  test('new residents and unlocks do not redraw existing destinations', () {
    final random = ScriptedTownRandom([0, 1]);
    final visit = TownVisit(random: random);
    expect(residentCurrentArea(TownResident.shiba, 0, visit: visit), TownArea.plaza);
    expect(residentCurrentArea(TownResident.shiba, 90, visit: visit), TownArea.plaza);
    expect(residentCurrentArea(TownResident.rabbit, 90, visit: visit), TownArea.park);
    expect(residentCurrentArea(TownResident.shiba, 300, visit: visit), TownArea.plaza);
    expect(random.calls, 2);
    final nextVisit = TownVisit(random: ScriptedTownRandom([1]));
    expect(residentCurrentArea(TownResident.shiba, 300, visit: nextVisit), TownArea.park);
  });

  test('salon residents and the working shopkeeper never draw outdoor locations', () {
    final random = ScriptedTownRandom([]);
    final visit = TownVisit(random: random);
    for (final resident in [TownResident.c035_beaty,
        TownResident.c031_kimono_fox, TownResident.c038_lion_lady]) {
      expect(residentCurrentArea(resident, 300, visit: visit), isNull);
    }
    expect(residentCurrentArea(TownResident.c041_pig_middle, 300,
        visit: visit, marcheOpen: true), TownArea.plaza);
    expect(random.calls, 0);
  });

  test('invalid placement input stops without inventing another destination', () {
    final random = ScriptedTownRandom([1]);
    final visit = TownVisit(random: random);
    expect(() => visit.destinationFor(residentId: 'new', walkInTown: true,
        homeAreaId: 'missing', lifetimePoints: 300), throwsFormatException);
    expect(() => residentCurrentArea(TownResident.shiba, -1, visit: visit),
        throwsRangeError);
    expect(random.calls, 0);
    expect(residentCurrentArea(TownResident.shiba, 90, visit: visit), TownArea.park);
    expect(() => residentCurrentArea(TownResident.shiba, 0, visit: visit),
        throwsStateError);
    expect(random.calls, 1);
  });
}
