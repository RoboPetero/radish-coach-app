import 'package:radish_coach_app/features/payment/domain/gateways/alipay_payment_gateway.dart';
import 'package:tobias/tobias.dart';

class AlipayPaymentGatewayImpl implements AlipayPaymentGateway {
  final Tobias _tobias = Tobias();

  @override
  Future<bool> isInstalled() => _tobias.isAliPayInstalled;

  @override
  Future<Map<String, dynamic>> pay(String payString) async {
    final dynamic result = await _tobias.pay(payString);
    if (result is Map<String, dynamic>) {
      return result;
    }
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    return <String, dynamic>{
      'resultStatus': '',
      'memo': '支付失败',
    };
  }
}
