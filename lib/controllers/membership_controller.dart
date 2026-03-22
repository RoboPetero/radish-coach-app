import 'package:get/get.dart';
import 'package:radish_coach_app/model/req/order_create_req.dart';
import 'package:radish_coach_app/model/resp/order_create_resp.dart';
import 'package:radish_coach_app/model/resp/spu_detail.dart';
import 'package:radish_coach_app/pay/PaymentService.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../api/radish_api.dart';
import '../config/app_test_mode.dart';
import '../model/resp/user_resp.dart';
import '../enum/PaymentMethod.dart';
import '../services/cache_service.dart';
import '../widgets/fullDialog.dart';
import 'my_controller.dart';

class MembershipController extends GetxController {
  final _selectedIndex = 2.obs;
  final _user = Rxn<UserResp>();
  final _expiredTime = Rxn<String>();
  final _expiredDay = Rxn<int>();
  final _isLoading = true.obs;
  final List<Spu> spuList = <Spu>[];
  int _categoryId = 0;

  // 添加 selectedPayment 响应式变量
  final _selectedPayment = PaymentMethod.alipay.obs;

  // 提供一个公共方法用于设置支付方式
  void setSelectedPayment(PaymentMethod method) {
    _selectedPayment.value = method;
  }

  // 如果需要在其他地方读取该值，也可以提供 getter
  PaymentMethod get selectedPa => _selectedPayment.value;
  final isPaying = false.obs;

  int get selectedIndex => _selectedIndex.value;
  UserResp? get user => _user.value;
  String? get expiredTime => _expiredTime.value;
  int get expiredDay => _expiredDay.value ?? 0;

  bool get isLoading => _isLoading.value;
  PaymentService paymentService = PaymentService();
  final _myController = Get.find<MyController>();

  final _vipRightsContentOne = ''.obs;
  final _vipRightsTitleOne = ''.obs;
  final _vipRightsContentTwo = ''.obs;
  final _vipRightsTitleTwo = ''.obs;
  final _vipRightsContentThree = ''.obs;
  final _vipRightsTitleThree = ''.obs;
  final _vipRightsContentFour = ''.obs;
  final _vipRightsTitleFour = ''.obs;
  bool _membershipStatusChanged = false;

  String get vipRightsContentOne => _vipRightsContentOne.value;
  String get vipRightsTitleOne => _vipRightsTitleOne.value;
  String get vipRightsContentTwo => _vipRightsContentTwo.value;
  String get vipRightsTitleTwo => _vipRightsTitleTwo.value;
  String get vipRightsContentThree => _vipRightsContentThree.value;
  String get vipRightsTitleThree => _vipRightsTitleThree.value;
  String get vipRightsContentFour => _vipRightsContentFour.value;
  String get vipRightsTitleFour => _vipRightsTitleFour.value;
  bool get membershipStatusChanged => _membershipStatusChanged;

  CacheService get _cache => Get.find<CacheService>();

  @override
  Future<void> onInit() async {
    super.onInit();
    await getUser();
    await _loadNotices();
  }

  Future<void> _loadNotices() async {
    if (AppTestMode.enabled) {
      _loadTestModeNotices();
      return;
    }

    final cached = _cache.get<Map<String, String>>('membership_notices');
    if (cached != null) {
      _vipRightsTitleOne.value = cached['titleOne'] ?? '';
      _vipRightsContentOne.value = cached['contentOne'] ?? '';
      _vipRightsTitleTwo.value = cached['titleTwo'] ?? '';
      _vipRightsContentTwo.value = cached['contentTwo'] ?? '';
      _vipRightsTitleThree.value = cached['titleThree'] ?? '';
      _vipRightsContentThree.value = cached['contentThree'] ?? '';
      _vipRightsTitleFour.value = cached['titleFour'] ?? '';
      _vipRightsContentFour.value = cached['contentFour'] ?? '';
      return;
    }

    var notices = await RadishApi.getNoticeAll();
    if (notices.list.isNotEmpty) {
      // Some environments return only 4 notices, others return 6+.
      // Prefer legacy index range [2..5] when available, fallback to [0..3].
      final source = notices.list.length >= 6
          ? notices.list.sublist(2, 6)
          : notices.list.take(4).toList();

      String titleAt(int idx) => idx < source.length ? source[idx].title : '';
      String contentAt(int idx) =>
          idx < source.length ? stripHtmlTags(source[idx].content) : '';

      _vipRightsTitleOne.value = titleAt(0);
      _vipRightsContentOne.value = contentAt(0);
      _vipRightsTitleTwo.value = titleAt(1);
      _vipRightsContentTwo.value = contentAt(1);
      _vipRightsTitleThree.value = titleAt(2);
      _vipRightsContentThree.value = contentAt(2);
      _vipRightsTitleFour.value = titleAt(3);
      _vipRightsContentFour.value = contentAt(3);

      _cache.set(
          'membership_notices',
          {
            'titleOne': _vipRightsTitleOne.value,
            'contentOne': _vipRightsContentOne.value,
            'titleTwo': _vipRightsTitleTwo.value,
            'contentTwo': _vipRightsContentTwo.value,
            'titleThree': _vipRightsTitleThree.value,
            'contentThree': _vipRightsContentThree.value,
            'titleFour': _vipRightsTitleFour.value,
            'contentFour': _vipRightsContentFour.value,
          },
          ttl: CacheService.noticeTTL);
    }
  }

