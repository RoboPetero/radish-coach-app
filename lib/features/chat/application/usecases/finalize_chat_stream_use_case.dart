import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_history_repository.dart';

class FinalizeChatStreamUseCase {
  final ChatHistoryRepository _chatHistoryRepository;

  FinalizeChatStreamUseCase(this._chatHistoryRepository);

  Future<AppResult<void>> call({
    required String? actionId,
    required String actionName,
    required String userMessage,
    required String serverMessage,
    required String answerTimestamp,
    required String traceId,
  }) async {
    try {
      await _chatHistoryRepository.saveCompletedChat(
        actionId: actionId,
        actionName: actionName,
        userMessage: userMessage,
        serverMessage: serverMessage,
        answerTimestamp: answerTimestamp,
      );
      AppLogger.info(
        'Finalize chat stream success',
        feature: 'chat',
        action: 'finalize_stream',
        traceId: traceId,
      );
      return AppSuccess<void>(data: null, traceId: traceId);
    } catch (e, stackTrace) {
      AppLogger.error(
        'Finalize chat stream failed',
        feature: 'chat',
        action: 'finalize_stream',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure<void>(
        traceId: traceId,
        error: AppError.unknown(
          '保存聊天记录失败',
          code: 'CHAT_FINALIZE_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: {
            'actionId': actionId ?? '',
            'actionName': actionName,
          },
        ),
      );
    }
  }
}
