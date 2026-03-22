class OrderListResp {
  final List<Order> list;
  final int total;

  OrderListResp({
    required this.list,
    required this.total,
  });

  factory OrderListResp.fromJson(Map<String, dynamic> json) {
    return OrderListResp(
      list: (json['data']['list'] as List<dynamic>? ?? [])
          .map((e) => Order.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: json['data']['total'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'list': list.map((e) => e.toJson()).toList(),
    'total': total,
  };

  OrderListResp copyWith({
    List<Order>? list,
    int? total,
  }) {
    return OrderListResp(
      list: list ?? this.list,
      total: total ?? this.total,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is OrderListResp &&
              runtimeType == other.runtimeType &&
              list == other.list &&
              total == other.total;

  @override
  int get hashCode => list.hashCode ^ total.hashCode;

  @override
  String toString() => 'OrderListResp(list: $list, total: $total)';
}

class Order {
  final int id;
  final String no;
  final int type;
  final int status;
  final int productCount;
  final bool commentStatus;
  final int createTime;
  final int payOrderId;
  final int payPrice;
  final int deliveryType;
  final List<OrderItem> items;
  final int combinationRecordId;

  Order({
    required this.id,
    required this.no,
    required this.type,
    required this.status,
    required this.productCount,
    required this.commentStatus,
    required this.createTime,
    required this.payOrderId,
    required this.payPrice,
    required this.deliveryType,
    required this.items,
    required this.combinationRecordId,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] as int? ?? 0,
      no: json['no'] as String? ?? '',
      type: json['type'] as int? ?? 0,
      status: json['status'] as int? ?? 0,
      productCount: json['productCount'] as int? ?? 0,
      commentStatus: json['commentStatus'] as bool? ?? false,
      createTime: json['createTime'] as int,
      payOrderId: json['payOrderId'] as int? ?? 0,
      payPrice: json['payPrice'] as int? ?? 0,
      deliveryType: json['deliveryType'] as int? ?? 0,
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      combinationRecordId: json['combinationRecordId'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'no': no,
    'type': type,
    'status': status,
    'productCount': productCount,
    'commentStatus': commentStatus,
    'createTime': createTime,
    'payOrderId': payOrderId,
    'payPrice': payPrice,
    'deliveryType': deliveryType,
    'items': items.map((e) => e.toJson()).toList(),
    'combinationRecordId': combinationRecordId,
  };

  Order copyWith({
    int? id,
    String? no,
    int? type,
    int? status,
    int? productCount,
    bool? commentStatus,
    int? createTime,
    int? payOrderId,
    int? payPrice,
    int? deliveryType,
    List<OrderItem>? items,
    int? combinationRecordId,
  }) {
    return Order(
      id: id ?? this.id,
      no: no ?? this.no,
      type: type ?? this.type,
      status: status ?? this.status,
      productCount: productCount ?? this.productCount,
      commentStatus: commentStatus ?? this.commentStatus,
      createTime: createTime ?? this.createTime,
      payOrderId: payOrderId ?? this.payOrderId,
      payPrice: payPrice ?? this.payPrice,
      deliveryType: deliveryType ?? this.deliveryType,
      items: items ?? this.items,
      combinationRecordId: combinationRecordId ?? this.combinationRecordId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Order &&
              runtimeType == other.runtimeType &&
              id == other.id &&
              no == other.no &&
              type == other.type &&
              status == other.status &&
              productCount == other.productCount &&
              commentStatus == other.commentStatus &&
              createTime == other.createTime &&
              payOrderId == other.payOrderId &&
              payPrice == other.payPrice &&
              deliveryType == other.deliveryType &&
              items == other.items &&
              combinationRecordId == other.combinationRecordId;

  @override
  int get hashCode =>
      id.hashCode ^
      no.hashCode ^
      type.hashCode ^
      status.hashCode ^
      productCount.hashCode ^
      commentStatus.hashCode ^
      createTime.hashCode ^
      payOrderId.hashCode ^
      payPrice.hashCode ^
      deliveryType.hashCode ^
      items.hashCode ^
      combinationRecordId.hashCode;

  @override
  String toString() {
    return 'Order(id: $id, no: $no, type: $type, status: $status, '
        'productCount: $productCount, commentStatus: $commentStatus, '
        'createTime: $createTime, payOrderId: $payOrderId, '
        'payPrice: $payPrice, deliveryType: $deliveryType, '
        'items: $items, combinationRecordId: $combinationRecordId)';
  }
}

class OrderItem {
  final int id;
  final int orderId;
  final int spuId;
  final String spuName;
  final int skuId;
  final List<Property> properties;
  final String picUrl;
  final int count;
  final bool commentStatus;
  final int price;
  final int payPrice;

  OrderItem({
    required this.id,
    required this.orderId,
    required this.spuId,
    required this.spuName,
    required this.skuId,
    required this.properties,
    required this.picUrl,
    required this.count,
    required this.commentStatus,
    required this.price,
    required this.payPrice,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] as int? ?? 0,
      orderId: json['orderId'] as int? ?? 0,
      spuId: json['spuId'] as int? ?? 0,
      spuName: json['spuName'] as String? ?? '',
      skuId: json['skuId'] as int? ?? 0,
      properties: (json['properties'] as List<dynamic>? ?? [])
          .map((e) => Property.fromJson(e as Map<String, dynamic>))
          .toList(),
      picUrl: json['picUrl'] as String? ?? '',
      count: json['count'] as int? ?? 0,
      commentStatus: json['commentStatus'] as bool? ?? false,
      price: json['price'] as int? ?? 0,
      payPrice: json['payPrice'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderId': orderId,
    'spuId': spuId,
    'spuName': spuName,
    'skuId': skuId,
    'properties': properties.map((e) => e.toJson()).toList(),
    'picUrl': picUrl,
    'count': count,
    'commentStatus': commentStatus,
    'price': price,
    'payPrice': payPrice,
  };

  OrderItem copyWith({
    int? id,
    int? orderId,
    int? spuId,
    String? spuName,
    int? skuId,
    List<Property>? properties,
    String? picUrl,
    int? count,
    bool? commentStatus,
    int? price,
    int? payPrice,
  }) {
    return OrderItem(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      spuId: spuId ?? this.spuId,
      spuName: spuName ?? this.spuName,
      skuId: skuId ?? this.skuId,
      properties: properties ?? this.properties,
      picUrl: picUrl ?? this.picUrl,
      count: count ?? this.count,
      commentStatus: commentStatus ?? this.commentStatus,
      price: price ?? this.price,
      payPrice: payPrice ?? this.payPrice,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is OrderItem &&
              runtimeType == other.runtimeType &&
              id == other.id &&
              orderId == other.orderId &&
              spuId == other.spuId &&
              spuName == other.spuName &&
              skuId == other.skuId &&
              properties == other.properties &&
              picUrl == other.picUrl &&
              count == other.count &&
              commentStatus == other.commentStatus &&
              price == other.price &&
              payPrice == other.payPrice;

  @override
  int get hashCode =>
      id.hashCode ^
      orderId.hashCode ^
      spuId.hashCode ^
      spuName.hashCode ^
      skuId.hashCode ^
      properties.hashCode ^
      picUrl.hashCode ^
      count.hashCode ^
      commentStatus.hashCode ^
      price.hashCode ^
      payPrice.hashCode;

  @override
  String toString() {
    return 'OrderItem(id: $id, orderId: $orderId, spuId: $spuId, '
        'spuName: $spuName, skuId: $skuId, properties: $properties, '
        'picUrl: $picUrl, count: $count, commentStatus: $commentStatus, '
        'price: $price, payPrice: $payPrice)';
  }
}

class Property {
  final int propertyId;
  final String propertyName;
  final int valueId;
  final String valueName;

  Property({
    required this.propertyId,
    required this.propertyName,
    required this.valueId,
    required this.valueName,
  });

  factory Property.fromJson(Map<String, dynamic> json) {
    return Property(
      propertyId: json['propertyId'] as int? ?? 0,
      propertyName: json['propertyName'] as String? ?? '',
      valueId: json['valueId'] as int? ?? 0,
      valueName: json['valueName'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'propertyId': propertyId,
    'propertyName': propertyName,
    'valueId': valueId,
    'valueName': valueName,
  };

  Property copyWith({
    int? propertyId,
    String? propertyName,
    int? valueId,
    String? valueName,
  }) {
    return Property(
      propertyId: propertyId ?? this.propertyId,
      propertyName: propertyName ?? this.propertyName,
      valueId: valueId ?? this.valueId,
      valueName: valueName ?? this.valueName,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Property &&
              runtimeType == other.runtimeType &&
              propertyId == other.propertyId &&
              propertyName == other.propertyName &&
              valueId == other.valueId &&
              valueName == other.valueName;

  @override
  int get hashCode =>
      propertyId.hashCode ^
      propertyName.hashCode ^
      valueId.hashCode ^
      valueName.hashCode;

  @override
  String toString() {
    return 'Property(propertyId: $propertyId, propertyName: $propertyName, '
        'valueId: $valueId, valueName: $valueName)';
  }
}

class OrderListParameter {
  /// 订单状态（默认为空，表示查询全部状态）
  final int status;

  /// 当前页码（默认从第1页开始）
  final int pageNo;

  /// 每页数量（默认每页10条）
  final int pageSize;

  /// 构造函数（完整参数）
  const OrderListParameter({
    this.status =1 ,
    this.pageNo = 1,
    this.pageSize = 10,
  });

  /// 构造函数（空参数）
  OrderListParameter.empty()
      : status = 1,
        pageNo = 1,
        pageSize = 10;

  /// 工厂方法：从JSON反序列化
  factory OrderListParameter.fromJson(Map<String, dynamic> json) {
    return OrderListParameter(
      status: json['status'] as int? ?? 1,
      pageNo: json['pageNo'] as int? ?? 1,
      pageSize: json['pageSize'] as int? ?? 10,
    );
  }

  /// 转换为JSON（用于网络请求）
  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'pageNo': pageNo,
      'pageSize': pageSize,
    };
  }

  /// 复制对象并修改属性
  OrderListParameter copyWith({
    int? status,
    int? pageNo,
    int? pageSize,
  }) {
    return OrderListParameter(
      status: status ?? this.status,
      pageNo: pageNo ?? this.pageNo,
      pageSize: pageSize ?? this.pageSize,
    );
  }

  /// 参数有效性验证
  bool validate() {
    return pageNo > 0 && pageSize > 0 && pageSize <= 100;
  }

  @override
  String toString() {
    return 'OrderListParameter{status: $status, pageNo: $pageNo, pageSize: $pageSize}';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is OrderListParameter &&
              runtimeType == other.runtimeType &&
              status == other.status &&
              pageNo == other.pageNo &&
              pageSize == other.pageSize;

  @override
  int get hashCode => status.hashCode ^ pageNo.hashCode ^ pageSize.hashCode;
}