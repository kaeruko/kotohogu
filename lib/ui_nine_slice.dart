import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A frame whose painted height determines the uniform scale of its end caps.
/// Extra horizontal space is assigned only to the quiet center of the art.
///
/// [sourceCenter] is measured in the pixels of the original PNG. Flutter
/// expects the center slice in logical image coordinates, so use the same
/// uniform scale for both the image provider and the rectangle.
class UiNineSlice extends StatelessWidget {
  const UiNineSlice({
    super.key,
    required this.assetPath,
    required this.sourceSize,
    required this.sourceCenter,
    required this.height,
    required this.minimumCenterWidth,
    required this.child,
  });

  final String assetPath;
  final Size sourceSize;
  final Rect sourceCenter;
  final double height;
  final double minimumCenterWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (!constraints.hasBoundedWidth) {
        throw FlutterError('UiNineSlice requires a finite width: $assetPath');
      }
      final width = constraints.maxWidth;
      final heightLimit = math.min(height, constraints.maxHeight);
      if (width == 0 || heightLimit == 0) {
        return const SizedBox.shrink();
      }

      // On a narrow phone, reduce the entire frame uniformly enough to
      // reserve room for its label. Never squeeze the caps horizontally.
      final centerWidth = math.min(minimumCenterWidth, width / 2);
      final capsWidth = sourceSize.width - sourceCenter.width;
      final ratio = math.min(
        heightLimit / sourceSize.height,
        (width - centerWidth) / capsWidth,
      );
      return Align(
        alignment: Alignment.center,
        child: SizedBox(
          width: width,
          height: sourceSize.height * ratio,
          child: DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: ExactAssetImage(assetPath, scale: 1 / ratio),
                centerSlice: Rect.fromLTRB(
                  sourceCenter.left * ratio,
                  sourceCenter.top * ratio,
                  sourceCenter.right * ratio,
                  sourceCenter.bottom * ratio,
                ),
                fit: BoxFit.fill,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: sourceCenter.left * ratio,
                right: (sourceSize.width - sourceCenter.right) * ratio,
              ),
              child: Center(child: child),
            ),
          ),
        ),
      );
    },
  );
}
