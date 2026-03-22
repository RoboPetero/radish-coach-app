import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/model/resp/submit_pay_order_resp.dart';

abstract class PaymentOrderRepository {
  Future<AppResult<SubmitPayOrderResp>> submitPayOrder({
    required int payOrderId,
    required String channelCode,
    required String traceId,
  });
}
