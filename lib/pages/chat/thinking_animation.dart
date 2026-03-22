import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class ThinkingDotsAnimation extends StatefulWidget {
  final Color dotColor;
  final double dotSize;
  final double spacing;
  final String? lottieAsset;
  final double lottieSize;

  const ThinkingDotsAnimation({
    super.key,
    this.dotColor = Colors.grey,
    this.dotSize = 10.0,
    this.spacing = 8.0,
    this.lottieAsset,
    this.lottieSize = 40.0,
  });

  @override
  State<ThinkingDotsAnimation> createState() => _ThinkingDotsAnimationState();
}

class _ThinkingDotsAnimationState extends State<ThinkingDotsAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();

    _animations = List.generate(3, (index) {
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _controller,
          curve:
              Interval(index * 0.2, (index + 1) * 0.2, curve: Curves.easeInOut),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if ((widget.lottieAsset ?? '').isNotEmpty) {
      return SizedBox(
        width: widget.lottieSize,
        height: widget.lottieSize,
        child: Lottie.asset(
          widget.lottieAsset!,
          repeat: true,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _buildDots(),
        ),
      );
    }

    return _buildDots();
  }

  Widget _buildDots() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.spacing / 2),
          child: FadeTransition(
            opacity: _animations[index],
            child: Container(
              width: widget.dotSize,
              height: widget.dotSize,
              decoration: BoxDecoration(
                color: widget.dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      }),
    );
  }
}
