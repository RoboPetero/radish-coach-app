import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/logging/trace_id.dart';
import 'package:radish_coach_app/enum/PaymentMethod.dart';
import 'package:radish_coach_app/features/payment/application/services/payment_session_guard.dart';
import 'package:radish_coach_app/features/payment/application/usecases/submit_pay_order_with_policy_use_case.dart';
import 'package:radish_coach_app/features/payment/data/gateways/alipay_payment_gateway_impl.dart';
import 'package:radish_coach_app/features/payment/data/gateways/wechat_payment_gateway_impl.dart';
import 'package:radish_coach_app/features/payment/data/repositories/payment_order_repository_impl.dart';
import 'package:radish_coach_app/features/payment/domain/gateways/alipay_payment_gateway.dart';
import 'package:radish_coach_app/features/payment/domain/gateways/wechat_payment_gateway.dart';
import 'package:radish_coach_app/features/payment/domain/policies/payment_channel_policy.dart';
import 'package:radish_coach_app/widgets/fullDialog.dart';

class PaymentService {
  final WechatPaymentGateway _wechatGateway = WechatPaymentGatewayImpl();
  final AlipayPaymentGateway _alipayGateway = AlipayPaymentGatewayImpl();
  final PaymentSessionGuard _paymentSessionGuard = PaymentSessionGuard();
  final SubmitPayOrderWithPolicyUseCase _submitPayOrderWithPolicyUseCase =
      SubmitPayOrderWithPolicyUseCase(
    repository: PaymentOrderRepositoryImpl(),
    policy: PaymentChannelPolicy(),
  );
  static const String _defaultWechatAppId = 'wx9a784e41b4fc6e4d';
  static const String _wechatUniversalLink = 'https://help.wechat.com/app';
  RxBool isPaySuccess = false.obs;
  VoidCallback? onPaymentSuccess;
  String currentTraceId = '';
  String _registeredWechatAppId = '';

  // 单例模式
  static final PaymentService _instance = PaymentService._internal();
  factory PaymentService() => _instance;
  PaymentService._internal() {
    init();
  }

  Future<void> init() async {
    await _registerWechatApiIfNeeded(_defaultWechatAppId);
    // 设置微信支付结果监听器
    _wechatGateway.setPaymentResultListener((result) async {
      final session = _paymentSessionGuard.activeSession;
      if (session == null || session.method != PaymentMethod.wechat) {
        AppLogger.warn(
          'Ignore stale WeChat callback without active wechat session',
          feature: 'payment',
          action: 'wechat_callback_ignore',
          traceId: currentTraceId,
        );
        return;
      }

      currentTraceId = session.traceId;
      AppLogger.info(
        'Received WeChat payment callback',
        feature: 'payment',
        action: 'wechat_callback',
        traceId: session.traceId,
        data: {
          'isSuccessful': result.isSuccessful,
          'raw': result.raw,
          'payOrderId': session.payOrderId,
        },
      );
      debugPrint("微信支付响应: ${result.raw}");
      if (result.isSuccessful) {
        debugPrint("微信支付成功");
        await _finalizePaymentSuccess(
          session: session,
          action: 'wechat_callback',
        );
      } else {
        _finalizePaymentFailure(
          session: session,
          message: "支付失败，请重新支付",
          action: 'wechat_callback',
        );
      }
    });

    // 监听支付成功状态，触发回调
    ever(isPaySuccess, (bool value) {
      if (value) {
        onPaymentSuccess?.call();
      }
    });
  }

