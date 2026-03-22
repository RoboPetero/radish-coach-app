class ChatFinalizeContext {
  final String actionName;
  final bool shouldPersist;

  const ChatFinalizeContext({
    required this.actionName,
    required this.shouldPersist,
  });
}

class BuildChatFinalizeContextUseCase {
  static const String _defaultActionName = '请选择动作';
  static const String _skipPersistUserMessage = '你是谁';

  ChatFinalizeContext call({
    required Iterable<String> movementNames,
    required String? userMessage,
  }) {
    final names = movementNames
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final actionName =
        names.isEmpty ? _defaultActionName : names.reversed.join('/');
    final shouldPersist = userMessage != _skipPersistUserMessage;
    return ChatFinalizeContext(
      actionName: actionName,
      shouldPersist: shouldPersist,
    );
  }
}
