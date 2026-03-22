import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:volc_engine_rtc/volc_engine_rtc.dart';

import 'package:radish_coach_app/config/coze_chat_config.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';

typedef RealtimeConnectionChanged = void Function(bool connected);
typedef RealtimeAssistantTextStarted = void Function();
typedef RealtimeAssistantTextDelta = void Function(String delta);
typedef RealtimeAssistantTextCompleted = void Function(String fullText);
typedef RealtimeSpeechStarted = void Function();
typedef RealtimeUserTranscriptCompleted = void Function(String transcript);
typedef RealtimeAudioActivity = void Function();
typedef RealtimeError = void Function(String message);

class CozeRealtimeVoiceChatService {
  final Dio _dio = Dio();
  RTCEngine? _rtcEngine;
  RTCRoom? _rtcRoom;
  String _rtcLocalUserId = '';

  bool _running = false;
  bool _assistantStarted = false;
  bool _stopping = false;
  bool _lowLoadMode = false;
  final StringBuffer _assistantBuffer = StringBuffer();
  final StringBuffer _userTranscriptBuffer = StringBuffer();
  String _lastUserTranscript = '';
  int _lastUserTranscriptAtMs = 0;

  RealtimeConnectionChanged? _onConnectionChanged;
  RealtimeAssistantTextStarted? _onAssistantTextStarted;
  RealtimeAssistantTextDelta? _onAssistantTextDelta;
  RealtimeAssistantTextCompleted? _onAssistantTextCompleted;
  RealtimeSpeechStarted? _onUserSpeechStarted;
  RealtimeUserTranscriptCompleted? _onUserTranscriptCompleted;
  RealtimeAudioActivity? _onAssistantAudioActivity;
  RealtimeAudioActivity? _onUserAudioActivity;
  RealtimeError? _onError;

  bool get isRunning => _running;

