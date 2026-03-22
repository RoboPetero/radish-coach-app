import 'package:flutter/material.dart';

class DashedHorizontalLine extends StatelessWidget {
  final double length; // 线段长度，对应 Android 的 width
  final double thickness; // 线宽，对应 Android 的 height
  final Color color;
  final double dashWidth; // 虚线段长度
  final double dashSpace; // 虚线间隔

  const DashedHorizontalLine({
    super.key,
    required this.length,
    this.thickness = 1.0,
    this.color = const Color(0xff6f4dfc),
    this.dashWidth = 4.0,
    this.dashSpace = 4.0,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(length, thickness),
      painter: DashedHorizontalLinePainter(
        color: color,
        dashWidth: dashWidth,
        dashSpace: dashSpace,
      ),
    );
  }
}

class DashedHorizontalLinePainter extends CustomPainter {
  final Color color;
  final double dashWidth;
  final double dashSpace;

  DashedHorizontalLinePainter({
    required this.color,
    required this.dashWidth,
    required this.dashSpace,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX + dashWidth, size.height / 2),
        Offset(startX + dashWidth + dashSpace, size.height / 2),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
