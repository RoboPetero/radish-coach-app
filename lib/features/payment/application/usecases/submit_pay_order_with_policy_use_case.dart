import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/enum/PaymentMethod.dart';
import 'package:radish_coach_app/features/payment/domain/policies/payment_channel_policy.dart';
import 'package:radish_coach_app/features/payment/domain/repositories/payment_order_repository.dart';
import 'package:radish_coach_app/model/resp/submit_pay_order_resp.dart';

class SubmitPayOrderWithPolicyResult {
  final SubmitPayOrderResp? response;
  final List<String> triedCodes;
  final String? errorMessage;

  const SubmitPayOrderWithPolicyResult({
    required this.response,
    required this.triedCodes,
    this.errorMessage,
  });

  bool get isSuccessful => response?.code == 0 && response?.data != null;
}

class SubmitPayOrderWithPolicyUseCase {
  final PaymentOrderRepository _repository;
  final PaymentChannelPolicy _policy;

  SubmitPayOrderWithPolicyUseCase({
    required PaymentOrderRepository repository,
    required PaymentChannelPolicy policy,
  })  : _repository = repository,
        _policy = policy;

  Future<SubmitPayOrderWithPolicyResult> call({
    required int payOrderId,
    required PaymentMethod method,
    required String traceId,
  }) async {
    final channelCodes = _policy.channelCodesFor(method);
    final triedCodes = <String>[];
    SubmitPayOrderResp? lastResp;
    String? lastErrorMessage;

    for (final channelCode in channelCodes) {
      triedCodes.add(channelCode);
      final result = await _repository.submitPayOrder(
        payOrderId: payOrderId,
        channelCode: channelCode,
        traceId: traceId,
      );

      if (result is AppSuccess<SubmitPayOrderResp>) {
        final response = result.data;
        if (response.code == 0 && response.data != null) {
          return SubmitPayOrderWithPolicyResult(
            response: response,
            triedCodes: triedCodes,
          );
        }
        lastResp = response;
        lastErrorMessage =
            response.msg?.isNotEmpty == true ? response.msg! : '创建订单失败';
      } else if (result is AppFailure<SubmitPayOrderResp>) {
        lastErrorMessage = result.error.message;
        AppLogger.warn(
          'Submit pay order candidate failed',
          feature: 'payment',
          action: 'submit_order_candidate',
          traceId: traceId,
          data: {
            'channelCode': channelCode,
            'message': result.error.message,
          },
        );
        lastResp = SubmitPayOrderResp(
          code: -1,
          msg: result.error.message,
          data: null,
        );
      }
    }

    return SubmitPayOrderWithPolicyResult(
      response: lastResp,
      triedCodes: triedCodes,
      errorMessage: lastErrorMessage,
    );
  }
}
