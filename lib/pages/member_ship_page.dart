import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../config/asset_config.dart';
import '../controllers/membership_controller.dart';
import '../util/device_util.dart';
import 'order/payment_bottom_sheet.dart';
import '../enum/PaymentMethod.dart';

class MembershipPage extends GetView<MembershipController> {
  @override
  final MembershipController controller = Get.put(MembershipController());

  MembershipPage({super.key});

  void _closeWithResult() {
    Get.back(result: controller.membershipStatusChanged);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        _closeWithResult();
      },
      child: Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
            onPressed: _closeWithResult,
          ),
          iconTheme: const IconThemeData(
            color: Color(0xFF333333),
          ),
          backgroundColor: const Color(0xFFDFF1FF),
          title: const Text(
            '成为会员',
            style: TextStyle(
              fontSize: 17,
              color: Color(0xFF333333),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFDFF1FF),
                Color(0xFFF7F1FF),
              ],
            ),
          ),
          child: Obx(() => controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF4C66FD),
                              Color(0xFF724AFB),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Row(
                            children: [
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Image.asset(AssetConfig.mySmallStar,
                                          width: 20, height: 20),
                                      const SizedBox(width: 5),
                                      const Text(
                                        '我的会员',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    MyDeviceUtil.isVipEnd(
                                            controller.expiredTime ?? '')
                                        ? '您还不是会员'
                                        : "${controller.expiredTime}到期",
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Obx(() => Text(
                                        MyDeviceUtil.isVipEnd(
                                                controller.expiredTime ?? '')
                                            ? ""
                                            : 'Lv ${controller.user?.level.level}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                        ),
                                      )),
                                ],
                              ),
                              const Spacer(),
                              Image.asset(
                                MyDeviceUtil.isVipEnd(
                                        controller.expiredTime ?? '')
                                    ? AssetConfig.myStar
                                    : AssetConfig.myLightStar,
                                width: 104,
                                height: 87,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Column(
                        children: [
                          _buildMembershipBenefit(controller.vipRightsTitleOne,
                              controller.vipRightsContentOne, 0),
                          const SizedBox(height: 10),
                          _buildMembershipBenefit(controller.vipRightsTitleTwo,
                              controller.vipRightsContentTwo, 1),
                          const SizedBox(height: 10),
                          _buildMembershipBenefit(
                              controller.vipRightsTitleThree,
                              controller.vipRightsContentThree,
                              2),
                          const SizedBox(height: 10),
                          _buildMembershipBenefit(controller.vipRightsTitleFour,
                              controller.vipRightsContentFour, 3),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildPriceOption(0, '月卡',
                              "${controller.spuList[0].price / 100}", '6.5折'),
                          const SizedBox(width: 16),
                          _buildPriceOption(1, '季卡',
                              "${controller.spuList[1].price / 100}", '6.3折'),
                          const SizedBox(width: 16),
                          _buildPriceOption(2, '年卡',
                              "${controller.spuList[2].price / 100}", '2.5折'),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            if (!controller.isPaying.value) {
                              // 弹出支付方式选择框
                              PaymentBottomSheet.show((method) {
                                if (method == PaymentMethod.wechat) {
                                  controller
                                      .setSelectedPayment(PaymentMethod.wechat);
                                } else {
                                  controller
                                      .setSelectedPayment(PaymentMethod.alipay);
                                }
                                controller.pay(); // 开始支付流程
                              });
                            }
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF4C66FD),
                                  Color(0xFF724AFB),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            width: 208,
                            height: 50,
                            child: const Center(
                              child: Text(
                                '购买会员',
                                style: TextStyle(
                                    fontSize: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
        ),
      ),
    );
  }

  Widget _buildMembershipBenefit(String title, String content, int index) {
    List<String> _img = [
      AssetConfig.memberOneIcon,
      AssetConfig.memberTwoIcon,
      AssetConfig.memberThreeIcon,
      AssetConfig.memberFourIcon,
    ];
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(
            _img[index],
            width: 65,
            height: 65,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF999999)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceOption(
      int index, String title, String price, String originalPrice) {
    return Expanded(
      child: Obx(
        () => GestureDetector(
          onTap: () => controller.setSelectedIndex(index),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: controller.selectedIndex == index
                    ? [
                        const Color(0xFF4C66FD),
                        const Color(0xFF724AFB),
                      ]
                    : [
                        Colors.white,
                        Colors.white,
                      ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: controller.selectedIndex == index
                  ? null
                  : Border.all(color: Colors.grey[300]!),
            ),
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: controller.selectedIndex == index
                        ? Colors.white
                        : const Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  price,
                  style: TextStyle(
                    fontSize: 18,
                    color: controller.selectedIndex == index
                        ? Colors.white
                        : Colors.black,
                  ),
                ),
                Text(
                  originalPrice,
                  style: TextStyle(
                    fontSize: 12,
                    color: controller.selectedIndex == index
                        ? Colors.white.withOpacity(0.7)
                        : Colors.grey,
                    // decoration: TextDecoration.lineThrough,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
