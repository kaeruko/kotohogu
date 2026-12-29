import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/oyasumi_club.dart';
import 'package:future_lift/oyasumi_config.g.dart';
import 'package:future_lift/progress.dart';
import 'package:future_lift/resident_collection.dart';
import 'package:future_lift/town_areas.dart';
import 'package:future_lift/town_rules.dart';
import 'package:future_lift/main.dart';
import 'package:future_lift/town.dart';
import 'package:future_lift/local_content_preview.dart';
import 'package:future_lift/dialogue_engine.dart';

import 'progress_test.dart' show MemoryStore;

const host = OyasumiScene.host;
const frog = OyasumiScene.frog;
const mosa = OyasumiScene.nightPatroller;
OyasumiScene scene(
  int day, {
  int hour = 19,
  bool hasFrog = true,
  bool hasKoala = false,
  int kotohogi = 0,
  OyasumiProgress saved = const OyasumiProgress(),
  Iterable<String> seenDialogues = const [],
  bool cleanerStarted = false,
}) => OyasumiScene(
  saved: saved,
  owned: [host, if (hasFrog) frog, if (hasKoala) OyasumiScene.koala],
  now: DateTime(2026, 10, day, hour),
  earnedKotohogi: kotohogi,
  seenDialogues: seenDialogues,
  parkCleanerStarted: cleanerStarted,
);
Progress progress(DateTime now, OyasumiProgress state) => Progress(
  day: localDay(now),
  lastCompletedDay: null,
  points: 0,
  completed: {},
  oyasumi: state,
  residents: ResidentCollection(
    baselinePoints: 0,
    debugTicketsGranted: 2,
    counts: {"001_shiba": 1, "002_usagi": 1, host.id: 1, frog.id: 1},
  ),
);
void main() {
  test('runtime and CMS match the shared 96-scenario contract', () {
    final cases = jsonDecode(
      File('test/fixtures/oyasumi_preview.json').readAsStringSync(),
    ) as List;
    for (final row in cases) {
      final input = row['input'];
      final state = OyasumiProgress(
        completed: input['completed'],
        lastNight: input['lastNight'],
        lastKotohogi: input['lastKotohogi'],
      );
      final model = OyasumiScene(
        saved: state,
        owned: (input['owned'] as List).map((id) => TownResident.fromId(id)),
        now: DateTime.parse(input['now']),
        earnedKotohogi: input['earnedKotohogi'],
      );
      final speaker = model.step == 1 ? host : frog;
      final next = model.completeIntroduction(speaker, model.stage);
      expect(
        {
          'active': model.active,
          'stage': model.stage,
          'nightKey': model.nightKey,
          'cast': model.cast.map((r) => r.id).toList(),
          'frogResting': model.frogResting,
          'canComplete': model.introduction(speaker, model.stage),
          'nextCompleted': next.completed,
        },
        row['expected'],
        reason: input.toString(),
      );
    }
  });
  test('club progresses with earned kotohogi, not passing calendar nights', () {
    final first = scene(20, hasFrog: false, kotohogi: 100);
    expect(first.stage, 'solo');
    var saved = first.completeIntroduction(host, 'solo');
    expect(saved.completed, 1);
    expect(saved.lastKotohogi, 100);
    expect(scene(30, hasFrog: false, kotohogi: 1000, saved: saved).stage,
        'solo');
    expect(scene(30, kotohogi: 120, saved: saved).stage, 'solo');
    expect(scene(21, hour: 1, kotohogi: 120, saved: saved).stage, 'solo');
    final second = scene(20, kotohogi: 130, saved: saved);
    expect(second.stage, 'watching');
    expect(second.route(TownArea.plaza, frog)!.x,
        greaterThan(second.route(TownArea.plaza, host)!.x));
    expect(second.completeIntroduction(host, 'watching'), same(saved));
    saved = second.completeIntroduction(frog, 'watching');
    expect(saved.completed, 2);
    expect(saved.lastKotohogi, 130);
    expect(scene(25, kotohogi: 150, saved: saved).stage, 'watching');
    final third = scene(20, kotohogi: 160, saved: saved);
    expect(third.stage, 'joining');
    expect(third.dialogue(frog, 'joining', 0).text, isNot(contains('辞め')));
    saved = third.completeIntroduction(frog, 'joining');
    expect(saved.completed, 3);
    expect(saved.lastKotohogi, 160);
    expect(scene(20, kotohogi: 160, saved: saved).stage, 'joined');
    expect(scene(21, hour: 4, kotohogi: 160, saved: saved)
        .group(frog, inPlaza: true), 'joined');
    expect(scene(21, hour: 6, kotohogi: 160, saved: saved)
        .group(frog, inPlaza: false), 'resting');
    expect(scene(21, hour: 12, kotohogi: 160, saved: saved)
        .dialogue(frog, 'resting', 0).text, contains('会社を辞めて'));
    // A saved older game is never held hostage by a missing milestone.
    expect(scene(20, saved: const OyasumiProgress(
        completed: 1, lastNight: '2026-10-19')).stage, 'watching');
  });
  test('new routine and Koala introduction advance without erasing old checkpoints', () {
    const joined = OyasumiProgress(
      completed: 3, lastNight: '2026-10-20', lastKotohogi: 160,
      resignationAtKotohogi: 190,
    );
    final beforeJob = scene(25, saved: joined, kotohogi: 220);
    expect(beforeJob.stage, 'joined');
    final newRoutine = scene(25, saved: joined, kotohogi: 220,
        cleanerStarted: true, hasKoala: true);
    expect(newRoutine.stage, 'settling');
    expect(newRoutine.cast, [host, frog]);
    expect(newRoutine.introduction(frog, 'settling'), isTrue);
    final fifth = newRoutine.dialogue(frog, 'settling', 0);
    expect(fifth.id, 'oyasumi_settling_${frog.id}_intro');
    expect(fifth.text, contains('公園のおそうじ'));
    final savedFifth = newRoutine.completeIntroduction(frog, 'settling');
    expect(savedFifth.completed, 4);
    expect(savedFifth.lastKotohogi, 160);
    expect(savedFifth.resignationAtKotohogi, 190);
    expect(savedFifth.settlingAtKotohogi, 220);
    final restored = OyasumiProgress.fromJson(savedFifth.toJson());
    expect(restored.completed, 4);
    expect(restored.settlingAtKotohogi, 220);
    expect(restored.lastKotohogi, 160);

    final stillFifth = scene(25, saved: restored, kotohogi: 240,
        cleanerStarted: true, hasKoala: true);
    expect(stillFifth.stage, 'settling');
    expect(stillFifth.introduction(frog, 'settling'), isFalse);
    expect(scene(25, saved: restored, kotohogi: 250,
        cleanerStarted: true).stage, 'settling',
        reason: 'Koala is required to appear in the third member scene');

    final sixth = scene(25, saved: restored, kotohogi: 250,
        cleanerStarted: true, hasKoala: true,
        seenDialogues: ['oyasumi_joined_kotohoguma_rumor_001']);
    expect(sixth.stage, 'koala');
    expect(sixth.cast, [host, frog, OyasumiScene.koala]);
    expect(sixth.residents(TownArea.plaza, const []),
        [host, frog, OyasumiScene.koala]);
    expect(sixth.group(OyasumiScene.koala, inPlaza: true), 'koala');
    expect(sixth.introduction(frog, 'koala'), isTrue);
    final intro = sixth.dialogue(frog, 'koala', 0);
    expect(intro.id, 'oyasumi_koala_${frog.id}_intro');
    expect(intro.turns.length, 13);
    expect(intro.turns.first.resident, frog);
    expect(intro.turns.any((t) => t.resident == OyasumiScene.koala), isTrue);
    expect(intro.turns.any((t) => t.text.contains('ちがうもん')), isTrue);
    final savedSixth = sixth.completeIntroduction(frog, 'koala');
    expect(savedSixth.completed, 5);
    expect(savedSixth.settlingAtKotohogi, 220);
    expect(savedSixth.lastKotohogi, 160);
    expect(scene(25, saved: savedSixth, kotohogi: 250,
        cleanerStarted: true, hasKoala: true).stage, 'koala');
    expect(scene(25, saved: savedSixth, kotohogi: 250,
        cleanerStarted: true, hasKoala: true)
        .introduction(frog, 'koala'), isFalse);
    expect(sixth.dialogue(OyasumiScene.koala, 'koala', 0).turns.first.resident,
        OyasumiScene.koala);
    expect(() => OyasumiProgress.fromJson({
      'completed': 4, 'lastNight': '2026-10-20',
      'lastKotohogi': 160, 'resignationAtKotohogi': 190,
    }), throwsFormatException);
  });

  test('unread rumor and wishes remain accessible during later stages', () {
    const fifthRead = OyasumiProgress(
      completed: 4, lastNight: '2026-10-25',
      lastKotohogi: 160, resignationAtKotohogi: 190,
      settlingAtKotohogi: 220,
    );
    final later = scene(25, saved: fifthRead, kotohogi: 280,
        cleanerStarted: true, hasKoala: true);
    expect(later.stage, 'koala');
    expect(later.introduction(frog, 'koala'), isTrue);
    expect(later.dialogue(frog, 'koala', 0).id,
        'oyasumi_joined_kotohoguma_rumor_001');
    final rumorRead = scene(25, saved: fifthRead, kotohogi: 280,
        cleanerStarted: true, hasKoala: true,
        seenDialogues: ['oyasumi_joined_kotohoguma_rumor_001']);
    expect(rumorRead.dialogue(frog, 'koala', 0).id,
        'oyasumi_joined_wish_001');
    final specialsDone = scene(25, saved: fifthRead, kotohogi: 280,
        cleanerStarted: true, hasKoala: true,
        seenDialogues: [
          'oyasumi_joined_kotohoguma_rumor_001',
          'oyasumi_joined_wish_001',
        ]);
    expect(specialsDone.dialogue(frog, 'koala', 0).id,
        'oyasumi_koala_${frog.id}_intro');
  });

  test('resignation must be read and followed by 30 earned kotohogi', () {
    const joined = OyasumiProgress(
        completed: 3, lastNight: '2026-10-20', lastKotohogi: 160);
    const jobId = OyasumiScene.parkCleanerUnlockId;
    final early = scene(25, saved: joined, kotohogi: 180);
    expect(early.resignationDialogueAvailable, isFalse);
    expect(early.parkCleanerDialogueAvailable, isFalse);
    final resign = scene(25, saved: joined, kotohogi: 190);
    expect(resign.resignationDialogueAvailable, isTrue);
    expect(resign.dialogue(frog, 'joined', 0).id, OyasumiScene.resignationId);
    expect(resign.dialogue(frog, 'joined', 0).turns.last.text,
        contains('決めたのは、ぼくだ'));
    final unseenBacklog = scene(25, saved: joined, kotohogi: 300);
    expect(unseenBacklog.dialogue(frog, 'joined', 0).id,
        OyasumiScene.resignationId,
        reason: 'Accumulated points cannot skip the resignation');
    const resigned = OyasumiProgress(completed: 3,
        lastNight: '2026-10-20', lastKotohogi: 160,
        resignationAtKotohogi: 190);
    final earlyJob = scene(25, saved: resigned, kotohogi: 210);
    expect(earlyJob.resignationDialogueAvailable, isFalse);
    expect(earlyJob.parkCleanerDialogueAvailable, isFalse);
    final ready = scene(25, saved: resigned, kotohogi: 220);
    expect(ready.parkCleanerDialogueAvailable, isTrue);
    final report = ready.dialogue(frog, 'joined', 0);
    expect(report.id, jobId);
    expect(report.turns.map((t) => t.resident),
        [frog, host, frog, host, frog]);
    expect(report.turns.first.text, contains('公園のおそうじ'));
    expect(report.turns.last.text, contains('きれいにしなくちゃ'));

    // Even when all chapters are already unlocked, unread job comes first.
    // When resignation is late, work still requires new progress after it.
    const lateResignation = OyasumiProgress(completed: 3,
        lastNight: '2026-10-20', lastKotohogi: 160,
        resignationAtKotohogi: 300);
    expect(scene(25, saved: lateResignation, kotohogi: 300)
        .parkCleanerDialogueAvailable, isFalse);
    expect(scene(25, saved: lateResignation, kotohogi: 330)
        .dialogue(frog, 'joined', 0).id, jobId);
    final backlog = scene(25, saved: resigned, kotohogi: 300);
    expect(backlog.dialogue(frog, 'joined', 0).id, jobId);
    final seen = progress(DateTime(2026, 10, 25), joined)
        .markDialogueSeen(jobId);
    expect(Progress.decode(seen.encode()).seenDialogues, contains(jobId));
    final done = scene(25, saved: resigned, kotohogi: 300,
        seenDialogues: seen.seenDialogues, cleanerStarted: true);
    expect(done.parkCleanerDialogueAvailable, isFalse);
    expect(done.dialogue(frog, 'joined', 0).id,
        'oyasumi_joined_kotohoguma_rumor_001');

    // The entire daytime dialogue catalogue switches after the job report
    // is read, not merely when the +60 kotohogi threshold is reached.
    final beforeDay = scene(25, hour: 12, saved: joined,
        kotohogi: 220);
    final afterDay = scene(25, hour: 12, saved: joined,
        kotohogi: 220, cleanerStarted: true);
    expect(beforeDay.dialogue(frog, 'resting', 0).text,
        contains('会社を辞めて'));
    expect(afterDay.dialogue(frog, 'resting', 0).text,
        contains('落ち葉'));
    for (var rotation = 0; rotation < 8; rotation++) {
      final prev = beforeDay.dialogue(frog, 'resting', rotation,
          availableResidentIds: {frog.id, host.id});
      expect(prev.turns.any((turn) =>
          turn.text.contains('ぼくはこうえんじゃないもふ')), isFalse);
    }
    final after = [
      for (var rotation = 0; rotation < 8; rotation++)
        afterDay.dialogue(frog, 'resting', rotation,
            availableResidentIds: {frog.id, host.id}),
    ];
    expect(after.any((line) => line.turns.any(
        (turn) => turn.text.contains('ぼくはこうえんじゃないもふ'))), isTrue);
    expect(scene(25, saved: resigned, kotohogi: 300,
        seenDialogues: [jobId], cleanerStarted: true)
        .parkCleanerDialogueAvailable, isFalse);
  });

  test('rumor opens before the wish, with independent read states', () {
    const joined = OyasumiProgress(
      completed: 3, lastNight: '2026-10-20', lastKotohogi: 160);
    final early = scene(25, kotohogi: 240, saved: joined);
    expect(early.rumorDialogueAvailable, isFalse);
    final atRumor = scene(25, kotohogi: 250, saved: joined,
        cleanerStarted: true);
    expect(atRumor.rumorDialogueAvailable, isTrue);
    expect(atRumor.wishDialogueAvailable, isFalse);
    final rumor = atRumor.dialogue(frog, 'joined', 0);
    expect(rumor.id, 'oyasumi_joined_kotohoguma_rumor_001');
    expect(rumor.turns.map((t) => t.resident), [frog, host, frog, host]);
    expect(rumor.turns.map((t) => t.text), [
      'おやすみくん、コトホグマってしってる？',
      'くま、こわいもふ～',
      '見たらしあわせになれる、幸運のクマらしいよ',
      'もふ？',
    ]);
    final late = scene(25, kotohogi: 280, saved: joined,
        cleanerStarted: true);
    expect(late.dialogue(frog, 'joined', 0).id, rumor.id,
        reason: 'Rumor must precede wish even after both unlock');
    final rumorRead = scene(25, kotohogi: 280, saved: joined,
        cleanerStarted: true, seenDialogues: [rumor.id]);
    expect(rumorRead.rumorDialogueAvailable, isFalse);
    expect(rumorRead.dialogue(frog, 'joined', 0).id,
        'oyasumi_joined_wish_001');
    expect(scene(25, hour: 12, kotohogi: 280, saved: joined)
        .rumorDialogueAvailable, isFalse);
    expect(scene(25, kotohogi: 280, hasFrog: false, saved: joined)
        .rumorDialogueAvailable, isFalse);
  });

  test('wish conversation unlocks once after 120 earned kotohogi', () {
    const joined = OyasumiProgress(
      completed: 3, lastNight: '2026-10-20', lastKotohogi: 160);
    const rumorId = 'oyasumi_joined_kotohoguma_rumor_001';
    final notYet = scene(25, kotohogi: 270, saved: joined,
        cleanerStarted: true, seenDialogues: [rumorId]);
    expect(notYet.wishDialogueAvailable, isFalse);
    expect(notYet.dialogue(frog, 'joined', 0).id,
        isNot(notYet.wishDialogueId));

    final ready = scene(25, kotohogi: 280, saved: joined,
        cleanerStarted: true, seenDialogues: [rumorId]);
    expect(ready.wishDialogueAvailable, isTrue);
    final special = ready.dialogue(frog, 'joined', 0);
    expect(special.id, 'oyasumi_joined_wish_001');
    expect(special.turns.length, 5);
    expect(special.turns.map((t) => t.resident).toList(),
        [frog, host, frog, host, frog]);
    expect(special.turns[1].text,
        'もふ～。毎日ひなたぼっこしたいもふ。\n'
        'あと…あしたも、かえるくんがくるといいもふ');
    expect(special.turns.last.text,
        '（……おかねもちになりたいなんて、いえない）');
    expect(ready.dialogue(host, 'joined', 0).id,
        isNot(ready.wishDialogueId),
        reason: 'The frog starts the wish conversation');

    final read = scene(25, kotohogi: 280, saved: joined,
        cleanerStarted: true, seenDialogues: [rumorId, special.id]);
    expect(read.wishDialogueAvailable, isFalse);
    expect(read.dialogue(frog, 'joined', 0).id, isNot(special.id));
    expect(scene(26, kotohogi: 280, saved: joined,
        seenDialogues: [rumorId, special.id]).wishDialogueAvailable, isFalse);
    expect(scene(25, hour: 12, kotohogi: 280,
        saved: joined).wishDialogueAvailable, isFalse);
    expect(scene(25, kotohogi: 280, hasFrog: false,
        saved: joined).wishDialogueAvailable, isFalse);

    // Old v5 saves did not record a joining milestone; use lifetime total.
    const older = OyasumiProgress(
        completed: 3, lastNight: '2026-10-20');
    expect(scene(25, kotohogi: 110, saved: older).wishDialogueAvailable,
        isFalse);
    expect(scene(25, kotohogi: 120, saved: older,
        cleanerStarted: true).wishDialogueAvailable, isTrue);
  });

  test('debug cast never reverts retired frog to office-worker dialogue', () {
    const completed = OyasumiProgress(
      completed: 3, lastNight: '2026-10-23');
    final preview = OyasumiScene(
      saved: completed,
      owned: [host, frog],
      now: DateTime(2026, 10, 24, 19),
      enabled: false,
    );
    expect(preview.active, false, reason: 'Developer preview disables night events');
    expect(preview.frogResting, true,
        reason: 'Disabling events must not undo saved story progress');
    expect(preview.group(frog, inPlaza: true), 'resting');
    expect(preview.group(frog, inPlaza: false), 'resting');
    expect(preview.dialogue(frog, 'resting', 0).text,
        contains('会社を辞めて'));
    final before = OyasumiScene(
      saved: const OyasumiProgress(),
      owned: [host, frog],
      now: DateTime(2026, 10, 24, 19),
      enabled: false,
    );
    expect(before.frogResting, false);
    expect(before.group(frog, inPlaza: true), isNull);
  });

  test('post-club dialogue shows absent companions only when actually present', () {
    final previous = oyasumiConfig['restingDialogue'];
    oyasumiConfig['restingDialogue'] = [
      'ひとりでおさんぽしたよ。',
      {
        'turns': [
          {'speaker': frog.id, 'text': 'やすぞうさん、手伝ってもいい？'},
          {'speaker': '026_farmer', 'text': 'もちろんじゃよ。'},
          {'speaker': frog.id, 'text': 'じゃあ少しだけ！'},
        ],
      },
      '今日もぼちぼち。',
    ];
    try {
      final daytime = scene(
        25, hour: 12,
        saved: const OyasumiProgress(completed: 3, lastNight: '2026-10-24'),
      );
      final alone = daytime.dialogue(
        frog, 'resting', 1, availableResidentIds: {frog.id},
      );
      expect(alone.text, '今日もぼちぼち。');
      expect(alone.turns.length, 1);
      final together = daytime.dialogue(
        frog, 'resting', 1,
        availableResidentIds: {frog.id, '026_farmer'},
      );
      expect(together.turns.length, 3);
      expect(together.turns[1].resident.id, '026_farmer');
      expect(together.turns[2].resident, frog);
      expect(together.turns[2].text, 'じゃあ少しだけ！');
      final absent = daytime.dialogue(
        frog, 'resting', 1,
        availableResidentIds: {frog.id, host.id},
      );
      expect(absent.turns.length, 1);
      expect(absent.text, '今日もぼちぼち。');
    } finally {
      oyasumiConfig['restingDialogue'] = previous;
    }
  });

  test('job report changes all daytime dialogue; friends must be present', () {
    // Keep the dialogue-selection test independent of CMS ordering.
    final previousRest = oyasumiConfig['restingDialogue'];
    final previousCleaner = oyasumiConfig['cleanerDialogue'];
    addTearDown(() {
      oyasumiConfig['restingDialogue'] = previousRest;
      oyasumiConfig['cleanerDialogue'] = previousCleaner;
    });
    oyasumiConfig['restingDialogue'] = [
      '今日はお休みなんだ。', 'ゆっくりしてるよ。', '今日もぼちぼち。'
    ];
    oyasumiConfig['cleanerDialogue'] = [
      '今日は公園の落ち葉を集めたよ。',
      {
        'turns': [
          {'speaker': frog.id, 'text': '公園をおそうじしてきたよ。'},
          {'speaker': host.id, 'text': 'ぼくはこうえんじゃないもふ！！'},
        ],
      },
      '公園のベンチも磨いてきたよ。',
    ];
    const saved = OyasumiProgress(completed: 3, lastNight: '2026-10-24');
    final before = OyasumiScene(
      saved: saved, owned: [host, frog], now: DateTime(2026, 10, 25, 12),
    );
    final after = OyasumiScene(
      saved: saved, owned: [host, frog], now: DateTime(2026, 10, 25, 12),
      parkCleanerStarted: true,
    );
    expect(before.dialogue(frog, 'resting', 0).text, '今日はお休みなんだ。');
    expect(after.dialogue(frog, 'resting', 0).text,
        '今日は公園の落ち葉を集めたよ。');
    expect(after.dialogue(frog, 'resting', 1,
        availableResidentIds: {frog.id}).text, '公園のベンチも磨いてきたよ。');
    final together = after.dialogue(frog, 'resting', 1,
        availableResidentIds: {frog.id, host.id});
    expect(together.turns.length, 2);
    expect(together.turns.first.text, '公園をおそうじしてきたよ。');
    expect(together.turns.last.resident, host);
    expect(together.turns.last.text, 'ぼくはこうえんじゃないもふ！！');
  });

  test('everyone assembles in solo and joined Oyasumi Club', () {
    final solo = scene(24, hasFrog: false,
        saved: const OyasumiProgress(completed: 1, lastNight: '2026-10-23'));
    expect(solo.stage, 'solo');
    final first = solo.dialogue(host, 'solo', 0);
    expect(first.turns.map((t) => t.text), [
      'もふ〜。きょうも、おやすみくらぶをはじめるもふ〜',
      'さんかしゃは……ぼくひとりもふ。',
      'ぜんいんしゅうごうもふ〜！',
      '……ぜんいんそろったもふ〜。',
    ]);
    expect(first.turns.every((t) => t.resident == host), isTrue);
    expect(solo.dialogue(host, 'solo', 5).turns.last.text,
        '……ぜんいんそろったもふ〜。');

    final watching = scene(24, saved: const OyasumiProgress(
        completed: 1, lastNight: '2026-10-23'));
    expect(watching.stage, 'watching');
    expect(watching.dialogue(host, 'watching', 3).turns
        .any((t) => t.text == 'ぜんいんしゅうごうもふ〜！'), isTrue);
    expect(watching.dialogue(host, 'watching', 7).turns
        .any((t) => t.text == 'ぜんいんしゅうごうもふ〜！'), isTrue);

    final joining = scene(24, saved: const OyasumiProgress(
        completed: 2, lastNight: '2026-10-23'));
    expect(joining.stage, 'joining');
    final joiningWords = joining.dialogue(host, 'joining', 0);
    expect(joiningWords.turns.map((t) => t.resident).toList(),
        [host, frog, host, frog]);
    expect(joiningWords.turns[2].text, contains('ぜんいんしゅうごうもふ〜！'));

    final joined = scene(24, saved: const OyasumiProgress(
        completed: 3, lastNight: '2026-10-23'));
    expect(joined.stage, 'joined');
    final together = joined.dialogue(host, 'joined', 0);
    expect(together.turns.map((t) => t.resident).toList(),
        [host, host, host, frog]);
    expect(together.turns[2].text, 'ぜんいんしゅうごうもふ〜！');
    expect(together.turns.last.text, 'はい！ ふたりとも出席だね。');
  });

  test('joined frog cheers Oyasumi up before the nap', () {
    final joined = scene(24, saved: const OyasumiProgress(
        completed: 3, lastNight: '2026-10-23'));
    expect(joined.stage, 'joined');
    final exchange = joined.dialogue(frog, 'joined', 4);
    expect(exchange.turns.map((t) => t.resident).toList(),
        [frog, host, frog, host, frog]);
    expect(exchange.turns.map((t) => t.text).toList(), [
      'おやすみくん、もうちょっとがんばろうよ……',
      '……かえるくん、ぼくのこときらいになったもふ？',
      'ならないよ！',
      'よかったもふ〜。じゃあ、おひるねするもふ',
      'そういうところだよ！！',
    ]);
  });

  test('night chatter can be a multi-turn exchange within the event cast', () {
    final messages = (oyasumiConfig['stages']!['watching']!['chatter']!
        [frog.id] as List);
    final original = messages[0];
    messages[0] = {
      'turns': [
        {'speaker': frog.id, 'text': 'こんばんは'},
        {'speaker': host.id, 'text': 'もふ〜'},
      ],
    };
    try {
      final watching = scene(
        24, saved: const OyasumiProgress(
          completed: 2, lastNight: '2026-10-24', lastKotohogi: 0),
      );
      expect(watching.stage, 'watching');
      final exchange = watching.dialogue(frog, 'watching', 0);
      expect(exchange.turns.map((t) => t.resident).toList(), [frog, host]);
      expect(exchange.text, 'こんばんは');
    } finally {
      messages[0] = original;
    }
  });

  test('post-club resignation is shared gently and doubts stay private', () {
    final joined = scene(
      25, kotohogi: 30,
      saved: const OyasumiProgress(
        completed: 3, lastNight: '2026-10-24',
      ),
    );
    expect(joined.stage, 'joined');
    expect(joined.introduction(frog, 'joined'), isFalse);
    expect(joined.resignationDialogueAvailable, isTrue);
    final dialogue = joined.dialogue(frog, 'joined', 4);
    expect(dialogue.id, OyasumiScene.resignationId);
    expect(dialogue.turns.length, 8);
    expect(dialogue.turns.first.resident, frog);
    expect(dialogue.turns.first.text, contains('会社を辞めた'));
    expect(dialogue.turns[1].resident, host);
    expect(dialogue.turns[1].text, contains('あしたもあそべる'));
    expect(dialogue.turns[2].text, contains('しばらくゆっくり'));
    expect(dialogue.turns[6].text, contains('また明日ね'));
    expect(dialogue.turns.last.resident, frog);
    expect(dialogue.turns.last.text, contains('ひとりで'));
    expect(dialogue.turns.last.text, contains('決めたのは、ぼくだ'));
    expect(joined.dialogue(frog, 'joined', 9).id, dialogue.id,
        reason: 'The one-time resignation is not rotating chatter');
    final alreadyRead = scene(25, kotohogi: 30,
      saved: const OyasumiProgress(
        completed: 3, lastNight: '2026-10-24',
        resignationAtKotohogi: 30,
      ),
    );
    expect(alreadyRead.resignationDialogueAvailable, isFalse);
    expect(alreadyRead.dialogue(frog, 'joined', 0).id, isNot(dialogue.id));
  });

  test('owned Mosaedo patrol can talk with the host without joining the club', () {
    final withPatrol = OyasumiScene(
      saved: const OyasumiProgress(),
      owned: [host, frog, mosa],
      now: DateTime(2026, 10, 20, 19),
    );
    expect(withPatrol.stage, 'solo');
    expect(withPatrol.cast, [host]);
    expect(withPatrol.passersby, [mosa]);
    expect(withPatrol.residents(TownArea.plaza, [TownResident.shiba, mosa]),
      [host, mosa]);
    expect(withPatrol.residents(TownArea.park, [TownResident.shiba, mosa]),
      [TownResident.shiba]);
    final route = withPatrol.route(TownArea.plaza, mosa)!;
    expect(route.stay, isFalse);
    expect(route.width, greaterThan(0));
    expect(withPatrol.route(TownArea.park, mosa), isNull);
    expect(withPatrol.group(mosa, inPlaza: true), 'patrol');
    expect(withPatrol.group(mosa, inPlaza: false), isNull);
    expect(withPatrol.introduction(mosa, 'patrol'), isFalse);
    final line = withPatrol.dialogue(mosa, 'patrol', 0);
    expect(line.turns.length, 1);
    expect(line.turns.single.resident, mosa);
    expect(line.text, '今宵も町は平和でござる！ あおんあおん！');
    final exchange = withPatrol.dialogue(mosa, 'patrol', 4);
    expect(exchange.turns.length, 3);
    expect(exchange.turns.map((turn) => turn.resident).toList(),
        [mosa, host, mosa]);
    expect(exchange.turns[0].text, 'むむ！ このような夜更けに、何をしておるでござる！');
    expect(exchange.turns[1].text, 'なんにもしないをしてるでござる');
    expect(exchange.turns[2].text,
        'なんと！ 夜陰に乗じて何もしないとは！\nむむ…？何もしない…？');
    expect(withPatrol.completeIntroduction(mosa, 'patrol'),
      same(withPatrol.saved));
    final noMosa = scene(20);
    expect(noMosa.passersby, isEmpty);
    expect(noMosa.residents(TownArea.plaza, [mosa]), [host]);
    final daytime = OyasumiScene(
      saved: const OyasumiProgress(),
      owned: [host, frog, mosa],
      now: DateTime(2026, 10, 20, 12),
    );
    expect(daytime.passersby, isEmpty);
    expect(daytime.group(mosa, inPlaza: true), isNull);
    expect(daytime.residents(TownArea.plaza, [mosa]), [mosa]);
    final withoutHost = OyasumiScene(
      saved: const OyasumiProgress(),
      owned: [mosa], now: DateTime(2026, 10, 20, 19),
    );
    expect(withoutHost.passersby, isEmpty);
    expect(withoutHost.group(mosa, inPlaza: true), isNull);
  });

  test('Tonko returns by earned story days, regardless of date', () {
    const tonko = TownResident.c041_pig_middle;
    const joined = OyasumiProgress(
        completed: 3, lastNight: '2026-10-20', lastKotohogi: 100);
    OyasumiScene guest(int day, {
      int hour = 19,
      int kotohogi = 130,
      bool stall = true,
      bool tonkoOwned = true,
      bool frogOwned = true,
      OyasumiProgress? saved,
    }) => OyasumiScene(
      saved: saved ?? joined,
      owned: [host, if (frogOwned) frog, if (tonkoOwned) tonko],
      now: DateTime(2026, 10, day, hour),
      earnedKotohogi: kotohogi,
      marcheOpen: stall,
    );
    final visit = guest(21);
    expect(visit.teaVisitorVisible, isTrue);
    expect(visit.cast, [host, frog]);
    expect(visit.passersby, [tonko]);
    expect(visit.residents(TownArea.plaza, [tonko, host, frog]),
        [host, frog, tonko]);
    expect(visit.residents(TownArea.park, [tonko, TownResident.shiba]),
        [TownResident.shiba]);
    expect(visit.route(TownArea.plaza, tonko)!.stay, isTrue);
    expect(visit.group(tonko, inPlaza: true), OyasumiScene.teaVisitGroup);
    expect(visit.group(tonko, inPlaza: false), isNull);
    expect(visit.introduction(tonko, OyasumiScene.teaVisitGroup), isFalse);
    expect(visit.completeIntroduction(tonko, OyasumiScene.teaVisitGroup),
        same(joined));
    expect(visit.dialogue(tonko, OyasumiScene.teaVisitGroup, 0)
        .turns.map((t) => t.resident).toList(), [tonko, frog, host, tonko]);
    final foodFriends = visit.dialogue(
        tonko, OyasumiScene.teaVisitGroup, 1);
    expect(foodFriends.id, 'oyasumi_tea_visit_food_friends');
    expect(visit.teaVisitBadge(foodFriends.id), 'たべられなかま');
    expect(foodFriends.turns.map((t) => t.resident).toList(),
        [frog, host, tonko]);
    expect(foodFriends.turns.map((t) => t.text).toList(), [
      'ナマケモノって、野生だとジャガーやワシに狙われるんだって',
      'こわいもふ〜。ぼく、たべられたくないもふ……',
      'わかるわぁ……つらいわよね……',
    ]);
    expect(visit.dialogue(tonko, OyasumiScene.teaVisitGroup, 2).id,
        'oyasumi_tea_visit_${tonko.id}');
    expect(visit.teaVisitBadge(
        visit.dialogue(tonko, OyasumiScene.teaVisitGroup, 0).id),
        visit.teaVisitLabel);
    // The later tea visit can show food-friends immediately, even
    // after the application was restarted and local rotations reset.
    final nextVisit = guest(21, kotohogi: 220);
    expect(nextVisit.teaVisitNumber, 1);
    expect(nextVisit.dialogue(tonko, OyasumiScene.teaVisitGroup, 0).id,
        foodFriends.id);
    for (final off in [
      guest(22, kotohogi: 100),
      guest(22, kotohogi: 120),
      guest(22, kotohogi: 160),
      guest(21, hour: 12),
      guest(21, stall: false),
      guest(21, tonkoOwned: false),
      guest(21, frogOwned: false),
      guest(21, saved: const OyasumiProgress(
          completed: 2, lastNight: '2026-10-20', lastKotohogi: 100)),
    ]) {
      expect(off.teaVisitorVisible, isFalse);
      expect(off.group(tonko, inPlaza: true), isNull);
      expect(() => off.dialogue(tonko, OyasumiScene.teaVisitGroup, 0),
          throwsStateError);
    }
    expect(guest(24, kotohogi: 130).teaVisitorVisible, isTrue);
    expect(guest(21, kotohogi: 220).teaVisitorVisible, isTrue);
    expect(guest(22, hour: 2).teaVisitorVisible, isTrue);
  });

  testWidgets('Tonko is a tappable club guest rather than stallkeeper', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const tonko = TownResident.c041_pig_middle;
    final visit = OyasumiScene(
      saved: const OyasumiProgress(
          completed: 3, lastNight: '2026-10-20', lastKotohogi: 0),
      owned: [host, frog, tonko],
      now: DateTime(2026, 10, 21, 19),
      earnedKotohogi: 30,
      marcheOpen: true,
    );
    TownResident? tapped;
    var shopVisits = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TownScene(
        area: TownArea.plaza,
        lifetimePoints: 0,
        residents: const [host, frog, tonko],
        oyasumi: visit,
        marcheOpen: true,
        fillViewport: true,
        onResident: (resident) async {
          tapped = resident;
        },
        onVisitMarche: () => shopVisits++,
      )),
    ));
    await tester.pump();
    expect(find.byTooltip(tonko.label), findsOneWidget);
    expect(find.byKey(const ValueKey('marche-shopkeeper')), findsNothing);
    expect(find.byKey(const ValueKey('plaza-marche-entrance')), findsNothing);
    await tester.tap(find.byTooltip(tonko.label));
    expect(tapped, tonko);
    expect(shopVisits, 0);
    expect(tester.takeException(), isNull);
  });

  test('night boundaries and missing host do not activate club', () {
    expect(scene(20, hour: 17).active, isFalse);
    expect(scene(20, hour: 18).active, isTrue);
    expect(scene(21, hour: 4).active, isTrue);
    expect(scene(21, hour: 5).active, isTrue);
    expect(scene(21, hour: 6).active, isFalse);
    expect(
      OyasumiScene(
        saved: const OyasumiProgress(),
        owned: [frog],
        now: DateTime(2026, 10, 20, 19),
      ).active,
      isFalse,
    );
  });
  test('outdoor night backgrounds follow night hours independently of the club', () {
    const nightAsset = 'assets/kotohogu/park_background_night.png';
    const plazaNightAsset = 'assets/kotohogu/town_background_night.png';
    OyasumiScene at(int hour, {bool enabled = true}) => OyasumiScene(
      saved: const OyasumiProgress(),
      owned: const [],
      now: DateTime(2026, 10, 20, hour),
      enabled: enabled,
    );

    for (final hour in [18, 23, 0, 5]) {
      final model = at(hour);
      expect(model.active, isFalse);
      expect(model.background(TownArea.park), nightAsset);
      expect(model.background(TownArea.plaza), plazaNightAsset);
      expect(model.takesOver(TownArea.plaza), isFalse);
      expect(model.residents(TownArea.plaza, [frog]), [frog]);
      expect(model.background(TownArea.shopping),
          'assets/kotohogu/street_background_night.png');
      expect(model.background(TownArea.village),
          'assets/kotohogu/village_background_night.webp');
      expect(model.background(TownArea.library), isNull);
      expect(model.background(TownArea.hospital), isNull);
      expect(model.takesOver(TownArea.shopping), isFalse);
      expect(model.takesOver(TownArea.village), isFalse);
      expect(model.residents(TownArea.shopping, [frog]), [frog]);
      expect(model.residents(TownArea.village, [frog]), [frog]);
      expect(model.takesOver(TownArea.park), isFalse);
      expect(model.residents(TownArea.park, [frog]), [frog]);
    }
    for (final hour in [6, 12, 17]) {
      expect(at(hour).background(TownArea.park), isNull);
      expect(at(hour).background(TownArea.shopping), isNull);
      expect(at(hour).background(TownArea.village), isNull);
      expect(at(hour).background(TownArea.plaza), isNull);
      expect(scene(20, hour: hour).background(TownArea.plaza), isNull);
    }
    expect(at(19, enabled: false).background(TownArea.park), nightAsset);
    final disabled = OyasumiScene(
      saved: const OyasumiProgress(),
      owned: [host, frog],
      now: DateTime(2026, 10, 20, 22),
      enabled: false,
    );
    expect(disabled.background(TownArea.plaza), plazaNightAsset);
    expect(disabled.background(TownArea.shopping),
        'assets/kotohogu/street_background_night.png');
    expect(disabled.background(TownArea.village),
        'assets/kotohogu/village_background_night.webp');
    expect(disabled.takesOver(TownArea.plaza), isFalse);
    expect(disabled.residents(TownArea.plaza, [host, frog]), [host, frog]);
    final active = scene(20);
    expect(active.background(TownArea.park), nightAsset);
    expect(active.background(TownArea.plaza),
        'assets/kotohogu/town_background_night.png');
    expect(active.background(TownArea.shopping),
        'assets/kotohogu/street_background_night.png');
    expect(active.background(TownArea.village),
        'assets/kotohogu/village_background_night.webp');
    expect(active.takesOver(TownArea.shopping), isFalse);
    expect(active.takesOver(TownArea.village), isFalse);
    expect(active.takesOver(TownArea.park), isFalse);
    expect(active.takesOver(TownArea.plaza), isTrue);
    expect(active.residents(TownArea.plaza, [TownResident.shiba]), active.cast);
  });

  testWidgets('plaza swaps day and night artwork without the club host',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const owned = [TownResident.shiba, TownResident.rabbit];
    final visit = TownVisit();

    Widget show(int hour, [int minute = 0]) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: TownScene(
          area: TownArea.plaza,
          lifetimePoints: 0,
          residents: owned,
          visit: visit,
          oyasumi: OyasumiScene(
            saved: const OyasumiProgress(),
            owned: owned,
            now: DateTime(2026, 10, 20, hour, minute),
          ),
          fillViewport: true,
        ),
      ),
    );

    for (final (hour, minute, asset) in [
      (17, 59, 'assets/kotohogu/town_plaza_background.png'),
      (18, 0, 'assets/kotohogu/town_background_night.png'),
      (22, 36, 'assets/kotohogu/town_background_night.png'),
      (5, 59, 'assets/kotohogu/town_background_night.png'),
      (6, 0, 'assets/kotohogu/town_plaza_background.png'),
    ]) {
      await tester.pumpWidget(show(hour, minute));
      await tester.pump();
      final image = tester.widget<Image>(
        find.byKey(const ValueKey('town-background')),
      );
      expect((image.image as AssetImage).assetName, asset);
      for (final resident in owned) {
        expect(find.byTooltip(resident.label), findsOneWidget);
      }
      expect(find.byTooltip(host.label), findsNothing);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('park, shopping and village swap day and night artwork in place',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget show(TownArea area, int hour) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: TownScene(
          area: area,
          lifetimePoints: area.unlockAt,
          residents: const [],
          oyasumi: OyasumiScene(
            saved: const OyasumiProgress(),
            owned: const [],
            now: DateTime(2026, 10, 20, hour),
          ),
          fillViewport: true,
        ),
      ),
    );

    String background() => (tester.widget<Image>(
      find.byKey(const ValueKey('town-background')),
    ).image as AssetImage).assetName;

    for (final (area, name) in [
      (TownArea.park, 'park'),
      (TownArea.shopping, 'street'),
      (TownArea.village, 'village'),
    ]) {
      for (final (hour, suffix) in [(17, ''), (18, '_night'), (6, '')]) {
        await tester.pumpWidget(show(area, hour));
        await tester.pump();
        expect(background(), 'assets/kotohogu/${name}_background$suffix.png');
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('exclusive cast and conversation peers use same event placement', () {
    final now = DateTime(2026, 10, 20, 19), state = scene(20);
    final rules = TownRules(
      progress(now, const OyasumiProgress()),
      visit: TownVisit(),
      oyasumi: state,
    );
    expect(rules.outdoors(TownArea.plaza), [host]);
    expect(
      rules.conversationPeers(ConversationSite.town, area: TownArea.plaza),
      {host.id},
    );
    for (final area in TownArea.values.where((a) => a != TownArea.plaza)) {
      expect(rules.outdoors(area), isEmpty);
    }

    final observing = scene(
      23,
      saved: const OyasumiProgress(
        completed: 1, lastNight: '2026-10-20',
      ),
    );
    final companions = [TownResident.shiba, host, frog, TownResident.rabbit];
    expect(observing.residents(TownArea.plaza, companions), [host, frog]);
    expect(observing.cast, [host, frog]);
    expect(observing.residents(TownArea.park, companions),
        [TownResident.shiba, TownResident.rabbit]);
    final laterRules = TownRules(
      progress(DateTime(2026, 10, 23, 19), observing.saved),
      visit: TownVisit(),
      oyasumi: observing,
    );
    expect(laterRules.outdoors(TownArea.plaza), [host, frog]);
    expect(
      laterRules.conversationPeers(ConversationSite.town, area: TownArea.plaza),
      {host.id, frog.id},
    );

    final daytime = scene(23, hour: 12, saved: observing.saved);
    expect(daytime.residents(TownArea.plaza, companions), companions);
    final withoutHost = OyasumiScene(
      saved: observing.saved,
      owned: [frog, TownResident.shiba],
      now: DateTime(2026, 10, 23, 19),
    );
    expect(withoutHost.residents(TownArea.plaza, companions), companions);
  });

  testWidgets('night plaza renders only the club cast, excluding remote previews and stall',
      (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const visitor = RemoteResident(
      id: '038_owl',
      label: 'ふくろう',
      artFolder: '038_owl',
      homeAreaId: 'plaza',
      profile: '',
    );
    Widget show(OyasumiScene club) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: TownScene(
          area: TownArea.plaza,
          lifetimePoints: 0,
          residents: const [
            TownResident.shiba, host, frog, TownResident.c041_pig_middle,
          ],
          oyasumi: club,
          fillViewport: true,
          marcheOpen: true,
          remoteVisitors: const [visitor],
          remoteContentBaseUri: Uri.parse('http://localhost:8765/'),
        ),
      ),
    );

    await tester.pumpWidget(show(scene(20)));
    await tester.pump();
    expect(find.byTooltip(host.label), findsOneWidget);
    expect(find.byTooltip(frog.label), findsNothing);
    expect(find.byTooltip(TownResident.shiba.label), findsNothing);
    expect(find.byTooltip(TownResident.c041_pig_middle.label), findsNothing);
    expect(find.byKey(const ValueKey('remote-visitor-038_owl')), findsNothing);
    expect(find.byKey(const ValueKey('plaza-marche-entrance')), findsNothing);
    expect(find.byKey(const ValueKey('marche-shopkeeper')), findsNothing);

    await tester.pumpWidget(show(scene(
      23,
      saved: const OyasumiProgress(
        completed: 1, lastNight: '2026-10-20',
      ),
    )));
    await tester.pump();
    expect(find.byTooltip(host.label), findsOneWidget);
    expect(find.byTooltip(frog.label), findsOneWidget);
    expect(find.byTooltip(TownResident.shiba.label), findsNothing);
    expect(find.byKey(const ValueKey('remote-visitor-038_owl')), findsNothing);

    await tester.pumpWidget(show(scene(23, hour: 12)));
    await tester.pump();
    expect(find.byTooltip(TownResident.shiba.label), findsOneWidget);
    expect(find.byTooltip(frog.label), findsOneWidget);
    expect(find.byKey(const ValueKey('remote-visitor-038_owl')), findsOneWidget);
    expect(find.byKey(const ValueKey('plaza-marche-entrance')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'save roundtrip, midnight, missions and history clearing retain progress',
    () {
      var saved = progress(
        DateTime(2026, 10, 20),
        const OyasumiProgress(
            completed: 2, lastNight: '2026-10-19', lastKotohogi: 50),
      );
      saved = Progress.decode(saved.encode())
          .onDay(DateTime(2026, 10, 21))
          .complete(Mission.hobby)
          .clearHistory()
          .markDialogueSeen('other');
      expect(saved.oyasumi.completed, 2);
      expect(saved.oyasumi.lastNight, '2026-10-19');
      expect(saved.oyasumi.lastKotohogi, 50);
      final committed = OyasumiProgress.fromJson({
      'completed': 3, 'lastNight': '2026-10-20',
      'lastKotohogi': 160, 'resignationAtKotohogi': 190,
    });
    expect(committed.resignationAtKotohogi, 190);
    expect(OyasumiProgress.fromJson(committed.toJson())
        .resignationAtKotohogi, 190);
    expect(() => OyasumiProgress.fromJson({
      'completed': 3, 'lastNight': '2026-10-20',
      'lastKotohogi': 160, 'resignationAtKotohogi': 150,
    }), throwsFormatException);
    final old = jsonDecode(saved.encode()) as Map<String, dynamic>;
      final oldOyasumi = Map<String, dynamic>.from(old['oyasumi'] as Map);
      oldOyasumi.remove('lastKotohogi');
      expect(OyasumiProgress.fromJson(oldOyasumi).lastKotohogi, isNull,
          reason: 'Existing version-5 saves remain readable');
      old.remove('oyasumi');
      expect(Progress.decode(jsonEncode(old)).oyasumi.completed, 0);
      expect(
        () => OyasumiProgress.fromJson({
          'completed': 1,
          'lastNight': '2026-02-30',
        }),
        throwsFormatException,
      );
    },
  );
  test('failed saves do not publish progress; stale completion cannot advance twice', () async {
    final now = DateTime(2026, 10, 20, 19);
    final store = MemoryStore()
      ..raw = progress(now, const OyasumiProgress()).encode();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    final old = store.raw;
    store.saveError = StateError('disk full');
    expect(await controller.completeOyasumi(scene(20), host, 'solo'), isFalse);
    expect(controller.progress!.oyasumi.completed, 0);
    expect(store.raw, old);
    controller.dispose();
    store.saveError = null;
    final retry = ProgressController(store, clock: () => now);
    await retry.initialize();
    expect(await retry.completeOyasumi(scene(20), host, 'solo'), isTrue);
    expect(await retry.completeOyasumi(scene(20), host, 'solo'), isFalse);
    expect(retry.progress!.oyasumi.completed, 1);
    retry.dispose();
  });
  test('resignation checkpoint is saved only after reading, atomically', () async {
    final now = DateTime(2026, 10, 25, 19);
    const joined = OyasumiProgress(
        completed: 3, lastNight: '2026-10-20', lastKotohogi: 160);
    final starting = Progress(
      day: localDay(now), lastCompletedDay: localDay(now), points: 190,
      completed: {}, oyasumi: joined,
      residents: ResidentCollection(
        baselinePoints: 190, debugTicketsGranted: 2,
        counts: {
          '001_shiba': 1, '002_usagi': 1,
          host.id: 1, frog.id: 1,
        },
      ),
    );
    final store = MemoryStore()..raw = starting.encode();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    final resignation = scene(25, saved: joined, kotohogi: 190);
    expect(resignation.resignationDialogueAvailable, isTrue);
    final oldSave = store.raw;
    store.saveError = StateError('disk full');
    expect(await controller.completeOyasumiResignation(resignation), isFalse);
    expect(store.raw, oldSave);
    controller.dispose();

    store.saveError = null;
    final retry = ProgressController(store, clock: () => now);
    await retry.initialize();
    expect(await retry.completeOyasumiResignation(resignation), isTrue);
    expect(retry.progress!.oyasumi.resignationAtKotohogi, 190);
    expect(retry.progress!.seenDialogues, contains(OyasumiScene.resignationId));
    final restored = Progress.decode(store.raw!);
    expect(restored.oyasumi.resignationAtKotohogi, 190);
    expect(restored.seenDialogues, contains(OyasumiScene.resignationId));
    expect(await retry.completeOyasumiResignation(resignation), isFalse);
    final after = scene(25, saved: restored.oyasumi, kotohogi: 190,
        seenDialogues: restored.seenDialogues);
    expect(after.resignationDialogueAvailable, isFalse);
    expect(after.parkCleanerDialogueAvailable, isFalse);
    expect(scene(25, saved: restored.oyasumi, kotohogi: 220,
        seenDialogues: restored.seenDialogues)
        .parkCleanerDialogueAvailable, isTrue);
    retry.dispose();
  });

  test('debug skip advances story by one beat without another night', () async {
    final now = DateTime(2026, 10, 20, 20);
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    final before = controller.progress!;
    expect(await controller.advanceOyasumiForDebug(), isTrue);
    expect(controller.progress!.oyasumi.completed, 1);
    expect(controller.progress!.oyasumi.lastNight, '2026-10-19');
    expect(controller.progress!.points, before.points);
    expect(controller.progress!.residents.counts, before.residents.counts);
    expect(controller.progress!.seenDialogues, before.seenDialogues);
    final restored = Progress.decode(store.raw!);
    expect(restored.oyasumi.completed, 1);
    expect(scene(20, saved: restored.oyasumi).stage, 'watching');
    expect(await controller.advanceOyasumiForDebug(), isTrue);
    expect(scene(20, saved: controller.progress!.oyasumi).stage, 'joining');
    expect(await controller.advanceOyasumiForDebug(), isTrue);
    expect(scene(20, saved: controller.progress!.oyasumi).stage, 'joined');
    expect(() => controller.advanceOyasumiForDebug(), throwsStateError);
    expect(await controller.resetOyasumiForDebug(), isTrue);
    expect(controller.progress!.oyasumi.completed, 0);
    expect(Progress.decode(store.raw!).oyasumi.lastNight, isNull);
    expect(controller.progress!.points, before.points);
    expect(controller.progress!.seenDialogues, before.seenDialogues);
    controller.dispose();
  });

  test('debug skip uses prior event night for before-dawn hours', () async {
    final now = DateTime(2026, 10, 21, 2);
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    expect(await controller.advanceOyasumiForDebug(), isTrue);
    expect(controller.progress!.oyasumi.lastNight, '2026-10-19');
    controller.dispose();
  });

  test('debug skip fails safely without committing after save error', () async {
    final now = DateTime(2026, 10, 20, 20);
    final store = MemoryStore();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    final original = store.raw;
    final diskError = StateError('test save failure');
    store.saveError = diskError;
    expect(await controller.advanceOyasumiForDebug(), isFalse);
    expect(controller.progress!.oyasumi.completed, 0);
    expect(store.raw, original);
    expect(controller.failure!.error, same(diskError));
    expect(controller.failure!.stackTrace.toString(), contains('MemoryStore.save'));
    controller.dispose();
  });

  testWidgets('actual game uses night art and saves only after final page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 10, 20, 19);
    final store = MemoryStore()
      ..raw = progress(
        now,
        const OyasumiProgress(),
      ).markDialogueSeen('tutorial_kotohogisu_v1').encode();
    final controller = ProgressController(store, clock: () => now);
    await controller.initialize();
    await tester.pumpWidget(
      MaterialApp(
        home: FutureLiftHome(
          controller: controller,
          initialPage: 2,
          enableTutorial: false,
          dialogueCatalog: DialogueCatalog.fromJson(
            jsonEncode({
              'version': 1,
              'dialogues': [
                for (final r in TownResident.values)
                  {
                    'id': r.id,
                    'residentId': r.id,
                    'text': 'こんにちは',
                    'priority': 0,
                    'once': false,
                    'logic': 'all',
                    'conditions': [],
                  },
              ],
            }),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final background = tester.widget<Image>(
      find.byKey(const ValueKey('town-background')),
    );
    expect(
      (background.image as AssetImage).assetName,
      'assets/kotohogu/town_background_night.png',
    );
    await tester.tap(find.byTooltip(host.label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.progress!.oyasumi.completed, 0);
    // Dismiss without reaching final page: no progress.
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.progress!.oyasumi.completed, 0);
    await tester.tap(find.byTooltip(host.label));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (
      var i = 0;
      i < 12 && find.byType(AlertDialog).evaluate().isNotEmpty;
      i++
    ) {
      await tester.tap(find.byType(AlertDialog));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(controller.progress!.oyasumi.completed, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
