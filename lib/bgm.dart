import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BgmTrack {
  island('music/Island-Walk.mp3', 0.35);

  const BgmTrack(this.asset, this.volume);
  final String asset;
  final double volume;
}

abstract interface class BgmOutput {
  Future<void> start(BgmTrack track);
  Future<void> pause();
  Future<void> resume();
  Future<void> dispose();
}

class _LoopPlayer implements BgmOutput {
  final _player = AudioPlayer();

  @override
  Future<void> start(BgmTrack track) async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource(track.asset), volume: track.volume);
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> dispose() => _player.dispose();
}

/// One output for the app. Reconcile the latest request after each async
/// operation so a late load cannot restart a scene that has already closed.
class BgmController {
  BgmController({
    required BgmOutput Function() create,
    required Future<bool> Function() readEnabled,
    required Future<void> Function(bool) saveEnabled,
  }) : _create = create,
       _read = readEnabled,
       _save = saveEnabled;

  final BgmOutput Function() _create;
  final Future<bool> Function() _read;
  final Future<void> Function(bool) _save;
  final enabled = ValueNotifier<bool?>(null);
  Future<void> _pending = Future<void>.value();
  Object? _owner;
  BgmTrack? _requested;
  BgmTrack? _loaded;
  BgmOutput? _output;
  bool _playing = false;
  bool _foreground = false;

  Future<void> show(Object owner, BgmTrack track, {required bool foreground}) {
    _owner = owner;
    _requested = track;
    _foreground = foreground;
    return _sync();
  }

  Future<void> leave(Object owner) {
    if (!identical(owner, _owner)) return _pending;
    _owner = null;
    _requested = null;
    return _sync();
  }

  Future<void> setEnabled(bool value) {
    enabled.value = value;
    _pending = _pending.then((_) => _save(value));
    return _sync();
  }

  Future<void> _sync() => _pending = _pending.then((_) => _reconcile());

  Future<void> _reconcile() async {
    if (_requested != null && enabled.value == null) {
      enabled.value = await _read();
    }
    if (_output != null && _loaded != _requested) {
      await _output!.dispose();
      _output = null;
      _loaded = null;
      _playing = false;
    }
    final track = _requested;
    if (track == null || !_foreground || enabled.value != true) {
      if (_playing) {
        await _output!.pause();
        _playing = false;
      }
      return;
    }
    if (_playing) return;
    if (_output == null) {
      _output = _create();
      _loaded = track;
      try {
        await _output!.start(track);
      } catch (_) {
        await _output!.dispose();
        rethrow;
      }
    } else {
      await _output!.resume();
    }
    _playing = true;
  }
}

const _key = 'kotohogu_bgm_enabled_v1';
final _bgm = BgmController(
  create: _LoopPlayer.new,
  readEnabled: () async => await SharedPreferencesAsync().getBool(_key) ?? true,
  saveEnabled: (value) => SharedPreferencesAsync().setBool(_key, value),
);

/// Wrap a route's content once, outside any area or interior switches.
class BgmScene extends StatefulWidget {
  const BgmScene({super.key, required this.track, required this.child});

  final BgmTrack track;
  final Widget child;

  @override
  State<BgmScene> createState() => _BgmSceneState();
}

class _BgmSceneState extends State<BgmScene> with WidgetsBindingObserver {
  bool _current = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _update(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didUpdateWidget(BgmScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track != widget.track) {
      _update(WidgetsBinding.instance.lifecycleState);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _update(state);

  void _update(AppLifecycleState? state) {
    if (_current) {
      unawaited(_bgm.show(this, widget.track,
          foreground: state == AppLifecycleState.resumed));
    } else {
      unawaited(_bgm.leave(this));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_bgm.leave(this));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class BgmButton extends StatelessWidget {
  const BgmButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool?>(
    valueListenable: _bgm.enabled,
    builder: (context, enabled, _) => IconButton(
      tooltip: enabled == true ? 'BGMをオフにする' : 'BGMをオンにする',
      icon: Icon(enabled == true ? Icons.volume_up : Icons.volume_off),
      onPressed: enabled == null ? null : () => _bgm.setEnabled(!enabled),
    ),
  );
}