  // 发起支付
  Future<void> initiatePayment({
    required PaymentMethod method,
    required int id,
    required int payOrderId,
    required String tradeNo,
    required int payPrice,
    required String productName,
    required String description,
    VoidCallback? onPaymentSuccess,
  }) async {
    final paymentTraceId = TraceId.newId(prefix: 'pay');
    final paymentSession = _paymentSessionGuard.begin(
      sessionId: TraceId.newId(prefix: 'pay_session'),
      method: method,
      relatedId: id,
      payOrderId: payOrderId,
      tradeNo: tradeNo,
      traceId: paymentTraceId,
    );

    if (paymentSession == null) {
      final active = _paymentSessionGuard.activeSession;
      final busyMessage = (active != null &&
              active.payOrderId == payOrderId &&
              active.method == method)
          ? "当前订单正在支付处理中，请勿重复提交"
          : "有订单正在支付处理中，请稍后再试";
      AppLogger.warn(
        'Reject concurrent payment initiation',
        feature: 'payment',
        action: 'initiate_concurrent_reject',
        traceId: active?.traceId ?? paymentTraceId,
        data: {
          'requestedMethod': method.name,
          'requestedPayOrderId': payOrderId,
          'activeMethod': active?.method.name,
          'activePayOrderId': active?.payOrderId,
        },
      );
      Get.dialog(ConfirmationDialog(
        content: busyMessage,
        title: "提示",
        isOneButton: true,
        confirmText: "确定",
      ));
      return;
    }

    try {
      isPaySuccess.value = false;
      this.onPaymentSuccess = onPaymentSuccess;
      currentTraceId = paymentSession.traceId;

      AppLogger.info(
        'Initiate payment request',
        feature: 'payment',
        action: 'initiate',
        traceId: paymentSession.traceId,
        data: {
          'method': method.name,
          'id': id,
          'payOrderId': payOrderId,
          'tradeNo': tradeNo,
          'payPrice': payPrice,
          'productName': productName,
        },
      );

      if (method == PaymentMethod.wechat) {
        await _wechatPay(
          id,
          payOrderId,
          tradeNo,
          traceId: paymentSession.traceId,
          sessionId: paymentSession.sessionId,
        );
      } else {
        await _alipay(
          id,
          payOrderId,
          tradeNo,
          traceId: paymentSession.traceId,
          sessionId: paymentSession.sessionId,
        );
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'Payment flow threw exception',
        feature: 'payment',
        action: 'initiate',
        traceId: paymentSession.traceId,
        error: e,
        stackTrace: stackTrace,
      );
      _finalizePaymentFailure(
        session: paymentSession,
        message: "支付异常: ${e.toString()}",
        action: 'initiate',
      );
    }
  }

  // 微信支付
  Future<void> _wechatPay(
    int id,
    int payOrderId,
    String tradeNo, {
    required String traceId,
    required String sessionId,
  }) async {
    final session = _paymentSessionGuard.activeSession;
    if (session == null || session.sessionId != sessionId) {
      AppLogger.warn(
        'Abort wechat pay for inactive session',
        feature: 'payment',
        action: 'wechat_session_inactive',
        traceId: traceId,
      );
      return;
    }

    final isInstalled = await _wechatGateway.isInstalled();
    if (!isInstalled) {
      AppLogger.warn(
        'WeChat is not installed',
        feature: 'payment',
        action: 'wechat_check_install',
        traceId: traceId,
      );
      _finalizePaymentFailure(
        session: session,
        message: "未安装微信",
        action: 'wechat_check_install',
      );
      return;
    }

    final submitResult = await _submitPayOrderWithPolicyUseCase(
      payOrderId: payOrderId,
      method: PaymentMethod.wechat,
      traceId: traceId,
    );
    final response = submitResult.response;
    debugPrint(
      "wechat submitPayOrder tried=${submitResult.triedCodes} code=${response?.code} msg=${response?.msg}",
    );
    AppLogger.info(
      'Submit wechat pay order completed',
      feature: 'payment',
      action: 'wechat_submit_order',
      traceId: traceId,
      data: {
        'triedCodes': submitResult.triedCodes.join(','),
        'backendCode': response?.code ?? -1,
        'hasData': response?.data != null,
      },
    );

    if (!submitResult.isSuccessful || response == null) {
      final backendMsg = response?.msg;
      final msg = submitResult.errorMessage ??
          ((backendMsg != null && backendMsg.isNotEmpty)
              ? backendMsg
              : "创建订单失败");
      AppLogger.warn(
        'Submit wechat pay order failed',
        feature: 'payment',
        action: 'wechat_submit_order',
        traceId: traceId,
        data: {'message': msg},
      );
      _finalizePaymentFailure(
        session: session,
        message: "微信支付暂不可用：$msg",
        action: 'wechat_submit_order',
      );
      return;
    }

    if (response.code == 0 && response.data != null) {
      final payInfo = jsonDecode(response.data!.displayContent);
      debugPrint("wechat payInfo=$payInfo");

      try {
        final appId = _readPayField(payInfo, const ['appid', 'appId']);
        final partnerId = _readPayField(payInfo, const ['partnerId', 'partnerid', 'mch_id']);
        final prepayId = _readPayField(payInfo, const ['prepayId', 'prepayid']);
        final packageValue = _readPayField(payInfo, const ['packageValue', 'package']);
        final nonceStr = _readPayField(payInfo, const ['noncestr', 'nonceStr']);
        final sign = _readPayField(payInfo, const ['sign']);
        final timestampRaw = _readPayField(payInfo, const ['timestamp', 'timeStamp']);
        final timestamp = int.tryParse(timestampRaw);

        if (appId.isEmpty ||
            partnerId.isEmpty ||
            prepayId.isEmpty ||
            packageValue.isEmpty ||
            nonceStr.isEmpty ||
            sign.isEmpty ||
            timestamp == null) {
          AppLogger.warn(
            'WeChat payment payload missing required fields',
            feature: 'payment',
            action: 'wechat_build_payload',
            traceId: traceId,
            data: {
              'appId': appId,
              'partnerId': partnerId,
              'prepayId': prepayId,
              'packageValue': packageValue,
              'nonceStr': nonceStr,
              'timestamp': timestampRaw,
            },
          );
          _finalizePaymentFailure(
            session: session,
            message: "微信支付参数异常，请稍后重试",
            action: 'wechat_build_payload',
          );
          return;
        }

        await _registerWechatApiIfNeeded(appId, traceId: traceId);

        // 只调起支付，不等待结果（结果在init监听器中处理）
        final result = await _wechatGateway.launchPayment(
          WechatPaymentLaunchPayload(
            appId: appId,
            partnerId: partnerId,
            prepayId: prepayId,
            packageValue: packageValue,
            nonceStr: nonceStr,
            timestamp: timestamp,
            sign: sign,
            extData: '$payOrderId',
          ),
        );
        if (!result) {
          // 调起支付失败
          AppLogger.warn(
            'Failed to launch WeChat payment sheet',
            feature: 'payment',
            action: 'wechat_launch',
            traceId: traceId,
          );
          _finalizePaymentFailure(
            session: session,
            message: "调起微信支付失败",
            action: 'wechat_launch',
          );
          return;
        }
        _paymentSessionGuard.markAwaitingExternalCallback(sessionId);
        AppLogger.info(
          'Waiting for WeChat payment callback',
          feature: 'payment',
          action: 'wechat_wait_callback',
          traceId: traceId,
          data: {'payOrderId': payOrderId},
        );
      } catch (e, stackTrace) {
        debugPrint("微信支付异常: ${e.toString()}");
        AppLogger.error(
          'WeChat payment exception while parsing payload',
          feature: 'payment',
          action: 'wechat_build_payload',
          traceId: traceId,
          error: e,
          stackTrace: stackTrace,
        );
        _finalizePaymentFailure(
          session: session,
          message: "微信支付异常: ${e.toString()}",
          action: 'wechat_build_payload',
        );
      }
    } else {
      AppLogger.warn(
        'WeChat pay order returned unexpected state',
        feature: 'payment',
        action: 'wechat_submit_order',
        traceId: traceId,
      );
      _finalizePaymentFailure(
        session: session,
        message: "获取支付信息失败",
        action: 'wechat_submit_order',
      );
    }
  }