  Future<void> start({
    required String botId,
    required String userId,
    String? conversationId,
    String? voiceId,
    RealtimeConnectionChanged? onConnectionChanged,
    RealtimeAssistantTextStarted? onAssistantTextStarted,
    RealtimeAssistantTextDelta? onAssistantTextDelta,
    RealtimeAssistantTextCompleted? onAssistantTextCompleted,
    RealtimeSpeechStarted? onUserSpeechStarted,
    RealtimeUserTranscriptCompleted? onUserTranscriptCompleted,
    RealtimeAudioActivity? onAssistantAudioActivity,
    RealtimeAudioActivity? onUserAudioActivity,
    RealtimeError? onError,
  }) async {
    if (_running) {
      return;
    }
    _stopping = false;
    _lowLoadMode = false;

    final String token = CozeChatConfig.authToken.trim();
    if (token.isEmpty) {
      throw Exception('缺少 Coze Token');
    }
    if (botId.trim().isEmpty) {
      throw Exception('缺少 Coze Bot ID');
    }

    _onConnectionChanged = onConnectionChanged;
    _onAssistantTextStarted = onAssistantTextStarted;
    _onAssistantTextDelta = onAssistantTextDelta;
    _onAssistantTextCompleted = onAssistantTextCompleted;
    _onUserSpeechStarted = onUserSpeechStarted;
    _onUserTranscriptCompleted = onUserTranscriptCompleted;
    _onAssistantAudioActivity = onAssistantAudioActivity;
    _onUserAudioActivity = onUserAudioActivity;
    _onError = onError;

    try {
      final String resolvedUserId = _resolveRealtimeUserId(userId.trim());

      final Map<String, dynamic> roomInfo = await _createAudioRoom(
        botId: botId.trim(),
        userId: resolvedUserId,
        token: token,
        conversationId: conversationId,
        voiceId: voiceId,
      );

      await _initRtcAndJoinRoom(roomInfo);

      _running = true;
      _onConnectionChanged?.call(true);
    } catch (e, stackTrace) {
      await _safeCloseAll();
      AppLogger.error(
        'Failed to start realtime voice chat',
        feature: 'voice',
        action: 'realtime_start',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> stop() async {
    if (_stopping) {
      return;
    }
    _stopping = true;
    _running = false;
    _onConnectionChanged?.call(false);
    if (_rtcRoom == null) {
      _resetTransientState();
      _stopping = false;
      return;
    }
    _sendEvent(eventType: 'conversation.chat.cancel');
    try {
      await _safeCloseAll();
    } finally {
      _running = false;
      _stopping = false;
    }
  }

  Future<void> dispose() async {
    _stopping = true;
    _running = false;
    try {
      await _safeCloseAll();
    } finally {
      _stopping = false;
    }
  }

  Future<void> setLowLoadMode(bool enabled) async {
    if (_stopping) {
      return;
    }
    if (_lowLoadMode == enabled) {
      return;
    }
    _lowLoadMode = enabled;
    AppLogger.info(
      'Realtime voice low-load mode changed',
      feature: 'voice',
      action: 'realtime_low_load_mode',
      data: {'enabled': _lowLoadMode},
    );
  }

  void interruptAssistant() {
    _sendEvent(eventType: 'conversation.chat.cancel');
  }

  void sendText(String text) {
    if (!_running || _stopping) {
      return;
    }
    final String normalized = text.trim();
    if (normalized.isEmpty) {
      return;
    }
    _sendEvent(
      eventType: 'input_text_buffer.append',
      data: <String, dynamic>{'delta': normalized},
    );
    _sendEvent(eventType: 'input_text_buffer.complete');
  }

  // ---------------------------------------------------------------------------
  // Room creation via Coze REST API
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _createAudioRoom({
    required String botId,
    required String userId,
    required String token,
    String? conversationId,
    String? voiceId,
  }) async {
    final String normalizedConversationId = (conversationId ?? '').trim();
    final String normalizedVoiceId = (voiceId ?? '').trim();
    final Response<dynamic> response = await _dio.post(
      '${CozeChatConfig.apiBaseUrl}/v1/audio/rooms',
      data: <String, dynamic>{
        'bot_id': botId,
        'connector_id': '1024',
        'uid': userId,
        if (normalizedVoiceId.isNotEmpty) 'voice_id': normalizedVoiceId,
        if (normalizedConversationId.isNotEmpty)
          'conversation_id': normalizedConversationId,
      },
      options: Options(headers: <String, dynamic>{
        'Authorization': 'Bearer $token',
      }),
    );
    final dynamic body = response.data;
    if (body is! Map || body['data'] == null) {
      throw Exception('创建语音房间失败：响应格式异常');
    }
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  // ---------------------------------------------------------------------------
  // RTC initialization
  // ---------------------------------------------------------------------------

  Future<void> _initRtcAndJoinRoom(Map<String, dynamic> roomInfo) async {
    final String appId = (roomInfo['app_id'] ?? '').toString();
    final String roomId = (roomInfo['room_id'] ?? '').toString();
    final String rtcToken = (roomInfo['token'] ?? '').toString();
    final String uid = (roomInfo['uid'] ?? '').toString();

    if (appId.isEmpty || roomId.isEmpty || rtcToken.isEmpty || uid.isEmpty) {
      throw Exception('房间信息不完整: appId=$appId, roomId=$roomId, uid=$uid');
    }

    _rtcLocalUserId = uid;
    _rtcEngine = await RTCEngine.createRTCEngine(
      RTCVideoContext(
        appId: appId,
        eventHandler: IRTCEngineEventHandler(
          onLocalAudioPropertiesReport: _onLocalAudioPropertiesReport,
          onRemoteAudioPropertiesReport: _onRemoteAudioPropertiesReport,
          onActiveSpeaker: _onActiveSpeaker,
        ),
      ),
    );
    await _rtcEngine!.enableAudioPropertiesReport(
      AudioPropertiesConfig(
        interval: 300,
        enableSpectrum: false,
        enableVad: true,
        localMainReportMode: AudioReportMode.normal,
        audioReportMode: AudioPropertiesMode.microphone,
        smooth: 0.6,
        enableVoicePitch: false,
      ),
    );

    _rtcRoom = await _rtcEngine!.createRTCRoom(roomId);
    if (_rtcRoom == null) {
      throw Exception('RTC 房间创建失败');
    }

    await _rtcRoom!.setRTCRoomEventHandler(IRTCRoomEventHandler(
      onRoomStateChanged: _onRoomStateChanged,
      onUserMessageReceived: _onRtcTextMessageReceived,
      onRoomMessageReceived: _onRtcTextMessageReceived,
      onUserBinaryMessageReceived: _onRtcBinaryMessageReceived,
      onRoomBinaryMessageReceived: _onRtcBinaryMessageReceived,
    ));

    await _rtcRoom!.joinRoom(
      token: rtcToken,
      userInfo: UserInfo(userId: uid, extraInfo: ''),
      userVisibility: true,
      roomConfig: RoomConfig(
        profile: RoomProfile.communication,
        isPublishAudio: true,
        isPublishVideo: false,
        isAutoSubscribeAudio: true,
        isAutoSubscribeVideo: false,
      ),
    );

    await _rtcEngine!.startAudioCapture();
  }

  void _onLocalAudioPropertiesReport(
    List<LocalAudioPropertiesInfo> audioPropertiesInfos,
  ) {
    if (_stopping || !_running) {
      return;
    }
    if (_hasLocalAudioActivity(audioPropertiesInfos)) {
      _onUserAudioActivity?.call();
    }
  }

  void _onRemoteAudioPropertiesReport(
    List<RemoteAudioPropertiesInfo> audioPropertiesInfos,
    int totalRemoteVolume,
  ) {
    if (_stopping || !_running) {
      return;
    }
    if (_hasRemoteAudioActivity(audioPropertiesInfos, totalRemoteVolume)) {
      _onAssistantAudioActivity?.call();
    }
  }

  void _onActiveSpeaker(String roomId, String userId) {
    if (_stopping || !_running) {
      return;
    }
    if (userId.isEmpty || userId == _rtcLocalUserId) {
      return;
    }
    _onAssistantAudioActivity?.call();
  }

  void _onRoomStateChanged(
      String roomId, String uid, int state, String extraInfo) {
    AppLogger.info(
      'RTC room state changed',
      feature: 'voice',
      action: 'rtc_room_state',
      data: {'roomId': roomId, 'uid': uid, 'state': state},
    );
    if (state != 0 && !_stopping) {
      _emitError('加入语音房间失败，错误码: $state');
      _onConnectionChanged?.call(false);
      _running = false;
    }
  }

  FutureOr<void> _onRtcTextMessageReceived(
      int msgid, String uid, String message) {
    AppLogger.info(
      'RTC text message received',
      feature: 'voice',
      action: 'rtc_text_message',
      data: {'uid': uid, 'length': message.length},
    );
    _handleEventData(message);
  }

  FutureOr<void> _onRtcBinaryMessageReceived(
      int msgid, String uid, Uint8List message) {
    AppLogger.info(
      'RTC binary message received',
      feature: 'voice',
      action: 'rtc_binary_message',
      data: {'uid': uid, 'length': message.length},
    );
    _handleEventData(message);
  }

  // ---------------------------------------------------------------------------
  // Event handling (same JSON format as previous WebSocket approach)
  // ---------------------------------------------------------------------------

  void _handleEventData(dynamic raw) {
    if (_stopping) {
      return;
    }
    final String? message = _normalizeMessage(raw);
    if (message == null || message.trim().isEmpty) {
      return;
    }

    dynamic decoded;
    try {
      decoded = json.decode(message);
    } catch (_) {
      return;
    }
    if (decoded is! Map) {
      return;
    }

    final String rawEventType = (decoded['event_type'] ?? '').toString().trim();
    final String eventType = rawEventType.startsWith('server.')
        ? rawEventType.substring('server.'.length)
        : rawEventType;
    final dynamic data = decoded['data'];

    switch (eventType) {
      case 'conversation.chat.created':
        _assistantBuffer.clear();
        _userTranscriptBuffer.clear();
        _assistantStarted = false;
        break;
      case 'conversation.message.delta':
        final String delta = _extractAssistantMessageContent(data);
        if (delta.isEmpty) {
          return;
        }
        if (!_assistantStarted) {
          _assistantStarted = true;
          _onAssistantTextStarted?.call();
        }
        _assistantBuffer.write(delta);
        _onAssistantTextDelta?.call(delta);
        break;
      case 'conversation.message.completed':
        final String userCompleted = _extractUserMessageContent(data);
        if (userCompleted.isNotEmpty) {
          _emitUserTranscriptCompleted(userCompleted);
          return;
        }
        final String completed = _extractAssistantMessageContent(data);
        if (completed.isEmpty || _assistantStarted) {
          return;
        }
        _assistantStarted = true;
        _onAssistantTextStarted?.call();
        _assistantBuffer.write(completed);
        _onAssistantTextDelta?.call(completed);
        break;
      case 'conversation.audio_transcript.delta':
      case 'conversation.audio_transcript.update':
        final String transcriptDelta = _extractTranscriptContent(data);
        if (transcriptDelta.isEmpty) {
          return;
        }
        _userTranscriptBuffer.write(transcriptDelta);
        break;
      case 'conversation.audio_transcript.completed':
        final String completedTranscript = _extractTranscriptContent(data);
        final String transcript = completedTranscript.isNotEmpty
            ? completedTranscript
            : _userTranscriptBuffer.toString();
        _userTranscriptBuffer.clear();
        _emitUserTranscriptCompleted(transcript);
        break;
      case 'conversation.chat.completed':
        final String fullText = _assistantBuffer.toString().trim();
        if (fullText.isNotEmpty) {
          _onAssistantTextCompleted?.call(fullText);
        }
        _assistantBuffer.clear();
        _assistantStarted = false;
        break;
      case 'conversation.chat.canceled':
        _assistantStarted = false;
        _assistantBuffer.clear();
        _userTranscriptBuffer.clear();
        break;
      case 'input_audio_buffer.speech_started':
        _onUserSpeechStarted?.call();
        break;
      case 'conversation.chat.failed':
      case 'error':
        _emitError(_extractErrorMessage(data));
        _assistantBuffer.clear();
        _userTranscriptBuffer.clear();
        _assistantStarted = false;
        break;
      default:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String? _normalizeMessage(dynamic raw) {
    if (raw is String) {
      return raw;
    }
    if (raw is List<int>) {
      return utf8.decode(raw, allowMalformed: true);
    }
    return null;
  }

  String _extractAssistantMessageContent(dynamic data) {
    if (data is! Map) {
      return '';
    }
    final String role = (data['role'] ?? '').toString().trim().toLowerCase();
    final String type = (data['type'] ?? '').toString().trim().toLowerCase();
    if (role.isNotEmpty && role != 'assistant') {
      return '';
    }
    if (type.isNotEmpty && type != 'answer') {
      return '';
    }
    return (data['content'] ?? '').toString();
  }

  String _extractUserMessageContent(dynamic data) {
    if (data is! Map) {
      return '';
    }
    final String role = (data['role'] ?? '').toString().trim().toLowerCase();
    final String type = (data['type'] ?? '').toString().trim().toLowerCase();
    if (role.isNotEmpty && role != 'user') {
      return '';
    }
    if (type.isNotEmpty && type != 'question') {
      return '';
    }
    // Avoid treating assistant events without role/type as user transcript.
    if (role.isEmpty && type.isEmpty) {
      return '';
    }
    return (data['content'] ?? '').toString();
  }

  String _extractTranscriptContent(dynamic data) {
    if (data is! Map) {
      return '';
    }
    return (data['content'] ?? '').toString();
  }

  void _emitUserTranscriptCompleted(String transcript) {
    final String normalized = transcript.trim();
    if (normalized.isEmpty) {
      return;
    }
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final bool isDuplicate = normalized == _lastUserTranscript &&
        nowMs - _lastUserTranscriptAtMs <= 3000;
    if (isDuplicate) {
      return;
    }
    _lastUserTranscript = normalized;
    _lastUserTranscriptAtMs = nowMs;
    _onUserTranscriptCompleted?.call(normalized);
  }

  String _extractErrorMessage(dynamic data) {
    if (data is! Map) {
      return '实时语音对话失败，请稍后重试';
    }
    final int? code = int.tryParse('${data['code'] ?? ''}');
    if (code == 4101 || code == 401 || code == 403) {
      return 'Coze 鉴权失败，请检查 Token 是否有效';
    }
    final String msg = (data['msg'] ?? data['message'] ?? '').toString().trim();
    if (msg.isNotEmpty) {
      return msg;
    }
    return '实时语音对话失败，请稍后重试';
  }

  String _resolveRealtimeUserId(String userId) {
    if (userId.isNotEmpty) {
      return userId;
    }
    return 'radish_${DateTime.now().millisecondsSinceEpoch}';
  }

  void _sendEvent({
    required String eventType,
    Map<String, dynamic>? data,
  }) {
    final RTCRoom? room = _rtcRoom;
    if (room == null) {
      return;
    }
    final payload = <String, dynamic>{
      'id': _buildEventId(),
      'event_type': eventType,
      if (data != null) 'data': data,
    };
    try {
      room.sendRoomMessage(jsonEncode(payload));
    } catch (e) {
      AppLogger.warn(
        'Failed to send RTC room message',
        feature: 'voice',
        action: 'realtime_send_event',
        data: {'eventType': eventType, 'error': '$e'},
      );
    }
  }

  String _buildEventId() {
    final int now = DateTime.now().microsecondsSinceEpoch;
    final int randomPart = Random().nextInt(1 << 20);
    return '${now}_$randomPart';
  }

  void _emitError(String message) {
    _onError?.call(message);
  }

  bool _hasLocalAudioActivity(
    List<LocalAudioPropertiesInfo> audioPropertiesInfos,
  ) {
    for (final info in audioPropertiesInfos) {
      if (_isAudioFrameActive(info.audioPropertiesInfo)) {
        return true;
      }
    }
    return false;
  }

  bool _hasRemoteAudioActivity(
    List<RemoteAudioPropertiesInfo> audioPropertiesInfos,
    int totalRemoteVolume,
  ) {
    for (final info in audioPropertiesInfos) {
      if (_rtcLocalUserId.isNotEmpty &&
          info.streamInfo.userId == _rtcLocalUserId) {
        continue;
      }
      if (_isAudioFrameActive(info.audioPropertiesInfo)) {
        return true;
      }
    }
    return totalRemoteVolume >= 26;
  }

  bool _isAudioFrameActive(AudioPropertiesInfo properties) {
    return properties.vad > 0 || properties.linearVolume >= 26;
  }

  void _resetTransientState() {
    _lowLoadMode = false;
    _assistantStarted = false;
    _assistantBuffer.clear();
    _userTranscriptBuffer.clear();
    _lastUserTranscript = '';
    _lastUserTranscriptAtMs = 0;
    _rtcLocalUserId = '';
  }

  Future<void> _safeCloseAll() async {
    try {
      await _rtcEngine?.stopAudioCapture();
    } catch (_) {}
    try {
      await _rtcRoom?.leaveRoom();
    } catch (_) {}
    try {
      await _rtcRoom?.destroy();
    } catch (_) {}
    _rtcRoom = null;
    _rtcEngine?.destroy();
    _rtcEngine = null;
    _resetTransientState();
  }
}
