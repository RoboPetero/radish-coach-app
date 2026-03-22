import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_controller.dart';
import 'package:radish_coach_app/features/workout_plan/presentation/workout_plan_page.dart';
import 'package:radish_coach_app/pages/login/login_page.dart';
import 'package:radish_coach_app/pages/member_ship_page.dart';
import 'package:radish_coach_app/pages/setting_page.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:radish_coach_app/widgets/fullDialog.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import '../api/radish_api.dart';
import '../config/asset_config.dart';
import '../controllers/my_controller.dart';
import '../model/req/feedback_req.dart';
import '../services/cache_service.dart';
import '../widgets/ReadonlyWebview.dart';
import 'order_page.dart';

class MyPage extends GetView<MyController> {
  const MyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final MyController controller = Get.find<MyController>();
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '我的',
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
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFDFF1FF),
              Color(0xFFF7F1FF),
            ],
          ),
        ),
        child: Obx(() {
          if (controller.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Error: ${controller.error}'),
                  ElevatedButton(
                    onPressed: controller.fetchUser,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final user = controller.user;
          if (user == null) {
            return const Center(child: Text('No user data available'));
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: <Widget>[
                Column(
                  children: [
                    controller.user!.avatar.isNotEmpty
                        ? CachedNetworkImage(
                            width: 106,
                            height: 106,
                            imageUrl: controller.user!.avatar,
                            imageBuilder: (context, imageProvider) =>
                                CircleAvatar(
                              radius: 50,
                              backgroundImage: imageProvider,
                              backgroundColor: Colors.white,
                            ),
                          )
                        : const CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.white,
                            child: Icon(
                              Icons.person,
                              size: 50,
                            )),
                    const SizedBox(height: 10),
                    Text(
                      user.nickname,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                GestureDetector(
                    onTap: () {
                      Get.to(MembershipPage());
                    },
                    child: Container(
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
                                GestureDetector(
                                  onTap: () {
                                    Get.to(MembershipPage());
                                  },
                                  child: Row(
                                    children: [
                                      Image.asset(
                                        AssetConfig.mySmallStar,
                                        width: 20,
                                        height: 20,
                                      ),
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
                                Text(
                                  MyDeviceUtil.isVipEnd(
                                          controller.expiredTime ?? '')
                                      ? ""
                                      : 'Lv ${controller.user?.level.level}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Image.asset(
                              MyDeviceUtil.isVipEnd(
                                      controller.expiredTime ?? "")
                                  ? AssetConfig.myStar
                                  : AssetConfig.myLightStar,
                              width: 104,
                              height: 87,
                            ),
                          ],
                        ),
                      ),
                    )),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => Get.to(() => OrderPage()),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '会员订单',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF333333),
                                ),
                              ),
                              Text(
                                '查看全部 >',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF999999),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                children: [
                                  Image.asset(AssetConfig.myUnpaid,
                                      width: 40, height: 40),
                                  const SizedBox(height: 8),
                                  const Text(
                                    '未支付',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF333333),
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                children: [
                                  Image.asset(AssetConfig.myPaid,
                                      width: 40, height: 40),
                                  const SizedBox(height: 8),
                                  const Text(
                                    '已支付',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF333333),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildWorkoutPlanCard(),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            Get.to(() => SettingsFormPage());
                          },
                          behavior: HitTestBehavior.translucent,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(AssetConfig.mySetting,
                                    width: 25, height: 25),
                                const SizedBox(height: 8),
                                const Text(
                                  '设置',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            _showFeedbackDialog(controller);
                          },
                          behavior: HitTestBehavior.translucent,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.feedback_outlined,
                                  color: Colors.blue,
                                  size: 25,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '举报反馈',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            _showCustomerServiceDialog();
                          },
                          behavior: HitTestBehavior.translucent,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.headset_mic_outlined,
                                  color: Colors.green,
                                  size: 25,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '联系客服',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // --- 退出登录按钮 ---
                InkWell(
                  onTap: () async {
                    print("click");
                    Get.dialog(ConfirmationDialog(
                      content: '确定退出登录吗？',
                      title: "提示",
                      isOneButton: false,
                      confirmText: "退出",
                      cancelText: "取消",
                      onConfirm: () async {
                        final myController = Get.find<MyController>();
                        myController.clearUserData();
                        Get.find<CacheService>().clearAll();

                        SharedPreferences prefs =
                            await SharedPreferences.getInstance();
                        prefs.setString('accessToken', "").then((x) {
                          prefs.setString('refreshToken', "").then((x) {
                            prefs.setInt("loginType", -1);
                            prefs.setString("wxOpenId", "");
                            Get.offAll(() => LoginPage());
                          });
                        });
                      },
                    ));
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF4C66FD),
                          Color(0xFF724AFB),
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    width: 208,
                    height: 50,
                    child: const Center(
                      child: Text(
                        '退出登录',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildWorkoutPlanCard() {
    final WorkoutPlanController planController =
        Get.put(WorkoutPlanController());
    return Obx(() {
      final plan = planController.plan.value;
      final bool hasPlan = plan != null;
      final int total = hasPlan ? plan.totalExercises : 0;
      final int done = hasPlan ? plan.completedExercises : 0;
      final double progress = total > 0 ? done / total : 0;

      return GestureDetector(
        onTap: () => Get.to(() => const WorkoutPlanPage()),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.fitness_center,
                      color: Color(0xFF4C66FD), size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    '运动计划',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF333333),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    hasPlan ? '查看详情 >' : '暂无计划 >',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF999999),
                    ),
                  ),
                ],
              ),
              if (hasPlan) ...[
                const SizedBox(height: 10),
                Text(
                  plan.title,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF666666),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: const Color(0xFFEEEEEE),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF4C66FD)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$done/$total',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF999999),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  void _showFeedbackDialog(MyController controller) {
    final user = controller.user;
    if (user == null) return;

    final phoneController = TextEditingController(text: user.mobile ?? '');
    final contentController = TextEditingController();

    Get.defaultDialog(
      title: "添加举报反馈",
      content: SizedBox(
        width: 300,
        child: Column(
          children: [
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(
                labelText: "联系电话",
                hintText: "请输入联系电话",
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: contentController,
              decoration: const InputDecoration(
                labelText: "反馈内容",
                hintText: "请输入反馈内容",
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
      confirm: ElevatedButton(
        onPressed: () async {
          if (contentController.text.isEmpty) {
            Get.snackbar("提示", "请输入反馈内容");
            return;
          }

          try {
            final feedback = FeedbackReq(
              userId: user.id.toString(),
              phone: phoneController.text,
              content: contentController.text,
              status: 1,
            );

            final response = await RadishApi.submitFeedback(feedback);
            if (response.code == 0) {
              Get.back();
              Get.snackbar("成功", "反馈提交成功");
            } else {
              Get.snackbar("错误", response.msg ?? "提交失败");
            }
          } catch (e) {
            Get.snackbar("错误", "提交失败: $e");
          }
        },
        child: const Text("提交"),
      ),
      cancel: ElevatedButton(
        onPressed: () {
          Get.back();
        },
        child: const Text("取消"),
      ),
    );
  }

  void _showCustomerServiceDialog() async {
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    try {
      final cache = Get.find<CacheService>();
      final customerServiceContent = await cache.getOrFetch(
        'notice_customer_service',
        fetcher: () => RadishApi.getNotice(8),
        ttl: CacheService.noticeTTL,
      );

      Get.back(); // dismiss loading
      if (!Get.context!.mounted) return;

      Get.dialog(
        Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                decoration: const BoxDecoration(
                  color: Color(0xFFDFF1FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                ),
                child: Text(
                  customerServiceContent.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Container(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      _formatHtmlContent(customerServiceContent.content),
                      style: const TextStyle(
                        fontSize: 14.0,
                        height: 1.5,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                child: ElevatedButton(
                  onPressed: () {
                    Get.back();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: "#5560FD".toColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    '关闭',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      Get.back(); // dismiss loading
      debugPrint('获取客服信息失败: $e');
      if (!Get.context!.mounted) return;

      Get.dialog(
        Dialog(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '提示',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                const Text('获取客服信息失败，请稍后再试'),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    Get.back();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: "#5560FD".toColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text(
                    '确定',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  String _formatHtmlContent(String htmlString) {
    // 移除HTML标签并格式化内容
    String content = htmlString;

    // 移除script和style标签及其内容
    content = content.replaceAll(
        RegExp(r'<script[^>]*>.*?</script>', dotAll: true), '');
    content = content.replaceAll(
        RegExp(r'<style[^>]*>.*?</style>', dotAll: true), '');

    // 解析标题标签
    content = content.replaceAllMapped(
        RegExp(r'<h[1-6][^>]*>(.*?)</h[1-6]>', dotAll: true), (Match match) {
      return '\n\n${match.group(1)}\n\n';
    });

    // 解析段落标签
    content = content.replaceAllMapped(
        RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true), (Match match) {
      return '\n${match.group(1)}\n';
    });

    // 解析换行标签
    content =
        content.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    content = content.replaceAll(RegExp(r'</div>', caseSensitive: false), '\n');

    // 移除剩余的HTML标签
    content = content.replaceAll(
        RegExp(r'<[^>]*>', multiLine: true, caseSensitive: false), '');

    // 处理HTML实体
    content = content
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");

    // 清理多余的空白行
    content = content.replaceAll(RegExp(r'\n\s*\n\s*\n'), '\n\n');
    content = content.trim();

    return content;
  }
}
