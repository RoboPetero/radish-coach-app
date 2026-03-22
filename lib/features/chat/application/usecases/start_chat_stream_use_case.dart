import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/application/services/chat_quota_service.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_stream_repository.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';

class StartChatStreamUseCase {
  final ChatStreamRepository _repository;
  final ChatQuotaService _chatQuotaService;

  StartChatStreamUseCase(
    this._repository, {
    ChatQuotaService? chatQuotaService,
  }) : _chatQuotaService = chatQuotaService ?? ChatQuotaService();

  Future<AppResult<Stream<String>>> call({
    required ChatReq request,
    required String botId,
    required String traceId,
  }) async {
    final quotaStatus = await _chatQuotaService.getStatus();
    if (quotaStatus.isExceeded) {
      AppLogger.warn(
        'Chat blocked by per-account quota',
        feature: 'chat',
        action: 'use_case_quota_block',
        traceId: traceId,
        data: {
          'accountKey': quotaStatus.accountKey,
          'used': quotaStatus.used,
          'limit': quotaStatus.limit,
        },
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.business(
          '当前账号对话次数已达上限（${quotaStatus.limit}次），请联系管理员调整配置',
          code: 'CHAT_QUOTA_EXCEEDED',
          context: {
            'accountKey': quotaStatus.accountKey,
            'used': quotaStatus.used,
            'limit': quotaStatus.limit,
          },
        ),
      );
    }

    AppLogger.info(
      'Start chat stream use case',
      feature: 'chat',
      action: 'use_case_start_stream',
      traceId: traceId,
      data: {
        'messageCount': request.messages?.length ?? 0,
        'botIdReady': botId.isNotEmpty,
        'quotaEnabled': quotaStatus.enabled,
        'quotaUsed': quotaStatus.used,
        'quotaLimit': quotaStatus.limit,
      },
    );
    final result = await _repository.createChatCompletionStream(
      request: request,
      botId: botId,
      traceId: traceId,
    );
    if (result is AppSuccess<Stream<String>>) {
      try {
        final consumed = await _chatQuotaService.increaseUsage();
        AppLogger.info(
          'Chat quota usage increased',
          feature: 'chat',
          action: 'use_case_quota_consume',
          traceId: traceId,
          data: {
            'accountKey': consumed.accountKey,
            'used': consumed.used,
            'limit': consumed.limit,
            'remaining': consumed.remaining,
          },
        );
      } catch (e, stackTrace) {
        AppLogger.error(
          'Failed to increase chat quota usage',
          feature: 'chat',
          action: 'use_case_quota_consume',
          traceId: traceId,
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
    return result;
  }
}
