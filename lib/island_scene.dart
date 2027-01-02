import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bgm.dart';
import 'resident_collection.dart';

/// Lifetime earned kotohogi; opening or visiting never spends points.
enum IslandArea {
  harbor('船着き場', 480, 'island_harbor_background.png'),
  house('おひさまのいえ', 540, 'island_house_background.png'),
  hill('かざぐるまのおか', 660, 'island_windmill_hill_background.png'),
  stars('ほしぞらのこや', 780, 'island_starlight_hut_background.png');

  const IslandArea(this.label, this.unlockAt, this.background);
  final String label;
  final int unlockAt;
  final String background;

  bool isUnlocked(int lifetimePoints) => lifetimePoints >= unlockAt;
}

bool isIslandUnlocked(int lifetimePoints) =>
    IslandArea.harbor.isUnlocked(lifetimePoints);

const _invitationKey = 'kotohogu_island_invitation_accepted_v1';

/// The invitation is a local presentation flag, independent of the points
/// that unlock the destination. Returning visitors can travel directly.
Future<void> enterKotohoguIsland(
    BuildContext context, int lifetimePoints) async {
  if (!isIslandUnlocked(lifetimePoints)) return;
  final preferences = SharedPreferencesAsync();
  final invited = await preferences.getBool(_invitationKey) ?? false;
  if (!context.mounted) return;
  if (!invited) {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('とんこさんからのおさそい'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(TownResident.c041_pig_middle.idleAsset, height: 92),
            const SizedBox(height: 12),
            const Text('あたし、こんどバカンスに行くのよぉ。'
                'ここんところ、ずっと働きづめだったんだものぉ。\n\n'
                '子供のころによく遊んだ島があってねぇ……。'
                'あなたもいっしょに行かない？'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('またこんど'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('いっしょにいく'),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    await preferences.setBool(_invitationKey, true);
    if (!context.mounted) return;
  }
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/island'),
      builder: (_) => BgmScene(
        track: BgmTrack.island,
        child: IslandScene(lifetimePoints: lifetimePoints),
      ),
    ),
  );
}

/// Initial island implementation. All destinations use their own artwork;
/// unimplemented destinations are deliberately not shown as visitable.
class IslandScene extends StatefulWidget {
  const IslandScene({super.key, required this.lifetimePoints});

  final int lifetimePoints;

  @override
  State<IslandScene> createState() => _IslandSceneState();
}

class _IslandSceneState extends State<IslandScene> {
  IslandArea _area = IslandArea.harbor;
  bool _indoors = false;

  String get _background {
    if (_indoors) {
      return switch (_area) {
        IslandArea.house => 'island_house_interior.png',
        IslandArea.stars => 'island_starlight_hut_interior.png',
        _ => throw StateError('No interior for ${_area.name}'),
      };
    }
    final hour = DateTime.now().hour;
    if (_area == IslandArea.stars && (hour >= 18 || hour < 6)) {
      return 'island_starlight_hut_background_night.png';
    }
    return _area.background;
  }

  void _visit(IslandArea area) {
    if (!area.isUnlocked(widget.lifetimePoints)) return;
    setState(() {
      _area = area;
      _indoors = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasInterior = _area == IslandArea.house || _area == IslandArea.stars;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6DE),
      appBar: AppBar(
        actions: const [BgmButton()],
        title: Text('コトホグ島・${_area.label}'),
        backgroundColor: const Color(0xFFFFF6DE),
        leading: IconButton(
          key: const ValueKey('island-header-back'),
          tooltip: _indoors ? 'そとにでる' : 'まちへかえる',
          icon: Icon(_indoors ? Icons.arrow_back : Icons.directions_boat),
          onPressed: () {
            if (_indoors) {
              setState(() => _indoors = false);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _area == IslandArea.harbor
                    ? _Harbor(key: ValueKey('island-background-$_background'))
                    : Image.asset(
                        'assets/island/$_background',
                        key: ValueKey('island-background-$_background'),
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
              ),
            ),
            if (hasInterior && !_indoors)
              TextButton.icon(
                key: const ValueKey('island-interior-toggle'),
                onPressed: () => setState(() => _indoors = true),
                icon: const Icon(Icons.home),
                label: const Text('なかにはいる'),
              ),
            if (!_indoors)
              Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final area in IslandArea.values)
                    ChoiceChip(
                      key: ValueKey('island-area-${area.name}'),
                      selected: area == _area,
                      label: Text(area.isUnlocked(widget.lifetimePoints)
                          ? area.label
                          : '${area.label}（あと${area.unlockAt - widget.lifetimePoints}）'),
                      onSelected: area.isUnlocked(widget.lifetimePoints)
                          ? (_) => _visit(area)
                          : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Harbor extends StatefulWidget {
  const _Harbor({super.key});

  @override
  State<_Harbor> createState() => _HarborState();
}

class _HarborState extends State<_Harbor> with SingleTickerProviderStateMixin {
  static const _path = 'assets/island/island_harbor_layers/';
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.reset();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Widget _image(String name) => Image.asset(
    '${_path}island_$name.webp',
    fit: BoxFit.fill,
    excludeFromSemantics: true,
  );

  @override
  Widget build(BuildContext context) {
    // All offsets are in the original harbor artwork's pixel coordinates.
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 941,
        height: 1671,
        child: Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(child: _image('harbor_empty'))),
            Positioned(
              left: 380,
              top: 760,
              width: 160,
              height: 160,
              child: Semantics(
                button: true,
                label: 'とんこさん',
                child: GestureDetector(
                  key: const ValueKey('island-harbor-tonko'),
                  onTap: () => showGeneralDialog<void>(
                    context: context,
                    barrierDismissible: true,
                    barrierLabel: '会話を閉じる',
                    barrierColor: Colors.transparent,
                    pageBuilder: (dialogContext, _, _) => SafeArea(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Material(
                            color: const Color(0xFFFFF6DE),
                            elevation: 4,
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('とんこ',
                                      style: Theme.of(dialogContext)
                                          .textTheme.titleMedium),
                                  const SizedBox(height: 8),
                                  const Text('まあぁ、なつかしいわぁ。'
                                      '子供のころは、この船着き場でよく遊んだものよぉ。'
                                      '今日はのんびりおさんぽしましょうねぇ。'),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: () => Navigator.pop(dialogContext),
                                      child: const Text('またね'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: Image.asset(
                    TownResident.c041_pig_middle.idleAsset,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 600,
              top: 1310,
              width: 341,
              height: 340,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) {
                    final t = _clock.value * 2 * math.pi;
                    final x = 2 * math.sin(t);
                    final y = 6 * math.sin(2 * t) + 1.5 * math.sin(t);
                    final roll = 0.037 * math.sin(2 * t - 1);
                    // Keep the pier end fixed as the bow lifts and falls.
                    final rope = Matrix4.identity()
                      ..setEntry(0, 0, 1 + x / 96)
                      ..setEntry(1, 0, y / 96 - roll);
                    return Stack(
                      children: [
                        Positioned(
                          left: 90 + x,
                          top: 40 + y,
                          width: 216,
                          height: 160,
                          child: Transform.rotate(
                            angle: roll,
                            alignment: const Alignment(0, 0.375),
                            child: _image('boat'),
                          ),
                        ),
                        Positioned(
                          left: 90 + x,
                          top: 177 + y * 0.91,
                          width: 220,
                          height: 36,
                          child: Transform.rotate(
                            angle: roll * 0.42,
                            child: _image('wave'),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          top: 129,
                          width: 112,
                          height: 70,
                          child: Transform(
                            transform: rope,
                            child: _image('rope'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
