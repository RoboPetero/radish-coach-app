class OrderUpdateReq {
  String merchantOrderId = '';
  int payOrderId = 0;

  OrderUpdateReq({required this.merchantOrderId, required this.payOrderId});

  OrderUpdateReq.fromJson(Map<String, dynamic> json) {
    merchantOrderId = json['merchantOrderId'];
    payOrderId = json['payOrderId'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['merchantOrderId'] = merchantOrderId;
    data['payOrderId'] = payOrderId;
    return data;
  }
}

class OrderUpdateResponse {
  final int code;
  final bool? data;
  final String msg;

  OrderUpdateResponse({required this.code, required this.data, required this.msg});

  factory OrderUpdateResponse.fromJson(Map<String, dynamic> json) {
    return OrderUpdateResponse(
      // 根据实际字段赋值，例如：
      code: json['code'],
      data: json['data'],
      msg: json['msg'],
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['code'] = code;
    data['data'] = data;
    data['msg'] = msg;
    return data;
  }
}