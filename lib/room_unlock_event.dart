import 'package:flutter/material.dart';

/// マイルーム開放イベントの紙芝居（コトホグルのメインのストーリーとは別物）。
///
/// 昼にまちで見知らぬクマをみかけ、路地裏を通り夜のまちへ向かう3枚の絵を順に映す。
/// タップで次へ進み、最後の「おしまい」で閉じる。見終わったことは
/// 呼び出し側が保存する（途中で閉じた場合は未見のまま）。
class RoomUnlockEvent extends StatefulWidget {
  const RoomUnlockEvent({super.key});

  @override
  State<RoomUnlockEvent> createState() => _RoomUnlockEventState();
}

class _RoomUnlockEventState extends State<RoomUnlockEvent> {
  static const _scenes = [
    ('assets/events/room_unlock/01.webp', 'あれ……？ みしらぬクマさんがいる。'),
    ('assets/events/room_unlock/02.webp', 'なんだか こっちへおいでって いってるみたい。'),
    ('assets/events/room_unlock/03.webp', 'ここは……？'),
  ];

  int _index = 0;

  void _advance() {
    if (_index < _scenes.length - 1) {
      setState(() => _index++);
    } else {
      Navigator.of(context).pop(true);
    }
  }

  static const _ink = Color(0xFF63351F);
  static const _cream = Color(0xFFFFF5DF);
  static const _ui = 'assets/ui/story/';

  static const _dialogueStyle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: _ink,
  );

  double _dialogueHeight(BuildContext context, double width) {
    var height = 130.0;
    for (final (_, line) in _scenes) {
      final painter = TextPainter(
        text: TextSpan(
          text: line,
          style: DefaultTextStyle.of(context).style.merge(_dialogueStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: width - 24 - 64);
      final requiredHeight = painter.height.ceilToDouble() + 86;
      painter.dispose();
      if (requiredHeight > height) height = requiredHeight;
    }
    return height;
  }

  Widget _headerButton(String asset, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 64,
          height: 48,
          child: Image.asset('$_ui$asset', excludeFromSemantics: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (image, line) = _scenes[_index];
    final isLast = _index == _scenes.length - 1;
    return Scaffold(
      backgroundColor: _cream,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(child: _RoomEventBackdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(
                children: [
                  _headerButton('button_back.png', '戻る',
                      () => Navigator.of(context).pop(false)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset('${_ui}title_frame.png',
                              fit: BoxFit.fill, excludeFromSemantics: true),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 22),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('ある日のこと……',
                                    style: TextStyle(
                                      color: _ink,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    )),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _headerButton('button_skip.png', 'スキップ',
                      () => Navigator.of(context).pop(true)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _scenes.length; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= _index ? _ink : _cream,
                        border: Border.all(color: _ink),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text('${_index + 1}/${_scenes.length}',
                      style: const TextStyle(
                          color: _ink, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _advance,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      image,
                      key: ValueKey('room-unlock-image-$_index'),
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
            ),
            GestureDetector(
              onTap: _advance,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  width: double.infinity,
                  // The nine-slice has 110.8 logical pixels of fixed vertical
                  // borders (644 / 5 - (76 - 58)). Keep even one-line text
                  // above that minimum so painting cannot collapse the frame.
                  height: _dialogueHeight(context, constraints.maxWidth),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.fromLTRB(32, 48, 32, 38),
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage('${_ui}dialogue_frame.png'),
                      scale: 5,
                      centerSlice: Rect.fromLTRB(72, 58, 230, 76),
                      fit: BoxFit.fill,
                    ),
                  ),
                  child: Text(
                    line,
                    key: const ValueKey('room-unlock-dialogue'),
                    textAlign: TextAlign.center,
                    style: _dialogueStyle,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 116,
                    height: 52,
                    child: Semantics(
                      button: true,
                      enabled: _index > 0,
                      label: 'まえへ',
                      child: InkWell(
                        key: const ValueKey('room-unlock-back'),
                        onTap: _index == 0
                            ? null
                            : () => setState(() => _index--),
                        child: Opacity(
                          opacity: _index == 0 ? 0.4 : 1,
                          child: Image.asset('${_ui}button_prev.png',
                              excludeFromSemantics: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 116,
                    height: 52,
                    child: isLast
                        ? FilledButton(
                            key: const ValueKey('room-unlock-finish'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFA54C45),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _advance,
                            child: const Text('おしまい'),
                          )
                        : Semantics(
                            button: true,
                            label: 'つぎへ',
                            child: InkWell(
                              key: const ValueKey('room-unlock-advance'),
                              onTap: _advance,
                              child: Image.asset('${_ui}button_next.png',
                                  excludeFromSemantics: true),
                            ),
                          ),
                  ),
                ],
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
}

class _RoomEventBackdrop extends StatelessWidget {
  const _RoomEventBackdrop();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _RoomEventBands()),
            ),
            Positioned(
              left: -width * 0.13,
              top: height * 0.035,
              width: width * 0.48,
              child: Image.asset('assets/ui/story/cloud_gold.png',
                  excludeFromSemantics: true),
            ),
            Positioned(
              right: -width * 0.12,
              top: height * 0.13,
              width: width * 0.36,
              child: Image.asset('assets/ui/story/cloud_line_large.png',
                  excludeFromSemantics: true),
            ),
            Positioned(
              right: -width * 0.12,
              bottom: height * 0.15,
              width: width * 0.46,
              child: Image.asset('assets/ui/story/cloud_gold.png',
                  excludeFromSemantics: true),
            ),
            Positioned(
              left: -width * 0.12,
              bottom: height * 0.045,
              width: width * 0.55,
              child: Image.asset('assets/ui/story/cloud_gold.png',
                  excludeFromSemantics: true),
            ),
          ],
        );
      },
    );
  }
}

class _RoomEventBands extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pink = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.14)
      ..quadraticBezierTo(w * 0.45, h * 0.015, 0, h * 0.12)
      ..close()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * 0.48, h * 0.90, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(pink, Paint()..color = const Color(0xFFF2A3A5));
    canvas.save();
    canvas.clipPath(pink);
    final wave = Paint()
      ..color = const Color(0x33FFF4D9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    const step = 28.0;
    for (var y = 0.0; y < h + step; y += step / 2) {
      final offset = (y / (step / 2)).round().isEven ? 0.0 : step / 2;
      for (var x = -step + offset; x < w + step; x += step) {
        for (var radius = 5.0; radius <= 14; radius += 4.5) {
          canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: radius),
              3.14159265, 3.14159265, false, wave);
        }
      }
    }
    canvas.restore();
    canvas.drawPath(pink, Paint()
      ..color = const Color(0xFFD6AC69)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _RoomEventBands oldDelegate) => false;
}
