import 'package:flutter/material.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

class MovementSelectByStep extends StatelessWidget {
  final int index;
  final int length;
  final Widget child;
  final String image;
  final String title;
  /// 可选参数：宽度
  final double? width;

  /// 可选参数：高度
  final double? height;

  /// 可选参数：外边距
  final EdgeInsetsGeometry? margin;
  final int level;

  const MovementSelectByStep({
    super.key,
    required this.index,
    required this.length,
    required this.child,
    required this.image,
    required this.title,
    this.width,
    this.height,
    this.margin,
    required this.level,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin ?? EdgeInsets.zero,
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          // 图片容器
          ScreenRoundCut(
            radius: 16,
            color: Colors.white,
            image: DecorationImage(
              image: image.isNotEmpty
                  ? AssetImage(image)
                  : const AssetImage(AssetConfig.armStepOne),
              fit: BoxFit.fill,
            ),
            child: child,
          ),

          // 左侧文本（垂直居中，距离左侧30）
          Positioned(
            left: 30.0,
            top: 0,
            bottom: 0,
            child: Center(
              child: Text(
                title, // 替换为你需要显示的内容
                style: TextStyle(
                  color: "#FF333333".toColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

