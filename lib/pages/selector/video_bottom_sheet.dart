import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../../config/asset_config.dart';

class VideoBottomSheet {
  static void show(context, Function(int) onSelected) {
    Get.bottomSheet(
      Container(
        height: 150, // 固定高度 150dp
        width: double.infinity, // 宽度占满
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: Color(0xFFF9F9F9), // 背景色 #F9F9F9
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)), // 上圆角 18dp
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildActionButton(context, AssetConfig.takePhotoIcon, '拍摄', () {
              onSelected(1); // 示例：点击返回动作类型 1
              Get.back();
            }),
            _buildActionButton(context, AssetConfig.albumIcon, '相册', () {
              onSelected(2); // 示例：点击返回动作类型 2
              Get.back();
            }),
          ],
        ),
      ),
    );
  }

  static Widget _buildActionButton(
      BuildContext context, String assetPath, String label, VoidCallback onTap) {
    return Expanded(
      flex: 1,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.2),
                spreadRadius: 1,
                blurRadius: 4,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center, // 可选：调整为 start 或 center
            children: [
              Image.asset(assetPath, width: 70, height: 70), // 图标小一点更合适
              const SizedBox(width: 12), // 图片与文字之间的间距
              Text(label, style: const TextStyle(fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
