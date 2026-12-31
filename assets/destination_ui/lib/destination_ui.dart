import 'package:flutter/widgets.dart';

enum DestinationFrame {
  panel(Rect.fromLTRB(54, 54, 236, 231), 108, 108),
  title(Rect.fromLTRB(62, 52, 258, 54), 124, 104),
  row(Rect.fromLTRB(38, 38, 282, 64), 76, 76),
  action(Rect.fromLTRB(62, 62, 258, 108), 124, 124);

  const DestinationFrame(this.slice, this.fixedWidth, this.fixedHeight);
  final Rect slice;
  final double fixedWidth, fixedHeight;

  // Slice in source pixels, then scale the whole result uniformly.
  Widget build({required double width, required double height}) {
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      throw ArgumentError('Invalid frame size: $width x $height');
    }
    final factor = this == title ? 106.0 / height : 2.0;
    final w = width * factor;
    final h = this == title ? 106.0 : height * factor;
    if (w <= fixedWidth || h <= fixedHeight) {
      throw ArgumentError('$name too small: $width x $height');
    }
    return SizedBox(
      width: width, height: height,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Image.asset('assets/ui/destination/$name.png',
          scale: 1, width: w, height: h,
          centerSlice: slice, fit: BoxFit.fill),
      ),
    );
  }
}
