import 'dart:typed_data';
import 'package:flutter/material.dart';

class PlayImageFrameWidget extends StatefulWidget {
  final Uint8List? imageData;

  const PlayImageFrameWidget({super.key, this.imageData});

  @override
  State<PlayImageFrameWidget> createState() => _PlayImageFrameWidgetState();
}

class _PlayImageFrameWidgetState extends State<PlayImageFrameWidget> {
  late Uint8List _imageData;

  @override
  void initState() {
    super.initState();
    _imageData = widget.imageData ?? Uint8List(0);
  }

  @override
  void didUpdateWidget(covariant PlayImageFrameWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.imageData != oldWidget.imageData) {
      _imageData = widget.imageData ?? Uint8List(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return
      ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: Container(
          width: 200,
          height: 240,
          child: Image.memory(
            _imageData,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          )
        ),
      );
  }
}
