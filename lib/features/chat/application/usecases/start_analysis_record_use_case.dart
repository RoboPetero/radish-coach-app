import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_history_repository.dart';

class AnalysisRecordIds {
  final int actionId;
  final int messageId;

  const AnalysisRecordIds({
    required this.actionId,
    required this.messageId,
  });
}

class StartAnalysisRecordUseCase {
  final ChatHistoryRepository _chatHistoryRepository;

  StartAnalysisRecordUseCase(this._chatHistoryRepository);

  Future<AppResult<AnalysisRecordIds>> call({
    required String actionName,
    required String askTimestamp,
    String? videoPath,
    required String traceId,
  }) async {
    try {
      final ids = await _chatHistoryRepository.saveChatWithGeneratedActionId(
        actionName: actionName,
        parseResult: '{"status": "processing"}',
        userMessage: '视频分析请求',
        serverMessage: '分析中...',
        askTimestamp: askTimestamp,
        videoPath: videoPath,
      );

      if (ids.length < 2) {
        return AppFailure(
          traceId: traceId,
          error: AppError.unknown(
            '初始化分析记录失败',
            code: 'ANALYSIS_RECORD_INVALID_IDS',
            context: {'idsLength': ids.length},
          ),
        );
      }

      final result = AnalysisRecordIds(
        actionId: ids[0],
        messageId: ids[1],
      );

      AppLogger.info(
        'Start analysis record success',
        feature: 'chat',
        action: 'start_analysis_record',
        traceId: traceId,
        data: {
          'actionId': result.actionId,
          'messageId': result.messageId,
        },
      );
      return AppSuccess(data: result, traceId: traceId);
    } catch (e, stackTrace) {
      AppLogger.error(
        'Start analysis record failed',
        feature: 'chat',
        action: 'start_analysis_record',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.unknown(
          '创建分析记录失败',
          code: 'ANALYSIS_RECORD_CREATE_FAILED',
          cause: e,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
