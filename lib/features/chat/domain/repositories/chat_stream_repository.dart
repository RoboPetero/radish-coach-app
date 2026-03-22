import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/models/chat_completion_snapshot.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';

abstract class ChatStreamRepository {
  Future<AppResult<Stream<String>>> createChatCompletionStream({
    required ChatReq request,
    required String botId,
    required String traceId,
  });

  Future<AppResult<ChatCompletionSnapshot?>> fetchChatCompletionSnapshot({
    required String conversationId,
    String? chatId,
    required String traceId,
  });
}
