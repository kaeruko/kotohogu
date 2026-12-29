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

  @override
  Widget build(BuildContext context) {
    final (image, line) = _scenes[_index];
    final isLast = _index == _scenes.length - 1;
    return Scaffold(
      backgroundColor: const Color(0xFF2B2340),
      appBar: AppBar(
        title: const Text('紙芝居'),
        backgroundColor: const Color(0xFF2B2340),
        foregroundColor: Colors.white,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _advance,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    image,
                    key: ValueKey('room-unlock-image-$_index'),
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  line,
                  key: const ValueKey('room-unlock-dialogue'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF63351F),
                  ),
                ),
              ),
            ),
            Text(
              '${_index + 1} / ${_scenes.length}',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: ValueKey(
                    isLast ? 'room-unlock-finish' : 'room-unlock-advance',
                  ),
                  onPressed: _advance,
                  child: Text(isLast ? 'おしまい' : 'つぎへ'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
