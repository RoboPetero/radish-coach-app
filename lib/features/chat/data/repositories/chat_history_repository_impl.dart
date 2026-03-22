import 'package:radish_coach_app/features/chat/domain/repositories/chat_history_repository.dart';
import 'package:radish_coach_app/util/sql/DatabaseHelper.dart';

class ChatHistoryRepositoryImpl implements ChatHistoryRepository {
  final DatabaseHelper _databaseHelper;

  ChatHistoryRepositoryImpl({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper();

  @override
  Future<List<int>> saveChatWithGeneratedActionId({
    required String actionName,
    required String parseResult,
    required String userMessage,
    required String serverMessage,
    required String askTimestamp,
    String? videoPath,
  }) async {
    return _databaseHelper.saveChatToDatabaseWithId(
      actionName,
      parseResult,
      userMessage,
      serverMessage,
      askTimestamp,
      videoPath: videoPath,
    );
  }

  @override
  Future<void> saveCompletedChat({
    required String? actionId,
    required String actionName,
    required String userMessage,
    required String serverMessage,
    required String answerTimestamp,
  }) async {
    await _databaseHelper.saveChatToDatabase(
      actionId,
      actionName,
      '{"status": "completed"}',
      userMessage,
      serverMessage,
      answerTimestamp,
      videoPath: '',
    );
  }

  @override
  Future<void> updateChatRecord({
    required int messageId,
    required String parseResult,
    required String serverMessage,
    required String answerTimestamp,
    String? videoPath,
  }) async {
    await _databaseHelper.updateChatInDatabase(
      messageId,
      parseResult,
      serverMessage,
      answerTimestamp,
      videoPath: videoPath,
    );
  }
}
