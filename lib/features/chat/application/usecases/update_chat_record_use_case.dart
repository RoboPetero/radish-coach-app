import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_history_repository.dart';

class UpdateChatRecordUseCase {
  final ChatHistoryRepository _chatHistoryRepository;

  UpdateChatRecordUseCase(this._chatHistoryRepository);

  Future<AppResult<void>> call({
    required int messageId,
    required String serverMessage,
    required bool isError,
    required String answerTimestamp,
    String? videoPath,
    required String traceId,
  }) async {
    try {
      await _chatHistoryRepository.updateChatRecord(
        messageId: messageId,
        parseResult: isError ? '{"error": "解析失败"}' : '',
        serverMessage: serverMessage,
        answerTimestamp: answerTimestamp,
        videoPath: videoPath,
      );
      AppLogger.info(
        'Update chat record success',
        feature: 'chat',
        action: 'update_chat_record',
        traceId: traceId,
        data: {'messageId': messageId, 'isError': isError},
      );
      return AppSuccess<void>(data: null, traceId: traceId);
    } catch (e, stackTrace) {
      AppLogger.error(
        'Update chat record failed',
        feature: 'chat',
        action: 'update_chat_record',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
        data: {'messageId': messageId, 'isError': isError},
      );
      return AppFailure<void>(
        traceId: traceId,
        error: AppError.unknown(
          '更新聊天记录失败',
          code: 'CHAT_RECORD_UPDATE_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: {
            'messageId': messageId,
            'isError': isError,
          },
        ),
      );
    }
  }
}