  String stripHtmlTags(String html) {
    return html.replaceAll(RegExp(r'<[^>]*>'), ''); // 移除所有HTML标签
  }

  // 请求支付
  void pay() async {
    if (selectedIndex < 0) return;

    // 设置为正在支付状态
    isPaying.value = true;
    try {
      if (AppTestMode.enabled) {
        await _simulateTestModePayment();
        return;
      }

      if (spuList.isEmpty || selectedIndex >= spuList.length) {
        Get.dialog(const ConfirmationDialog(
          content: "会员套餐信息加载失败，请稍后重试",
          title: "提示",
          isOneButton: true,
          confirmText: "确定",
        ));
        return;
      }

      if (_categoryId <= 0) {
        await getSku();
      }

      OrderItem singleItem;
      switch (selectedIndex) {
        case 0:
          singleItem = OrderItem(
              skuId: "${spuList[0].id}", count: 1, categoryId: _categoryId);
          break;
        case 1:
          singleItem = OrderItem(
              skuId: "${spuList[1].id}", count: 1, categoryId: _categoryId);
          break;
        case 2:
          singleItem = OrderItem(
              skuId: "${spuList[2].id}", count: 1, categoryId: _categoryId);
          break;
        default:
          singleItem = OrderItem(
              skuId: "${spuList[0].id}", count: 1, categoryId: _categoryId);
          break;
      }
      OrderCreateReq req = OrderCreateReq(remark: '创建订单', items: [singleItem]);
      OrderCreateResp orderCreateResp = await RadishApi.orderCreate(req);
      final createData = orderCreateResp.data;
      if (orderCreateResp.code != 0 ||
          createData == null ||
          createData.payOrderId <= 0 ||
          createData.id <= 0) {
        isPaying.value = false;
        Get.dialog(ConfirmationDialog(
          content: orderCreateResp.msg.isNotEmpty
              ? orderCreateResp.msg
              : "创建订单失败，请重新尝试",
          title: "提示",
          isOneButton: true,
          confirmText: "确定",
        ));
        return;
      }

      // 优先使用创建订单接口返回的订单信息，避免详情接口短时未同步导致 payOrderId 为 0
      int orderId = createData.id;
      int payOrderId = createData.payOrderId;
      String tradeNo = '';
      int payPrice = spuList[selectedIndex].price;
      String productName = '购买会员';

      try {
        final order = await RadishApi.getOrderDetail(createData.id);
        orderId = order.id > 0 ? order.id : orderId;
        if (order.payOrderId > 0) {
          payOrderId = order.payOrderId;
        }
        tradeNo = order.no;
        payPrice = order.payPrice > 0 ? order.payPrice : payPrice;
        if (order.items.isNotEmpty && order.items.first.spuName.isNotEmpty) {
          productName = order.items.first.spuName;
        }
      } catch (e) {
        print('getOrderDetail failed, fallback to orderCreate data: $e');
      }

      // 使用 PaymentService 统一处理支付
      await PaymentService().initiatePayment(
        method: _selectedPayment.value,
        id: orderId,
        payOrderId: payOrderId,
        tradeNo: tradeNo,
        payPrice: payPrice,
        productName: productName,
        description: "购买会员",
        onPaymentSuccess: () {
          _membershipStatusChanged = true;
          _myController.refreshUser();
          getUser();
        },
      );
    } catch (e) {
      Get.dialog(ConfirmationDialog(
        content: "创建订单失败: $e",
        title: "提示",
        isOneButton: true,
        confirmText: "确定",
      ));
    } finally {
      isPaying.value = false;
    }
  }

