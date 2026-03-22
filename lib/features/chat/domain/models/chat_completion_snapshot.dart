class ChatCompletionSnapshot {
  const ChatCompletionSnapshot({
    required this.conversationId,
    required this.chatId,
    required this.answerText,
  });

  final String conversationId;
  final String chatId;
  final String answerText;
}
