class OrderCreateResp {
  int code;
  RespData? data;
  String msg;

  OrderCreateResp({
    required this.code,
    required this.data,
    required this.msg,
  });

  factory OrderCreateResp.fromJson(Map<String, dynamic> json) {
    print("OrderCreateResp json $json");
    return OrderCreateResp(
      code: json['code'],
      data: RespData.fromJson(json['data'] ?? {}),
      msg: json['msg'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'data': data?.toJson(),
      'msg': msg,
    };
  }
}

class RespData {
  int id;
  int payOrderId;

  RespData({
    required this.id,
    required this.payOrderId,
  });

  factory RespData.fromJson(Map<String, dynamic> json) {
    print("RespData json $json");
    return RespData(
      id: json['id'] ?? 0,
      payOrderId: json['payOrderId'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'payOrderId': payOrderId,
    };
  }
}