import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:future_lift/bgm.dart';

class _Output implements BgmOutput {
  final calls = <String>[];

  @override
  Future<void> start(BgmTrack track) async {
    calls.add(track.asset);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
  }
}

void main() {
  late _Output output;
  late BgmController bgm;
  late Completer<bool> setting;
  late List<bool> saved;
  final island = Object();

  setUp(() {
    output = _Output();
    setting = Completer<bool>();
    saved = [];
    bgm = BgmController(
      create: () => output,
      readEnabled: () => setting.future,
      saveEnabled: (value) async {
        saved.add(value);
      },
    );
  });

  test('same track continues, background pauses and exit releases', () async {
    setting.complete(true);
    await bgm.show(island, BgmTrack.island, foreground: true);
    await bgm.show(island, BgmTrack.island, foreground: true);
    await bgm.show(island, BgmTrack.island, foreground: false);
    await bgm.show(island, BgmTrack.island, foreground: true);
    final next = Object();
    await bgm.show(next, BgmTrack.island, foreground: true);
    await bgm.leave(island);
    expect(output.calls, ['music/Island-Walk.mp3', 'pause', 'resume']);
    await bgm.leave(next);
    expect(output.calls.last, 'dispose');
  });

  test('saved mute prevents startup and changes persist', () async {
    setting.complete(false);
    await bgm.show(island, BgmTrack.island, foreground: true);
    expect(output.calls, isEmpty);
    await bgm.setEnabled(true);
    await bgm.setEnabled(false);
    expect(saved, [true, false]);
    expect(output.calls, ['music/Island-Walk.mp3', 'pause']);
    await bgm.leave(island);
  });

  test('leaving during preference load never starts audio', () async {
    final show = bgm.show(island, BgmTrack.island, foreground: true);
    await Future<void>.delayed(Duration.zero);
    final leave = bgm.leave(island);
    setting.complete(true);
    await Future.wait([show, leave]);
    expect(output.calls, isEmpty);
  });
}
