import 'package:fluwx/fluwx.dart';
import 'package:radish_coach_app/features/payment/domain/gateways/wechat_payment_gateway.dart';

class WechatPaymentGatewayImpl implements WechatPaymentGateway {
  final Fluwx _fluwx = Fluwx();

  void Function(WechatPaymentGatewayResult result)? _listener;
  bool _subscriberBound = false;

  @override
  Future<bool> isInstalled() => _fluwx.isWeChatInstalled;

  @override
  Future<bool> registerApi({
    required String appId,
    required String universalLink,
  }) {
    return _fluwx.registerApi(
      appId: appId,
      universalLink: universalLink,
    );
  }

  @override
  void setPaymentResultListener(
    void Function(WechatPaymentGatewayResult result) listener,
  ) {
    _listener = listener;
    if (_subscriberBound) return;

    _subscriberBound = true;
    _fluwx.addSubscriber((response) {
      if (response is WeChatPaymentResponse) {
        _listener?.call(
          WechatPaymentGatewayResult(
            isSuccessful: response.isSuccessful,
            raw: response.toRecord().toString(),
          ),
        );
      }
    });
  }

  @override
  Future<bool> launchPayment(WechatPaymentLaunchPayload payload) {
    final payment = Payment(
      appId: payload.appId,
      partnerId: payload.partnerId,
      prepayId: payload.prepayId,
      packageValue: payload.packageValue,
      nonceStr: payload.nonceStr,
      timestamp: payload.timestamp,
      sign: payload.sign,
      extData: payload.extData ?? '',
    );
    return _fluwx.pay(which: payment);
  }
}
