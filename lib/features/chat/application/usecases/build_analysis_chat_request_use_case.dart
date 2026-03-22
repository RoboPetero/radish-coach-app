import 'package:radish_coach_app/model/req/chat_req.dart';

class BuildAnalysisChatRequestUseCase {
  ChatReq call({
    required String chatId,
    required String? summary,
  }) {
    return ChatReq(
      chatId: chatId,
      stream: true,
      detail: false,
      variables: Variables(uid: chatId, name: '金牌运动教练'),
      messages: [Messages(content: summary, role: 'user')],
    );
  }
}