  void setSelectedIndex(int index) {
    _selectedIndex.value = index;
  }

  Future<void> getUser() async {
    try {
      _isLoading.value = true;
      if (spuList.isEmpty) {
        await getSku();
      }

      // Reuse cached user from MyController instead of a separate API call
      final myCtrl = _myController;
      if (myCtrl.user != null && !myCtrl.isLoading) {
        _user.value = myCtrl.user;
        _expiredTime.value = myCtrl.expiredTime;
        _expiredDay.value = myCtrl.expiredDay;
      } else {
        await myCtrl.fetchUser();
        _user.value = myCtrl.user;
        _expiredTime.value = myCtrl.expiredTime;
        _expiredDay.value = myCtrl.expiredDay;
      }
    } catch (e) {
      print(e);
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> getSku() async {
    try {
      if (AppTestMode.enabled) {
        _loadTestModeSkus();
        return;
      }

      final cachedSpuList = _cache.get<List<Spu>>('sku_spuList');
      final cachedCategoryId = _cache.get<int>('sku_categoryId');
      if (cachedSpuList != null && cachedSpuList.isNotEmpty) {
        spuList.clear();
        spuList.addAll(cachedSpuList);
        _categoryId = cachedCategoryId ?? 84;
        return;
      }

      spuList.clear();
      final skuData = await RadishApi.getSku();
      final spuDetail = await RadishApi.getSkuDetail(
          skuData.data?.list.getFirstOrNull()?.id ?? 642);
      _categoryId = spuDetail.data?.categoryId ?? 84;
      spuDetail.data?.skus.forEach((element) {
        String valueName = element.properties.first.valueName;
        if (valueName == "30" || valueName == "90" || valueName == "365") {
          spuList.add(element);
        }
      });
      spuList.sort((a, b) {
        int aVal = int.tryParse(a.properties.first.valueName) ?? 0;
        int bVal = int.tryParse(b.properties.first.valueName) ?? 0;
        return aVal.compareTo(bVal);
      });

      _cache.set('sku_spuList', List<Spu>.from(spuList),
          ttl: CacheService.skuTTL);
      _cache.set('sku_categoryId', _categoryId, ttl: CacheService.skuTTL);
    } catch (e) {
      print(e);
    }
  }

  void _loadTestModeNotices() {
    _vipRightsTitleOne.value = '无限测试登录';
    _vipRightsContentOne.value = '测试模式下可直接进入应用，无需账号和验证码。';
    _vipRightsTitleTwo.value = '支付模拟成功';
    _vipRightsContentTwo.value = '会员购买可走模拟支付，不会产生真实扣费。';
    _vipRightsTitleThree.value = '会员权益已开通';
    _vipRightsContentThree.value = '默认赋予会员权益，便于回归会员功能。';
    _vipRightsTitleFour.value = '仅限测试包';
    _vipRightsContentFour.value = '正式发布请关闭 RADISH_TEST_MODE。';
  }

  void _loadTestModeSkus() {
    spuList
      ..clear()
      ..addAll([
        Spu(
          id: 9001,
          price: 1900,
          marketPrice: 2900,
          vipPrice: 1900,
          picUrl: '',
          stock: 9999,
          weight: 0.0,
          volume: 0.0,
          properties: [
            Property(
              propertyId: 1,
              propertyName: '有效期',
              valueId: 30,
              valueName: '30',
            ),
          ],
        ),
        Spu(
          id: 9002,
          price: 4900,
          marketPrice: 7900,
          vipPrice: 4900,
          picUrl: '',
          stock: 9999,
          weight: 0.0,
          volume: 0.0,
          properties: [
            Property(
              propertyId: 1,
              propertyName: '有效期',
              valueId: 90,
              valueName: '90',
            ),
          ],
        ),
        Spu(
          id: 9003,
          price: 12900,
          marketPrice: 19900,
          vipPrice: 12900,
          picUrl: '',
          stock: 9999,
          weight: 0.0,
          volume: 0.0,
          properties: [
            Property(
              propertyId: 1,
              propertyName: '有效期',
              valueId: 365,
              valueName: '365',
            ),
          ],
        ),
      ]);
    _categoryId = 84;
  }

  Future<void> _simulateTestModePayment() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    Get.dialog(const ConfirmationDialog(
      content: '测试模式：已模拟支付成功，并发放会员权益',
      title: '提示',
      isOneButton: true,
      confirmText: '确定',
    ));
    _membershipStatusChanged = true;
    await _myController.refreshUser();
    await getUser();
  }
}
