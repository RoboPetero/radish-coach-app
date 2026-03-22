import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:radish_coach_app/pay/PaymentService.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../controllers/order_controller.dart';
import '../model/resp/order_list_resp.dart';
import 'order/payment_bottom_sheet.dart';

double width = 0;
class OrderPage extends GetView<OrderController> {
  const OrderPage({super.key});

  // 自定义 Tab 组件
  Widget _buildTab(String title, int count) {
    return Tab(
      height: 35,
      child: Center(
        child: Text(
          '$title（$count）',
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF333333)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final OrderController controller = Get.put(OrderController());
    width = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '会员订单',
          style: TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Container(
        padding: const EdgeInsets.symmetric(horizontal:15),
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
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(85),
                color: Colors.white,
              ),
              child: Obx(() {
                final unpaidCount = controller.unpaid_orderList.length;
                final paidCount = controller.paid_orderList.length;

                return TabBar(
                  padding: const EdgeInsets.only(left: 3, right: 2),
                  labelPadding: const EdgeInsets.only(right:2),
                  indicatorColor: Colors.white,
                  controller: controller.tabController,
                  tabs: [
                    _buildTab('未支付', unpaidCount),
                    _buildTab('已支付', paidCount),
                  ],
                  indicatorWeight: 0,
                  dividerHeight: 0,
                  indicator: _CustomTabIndicator(),
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.grey,
                  onTap: (_) => controller.update(),
                );
              }),
            ),
            Expanded(
              child: Obx(() {
                if (controller.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                print("_buildOrderList ${controller.error}");
                if (controller.error != null) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Error: ${controller.error}'),
                        ElevatedButton(
                          onPressed: () => controller.fetchOrders(-1),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }
                return TabBarView(
                    controller: controller.tabController,
                    children: [
                      _buildOrderList(controller.unpaid_orderList, controller.unpaidMore),
                      _buildOrderList(controller.paid_orderList, controller.paidMore),
                    ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderList(RxList<Order> orderList, bool hasMore) {
    print("_buildOrderList ${orderList.length}");
    return GetBuilder<OrderController>(
      builder: (controller) =>
          ListView.separated(
            padding: const EdgeInsets.only(left: 0, top: 16, right: 0, bottom: 16),
            itemCount: orderList.length + 1,
            separatorBuilder: (context, index) {
              if (index == orderList.length - 1) {
                // 最后一个订单与“加载更多”之间的间距设为 6
                return const SizedBox();
              }
              return const SizedBox(height: 12); // 其他间距保持不变
            },
            itemBuilder: (context, index) {
              if (index == orderList.length) {
                if (controller.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                return TextButton(
                  onPressed: hasMore ? controller.loadMore : null,
                  child: hasMore ? const Text('加载更多', style: TextStyle(color: Color(0xFF999999)),)
                      : const Text('到底了~', style: TextStyle(color: Color(0xFF999999)),),
                );
              }
              return OrderItemCard(controller: controller, order: orderList[index]);
            },
          ),
    );
  }
}

class OrderItemCard extends StatelessWidget {
  final Order order;
  final OrderController controller;

  const OrderItemCard({super.key, required this.controller, required this.order});

  // 在 OrderItemCard 内部定义方法（写在 build 外）
  String _formatTime(int timestamp) {
    final DateTime date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(date);
  }

  bool isOrderOlderThan30Minutes(int createTime) {
    // 将时间戳转换为 DateTime 对象
    final createDateTime = DateTime.fromMillisecondsSinceEpoch(createTime);

    // 获取当前时间
    final currentTime = DateTime.now();

    // 计算创建时间和当前时间的时间差
    final difference = currentTime.difference(createDateTime);

    // 判断是否超过30分钟
    return difference.inMinutes < 30;
  }

  @override
  Widget build(BuildContext context) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final mediaWidth = MediaQuery
        .of(context)
        .size
        .width;

    return Card(
      color: Colors.white,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 第一行：订单编号 + 状态
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: mediaWidth * 0.6,
                  child: Text(
                    '订单编号：${order.no}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF999999),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  order.status == 10 ? '已支付' : order.status == 0 ? '未支付' : '已关闭',
                  style: const TextStyle(
                    color: Color(0xFF6F4DFC),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            // 第二行：商品详情行
            if (firstItem != null)
              LayoutBuilder(
                builder: (context, constraints) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 图片区域（占 1/4）
                      SizedBox(
                        width: mediaWidth * 0.2,
                        height: mediaWidth * 0.2,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            firstItem.picUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(
                                  color: Colors.grey[200],
                                  child: const Icon(Icons.error),
                                ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 16),

                      //   商品说明（占 1/2）
                      SizedBox(
                        width: mediaWidth * 0.35,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              firstItem.spuName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, color: Color(0xFF333333)),
                            ),
                            Text(
                              order.no,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF999999)),
                            ),
                            Text(
                              _formatTime(order.createTime),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF999999)),
                            ),
                            Text(
                              '¥${double.parse((order.payPrice / 100).toStringAsFixed(2))}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFFFF3E3E)),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 16),

                      //   按钮区域（占 1/4）
                      Padding(
                        padding: const EdgeInsets.only(left: 4, top: 60),
                        // width: mediaWidth * 0.12,
                        child: Align(
                            child: order.status == 0 ? isOrderOlderThan30Minutes(order.createTime) ? InkWell(
                              onTap: () {
                                PaymentService payService = PaymentService();
                                PaymentBottomSheet.show((method) {
                                  payService.initiatePayment(
                                      method: method,
                                      id: order.id,
                                      payOrderId: order.payOrderId,
                                      tradeNo: order.no,
                                      payPrice: firstItem.payPrice,
                                      productName: firstItem.spuName,
                                      description: firstItem.spuName,
                                      onPaymentSuccess: () {
                                        print("回调啦");
                                        controller.fetchOrders(-1); // 刷新订单列表
                                      });
                                });
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding:
                                const EdgeInsets.only(left: 6, top: 4, right: 6, bottom: 4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF9C8BFC),
                                      Color(0xFF806EF9)
                                    ],
                                  ),
                                ),
                                child: const Text(
                                  '去支付',
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ) : Padding(
                                padding: const EdgeInsets.only(left: 10, top: 4),
                                child: Text(
                                  '已关闭',
                                  style: TextStyle(
                                      color: '#FF999999'.toColor, fontSize: 12),
                                ),) : Padding(
                              padding: const EdgeInsets.only(left: 10, top: 4),
                              child: Text(
                                '已完成',
                                style: TextStyle(
                                    color: '#FF999999'.toColor, fontSize: 12),
                              ),)
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

enum OrderStatus { paid, unpaid }

extension OrderStatusExt on OrderStatus {
  String get displayName {
    switch (this) {
      case OrderStatus.paid:
        return '已支付';
      case OrderStatus.unpaid:
        return '未支付';
    }
  }
}

// 自定义指示器样式
class _CustomTabIndicator extends Decoration {
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _CustomTabPainter();
  }
}

class _CustomTabPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final Rect rect = offset & Size((width - 36) / 2, 35);
    final Paint paint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF4C66FD), Color(0xFF724AFB)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);

    const double radius = 18; // 圆角半径
    final path = Path()
    // 起点：左上斜角位置
      ..moveTo(rect.left + radius, rect.top)
    // 上边线（从左到右）
      ..lineTo(rect.right - radius, rect.top)
    // 右上圆角（用圆弧替代尖角）
      ..arcToPoint(
        Offset(rect.right, rect.top + radius),
        radius: const Radius.circular(radius),
      )
    // 右边线（从上到下）
      ..lineTo(rect.right, rect.bottom - radius)
    // 右下圆角
      ..arcToPoint(
        Offset(rect.right - radius, rect.bottom),
        radius: const Radius.circular(radius),
      )
    // 下边线（从右到左）
      ..lineTo(rect.left + radius, rect.bottom)
    // 左下圆角
      ..arcToPoint(
        Offset(rect.left, rect.bottom - radius),
        radius: const Radius.circular(radius),
      )
    // 左边线（从下到上）
      ..lineTo(rect.left, rect.top + radius)
    // 左上圆角
      ..arcToPoint(
        Offset(rect.left + radius, rect.top),
        radius: const Radius.circular(radius),
      )
      ..close();

    canvas.drawPath(path, paint);
  }
}
