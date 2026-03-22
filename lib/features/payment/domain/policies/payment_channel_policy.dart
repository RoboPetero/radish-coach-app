import 'package:radish_coach_app/enum/PaymentMethod.dart';

class PaymentChannelPolicy {
  List<String> channelCodesFor(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.wechat:
        return const <String>['wx_app', 'wechat_app', 'wxpay_app'];
      case PaymentMethod.alipay:
        return const <String>['alipay_app'];
    }
  }
}
