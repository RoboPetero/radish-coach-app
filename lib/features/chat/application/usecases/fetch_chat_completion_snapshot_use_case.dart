import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/models/chat_completion_snapshot.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_stream_repository.dart';

class FetchChatCompletionSnapshotUseCase {
  FetchChatCompletionSnapshotUseCase(this._repository);

  final ChatStreamRepository _repository;

  Future<AppResult<ChatCompletionSnapshot?>> call({
    required String conversationId,
    String? chatId,
    required String traceId,
  }) async {
    AppLogger.info(
      'Fetch chat completion snapshot',
      feature: 'chat',
      action: 'use_case_fetch_completion_snapshot',
      traceId: traceId,
      data: {
        'hasConversationId': conversationId.trim().isNotEmpty,
        'hasChatId': (chatId ?? '').trim().isNotEmpty,
      },
    );
    return _repository.fetchChatCompletionSnapshot(
      conversationId: conversationId,
      chatId: chatId,
      traceId: traceId,
    );
  }
}
