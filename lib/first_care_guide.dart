import 'package:flutter/material.dart';

import 'home_skin.dart';
import 'progress.dart';

/// A real, optional first record. This widget never awards points itself.
class FirstCareGuide extends StatefulWidget {
  const FirstCareGuide({
    super.key,
    required this.progress,
    required this.saving,
    required this.onSkip,
    required this.onComplete,
    this.onTransfer,
  });

  final Progress progress;
  final bool saving;
  final VoidCallback onSkip;
  final ValueChanged<Mission> onComplete;
  final VoidCallback? onTransfer;

  @override
  State<FirstCareGuide> createState() => _FirstCareGuideState();
}

class _FirstCareGuideState extends State<FirstCareGuide> {
  bool _choosing = false;

  @override
  Widget build(BuildContext context) {
    final remaining = Mission.forPeriod(MissionPeriod.daily)
        .where((mission) => !widget.progress.completed.contains(mission))
        .toList();
    return Stack(
      key: const ValueKey('first-care-guide'),
      children: [
        const Positioned.fill(
          child: ModalBarrier(color: Color(0x990B251D), dismissible: false),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  decoration: parchment(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Image.asset(
                            'assets/characters/013_kotohogisu/idle_front_01.webp',
                            width: 76,
                            height: 76,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _choosing ? '今日できたこと' : 'ぼくはコトホギス！',
                              style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w900,
                                color: wood,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _choosing
                            ? '実際にできたことを一つ選んでね。'
                            : '今日、健康のために何かできたかな？\nできたことを教えてくれたら、みんなでお祝いするよ。',
                        style: const TextStyle(
                          fontSize: 18, height: 1.45, color: wood,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!_choosing)
                        FilledButton(
                          key: const ValueKey('first-care-start'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 60),
                          ),
                          onPressed: widget.saving ? null :
                              () => setState(() => _choosing = true),
                          child: const Text('今日できたことを記録する',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18)),
                        )
                      else if (remaining.isEmpty)
                        const Text('今日の記録はすべてできているよ！',
                          style: TextStyle(fontSize: 18, color: wood))
                      else
                        for (final mission in remaining) ...[
                          OutlinedButton(
                            key: ValueKey('first-care-${mission.name}'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: wood,
                              backgroundColor: const Color(0xFFFFF9EC),
                              minimumSize: const Size(0, 56),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            ),
                            onPressed: widget.saving ? null :
                                () => widget.onComplete(mission),
                            child: Text(mission.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18)),
                          ),
                          const SizedBox(height: 8),
                        ],
                      if (!_choosing && widget.onTransfer != null)
                        TextButton(
                          key: const ValueKey('first-care-transfer'),
                          onPressed: widget.saving ? null : widget.onTransfer,
                          child: const Text('以前のまちを引き継ぐ'),
                        ),
                      TextButton(
                        key: const ValueKey('first-care-later'),
                        onPressed: widget.saving ? null : widget.onSkip,
                        child: Text(
                          widget.saving ? '保存中…' : 'あとでやる',
                          style: const TextStyle(fontSize: 16, color: wood),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
