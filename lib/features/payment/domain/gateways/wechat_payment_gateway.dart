class WechatPaymentGatewayResult {
  final bool isSuccessful;
  final String raw;

  const WechatPaymentGatewayResult({
    required this.isSuccessful,
    required this.raw,
  });
}

class WechatPaymentLaunchPayload {
  final String appId;
  final String partnerId;
  final String prepayId;
  final String packageValue;
  final String nonceStr;
  final int timestamp;
  final String sign;
  final String? extData;

  const WechatPaymentLaunchPayload({
    required this.appId,
    required this.partnerId,
    required this.prepayId,
    required this.packageValue,
    required this.nonceStr,
    required this.timestamp,
    required this.sign,
    this.extData,
  });
}

abstract class WechatPaymentGateway {
  Future<bool> isInstalled();

  Future<bool> registerApi({
    required String appId,
    required String universalLink,
  });

  void setPaymentResultListener(
    void Function(WechatPaymentGatewayResult result) listener,
  );

  Future<bool> launchPayment(WechatPaymentLaunchPayload payload);
}