  // 支付宝支付
  Future<void> _alipay(
    int id,
    int payOrderId,
    String tradeNo, {
    required String traceId,
    required String sessionId,
  }) async {
    final session = _paymentSessionGuard.activeSession;
    if (session == null || session.sessionId != sessionId) {
      AppLogger.warn(
        'Abort alipay for inactive session',
        feature: 'payment',
        action: 'alipay_session_inactive',
        traceId: traceId,
      );
      return;
    }

    final isInstalled = await _alipayGateway.isInstalled();
    if (!isInstalled) {
      AppLogger.warn(
        'AliPay is not installed',
        feature: 'payment',
        action: 'alipay_check_install',
        traceId: traceId,
      );
      _finalizePaymentFailure(
        session: session,
        message: "未安装支付宝",
        action: 'alipay_check_install',
      );
      return;
    }

    final submitResult = await _submitPayOrderWithPolicyUseCase(
      payOrderId: payOrderId,
      method: PaymentMethod.alipay,
      traceId: traceId,
    );
    final response = submitResult.response;
    if (!submitResult.isSuccessful || response == null) {
      final backendMsg = response?.msg;
      final msg = submitResult.errorMessage ??
          ((backendMsg != null && backendMsg.isNotEmpty)
              ? backendMsg
              : "创建订单失败");
      AppLogger.warn(
        'Submit alipay order failed',
        feature: 'payment',
        action: 'alipay_submit_order',
        traceId: traceId,
        data: {'message': msg},
      );
      if (msg.contains('证书文件') || msg.contains('CUSTOM_ERROR')) {
        _finalizePaymentFailure(
          session: session,
          message: '支付宝支付通道暂不可用，请先选择微信支付',
          action: 'alipay_submit_order',
        );
      } else {
        _finalizePaymentFailure(
          session: session,
          message: msg,
          action: 'alipay_submit_order',
        );
      }
      return;
    }

    final payString = response.data?.displayContent ?? "";
    final result = await _alipayGateway.pay(payString);

    try {
      if (result['resultStatus'] == '9000') {
        AppLogger.info(
          'AliPay payment callback success',
          feature: 'payment',
          action: 'alipay_callback',
          traceId: traceId,
        );
        await _finalizePaymentSuccess(
          session: session,
          action: 'alipay_callback',
        );
      } else {
        final memo = result['memo'] ?? "支付失败";
        AppLogger.warn(
          'AliPay payment callback failed',
          feature: 'payment',
          action: 'alipay_callback',
          traceId: traceId,
          data: {'memo': '$memo'},
        );
        _finalizePaymentFailure(
          session: session,
          message: '$memo',
          action: 'alipay_callback',
        );
      }
    } catch (e, stackTrace) {
      AppLogger.error(
        'AliPay callback parse exception',
        feature: 'payment',
        action: 'alipay_callback',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      _finalizePaymentFailure(
        session: session,
        message: "解析支付结果异常",
        action: 'alipay_callback',
      );
    }
  }

  Future<void> _finalizePaymentSuccess({
    required PaymentSession session,
    required String action,
  }) async {
    final marked = _paymentSessionGuard.markResolved(session.sessionId);
    if (!marked) {
      AppLogger.warn(
        'Ignore duplicate payment success finalization',
        feature: 'payment',
        action: '${action}_dedupe',
        traceId: session.traceId,
        data: {'payOrderId': session.payOrderId},
      );
      return;
    }

    currentTraceId = session.traceId;
    AppLogger.info(
      'Payment session resolved success',
      feature: 'payment',
      action: action,
      traceId: session.traceId,
      data: {'payOrderId': session.payOrderId},
    );
    await _handlePaymentSuccess(
      session.payOrderId,
      '${session.relatedId}',
      traceId: session.traceId,
    );
    isPaySuccess.value = true;
    _paymentSessionGuard.finish(session.sessionId);
  }

  void _finalizePaymentFailure({
    required PaymentSession session,
    required String message,
    required String action,
  }) {
    final marked = _paymentSessionGuard.markResolved(session.sessionId);
    if (!marked) {
      AppLogger.warn(
        'Ignore duplicate payment failure finalization',
        feature: 'payment',
        action: '${action}_dedupe',
        traceId: session.traceId,
        data: {'payOrderId': session.payOrderId, 'message': message},
      );
      return;
    }

    currentTraceId = session.traceId;
    AppLogger.info(
      'Payment session resolved failure',
      feature: 'payment',
      action: action,
      traceId: session.traceId,
      data: {'payOrderId': session.payOrderId, 'message': message},
    );
    _handlePaymentFailure(message, traceId: session.traceId);
    _paymentSessionGuard.finish(session.sessionId);
  }

  // 支付成功处理 - 参数顺序和类型与1.txt保持一致
  Future<void> _handlePaymentSuccess(
    int payOrderId,
    String tradeNo, {
    required String traceId,
  }) async {
    AppLogger.info(
      'Payment marked as success',
      feature: 'payment',
      action: 'mark_success',
      traceId: traceId,
      data: {
        'payOrderId': payOrderId,
        'tradeNo': tradeNo,
      },
    );

      debugPrint("支付成功处理: payOrderId=$payOrderId, tradeNo=$tradeNo");

        Get.dialog(const ConfirmationDialog(
          content: "支付成功！",
          title: "提示",
          isOneButton: true,
          confirmText: "确定",
        ));
  }

  // 支付失败处理
  void _handlePaymentFailure(String message, {String? traceId}) {
    AppLogger.warn(
      'Payment marked as failure',
      feature: 'payment',
      action: 'mark_failure',
      traceId: traceId ?? currentTraceId,
      data: {'message': message},
    );
    debugPrint("支付失败: $message");
    Get.dialog(ConfirmationDialog(
      content: message,
      title: "支付失败",
      isOneButton: true,
      confirmText: "确定",
    ));
  }

  Future<void> _registerWechatApiIfNeeded(
    String appId, {
    String? traceId,
  }) async {
    final normalizedAppId = appId.trim();
    if (normalizedAppId.isEmpty || _registeredWechatAppId == normalizedAppId) return;
    final ok = await _wechatGateway.registerApi(
      appId: normalizedAppId,
      universalLink: _wechatUniversalLink,
    );
    if (ok) {
      _registeredWechatAppId = normalizedAppId;
    }
    AppLogger.info(
      'Register wechat api',
      feature: 'payment',
      action: 'register_wechat_api',
      traceId: traceId ?? currentTraceId,
      data: {
        'appId': normalizedAppId,
        'success': ok,
      },
    );
    debugPrint("register wechat api appId=$normalizedAppId success=$ok");
  }

  String _readPayField(dynamic source, List<String> keys) {
    if (source is! Map) return '';
    for (final key in keys) {
      final value = source[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }
}