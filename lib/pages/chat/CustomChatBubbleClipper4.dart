import 'package:flutter/material.dart';
import 'package:flutter_chat_bubble/bubble_type.dart';

/// Custom Clipper that creates a chat bubble shape with the nip (arrow) 
/// positioned at the top rather than the bottom.
class CustomChatBubbleClipper4 extends CustomClipper<Path> {
  final BubbleType? type;
  final double radius;
  final double nipSize;
  final double offset;

  CustomChatBubbleClipper4({
    this.type,
    this.radius = 5,
    this.offset = 10,
    this.nipSize = 7,
  });

  @override
  Path getClip(Size size) {
    var path = Path();

    if (type == BubbleType.sendBubble) {
      // Main bubble shape
      path.addRRect(RRect.fromLTRBR(
          0, nipSize, size.width - nipSize, size.height, Radius.circular(radius)));

      // Nip (arrow) path
      var path2 = Path();
      path2.moveTo(0, nipSize * 2);
      path2.lineTo(nipSize, nipSize);
      path2.lineTo(0, 0);
      path2.close();

      // Add nip to the main bubble path, position it at the top right
      path.addPath(path2, Offset(size.width - nipSize, offset));
    } else {
      // Main bubble shape
      path.addRRect(RRect.fromLTRBR(
          nipSize, nipSize, size.width, size.height, Radius.circular(radius)));

      // Nip (arrow) path
      var path2 = Path();
      path2.moveTo(0, nipSize * 2);
      path2.lineTo(-nipSize, nipSize);
      path2.lineTo(0, 0);
      path2.close();

      // Add nip to the main bubble path, position it at the top left
      path.addPath(path2, Offset(nipSize, offset));
    }

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}