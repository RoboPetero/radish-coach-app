import 'dart:convert';

import 'package:radish_coach_app/core/logging/app_logger.dart';

class ChatStreamPayloadParser {
  ChatStreamPayloadParser({
    this.allowAnyAssistantType = false,
  });

  String _pending = '';
  String? _eventName;
  String? _eventData;
  bool _done = false;
  bool _hasError = false;
  String? _latestConversationId;
  String? _latestChatId;
  final Set<String> _cozeDeltaMessageIds = <String>{};
  final Map<String, String> _deltaContentBuffer = <String, String>{};
  final Set<String> _suppressedMessageIds = <String>{};
  final Set<String> _processedCompletedIds = <String>{};
  bool _postDoneAnswerDelivered = false;
  final bool allowAnyAssistantType;
  static final RegExp _planTagPattern =
      RegExp(r'\[PLAN\].*?\[/PLAN\]', dotAll: true, caseSensitive: false);
  static const Set<String> _cozeInternalTypes = <String>{
    'knowledge',
    'knowledge_recall',
    'verbose',
    'function_call',
    'tool_response',
    'tool_output',
    'follow_up',
  };

  bool get isDone => _done;
  bool get hasError => _hasError;
  String? get latestConversationId => _latestConversationId;
  String? get latestChatId => _latestChatId;

  List<String> consume(
    String payload, {
    String? traceId,
  }) {
    _pending += payload;
    final contents = <String>[];
    while (true) {
      final int newlineIndex = _pending.indexOf('\n');
      if (newlineIndex < 0) {
        break;
      }
      String line = _pending.substring(0, newlineIndex);
      _pending = _pending.substring(newlineIndex + 1);
      if (line.endsWith('\r')) {
        line = line.substring(0, line.length - 1);
      }

      if (line.trim().isEmpty) {
        _flushEvent(contents, traceId: traceId);
        continue;
      }

      if (line.startsWith('event:')) {
        _eventName = line.substring(6).trim();
        continue;
      }
      if (line.startsWith('data:')) {
        final String part = line.substring(5).trim();
        _eventData = _eventData == null ? part : '${_eventData!}\n$part';
      }
    }
    return contents;
  }

  void reset() {
    _pending = '';
    _eventName = null;
    _eventData = null;
    _done = false;
    _hasError = false;
    _latestConversationId = null;
    _latestChatId = null;
    _cozeDeltaMessageIds.clear();
    _deltaContentBuffer.clear();
    _suppressedMessageIds.clear();
    _processedCompletedIds.clear();
    _postDoneAnswerDelivered = false;
  }

