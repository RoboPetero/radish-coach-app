import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:radish_coach_app/config/coze_chat_config.dart';
import 'package:radish_coach_app/core/error/app_error.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/domain/models/chat_completion_snapshot.dart';
import 'package:radish_coach_app/features/chat/domain/repositories/chat_stream_repository.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';
import 'package:radish_coach_app/util/network/http_util.dart';

class ChatStreamRepositoryImpl implements ChatStreamRepository {
  static const String _chatPath = '/v3/chat';
  static const String _conversationMessageListPath =
      '/v1/conversation/message/list';
  final Dio _dio = Dio();

  @override
  Future<AppResult<Stream<String>>> createChatCompletionStream({
    required ChatReq request,
    required String botId,
    required String traceId,
  }) async {
    final String authToken = CozeChatConfig.authToken;
    final String resolvedBotId = botId.trim().isNotEmpty
        ? botId.trim()
        : CozeChatConfig.defaultBotId.trim();

    if (authToken.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '缺少扣子 Token，请先配置 COZE_API_TOKEN 或 COZE_SERVICE_TOKEN',
          code: 'COZE_TOKEN_MISSING',
        ),
      );
    }
    if (resolvedBotId.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '缺少扣子 Bot ID，请先选择动作或配置默认 Bot',
          code: 'COZE_BOT_ID_MISSING',
        ),
      );
    }

    try {
      final String url = _appendConversationIdQuery(
        _joinUrl(CozeChatConfig.apiBaseUrl, _chatPath),
        request.conversationId,
      );
      final Map<String, dynamic> payload = _buildCozePayload(
        request: request,
        botId: resolvedBotId,
      );
      AppLogger.info(
        'Create chat stream request',
        feature: 'chat',
        action: 'repository_create_stream',
        traceId: traceId,
        data: {
          'messageCount': request.messages?.length ?? 0,
          'hasBotId': resolvedBotId.isNotEmpty,
          'hasConversationId': (request.conversationId ?? '').trim().isNotEmpty,
          'conversationInQuery': true,
        },
      );
      final dynamic response = await MyHttpUtil().post(
        url,
        data: payload,
        needToken: false,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Authorization': 'Bearer $authToken',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response is! ResponseBody) {
        return AppFailure(
          traceId: traceId,
          error: AppError.unknown(
            '聊天服务返回异常',
            code: 'CHAT_STREAM_INVALID_RESPONSE',
            context: {'runtimeType': '${response.runtimeType}'},
          ),
        );
      }

      final stream =
          response.stream.map((Uint8List data) => utf8.decode(data, allowMalformed: true));
      return AppSuccess<Stream<String>>(data: stream, traceId: traceId);
    } on DioException catch (e, stackTrace) {
      final statusCode = e.response?.statusCode;
      final body = e.response?.data?.toString() ?? '';
      final bool isAuthError =
          statusCode == 401 || statusCode == 403 || body.contains('4101');
      final String userMessage = isAuthError
          ? 'Coze 鉴权失败，请检查 COZE_SERVICE_TOKEN/COZE_API_TOKEN 是否有效'
          : '聊天请求失败，请稍后重试';
      AppLogger.error(
        'Failed to create chat completion stream',
        feature: 'chat',
        action: 'repository_create_stream',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.network(
          userMessage,
          code: isAuthError ? 'COZE_AUTH_FAILED' : 'CHAT_STREAM_CREATE_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: {
            'messageCount': request.messages?.length ?? 0,
            'botIdReady': resolvedBotId.isNotEmpty,
            'statusCode': statusCode,
            'response': body,
          },
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Failed to create chat completion stream',
        feature: 'chat',
        action: 'repository_create_stream',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.network(
          '聊天请求失败，请稍后重试',
          code: 'CHAT_STREAM_CREATE_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: {
            'messageCount': request.messages?.length ?? 0,
            'botIdReady': resolvedBotId.isNotEmpty,
          },
        ),
      );
    }
  }

  @override
  Future<AppResult<ChatCompletionSnapshot?>> fetchChatCompletionSnapshot({
    required String conversationId,
    String? chatId,
    required String traceId,
  }) async {
    final String authToken = CozeChatConfig.authToken.trim();
    final String normalizedConversationId = conversationId.trim();
    final String normalizedChatId = (chatId ?? '').trim();

    if (authToken.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '缺少扣子 Token，请先配置 COZE_API_TOKEN 或 COZE_SERVICE_TOKEN',
          code: 'COZE_TOKEN_MISSING',
        ),
      );
    }
    if (normalizedConversationId.isEmpty) {
      return AppFailure(
        traceId: traceId,
        error: AppError.validation(
          '缺少 conversation_id，无法补拉对话结果',
          code: 'COZE_CONVERSATION_ID_MISSING',
        ),
      );
    }

    final String url = _appendConversationIdQuery(
      _joinUrl(CozeChatConfig.apiBaseUrl, _conversationMessageListPath),
      normalizedConversationId,
    );
    try {
      final Response<dynamic> response = await _dio.post(
        url,
        data: <String, dynamic>{
          'order': 'desc',
          'limit': 50,
          if (normalizedChatId.isNotEmpty) 'chat_id': normalizedChatId,
        },
        options: Options(
          headers: <String, dynamic>{
            'Authorization': 'Bearer $authToken',
            'Content-Type': 'application/json',
          },
        ),
      );
      final ChatCompletionSnapshot? snapshot = _parseChatCompletionSnapshot(
        response.data,
        requestedConversationId: normalizedConversationId,
        requestedChatId: normalizedChatId,
      );
      return AppSuccess<ChatCompletionSnapshot?>(
        data: snapshot,
        traceId: traceId,
      );
    } on DioException catch (e, stackTrace) {
      AppLogger.error(
        'Failed to fetch chat completion snapshot',
        feature: 'chat',
        action: 'repository_fetch_completion_snapshot',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.network(
          '补拉对话结果失败，请稍后重试',
          code: 'CHAT_COMPLETION_SNAPSHOT_FETCH_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: <String, dynamic>{
            'conversationId': normalizedConversationId,
            'chatId': normalizedChatId,
            'statusCode': e.response?.statusCode,
            'response': e.response?.data?.toString(),
          },
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Failed to fetch chat completion snapshot',
        feature: 'chat',
        action: 'repository_fetch_completion_snapshot',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
      return AppFailure(
        traceId: traceId,
        error: AppError.network(
          '补拉对话结果失败，请稍后重试',
          code: 'CHAT_COMPLETION_SNAPSHOT_FETCH_FAILED',
          cause: e,
          stackTrace: stackTrace,
          context: <String, dynamic>{
            'conversationId': normalizedConversationId,
            'chatId': normalizedChatId,
          },
        ),
      );
    }
  }

  Map<String, dynamic> _buildCozePayload({
    required ChatReq request,
    required String botId,
  }) {
    final List<Map<String, dynamic>> additionalMessages = (request.messages ?? <Messages>[])
        .where((Messages item) => (item.content ?? '').trim().isNotEmpty)
        .map((Messages item) {
      final String role = (item.role ?? 'user').toLowerCase().trim();
      final bool isAssistant = role == 'assistant';
      return <String, dynamic>{
        'role': isAssistant ? 'assistant' : 'user',
        'type': isAssistant ? 'answer' : 'question',
        'content': item.content!.trim(),
        'content_type': 'text',
      };
    }).toList();

    final payload = <String, dynamic>{
      'bot_id': botId,
      'user_id': _resolveUserId(request),
      'stream': request.stream ?? true,
      'auto_save_history': true,
    };
    if (additionalMessages.isNotEmpty) {
      payload['additional_messages'] = additionalMessages;
    }
    if (request.variables != null) {
      payload['custom_variables'] = <String, dynamic>{
        if ((request.variables?.uid ?? '').trim().isNotEmpty)
          'uid': request.variables!.uid!.trim(),
        if ((request.variables?.name ?? '').trim().isNotEmpty)
          'name': request.variables!.name!.trim(),
      };
    }
    return payload;
  }

  String _joinUrl(String baseUrl, String path) {
    final String normalizedBase = baseUrl.trim();
    if (normalizedBase.endsWith('/')) {
      return '${normalizedBase.substring(0, normalizedBase.length - 1)}$path';
    }
    return '$normalizedBase$path';
  }

  String _appendConversationIdQuery(String url, String? conversationId) {
    final String normalizedConversationId = (conversationId ?? '').trim();
    if (normalizedConversationId.isEmpty) {
      return url;
    }
    final Uri uri = Uri.parse(url);
    final Map<String, String> queryParameters =
        Map<String, String>.from(uri.queryParameters);
    queryParameters['conversation_id'] = normalizedConversationId;
    return uri.replace(queryParameters: queryParameters).toString();
  }

  String _resolveUserId(ChatReq request) {
    final String uid = (request.variables?.uid ?? '').trim();
    if (uid.isNotEmpty) {
      return uid;
    }
    final String chatId = (request.chatId ?? '').trim();
    if (chatId.isNotEmpty) {
      return chatId;
    }
    return 'radish_${DateTime.now().millisecondsSinceEpoch}';
  }

  ChatCompletionSnapshot? _parseChatCompletionSnapshot(
    dynamic body, {
    required String requestedConversationId,
    required String requestedChatId,
  }) {
    if (body is! Map) {
      return null;
    }
    final dynamic rawData = body['data'];
    if (rawData is! List) {
      return null;
    }

    final List<Map<String, dynamic>> messages = rawData
        .whereType<Map>()
        .map((Map item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    if (messages.isEmpty) {
      return null;
    }

    String effectiveChatId = requestedChatId;
    if (effectiveChatId.isEmpty) {
      for (final Map<String, dynamic> item in messages) {
        final String candidate = (item['chat_id'] ?? '').toString().trim();
        if (candidate.isNotEmpty) {
          effectiveChatId = candidate;
          break;
        }
      }
    }
    if (effectiveChatId.isEmpty) {
      return null;
    }

    final Iterable<Map<String, dynamic>> answerMessages = messages.where(
      (Map<String, dynamic> item) {
        final String itemChatId = (item['chat_id'] ?? '').toString().trim();
        final String role = (item['role'] ?? '').toString().trim().toLowerCase();
        final String type = (item['type'] ?? '').toString().trim().toLowerCase();
        return itemChatId == effectiveChatId &&
            role == 'assistant' &&
            type == 'answer';
      },
    );

    final List<Map<String, dynamic>> orderedAnswerMessages =
        answerMessages.toList(growable: false).reversed.toList(growable: false);
    if (orderedAnswerMessages.isEmpty) {
      return null;
    }

    final String answerText = orderedAnswerMessages
        .map((Map<String, dynamic> item) => (item['content'] ?? '').toString())
        .where((String value) => value.trim().isNotEmpty)
        .join();
    if (answerText.trim().isEmpty) {
      return null;
    }

    final String resolvedConversationId = orderedAnswerMessages
        .map(
          (Map<String, dynamic> item) =>
              (item['conversation_id'] ?? '').toString().trim(),
        )
        .firstWhere(
          (String value) => value.isNotEmpty,
          orElse: () => requestedConversationId,
        );

    return ChatCompletionSnapshot(
      conversationId: resolvedConversationId,
      chatId: effectiveChatId,
      answerText: answerText,
    );
  }
}
