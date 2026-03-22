class OrderCreateReq {
  String? remark;
  List<OrderItem> items = [];

  OrderCreateReq({this.remark, required this.items});

  OrderCreateReq.fromJson(Map<String, dynamic> json) {
    remark = json['remark'];
    if (json['items'] != null) {
      items = <OrderItem>[];
      json['items'].forEach((v) {
        items.add(OrderItem.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['remark'] = remark;
    data['items'] = items.map((v) => v.toJson()).toList();
      return data;
  }
}

class OrderItem {
  String? skuId;
  int? count;
  int? categoryId;

  OrderItem({this.skuId, this.count, this.categoryId});

  OrderItem.fromJson(Map<String, dynamic> json) {
    skuId = json['skuId'];
    count = json['count'];
    categoryId = json['categoryId'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['skuId'] = skuId;
    data['count'] = count;
    data['categoryId'] = categoryId;
    return data;
  }
}