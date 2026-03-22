class PayOrder {
  int? code;
  PayOrderResp? payOrderResp;
  String? msg;

  PayOrder({required this.code, required this.payOrderResp, required this.msg});

  factory PayOrder.fromJson(Map<String, dynamic> json) {
    return PayOrder(
      code: json['code'],
      payOrderResp:
          json['data'] != null ? PayOrderResp.fromJson(json['data']) : null,
      msg: json['msg'],
    );
  }
}

class PayOrderResp {
  ///PayOrderRespVO，管理后台 - 支付订单 Response VO

  ///应用编号
  int appId;

  ///商品描述
  String body;

  ///渠道编码
  String? channelCode;

  ///渠道手续金额，单位：分
  int? channelFeePrice;

  ///渠道手续费，单位：百分比
  double? channelFeeRate;

  ///渠道编号
  int? channelId;

  ///渠道订单号
  String? channelOrderNo;

  ///渠道用户编号
  String? channelUserId;

  ///创建时间
  int createTime;

  ///订单失效时间
  int expireTime;

  ///支付成功的订单拓展单编号
  int? extensionId;

  ///支付订单编号
  int id;

  ///商户订单编号
  String merchantOrderId;

  ///支付订单号
  String? no;

  ///异步通知地址
  String notifyUrl;

  ///支付金额，单位：分
  int price;

  ///退款总金额，单位：分
  int refundPrice;

  ///支付状态
  int status;

  ///商品标题
  String subject;

  ///订单支付成功时间
  int? successTime;

  ///用户 IP
  String userIp;

  PayOrderResp({
    required this.appId,
    required this.body,
    this.channelCode,
    this.channelFeePrice,
    this.channelFeeRate,
    this.channelId,
    this.channelOrderNo,
    this.channelUserId,
    required this.createTime,
    required this.expireTime,
    this.extensionId,
    required this.id,
    required this.merchantOrderId,
    this.no,
    required this.notifyUrl,
    required this.price,
    required this.refundPrice,
    required this.status,
    required this.subject,
    this.successTime,
    required this.userIp,
  });

  factory PayOrderResp.fromJson(Map<String, dynamic> json) {
    return PayOrderResp(
      appId: json['appId'],
      body: json['body'],
      channelCode: json['channelCode'],
      channelFeePrice: json['channelFeePrice'],
      channelFeeRate: json['channelFeeRate'],
      channelId: json['channelId'],
      channelOrderNo: json['channelOrderNo'],
      channelUserId: json['channelUserId'],
      createTime: json['createTime'],
      expireTime: json['expireTime'],
      extensionId: json['extensionId'],
      id: json['id'],
      merchantOrderId: json['merchantOrderId'],
      no: json['no'],
      notifyUrl: json['notifyUrl'],
      price: json['price'],
      refundPrice: json['refundPrice'],
      status: json['status'],
      subject: json['subject'],
      successTime: json['successTime'],
      userIp: json['userIp'],
    );
  }
}
