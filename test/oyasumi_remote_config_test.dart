import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/oyasumi_club.dart';
import 'package:future_lift/oyasumi_config.g.dart';
import 'package:future_lift/oyasumi_remote_config.dart';

void main() {
  Map<String, dynamic> copyConfig() =>
      jsonDecode(jsonEncode(oyasumiConfig)) as Map<String, dynamic>;

  test('published club document preserves known stages and all three speakers', () {
    final parsed = parseHostedOyasumi(jsonEncode(copyConfig()));
    expect((parsed['followupChapters'] as List).map((c) => c['stage']),
        ['settling', 'koala', 'missed_night', 'movie_date', 'koala_jealousy']);
    final scene = OyasumiScene(
      config: parsed,
      saved: const OyasumiProgress(
        completed: 4,
        lastNight: '2026-10-23',
        lastKotohogi: 160,
        resignationAtKotohogi: 190,
        settlingAtKotohogi: 220,
      ),
      owned: {
        OyasumiScene.host, OyasumiScene.frog, OyasumiScene.koala,
      },
      now: DateTime(2026, 10, 25, 19),
      earnedKotohogi: 250,
      parkCleanerStarted: true,
    );
    expect(scene.stage, 'koala');
    expect(scene.cast, [
      OyasumiScene.host, OyasumiScene.frog, OyasumiScene.koala,
    ]);
    expect(scene.introduction(OyasumiScene.frog, 'koala'), isTrue);
  });

  test('AWS can append another chapter without changing Dart stage logic', () {
    final doc = copyConfig();
    final chapters = doc['followupChapters'] as List<dynamic>;
    // Isolate the original six-stage fixture to test arbitrary appends.
    final removed = chapters.skip(2).map((c) => c['stage']).toList();
    chapters.removeRange(2, chapters.length);
    for (final name in removed) {
      (doc['stages'] as Map<String, dynamic>).remove(name);
    }
    chapters.add({
      'stage': 'after_koala',
      'requiredSeenDialogues': <String>[],
      'requiredOwned': <String>[],
      'kotohogiAfterPrevious': 30,
    });
    final stages = doc['stages'] as Map<String, dynamic>;
    final newStage = jsonDecode(jsonEncode(stages['settling'])) as Map<String, dynamic>;
    newStage['label'] = 'もうひとつの夜';
    (newStage['chatter'] as Map<String, dynamic>)['029_office_worker'] =
        ((newStage['chatter'] as Map<String, dynamic>)['029_office_worker']
            as List).take(4).toList();
    newStage['intro'] = {
      'speaker': '029_office_worker',
      'text': 'またお話したいことがあるんだ。',
    };
    stages['after_koala'] = newStage;
    final parsed = parseHostedOyasumi(jsonEncode(doc));
    const saved = OyasumiProgress(
      completed: 5, lastNight: '2026-10-23',
      lastKotohogi: 160, resignationAtKotohogi: 190,
      settlingAtKotohogi: 220,
      chapterKotohogi: {'settling': 220, 'koala': 250},
    );
    OyasumiScene build(int points) => OyasumiScene(
      config: parsed, saved: saved,
      owned: {OyasumiScene.host, OyasumiScene.frog, OyasumiScene.koala},
      now: DateTime(2026, 10, 25, 19),
      earnedKotohogi: points,
      parkCleanerStarted: true,
    );
    expect(build(270).stage, 'koala');
    final next = build(280);
    expect(next.stage, 'after_koala');
    expect(next.cast, [OyasumiScene.host, OyasumiScene.frog]);
    expect(next.introduction(OyasumiScene.frog, 'after_koala'), isTrue);
    final updated = next.completeIntroduction(OyasumiScene.frog, 'after_koala');
    expect(updated.completed, 6);
    expect(updated.chapterKotohogi['after_koala'], 280);
    expect(OyasumiProgress.fromJson(updated.toJson()).chapterKotohogi['after_koala'], 280);
  });

  test('three new chapters unlock in sequence, persist and retain the final stage', () {
    final config = parseHostedOyasumi(jsonEncode(copyConfig()));
    var saved = const OyasumiProgress(
      completed: 5, lastNight: '2026-10-23', lastKotohogi: 160,
      resignationAtKotohogi: 190, settlingAtKotohogi: 220,
      chapterKotohogi: {'settling': 220, 'koala': 250},
    );
    OyasumiScene build(int points, {bool koala = true}) => OyasumiScene(
      config: config, saved: saved,
      owned: {OyasumiScene.host, OyasumiScene.frog,
        if (koala) OyasumiScene.koala},
      now: DateTime(2026, 10, 25, 19), earnedKotohogi: points,
      parkCleanerStarted: true,
      seenDialogues: const {'oyasumi_joined_kotohoguma_rumor_001',
        'oyasumi_joined_wish_001'},
    );
    var previous = 'koala';
    var points = 250;
    for (final name in ['missed_night', 'movie_date', 'koala_jealousy']) {
      expect(build(points + 20).stage, previous);
      expect(build(points + 30, koala: false).stage, previous);
      points += 30;
      final scene = build(points);
      expect(scene.stage, name);
      expect(scene.introduction(OyasumiScene.frog, name), isTrue);
      final opening = scene.dialogue(OyasumiScene.frog, name, 0);
      expect(opening.id, 'oyasumi_${name}_${OyasumiScene.frog.id}_intro');
      expect(scene.cast.contains(OyasumiScene.koala), name == 'koala_jealousy');
      saved = OyasumiProgress.fromJson(
          scene.completeIntroduction(OyasumiScene.frog, name).toJson());
      expect(saved.chapterKotohogi[name], points);
      expect(build(points).introduction(OyasumiScene.frog, name), isFalse);
      previous = name;
    }
    expect(saved.completed, 8);
    expect(build(1000).stage, 'koala_jealousy');
  });

  test('unknown resident or invalid cloud chapter stops instead of falling back', () {
    final doc = copyConfig();
    final stages = doc['stages'] as Map<String, dynamic>;
    final koala = stages['koala'] as Map<String, dynamic>;
    final positions = koala['positions'] as Map<String, dynamic>;
    positions['not_registered'] = [0.5, 0.6];
    expect(() => parseHostedOyasumi(jsonEncode(doc)),
        throwsFormatException);
    final missing = copyConfig()..remove('followupChapters');
    expect(() => parseHostedOyasumi(jsonEncode(missing)),
        throwsFormatException);
    final corrupt = copyConfig();
    (corrupt['followupChapters'] as List)[1]['kotohogiAfterPrevious'] = 15;
    expect(() => parseHostedOyasumi(jsonEncode(corrupt)),
        throwsFormatException);
  });

  test('old saved Koala completion receives a deterministic migration point', () {
    const old = OyasumiProgress(
      completed: 5, lastNight: '2026-10-23',
      lastKotohogi: 160, resignationAtKotohogi: 190,
      settlingAtKotohogi: 220,
    );
    final migrated = old.migrateLegacy(450);
    expect(migrated.chapterKotohogi['koala'], 450);
    expect(migrated.settlingAtKotohogi, 220);
    expect(migrated.migrateLegacy(999).chapterKotohogi['koala'], 450);
  });
}
