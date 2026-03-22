import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../model/resp/order_list_resp.dart';
import '../api/radish_api.dart';
import '../services/cache_service.dart';

class OrderController extends GetxController with GetSingleTickerProviderStateMixin {
  late final tabController = TabController(length: 2, vsync: this);
  final _isLoading = false.obs;
  final _error = Rxn<String>();
  final _unpaidCurrentPage = 1.obs;
  final _paidCurrentPage = 1.obs;
  final _unpaidMore = false.obs;
  final _paidMore = false.obs;
  var unpaid_orderList = <Order>[].obs;
  var paid_orderList = <Order>[].obs;
  bool get isLoading => _isLoading.value;
  String? get error => _error.value;
  int get unpaidCurrentPage => _unpaidCurrentPage.value;
  int get paidCurrentPage => _paidCurrentPage.value;
  bool get unpaidMore => _unpaidMore.value;
  bool get paidMore => _paidMore.value;

  CacheService get _cache => Get.find<CacheService>();

  @override
  void onInit() {
    super.onInit();
    fetchOrders(-1);
    tabController.addListener(() {
      update();
    });
  }

  @override
  void onClose() {
    tabController.dispose();
    paid_orderList.clear();
    unpaid_orderList.clear();
    super.onClose();
  }

  Future<void> fetchOrders(int type, {bool forceRefresh = false}) async {
    try {
      if (type == -1 && !forceRefresh) {
        final cachedUnpaid = _cache.get<List<Order>>('order_unpaid');
        final cachedPaid = _cache.get<List<Order>>('order_paid');
        if (cachedUnpaid != null || cachedPaid != null) {
          unpaid_orderList.clear();
          unpaid_orderList.addAll(cachedUnpaid ?? []);
          paid_orderList.clear();
          paid_orderList.addAll(cachedPaid ?? []);
          return;
        }
      }

      _isLoading.value = true;
      _error.value = null;

      if (type == -1) {
        final orderList = await RadishApi.getOrderList(1, 0);
        unpaid_orderList.clear();
        if (orderList.list.isNotEmpty) {
          unpaid_orderList.addAll(orderList.list);
        }
        _unpaidMore.value = orderList.list.isNotEmpty && orderList.total == 10 ? true : false;
        final paidOrderList = await RadishApi.getOrderList(1, 10);
        paid_orderList.clear();
        if (paidOrderList.list.isNotEmpty) {
          paid_orderList.addAll(paidOrderList.list);
        }
        _paidMore.value = paidOrderList.list.isNotEmpty && paidOrderList.total == 10 ? true : false;

        _cache.set('order_unpaid', List<Order>.from(unpaid_orderList), ttl: CacheService.orderTTL);
        _cache.set('order_paid', List<Order>.from(paid_orderList), ttl: CacheService.orderTTL);
      } else if (type == 0) {
        final orderList = await RadishApi.getOrderList(_unpaidCurrentPage.value, 0);
        print("unpaid_orderList ${orderList.total}");
        if (orderList.list.isNotEmpty) {
          unpaid_orderList.addAll(orderList.list);
        }
        _unpaidMore.value = orderList.list.isNotEmpty && orderList.total == 10 ? true : false;
      } else if (type == 1) {
        final paidOrderList = await RadishApi.getOrderList(_paidCurrentPage.value, 10);
        if (paidOrderList.list.isNotEmpty) {
          paid_orderList.addAll(paidOrderList.list);
        }
        _paidMore.value = paidOrderList.list.isNotEmpty && paidOrderList.total == 10 ? true : false;
      }
    } catch (e) {
      _error.value = e.toString();
      Get.snackbar(
        'Error',
        'Failed to load orders',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      _isLoading.value = false;
    }
  }

  void loadMore() {
    print("loadMore");
    if (tabController.index == 0) {
      _unpaidCurrentPage.value++;
    } else {
      _paidCurrentPage.value++;
    }
    fetchOrders(tabController.index);
  }

  void refresh() {
    // print("refresh");
    // _currentPage.value = 1;
    // fetchOrders(tabController.index);
  }
}
