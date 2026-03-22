import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import '../../enum/PaymentMethod.dart';

class PaymentBottomSheet {
  static void show(Function(PaymentMethod) onSelected) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Image.asset(AssetConfig.wxpay, width: 32, height: 32),
              title: const Text('微信支付'),
              onTap: () {
                onSelected(PaymentMethod.wechat);
                Get.back();
              },
            ),
            ListTile(
              leading: Image.asset(AssetConfig.alipay, width: 32, height: 32),
              title: const Text('支付宝支付'),
              onTap: () {
                onSelected(PaymentMethod.alipay);
                Get.back();
              },
            ),
          ],
        ),
      ),
    );
  }
}
