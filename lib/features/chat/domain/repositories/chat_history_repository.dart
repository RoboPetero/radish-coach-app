abstract class ChatHistoryRepository {
  Future<List<int>> saveChatWithGeneratedActionId({
    required String actionName,
    required String parseResult,
    required String userMessage,
    required String serverMessage,
    required String askTimestamp,
    String? videoPath,
  });

  Future<void> saveCompletedChat({
    required String? actionId,
    required String actionName,
    required String userMessage,
    required String serverMessage,
    required String answerTimestamp,
  });

  Future<void> updateChatRecord({
    required int messageId,
    required String parseResult,
    required String serverMessage,
    required String answerTimestamp,
    String? videoPath,
  });
}
