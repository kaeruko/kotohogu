import 'package:flutter/material.dart';

/// マイルーム開放イベントの紙芝居（コトホグルのメインのストーリーとは別物）。
///
/// 昼にまちで白いクマをみかけ、夜のまちで追いかける2枚の絵を順に映す。
/// タップで次へ進み、最後の「おしまい」で閉じる。見終わったことは
/// 呼び出し側が保存する（途中で閉じた場合は未見のまま）。
class RoomUnlockEvent extends StatefulWidget {
  const RoomUnlockEvent({super.key});

  @override
  State<RoomUnlockEvent> createState() => _RoomUnlockEventState();
}

class _RoomUnlockEventState extends State<RoomUnlockEvent> {
  static const _scenes = [
    ('assets/events/room_unlock/01.webp', 'あれ…？ はじめて見るクマさん。'),
    ('assets/events/room_unlock/02.webp', 'なんだか こっちへおいでって いってるみたい。'),
    ('assets/events/room_unlock/02.webp', 'ここは……？'),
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

  @override
  Widget build(BuildContext context) {
    final (image, line) = _scenes[_index];
    final isLast = _index == _scenes.length - 1;
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF5C0B5),
                image: DecorationImage(
                  image: AssetImage('${_ui}pattern_pink.png'),
                  fit: BoxFit.cover,
                  opacity: 0.45,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: '戻る',
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: Image.asset(
                        '${_ui}button_back.png',
                        width: 76,
                        height: 48,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset('${_ui}title_frame.png',
                              fit: BoxFit.fill, excludeFromSemantics: true),
                          const Center(
                            child: Text('ちいさなおはなし',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                )),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 76),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _scenes.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Opacity(
                        opacity: i <= _index ? 1 : 0.3,
                        child: Image.asset('${_ui}sakura_small.png',
                            width: 16, height: 16, excludeFromSemantics: true),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text('${_index + 1} / ${_scenes.length}',
                      style: const TextStyle(color: _ink)),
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
                  padding: const EdgeInsets.symmetric(
                      horizontal: 28, vertical: 38),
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
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Image.asset('${_ui}paw_print.png',
                      width: 28, height: 28, excludeFromSemantics: true),
                  Text('画面タップで次へ',
                      style: const TextStyle(color: _ink, fontSize: 12)),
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
    );
  }
}
