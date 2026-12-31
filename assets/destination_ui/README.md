# 行き先メニュー
assets と lib の中身をFlutterプロジェクトの対応する場所へコピーし、pubspec.yaml の flutter > assets に次のディレクトリを追加します。

    - assets/ui/destination/

lib 直下のファイルからの使用例

```dart
import 'destination_ui.dart';

Stack(
  clipBehavior: Clip.none,
  children: [
    DestinationFrame.panel.build(width: 320, height: 480),
    Positioned(left: 4, top: 4, child: Image.asset('assets/ui/destination/upper_left.png', width: 52)),
    Positioned(right: 4, bottom: 4, child: Image.asset('assets/ui/destination/lower_right.png', width: 56)),
  ],
)
```

看板は高さに合わせて全体を等倍比で縮尺調整し、横のみ伸縮します。幅は高さの1.17倍より大きくしてください。ほかの枠は原寸の半分を標準にしています。指定サイズを親が許容するようにしてください。

|素材|原寸px|個別PNGのcenterSlice (left, top, right, bottom)|表示例 (論理px)|
|---|---|---|---|
|panel|290×285|54,54,236,231|320×480|
|title|320×106|62,52,258,54|220×53|
|row|320×102|38,38,282,64|288×64|
|action|320×170|62,62,258,108|112×68|

シートは384px角、左上から行ごとに panel, title, row / action, close, sakura / upper_left, lower_right, petal。シートから切った余白付き画像に上記座標は使えません。装飾と閉じるボタンは縦横比を維持してください。
