import 'package:flutter/material.dart';

import '../../../core/theme/piece_palette.dart';
import '../../../core/theme/visual_style.dart';
import 'block_painter.dart';

/// Blocks side by side in one material: as many squares as fit the width.
class SkinPreviewPainter extends CustomPainter {
  const SkinPreviewPainter(this.style);

  final BlockStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = size.height;
    final double step = side + 2;
    for (int i = 0; i * step + side <= size.width; i++) {
      BlockPainter.paint(
        canvas,
        Rect.fromLTWH(i * step, 0, side, side),
        PiecePalette.all[i * 2 % PiecePalette.all.length],
        style: style,
      );
    }
  }

  @override
  bool shouldRepaint(SkinPreviewPainter oldDelegate) =>
      oldDelegate.style != style;
}
