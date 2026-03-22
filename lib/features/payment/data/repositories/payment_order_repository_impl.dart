import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/payment/domain/repositories/payment_order_repository.dart';
import 'package:radish_coach_app/model/req/submit_pay_order_req.dart';
import 'package:radish_coach_app/model/resp/submit_pay_order_resp.dart';

class PaymentOrderRepositoryImpl implements PaymentOrderRepository {
  @override
  Future<AppResult<SubmitPayOrderResp>> submitPayOrder({
    required int payOrderId,
    required String channelCode,
    required String traceId,
  }) async {
    try {
      final req = SubmitPayOrderReq(id: '$payOrderId', channelCode: channelCode);
      final response = await RadishApi.submitPayOrder(req);
      return AppSuccess(data: response, traceId: traceId);
    } catch (e, stackTrace) {
      return AppFailure(
        traceId: traceId,
        error: AppError.network(
          '支付请求异常',
          code: 'PAY_ORDER_SUBMIT_EXCEPTION',
          cause: e,
          stackTrace: stackTrace,
          context: {
            'channelCode': channelCode,
            'payOrderId': payOrderId,
          },
        ),
      );
    }
  }
}
