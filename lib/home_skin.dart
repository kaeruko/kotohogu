import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'progress.dart';

const wood = Color(0xFF63351F);
const gold = Color(0xFFE6AF53);

Widget uiPart(String name, {double? width, double? height}) => Image.asset(
  'assets/kotohogu/$name.png',
  width: width,
  height: height,
  fit: BoxFit.contain,
  excludeFromSemantics: true,
);

BoxDecoration parchment({bool completed = false}) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: completed
        ? const [Color(0xFFFFF8E6), Color(0xFFF3E8CC)]
        : const [Color(0xFFFFFBEB), Color(0xFFFFEDC2)],
  ),
  borderRadius: BorderRadius.circular(24),
  border: Border.all(color: gold, width: 2),
  boxShadow: const [
    BoxShadow(color: Color(0xFF986137), offset: Offset(0, 3)),
    BoxShadow(color: Color(0x18744520), offset: Offset(0, 6), blurRadius: 10),
  ],
);

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/kotohogu/31_dialogue_box.png',
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            constraints.maxWidth * .17,
            57,
            constraints.maxWidth * .11,
            36,
          ),
          child: Semantics(
            label: 'ハルからのメッセージ',
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '今日の小さな行動が、\n誰かの未来につながる。',
                  style: TextStyle(
                    color: wood,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'あなたのペースで。\nできたことを、ひとつずつ。',
                  style: TextStyle(
                    color: Color(0xFF82583B),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Shrine-style HUD showing the live earned kotohogi amount.
class KotohogiBar extends StatelessWidget {
  const KotohogiBar({super.key, required this.points, this.compact = false});

  final bool compact;

  /// The underlying persistent points field is intentionally unchanged.
  final int points;

  @override
  Widget build(BuildContext context) => compact
      ? CompactCurrencyBar(
          label: 'ことほぎ',
          amount: '$points',
          iconAsset: 'assets/ui/currency/kotohogi_charm.png',
          artKey: const ValueKey('kotohogi-bar-art'),
          amountKey: const ValueKey('total-points'),
        )
      : LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      // A layout transition may briefly measure the HUD at zero width.
      // The parent supplies a fixed positive width in normal layouts; do
      // not crash the entire screen during a transient zero-size pass.
      if (!width.isFinite || width <= 0) {
        return const SizedBox.shrink();
      }
      // Preserve the new 982 x 314 transparent asset's aspect ratio.
      final height = width * 314 / 982;
      return Semantics(
        label: 'ことほぎ $points',
        liveRegion: true,
        child: ExcludeSemantics(
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'assets/kotohogi_hud/kotohogi_bar.png',
                    key: const ValueKey('kotohogi-bar-art'),
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                  ),
                ),
                // Keep the decoration intact; only the numeric balance is
                // printed on the dark inset.
                Positioned(
                  left: width * .435,
                  right: width * .105,
                  top: height * .28,
                  bottom: height * .27,
                  child: SizedBox(
                    key: const ValueKey('kotohogi-number-zone'),
                    child: FittedBox(
                      alignment: Alignment.center,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$points',
                        key: const ValueKey('total-points'),
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 41,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          color: Color(0xFFFFF0C9),
                          shadows: [
                            Shadow(
                              color: Color(0xFF4A1B12),
                              blurRadius: 1,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Shared frame for both pinned currency rows.
class CompactCurrencyBar extends StatelessWidget {
  const CompactCurrencyBar({
    super.key,
    required this.label,
    required this.amount,
    required this.iconAsset,
    required this.artKey,
    required this.amountKey,
    this.error,
  });

  final String label;
  final String amount;
  final String iconAsset;
  final Key artKey;
  final Key amountKey;
  final String? error;

  static double heightForWidth(double width) => math.min(38.0, width * .235);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (!width.isFinite || width <= 0) return const SizedBox.shrink();
      final height = heightForWidth(width);
      final row = Semantics(
        label: '$label ${error ?? amount}',
        liveRegion: true,
        child: ExcludeSemantics(
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/ui/currency/bar_compact.png',
                  key: artKey,
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: width * .075, vertical: height * .16,
                  ),
                  child: Row(
                    children: [
                      Image.asset(iconAsset, width: height * .68,
                        height: height * .68, fit: BoxFit.contain,
                        excludeFromSemantics: true),
                      SizedBox(width: width * .025),
                      Expanded(
                        flex: 5,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(label, maxLines: 1, softWrap: false,
                            style: const TextStyle(color: Color(0xFFFFEFCD),
                              fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      SizedBox(width: width * .025),
                      Expanded(
                        flex: 6,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(amount, key: amountKey,
                            maxLines: 1, softWrap: false,
                            style: TextStyle(color: const Color(0xFFFFF0C9),
                              fontSize: height * .62,
                              fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return error == null ? row : Tooltip(message: error!, child: row);
    },
  );
}

class ContributionPanel extends StatelessWidget {
  const ContributionPanel({super.key, required this.points});
  final int points;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: FractionallySizedBox(
        widthFactor: .88,
        child: KotohogiBar(points: points),
      ),
    ),
  );
}

class MissionCard extends StatelessWidget {
  const MissionCard({
    super.key,
    required this.mission,
    required this.done,
    required this.onComplete,
  });
  final Mission mission;
  final bool done;
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    final icon = switch (mission) {
      Mission.strength => Icons.accessibility_new_rounded,
      Mission.outside => Icons.directions_walk_rounded,
      Mission.conversation || Mission.weeklyConversation => Icons.forum_rounded,
      _ => Icons.favorite_rounded,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: parchment(completed: done),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFFDF8E),
                  border: Border.all(color: gold, width: 2),
                ),
                child: Icon(icon, color: wood, size: 26),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mission.title,
                  style: const TextStyle(
                    color: wood,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (done)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: uiPart('24_badge_clear', width: 42, height: 42),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            mission.description,
            style: const TextStyle(color: Color(0xFF82583B), fontSize: 13),
          ),
          const SizedBox(height: 15),
          // Text stays native Flutter text: it scales and announces the real state.
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFF8D4424), width: 2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: done
                    ? const [Color(0xFFEEE3C4), Color(0xFFDCCC9F)]
                    : const [
                        Color(0xFFFF8F46),
                        Color(0xFFE94B20),
                        Color(0xFFBA341C),
                      ],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0xFFAE6B32), offset: Offset(0, 3)),
              ],
            ),
            padding: const EdgeInsets.all(3),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: ValueKey('complete-${mission.name}'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  foregroundColor: const Color(0xFFFFF5DB),
                  disabledForegroundColor: wood,
                  minimumSize: const Size(0, 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  side: const BorderSide(color: Color(0xFFFFD36D), width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(21),
                  ),
                ),
                onPressed: done ? null : onComplete,
                child: Text(
                  done ? 'できた！  達成済み' : 'できた！',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: done ? 18 : 25,
                    fontWeight: FontWeight.w900,
                    shadows: done
                        ? null
                        : const [
                            Shadow(
                              color: Color(0xFF96351D),
                              offset: Offset(0, 2),
                            ),
                          ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
