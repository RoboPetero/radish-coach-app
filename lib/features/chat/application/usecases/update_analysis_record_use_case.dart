import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_history_repository.dart';

class UpdateAnalysisRecordUseCase {
  final ChatHistoryRepository _chatHistoryRepository;

  UpdateAnalysisRecordUseCase(this._chatHistoryRepository);

  Future<AppResult<void>> call({
    required int messageId,
    required String parseResult,
    required String serverMessage,
    required String answerTimestamp,
    String? videoPath,
    required String traceId,
  }) async {
    try {
      await _chatHistoryRepository.updateChatRecord(
        messageId: messageId,
        parseResult: parseResult,
        serverMessage: serverMessage,
        answerTimestamp: answerTimestamp,
        videoPath: videoPath,
      );
      AppLogger.info(
        'Update analysis record success',
        feature: 'chat',
        action: 'update_analysis_record',
        traceId: traceId,
        data: {'messageId': messageId},
      );
      return AppSuccess<void>(data: null, traceId: traceId);
    } catch (e, stackTrace) {
      AppLogger.error(
        'Update analysis record failed',
        feature: 'chat',
        action: 'update_analysis_record',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
        data: {'messageId': messageId},
      );
      return AppFailure<void>(
        traceId: traceId,
        error: AppError.unknown(
          '更新分析记录失败',
          code: 'ANALYSIS_RECORD_UPDATE_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: {'messageId': messageId},
        ),
      );
    }
  }
}