  void _flushEvent(
    List<String> contents, {
    String? traceId,
  }) {
    if (_eventName == null && _eventData == null) {
      return;
    }
    final event = (_eventName ?? '').trim();
    final data = (_eventData ?? '').trim();
    _eventName = null;
    _eventData = null;

    if (event == 'done' || data == '[DONE]') {
      _done = true;
      return;
    }
    if (event == 'error' || event == 'conversation.chat.failed') {
      _hasError = true;
      return;
    }

    if (_done && _postDoneAnswerDelivered) {
      return;
    }

    try {
      if (data.isEmpty) {
        return;
      }
      _tryCaptureIdentifiers(data, eventName: event);

      // Old OpenAI style stream payload (no event line).
      if (event.isEmpty) {
        final content = _tryParseOpenAiContent(data);
        if (content != null && content.isNotEmpty) {
          contents.add(content);
        }
        return;
      }

      // Coze stream payload.
      if (event == 'conversation.message.delta' ||
          event == 'conversation.message.completed') {
        final dynamic decoded = json.decode(data);
        if (decoded is! Map) {
          return;
        }
        final String content = (decoded['content'] ?? '').toString();
        if (content.isEmpty) {
          return;
        }
        final bool hasPlanTag = _containsPlanTag(content);
        if (!hasPlanTag && !_shouldRenderCozeAssistantAnswer(decoded)) {
          return;
        }

        final String messageId = (decoded['id'] ?? '').toString().trim();
        if (event == 'conversation.message.delta') {
          if (messageId.isNotEmpty) {
            if (_suppressedMessageIds.contains(messageId)) {
              return;
            }
            final bool isFirstDelta =
                !_cozeDeltaMessageIds.contains(messageId);
            _cozeDeltaMessageIds.add(messageId);
            final String? existing = _deltaContentBuffer[messageId];
            if (existing != null ||
                (isFirstDelta && content.trimLeft().startsWith('{'))) {
              final String accumulated = (existing ?? '') + content;
              final String trimmed = accumulated.trimLeft();
              if (trimmed.length < 2 && trimmed.startsWith('{')) {
                _deltaContentBuffer[messageId] = accumulated;
                return;
              }
              if (trimmed.startsWith('{"')) {
                _suppressedMessageIds.add(messageId);
                _deltaContentBuffer.remove(messageId);
                return;
              }
              _deltaContentBuffer.remove(messageId);
              if (existing != null && existing.isNotEmpty) {
                contents.add(existing);
              }
            }
          }
          contents.add(content);
          return;
        }

        if (messageId.isNotEmpty && _suppressedMessageIds.contains(messageId)) {
          return;
        }
        if (messageId.isNotEmpty && _cozeDeltaMessageIds.contains(messageId)) {
          return;
        }
        if (messageId.isNotEmpty &&
            _processedCompletedIds.contains(messageId)) {
          return;
        }
        if (content.trimLeft().startsWith('{"')) {
          return;
        }
        if (messageId.isNotEmpty) {
          _processedCompletedIds.add(messageId);
        }
        contents.add(content);
        if (_done) {
          _postDoneAnswerDelivered = true;
        }
        return;
      }

      // Fallback for planner streams: some payloads wrap message content in
      // other events/shapes. Only recover content that actually carries PLAN.
      if (allowAnyAssistantType) {
        final String? recovered = _tryRecoverPlanContent(data);
        if (recovered != null && recovered.isNotEmpty) {
          contents.add(recovered);
        }
      }
    } catch (e, stackTrace) {
      AppLogger.warn(
        'Failed to parse chat stream payload segment',
        feature: 'chat',
        action: 'parse_stream_payload',
        traceId: traceId,
        data: {'error': '$e'},
      );
      AppLogger.error(
        'Chat stream payload parse exception',
        feature: 'chat',
        action: 'parse_stream_payload',
        traceId: traceId,
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  void _tryCaptureIdentifiers(
    String data, {
    required String eventName,
  }) {
    try {
      final dynamic decoded = json.decode(data);
      final String conversationId = _extractConversationIdFromDecoded(decoded);
      if (conversationId.isNotEmpty) {
        _latestConversationId = conversationId;
      }
      final String chatId = _extractChatIdFromDecoded(
        decoded,
        eventName: eventName,
      );
      if (chatId.isNotEmpty) {
        _latestChatId = chatId;
      }
    } catch (_) {
      // ignore non-json data segments
    }
  }

  String _extractConversationIdFromDecoded(dynamic decoded) {
    if (decoded is Map) {
      final String direct = (decoded['conversation_id'] ?? '').toString().trim();
      if (direct.isNotEmpty) {
        return direct;
      }
      final String fromData = _extractConversationIdFromDecoded(decoded['data']);
      if (fromData.isNotEmpty) {
        return fromData;
      }
      final String fromChat = _extractConversationIdFromDecoded(decoded['chat']);
      if (fromChat.isNotEmpty) {
        return fromChat;
      }
      final String fromMessage =
          _extractConversationIdFromDecoded(decoded['message']);
      if (fromMessage.isNotEmpty) {
        return fromMessage;
      }
      for (final dynamic value in decoded.values) {
        final String nested = _extractConversationIdFromDecoded(value);
        if (nested.isNotEmpty) {
          return nested;
        }
      }
      return '';
    }
    if (decoded is List) {
      for (final dynamic item in decoded) {
        final String nested = _extractConversationIdFromDecoded(item);
        if (nested.isNotEmpty) {
          return nested;
        }
      }
      return '';
    }
    if (decoded is String && decoded.contains('conversation_id')) {
      try {
        final dynamic nestedDecoded = json.decode(decoded);
        return _extractConversationIdFromDecoded(nestedDecoded);
      } catch (_) {
        return '';
      }
    }
    return '';
  }

  String _extractChatIdFromDecoded(
    dynamic decoded, {
    required String eventName,
  }) {
    if (decoded is Map) {
      final String direct = (decoded['chat_id'] ?? '').toString().trim();
      if (direct.isNotEmpty) {
        return direct;
      }
      if (eventName.startsWith('conversation.chat.')) {
        final String fromEventId = (decoded['id'] ?? '').toString().trim();
        if (fromEventId.isNotEmpty) {
          return fromEventId;
        }
      }
      final String fromData = _extractChatIdFromDecoded(
        decoded['data'],
        eventName: eventName,
      );
      if (fromData.isNotEmpty) {
        return fromData;
      }
      final String fromChat = _extractChatIdFromDecoded(
        decoded['chat'],
        eventName: eventName,
      );
      if (fromChat.isNotEmpty) {
        return fromChat;
      }
      final String fromMessage = _extractChatIdFromDecoded(
        decoded['message'],
        eventName: eventName,
      );
      if (fromMessage.isNotEmpty) {
        return fromMessage;
      }
      for (final dynamic value in decoded.values) {
        final String nested = _extractChatIdFromDecoded(
          value,
          eventName: eventName,
        );
        if (nested.isNotEmpty) {
          return nested;
        }
      }
      return '';
    }
    if (decoded is List) {
      for (final dynamic item in decoded) {
        final String nested = _extractChatIdFromDecoded(
          item,
          eventName: eventName,
        );
        if (nested.isNotEmpty) {
          return nested;
        }
      }
      return '';
    }
    if (decoded is String && decoded.contains('chat_id')) {
      try {
        final dynamic nestedDecoded = json.decode(decoded);
        return _extractChatIdFromDecoded(
          nestedDecoded,
          eventName: eventName,
        );
      } catch (_) {
        return '';
      }
    }
    return '';
  }

  String? _tryParseOpenAiContent(String data) {
    final dynamic decoded = json.decode(data);
    if (decoded is! Map) return null;
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final firstChoice = choices.first;
    if (firstChoice is! Map) return null;
    final delta = firstChoice['delta'];
    if (delta is! Map) return null;
    final content = delta['content'];
    if (content == null) return null;
    return content.toString();
  }

  bool _shouldRenderCozeAssistantAnswer(Map<dynamic, dynamic> payload) {
    final String role = (payload['role'] ?? '').toString().trim().toLowerCase();
    if (role.isNotEmpty && role != 'assistant') {
      return false;
    }

    final String type = (payload['type'] ?? '').toString().trim().toLowerCase();
    if (!allowAnyAssistantType && _cozeInternalTypes.contains(type)) {
      return false;
    }
    if (!allowAnyAssistantType && type.isNotEmpty && type != 'answer') {
      return false;
    }

    final String contentType =
        (payload['content_type'] ?? '').toString().trim().toLowerCase();
    if (contentType.isNotEmpty && contentType != 'text') {
      return false;
    }

    final String content = (payload['content'] ?? '').toString().trimLeft();
    if (content.startsWith('{"msg_type":')) {
      return false;
    }

    return role.isNotEmpty || type.isNotEmpty || contentType.isNotEmpty;
  }

  bool _containsPlanTag(String value) => _planTagPattern.hasMatch(value);

  String? _tryRecoverPlanContent(String rawData) {
    dynamic decoded;
    try {
      decoded = json.decode(rawData);
    } catch (_) {
      return _extractPlanFromNode(rawData);
    }
    return _extractPlanFromNode(decoded);
  }

  String? _extractPlanFromNode(dynamic node) {
    if (node == null) {
      return null;
    }
    if (node is String) {
      final String value = node.trim();
      if (value.isEmpty) {
        return null;
      }
      if (_containsPlanTag(value)) {
        return value;
      }
      try {
        final dynamic nested = json.decode(value);
        if (nested is! String || nested != value) {
          return _extractPlanFromNode(nested);
        }
      } catch (_) {
        return null;
      }
      return null;
    }
    if (node is List) {
      for (final dynamic item in node) {
        final String? recovered = _extractPlanFromNode(item);
        if (recovered != null && recovered.isNotEmpty) {
          return recovered;
        }
      }
      return null;
    }
    if (node is Map) {
      final dynamic content = node['content'];
      if (content != null) {
        final String? recovered = _extractPlanFromNode(content);
        if (recovered != null && recovered.isNotEmpty) {
          return recovered;
        }
      }
      for (final dynamic value in node.values) {
        final String? recovered = _extractPlanFromNode(value);
        if (recovered != null && recovered.isNotEmpty) {
          return recovered;
        }
      }
    }
    return null;
  }
}
