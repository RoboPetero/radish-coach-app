import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_minimal/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_minimal/return_code.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/coze_action_bot_mapping.dart';
import 'package:radish_coach_app/config/coze_chat_config.dart';
import 'package:radish_coach_app/config/coze_session_manager.dart';
import 'package:radish_coach_app/core/logging/app_logger.dart';
import 'package:radish_coach_app/core/result/app_result.dart';
import 'package:radish_coach_app/features/chat/application/services/chat_stream_payload_parser.dart';
import 'package:radish_coach_app/features/chat/application/usecases/fetch_chat_completion_snapshot_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/finalize_chat_stream_use_case.dart';
import 'package:radish_coach_app/features/chat/application/usecases/start_chat_stream_use_case.dart';
import 'package:radish_coach_app/features/chat/data/repositories/chat_history_repository_impl.dart';
import 'package:radish_coach_app/features/chat/data/repositories/chat_stream_repository_impl.dart';
import 'package:radish_coach_app/features/chat/domain/models/chat_completion_snapshot.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_parser.dart';
import 'package:radish_coach_app/model/req/chat_req.dart';
import 'package:radish_coach_app/model/resp/angle_pic_list.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/model/resp/video_parse_resp.dart';
import 'package:radish_coach_app/util/device_util.dart';

import '../../config/asset_config.dart';
import 'markdown_message.dart';

class ChatHistoryDetailPage extends StatelessWidget {
  final String actionName;
  final String displayTitle;
  final List<String> tags;
  final String? thumbnailUrl;
  final int primaryCategoryId;
  final List<Map<String, dynamic>> messages;
  final Map<int, MovementResp>? selectedMovementItemMap;

  const ChatHistoryDetailPage({
    super.key,
    required this.actionName,
    required this.displayTitle,
    required this.tags,
    required this.thumbnailUrl,
    this.primaryCategoryId = -1,
    required this.messages,
    required this.selectedMovementItemMap,
  });

  @override
  Widget build(BuildContext context) {
    final display = _resolveActionDisplay(actionName);
    final titleText = display.title.isEmpty ? displayTitle : display.title;
    final titleTags = display.tags.isEmpty ? tags : display.tags;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFDFF1FF),
        iconTheme: const IconThemeData(color: Color(0xFF333333)),
        titleSpacing: 0,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildThumbnail(size: 34),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF333333),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    titleTags.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TopActionButton(
                  iconAsset: AssetConfig.loginVideoPlayer,
                  label: '教学',
                ),
                _TopActionButton(
                  iconAsset: AssetConfig.loginMenu,
                  label: '历史',
                ),
                _TopActionButton(
                  iconAsset: AssetConfig.loginSmile,
                  label: '我的',
                ),
              ],
            ),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFDFF1FF), Color(0xFFF7F1FF)],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: _HistoryConversationView(
                actionName: actionName,
                primaryCategoryId: primaryCategoryId,
                initialMessages: messages,
                selectedMovementItemMap: selectedMovementItemMap,
                onRestoreToMainChat: (updatedMessages) {
                  Get.back(result: {
                    'messages': updatedMessages,
                    'actionName': actionName,
                    'selectedMovementItemMap': selectedMovementItemMap,
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail({double size = 52}) {
    if (thumbnailUrl == null || thumbnailUrl!.isEmpty) {
      return Image.asset(
        AssetConfig.defaultMovementIcon,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallbackThumbnail(size: size),
      );
    }
    return Image.network(
      thumbnailUrl!,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildFallbackThumbnail(size: size),
    );
  }

  Widget _buildFallbackThumbnail({double size = 52}) {
    return Container(
      width: size,
      height: size,
      color: const Color(0xFFE7EEFF),
      alignment: Alignment.center,
      child: Icon(
        Icons.fitness_center_rounded,
        size: size * 0.5,
        color: const Color(0xFF6F4DFC),
      ),
    );
  }

  _ActionDisplay _resolveActionDisplay(String actionPath) {
    final parts = actionPath
        .split('/')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return _ActionDisplay(title: actionPath, tags: const []);
    }

    final index = _resolveActionIndex(parts);
    final title = parts[index];
    List<String> rawTags;
    if (index == 0) {
      rawTags = parts.sublist(1).reversed.toList();
    } else if (index == parts.length - 1) {
      rawTags = parts.sublist(0, parts.length - 1);
    } else {
      rawTags = [
        ...parts.sublist(0, index),
        ...parts.sublist(index + 1),
      ];
    }
    return _ActionDisplay(
      title: title,
      tags: rawTags.take(2).toList(),
    );
  }

  int _resolveActionIndex(List<String> parts) {
    for (int i = 0; i < parts.length; i++) {
      if (_looksLikeActionName(parts[i])) {
        return i;
      }
    }
    final firstIsBody = _looksLikeBodyPart(parts.first);
    final lastIsBody = _looksLikeBodyPart(parts.last);
    if (firstIsBody && !lastIsBody) return parts.length - 1;
    if (lastIsBody && !firstIsBody) return 0;
    return parts.length - 1;
  }

  bool _looksLikeActionName(String value) {
    const keywords = [
      '举',
      '推',
      '拉',
      '蹲',
      '卧',
      '划',
      '飞鸟',
      '卷',
      '弯举',
      '硬拉',
      '下压',
      '挺身',
      '引体',
      '转体',
      '冲刺',
      '跳',
      '平板',
    ];
    return keywords.any(value.contains);
  }

  bool _looksLikeBodyPart(String value) {
    const keywords = [
      '肩',
      '背',
      '胸',
      '腿',
      '臀',
      '腹',
      '臂',
      '肱',
      '核心',
      '前束',
      '中束',
      '后束',
    ];
    return keywords.any(value.contains);
  }
}

class _HistoryConversationView extends StatefulWidget {
  final String actionName;
  final int primaryCategoryId;
  final List<Map<String, dynamic>> initialMessages;
  final Map<int, MovementResp>? selectedMovementItemMap;
  final ValueChanged<List<Map<String, dynamic>>> onRestoreToMainChat;

  const _HistoryConversationView({
    required this.actionName,
    required this.primaryCategoryId,
    required this.initialMessages,
    required this.selectedMovementItemMap,
    required this.onRestoreToMainChat,
  });

  @override
  State<_HistoryConversationView> createState() =>
      _HistoryConversationViewState();
}

class _HistoryConversationViewState extends State<_HistoryConversationView>
    with WidgetsBindingObserver {
  late final List<Map<String, dynamic>> _messages;
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final StartChatStreamUseCase _startChatStreamUseCase =
      StartChatStreamUseCase(ChatStreamRepositoryImpl());
  final FetchChatCompletionSnapshotUseCase
      _fetchChatCompletionSnapshotUseCase =
      FetchChatCompletionSnapshotUseCase(ChatStreamRepositoryImpl());
  final FinalizeChatStreamUseCase _finalizeChatStreamUseCase =
      FinalizeChatStreamUseCase(ChatHistoryRepositoryImpl());
  final ChatStreamPayloadParser _chatStreamPayloadParser =
      ChatStreamPayloadParser();
  bool _isSending = false;
  late final String _chatSessionId;
  StreamSubscription<String>? _chatStreamSubscription;
  bool _didBackgroundWhileSending = false;
  String? _pendingRecoveryConversationId;
  String? _pendingRecoveryChatId;
  static const Duration _chatRecoveryRetryDelay = Duration(seconds: 2);
  static const int _chatRecoveryMaxAttempts = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messages = widget.initialMessages
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    _chatSessionId = widget.primaryCategoryId > 0
        ? 'history_${widget.primaryCategoryId}'
        : 'history_${DateTime.now().millisecondsSinceEpoch}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom(immediate: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_chatStreamSubscription?.cancel());
    _inputController.dispose();
    _scrollController.dispose();
    _chatStreamPayloadParser.reset();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isSending) {
      return;
    }
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _didBackgroundWhileSending = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final autoPromptSummaries = _collectAutoPromptSummaries();
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    '暂无聊天内容',
                    style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    final showTimeTag = _shouldShowMessageTimeTag(index);
                    final timeText = showTimeTag
                        ? _formatWeChatStyleTime(
                            _resolveMessageTimestamp(message))
                        : '';
                    final parseSummary = _extractAnalysisSummary(
                      (message['action_parse'] ?? '').toString(),
                    );
                    return _HistoryMessageBlock(
                      message: message,
                      showTimeTag: showTimeTag,
                      timeText: timeText,
                      parseSummary: parseSummary,
                      autoPromptSummaries: autoPromptSummaries,
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildInputBar(),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onRestoreToMainChat(
                        _messages.map((item) {
                          final sanitized = Map<String, dynamic>.from(item);
                          sanitized['server_message'] =
                              WorkoutPlanParser.stripPlanTags(
                            (sanitized['server_message'] ?? '').toString(),
                          );
                          return sanitized;
                        }).toList(),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6F4DFC),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text(
                      '恢复到主聊天',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8E0FF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inputController,
              enabled: !_isSending,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: const InputDecoration(
                hintText: '继续和该动作教练对话...',
                hintStyle: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              ),
            ),
          ),
          IconButton(
            onPressed: _isSending ? null : _sendMessage,
            icon: _isSending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.send_rounded,
                    color: Color(0xFF6F4DFC),
                    size: 20,
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    final botId = _resolveBotId();
    if (botId.isEmpty) {
      Get.snackbar('提示', '未匹配到该动作对应的对话智能体');
      return;
    }
    final bool isWorkoutPlanBot = WorkoutPlanParser.isWorkoutPlanBot(botId);

    int assistantIndex = -1;
    final askTime = MyDeviceUtil.getCurrentTime();
    setState(() {
      _isSending = true;
      _inputController.clear();
      _messages.add({
        'action_name': widget.actionName,
        'action_parse': '',
        'user_message': text,
        'server_message': '',
        'ask_time': askTime,
        'answer_time': '',
        'video_path': '',
      });
      assistantIndex = _messages.length;
      _messages.add({
        'action_name': widget.actionName,
        'action_parse': '',
        'user_message': '',
        'server_message': '',
        'ask_time': '',
        'answer_time': MyDeviceUtil.getCurrentTime(),
        'video_path': '',
      });
    });
    _scrollToBottom();

    final traceId = 'history-chat-${DateTime.now().millisecondsSinceEpoch}';
    final request = ChatReq(
      chatId: _chatSessionId,
      stream: true,
      detail: false,
      variables: Variables(uid: _chatSessionId, name: '金牌运动教练'),
      messages: [Messages(content: text, role: 'user')],
    );
    final String persistedConversationId =
        (await CozeSessionManager.getConversationId(botId) ?? '').trim();
    if (persistedConversationId.isNotEmpty) {
      request.conversationId = persistedConversationId;
    }
    _didBackgroundWhileSending = false;
    _pendingRecoveryConversationId =
        (request.conversationId ?? '').trim().isEmpty
            ? null
            : request.conversationId!.trim();
    _pendingRecoveryChatId = null;
    _chatStreamSubscription = null;

    try {
      final streamResult = await _startChatStreamUseCase(
        request: request,
        botId: botId,
        traceId: traceId,
      );
      if (!mounted) return;

      if (streamResult is AppFailure<Stream<String>>) {
        setState(() {
          _isSending = false;
          _replaceAssistantMessage(
            assistantIndex,
            streamResult.error.message.isEmpty
                ? '对话请求失败，请稍后重试'
                : streamResult.error.message,
          );
        });
        _resetPendingRecoveryState();
        return;
      }

      final responseStream = (streamResult as AppSuccess<Stream<String>>).data;
      final rawReplyBuffer = StringBuffer();
      bool planCommandStarted = false;
      final completer = Completer<void>();
      _chatStreamPayloadParser.reset();

      late final StreamSubscription<String> subscription;
      subscription = responseStream.listen(
        (chunk) {
          _chatStreamSubscription = subscription;
          final contents = _chatStreamPayloadParser.consume(
            chunk,
            traceId: traceId,
          );
          _cachePendingRecoveryIds(botId);
          if (contents.isNotEmpty) {
            final delta = contents.join();
            rawReplyBuffer.write(delta);
            if (mounted) {
              setState(() {
                if (!isWorkoutPlanBot) {
                  _appendAssistantMessage(assistantIndex, delta);
                  return;
                }
                if (planCommandStarted) {
                  return;
                }
                final existing = _assistantMessageText(assistantIndex);
                final combined = '$existing$delta';
                final int planStartIndex =
                    combined.toLowerCase().indexOf('[plan]');
                if (planStartIndex >= 0) {
                  planCommandStarted = true;
                  _replaceAssistantMessage(
                    assistantIndex,
                    combined.substring(0, planStartIndex),
                  );
                  return;
                }
                _appendAssistantMessage(assistantIndex, delta);
              });
              _scrollToBottom();
            }
          }
          if (_chatStreamPayloadParser.isDone && !completer.isCompleted) {
            completer.complete();
          }
        },
        onError: (_) {
          if (identical(_chatStreamSubscription, subscription)) {
            _chatStreamSubscription = null;
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
        onDone: () {
          if (identical(_chatStreamSubscription, subscription)) {
            _chatStreamSubscription = null;
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
      );
      _chatStreamSubscription = subscription;

      await completer.future;
      await subscription.cancel();
      if (identical(_chatStreamSubscription, subscription)) {
        _chatStreamSubscription = null;
      }

      final bool hasError = _chatStreamPayloadParser.hasError;
      final bool parserDone = _chatStreamPayloadParser.isDone;
      _cachePendingRecoveryIds(botId);
      final bool shouldAttemptRecovery =
          _didBackgroundWhileSending && (hasError || !parserDone);
      final ChatCompletionSnapshot? recoveredSnapshot = shouldAttemptRecovery
          ? await _recoverInterruptedReply(traceId: traceId)
          : null;
      final String rawReply = (recoveredSnapshot?.answerText ?? '')
              .trim()
              .isNotEmpty
          ? recoveredSnapshot!.answerText.trim()
          : rawReplyBuffer.toString().trim();
      final String reply = WorkoutPlanParser.stripPlanTags(rawReply).trim();
      _chatStreamPayloadParser.reset();
      if (!mounted) return;

      if ((hasError || !parserDone) && recoveredSnapshot == null) {
        setState(() {
          _isSending = false;
          _replaceAssistantMessage(assistantIndex, '回复已中断，请重新发送');
        });
        _resetPendingRecoveryState();
        return;
      }

      if (reply.isEmpty) {
        if (isWorkoutPlanBot &&
            (planCommandStarted || recoveredSnapshot != null)) {
          setState(() {
            _isSending = false;
            _removeAssistantMessage(assistantIndex);
          });
          _resetPendingRecoveryState();
          return;
        }
        setState(() {
          _isSending = false;
          _replaceAssistantMessage(
            assistantIndex,
            hasError ? '对话请求失败，请稍后重试' : '暂无回复，请稍后重试',
          );
        });
        _resetPendingRecoveryState();
        return;
      }

      if (recoveredSnapshot != null) {
        setState(() {
          _replaceAssistantMessage(assistantIndex, reply);
        });
      }

      await _persistContinuedMessage(
        userMessage: text,
        serverMessage: reply,
        traceId: traceId,
      );
      if (!mounted) return;

      setState(() {
        _isSending = false;
        _setAnswerTimeIfMissing(assistantIndex);
      });
      _resetPendingRecoveryState();
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _replaceAssistantMessage(assistantIndex, '对话请求失败，请稍后重试');
      });
      _resetPendingRecoveryState();
    }
  }

  void _cachePendingRecoveryIds(String botId) {
    final String conversationId =
        (_chatStreamPayloadParser.latestConversationId ?? '').trim();
    final String chatId = (_chatStreamPayloadParser.latestChatId ?? '').trim();
    if (conversationId.isNotEmpty) {
      _pendingRecoveryConversationId = conversationId;
      unawaited(
        CozeSessionManager.saveConversationId(
          botId,
          conversationId,
        ),
      );
    }
    if (chatId.isNotEmpty) {
      _pendingRecoveryChatId = chatId;
    }
  }

  Future<ChatCompletionSnapshot?> _recoverInterruptedReply({
    required String traceId,
  }) async {
    final String conversationId = (_pendingRecoveryConversationId ?? '').trim();
    if (conversationId.isEmpty) {
      return null;
    }

    for (int attempt = 0; attempt < _chatRecoveryMaxAttempts; attempt++) {
      if (!mounted) {
        return null;
      }
      final AppResult<ChatCompletionSnapshot?> result =
          await _fetchChatCompletionSnapshotUseCase(
        conversationId: conversationId,
        chatId: _pendingRecoveryChatId,
        traceId: traceId,
      );
      if (result is AppSuccess<ChatCompletionSnapshot?>) {
        final ChatCompletionSnapshot? snapshot = result.data;
        if (snapshot != null && snapshot.answerText.trim().isNotEmpty) {
          _pendingRecoveryConversationId = snapshot.conversationId;
          _pendingRecoveryChatId = snapshot.chatId;
          return snapshot;
        }
      } else if (result is AppFailure<ChatCompletionSnapshot?>) {
        AppLogger.warn(
          'History detail chat recovery request failed',
          feature: 'chat',
          action: 'history_detail_recovery',
          traceId: traceId,
          data: {
            'attempt': attempt + 1,
            'message': result.error.message,
          },
        );
      }

      if (attempt < _chatRecoveryMaxAttempts - 1) {
        await Future<void>.delayed(_chatRecoveryRetryDelay);
      }
    }

    return null;
  }

  void _resetPendingRecoveryState() {
    unawaited(_chatStreamSubscription?.cancel());
    _chatStreamSubscription = null;
    _didBackgroundWhileSending = false;
    _pendingRecoveryConversationId = null;
    _pendingRecoveryChatId = null;
  }

  Future<void> _persistContinuedMessage({
    required String userMessage,
    required String serverMessage,
    required String traceId,
  }) async {
    await _finalizeChatStreamUseCase(
      actionId:
          widget.primaryCategoryId > 0 ? '${widget.primaryCategoryId}' : null,
      actionName: widget.actionName,
      userMessage: userMessage,
      serverMessage: serverMessage,
      answerTimestamp: MyDeviceUtil.getCurrentTime(),
      traceId: traceId,
    );
  }

  void _appendAssistantMessage(int index, String delta) {
    if (index < 0 || index >= _messages.length) return;
    final updated = Map<String, dynamic>.from(_messages[index]);
    final existing = (updated['server_message'] ?? '').toString();
    updated['server_message'] = '$existing$delta';
    updated['answer_time'] = MyDeviceUtil.getCurrentTime();
    _messages[index] = updated;
  }

  String _assistantMessageText(int index) {
    if (index < 0 || index >= _messages.length) return '';
    return (_messages[index]['server_message'] ?? '').toString();
  }

  void _removeAssistantMessage(int index) {
    if (index < 0 || index >= _messages.length) return;
    _messages.removeAt(index);
  }

  void _replaceAssistantMessage(int index, String content) {
    if (index < 0 || index >= _messages.length) return;
    final updated = Map<String, dynamic>.from(_messages[index]);
    updated['server_message'] = content;
    updated['answer_time'] = MyDeviceUtil.getCurrentTime();
    _messages[index] = updated;
  }

  void _setAnswerTimeIfMissing(int index) {
    if (index < 0 || index >= _messages.length) return;
    final updated = Map<String, dynamic>.from(_messages[index]);
    final answer = (updated['answer_time'] ?? '').toString().trim();
    if (answer.isEmpty) {
      updated['answer_time'] = MyDeviceUtil.getCurrentTime();
      _messages[index] = updated;
    }
  }

  String _resolveBotId() {
    final selectedMap =
        widget.selectedMovementItemMap ?? const <int, MovementResp>{};
    final preferredName = (selectedMap[3]?.name ?? '').trim();
    final preferredBot = CozeActionBotMapping.resolve(preferredName) ?? '';
    if (preferredBot.isNotEmpty) return preferredBot;

    for (final item in selectedMap.values) {
      final botId = CozeActionBotMapping.resolve(item.name) ?? '';
      if (botId.isNotEmpty) return botId;
    }

    final actionName = _resolveActionName(widget.actionName);
    final mapped = CozeActionBotMapping.resolve(actionName) ?? '';
    if (mapped.isNotEmpty) return mapped;
    return CozeChatConfig.defaultBotId.trim();
  }

  String _resolveActionName(String actionPath) {
    final parts = actionPath
        .split('/')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return actionPath.trim();
    final index = _resolveActionIndex(parts);
    return parts[index];
  }

  int _resolveActionIndex(List<String> parts) {
    for (int i = 0; i < parts.length; i++) {
      if (_looksLikeActionName(parts[i])) {
        return i;
      }
    }
    final firstIsBody = _looksLikeBodyPart(parts.first);
    final lastIsBody = _looksLikeBodyPart(parts.last);
    if (firstIsBody && !lastIsBody) return parts.length - 1;
    if (lastIsBody && !firstIsBody) return 0;
    return parts.length - 1;
  }

  bool _looksLikeActionName(String value) {
    const keywords = [
      '举',
      '推',
      '拉',
      '蹲',
      '卧',
      '划',
      '飞鸟',
      '卷',
      '弯举',
      '硬拉',
      '下压',
      '挺身',
      '引体',
      '转体',
      '冲刺',
      '跳',
      '平板',
    ];
    return keywords.any(value.contains);
  }

  bool _looksLikeBodyPart(String value) {
    const keywords = [
      '肩',
      '背',
      '胸',
      '腿',
      '臀',
      '腹',
      '臂',
      '肱',
      '核心',
      '前束',
      '中束',
      '后束',
    ];
    return keywords.any(value.contains);
  }

  Set<String> _collectAutoPromptSummaries() {
    final result = <String>{};
    for (final message in _messages) {
      final summary = _extractAnalysisSummary(
        (message['action_parse'] ?? '').toString(),
      );
      if (summary.isNotEmpty) {
        result.add(_normalizeDetailText(summary));
      }
    }
    return result;
  }

  String _extractAnalysisSummary(String parseRaw) {
    final raw = parseRaw.trim();
    if (raw.isEmpty) return '';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return '';
      return (decoded['summary'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  String _normalizeDetailText(String value) {
    return value.replaceAll(RegExp(r'\s+'), '');
  }

  String _resolveMessageTimestamp(Map<String, dynamic> message) {
    final ask = (message['ask_time'] ?? '').toString().trim();
    final answer = (message['answer_time'] ?? '').toString().trim();
    return ask.isNotEmpty ? ask : answer;
  }

  bool _shouldShowMessageTimeTag(int index) {
    if (index == 0) return true;
    final current = _parseCustomTimestamp(
      _resolveMessageTimestamp(_messages[index]),
    );
    final previous = _parseCustomTimestamp(
      _resolveMessageTimestamp(_messages[index - 1]),
    );
    if (current.millisecondsSinceEpoch == 0 ||
        previous.millisecondsSinceEpoch == 0) {
      return false;
    }
    if (!_isSameDay(current, previous)) {
      return true;
    }
    return current.difference(previous).inMinutes >= 5;
  }

  DateTime _parseCustomTimestamp(String timestamp) {
    final raw = timestamp.trim();
    if (raw.isEmpty) return DateTime.fromMillisecondsSinceEpoch(0);
    final parts = raw.split(' ');
    if (parts.length == 2 && parts[0].contains(':') && parts[1].contains('-')) {
      final dt = DateTime.tryParse('${parts[1]} ${parts[0]}');
      if (dt != null) return dt;
    }
    final normalized = raw.replaceAll('/', '-');
    final direct = DateTime.tryParse(normalized);
    if (direct != null) return direct;
    final withSeconds = DateTime.tryParse('$normalized:00');
    if (withSeconds != null) return withSeconds;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  String _weekdayZh(int weekday) {
    const names = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
    return names[(weekday - 1).clamp(0, 6)];
  }

  String _weekdayShortZh(int weekday) {
    const names = ['一', '二', '三', '四', '五', '六', '日'];
    return names[(weekday - 1).clamp(0, 6)];
  }

  DateTime _startOfWeekMonday(DateTime dt) {
    final dayStart = DateTime(dt.year, dt.month, dt.day);
    final offsetFromMonday = dt.weekday - DateTime.monday;
    return dayStart.subtract(Duration(days: offsetFromMonday));
  }

  String _formatWeChatStyleTime(String? rawTimestamp) {
    if (rawTimestamp == null || rawTimestamp.trim().isEmpty) return '';
    final dt = _parseCustomTimestamp(rawTimestamp);
    if (dt.millisecondsSinceEpoch == 0) return rawTimestamp;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final dayBeforeYesterdayStart =
        todayStart.subtract(const Duration(days: 2));
    final minuteText = '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';

    if (_isSameDay(dt, now)) {
      return '今天 $minuteText';
    }

    if (_isSameDay(dt, yesterdayStart)) {
      return '昨天 $minuteText';
    }

    if (_isSameDay(dt, dayBeforeYesterdayStart)) {
      return '前天 $minuteText';
    }

    final thisWeekStart = _startOfWeekMonday(now);
    final nextWeekStart = thisWeekStart.add(const Duration(days: 7));
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));

    if (!dt.isBefore(thisWeekStart) && dt.isBefore(nextWeekStart)) {
      return '${_weekdayZh(dt.weekday)} $minuteText';
    }

    if (!dt.isBefore(lastWeekStart) && dt.isBefore(thisWeekStart)) {
      return '上周${_weekdayShortZh(dt.weekday)} $minuteText';
    }

    if (dt.year == now.year) {
      return '${dt.month}月${dt.day}日 $minuteText';
    }

    return '${dt.year}年${dt.month}月${dt.day}日 $minuteText';
  }

  void _scrollToBottom({bool immediate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      if (immediate) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }
}

class _TopActionButton extends StatelessWidget {
  final String iconAsset;
  final String label;

  const _TopActionButton({
    required this.iconAsset,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: 30,
              minHeight: 30,
            ),
            visualDensity: VisualDensity.compact,
            splashRadius: 18,
            onPressed: () {},
            icon: Image.asset(
              iconAsset,
              width: 24,
              height: 24,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.circle,
                size: 16,
                color: Color(0xFF6F4DFC),
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -2),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF6F4DFC),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryMessageBlock extends StatelessWidget {
  static final Map<String, Future<Uint8List?>> _thumbnailFutureCache =
      <String, Future<Uint8List?>>{};

  final Map<String, dynamic> message;
  final bool showTimeTag;
  final String timeText;
  final String parseSummary;
  final Set<String> autoPromptSummaries;

  _HistoryMessageBlock({
    required this.message,
    required this.showTimeTag,
    required this.timeText,
    required this.parseSummary,
    required this.autoPromptSummaries,
  });

  @override
  Widget build(BuildContext context) {
    final String parseResult =
        (message['action_parse'] ?? '').toString().trim();
    final String userMessage =
        (message['user_message'] ?? '').toString().trim();
    final String serverMessage = WorkoutPlanParser.stripPlanTags(
      (message['server_message'] ?? '').toString(),
    ).trim();
    final String videoPath = (message['video_path'] ?? '').toString().trim();
    final bool hideUserMessage = _shouldHideAutoUserPrompt(
      userMessage,
      autoPromptSummaries: autoPromptSummaries,
    );
    final bool hideServerMessage = _shouldHideServerMessage(
      serverMessage,
      parseSummary: parseSummary,
      autoPromptSummaries: autoPromptSummaries,
    );
    final Widget? correctionWidget = _buildCorrectionCards(
      context,
      parseResult: parseResult,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTimeTag && timeText.isNotEmpty)
            Center(
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF).withOpacity(0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  timeText,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF9CA3AF),
                  ),
                ),
              ),
            ),
          if (userMessage.isNotEmpty && !hideUserMessage) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4C66FD), Color(0xFF724AFB)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: MarkdownMessage(
                      data: userMessage,
                      textColor: Colors.white,
                      fontSize: 14,
                      lineHeight: 1.35,
                      fontWeight: FontWeight.w500,
                      linkColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (videoPath.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 150,
                    height: 170,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EFFF),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x236F4DFC),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildVideoPreview(videoPath),
                        Container(
                          color: const Color(0x33000000),
                        ),
                        const Center(
                          child: Icon(
                            Icons.play_circle_outline_rounded,
                            size: 46,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (!_videoExists(videoPath))
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '视频文件不存在',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10, color: Colors.redAccent),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (correctionWidget != null) ...[
            correctionWidget,
            const SizedBox(height: 8),
          ],
          if (serverMessage.isNotEmpty && !hideServerMessage)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: const Icon(
                    Icons.smart_toy_outlined,
                    size: 18,
                    color: Color(0xFF6F4DFC),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFFFF).withOpacity(0.92),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE7EEFF)),
                    ),
                    child: MarkdownMessage(
                      data: serverMessage,
                      textColor: Color(0xFF333333),
                      fontSize: 14,
                      lineHeight: 1.42,
                      fontWeight: FontWeight.w500,
                      linkColor: Color(0xFF6F4DFC),
                      codeBackgroundColor: Color(0xFFF4F6FB),
                      quoteStripeColor: Color(0xFFB6C6FF),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildVideoPreview(String videoPath) {
    if (!_videoExists(videoPath)) {
      return _buildVideoFallback();
    }
    return FutureBuilder<Uint8List?>(
      future: _thumbnailFutureFor(videoPath),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
          );
        }
        return _buildVideoFallback();
      },
    );
  }

  Widget _buildVideoFallback() {
    return Image.asset(
      AssetConfig.defaultMovementIcon,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: const Color(0xFFE8EFFF),
      ),
    );
  }

  Future<Uint8List?> _thumbnailFutureFor(String videoPath) {
    return _thumbnailFutureCache.putIfAbsent(
      videoPath,
      () => _extractVideoThumbnail(videoPath),
    );
  }

  Future<Uint8List?> _extractVideoThumbnail(String videoPath) async {
    final file = File(videoPath);
    if (!file.existsSync()) return null;

    final tempPath = join(
      Directory.systemTemp.path,
      'history_thumb_${videoPath.hashCode}_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    final ffmpegInput = videoPath.replaceAll('\\', '/').replaceAll('"', r'\"');
    final ffmpegOutput = tempPath.replaceAll('\\', '/').replaceAll('"', r'\"');

    try {
      final FFmpegSession session = await FFmpegKit.execute(
        '-y -ss 0.1 -i "$ffmpegInput" -frames:v 1 "$ffmpegOutput"',
      );
      final returnCode = await session.getReturnCode();
      if (!ReturnCode.isSuccess(returnCode)) {
        return null;
      }
      final thumbFile = File(tempPath);
      if (!thumbFile.existsSync()) {
        return null;
      }
      return await thumbFile.readAsBytes();
    } catch (_) {
      return null;
    } finally {
      try {
        final thumbFile = File(tempPath);
        if (thumbFile.existsSync()) {
          await thumbFile.delete();
        }
      } catch (_) {}
    }
  }

  bool _videoExists(String path) {
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  bool _shouldHideServerMessage(
    String text, {
    required String parseSummary,
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '分析中...') return true;
    final normalized = _normalizeText(value);
    if (parseSummary.isNotEmpty && normalized == _normalizeText(parseSummary)) {
      return true;
    }
    return autoPromptSummaries.contains(normalized);
  }

  bool _shouldHideAutoUserPrompt(
    String text, {
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '视频分析请求') return true;
    return autoPromptSummaries.contains(_normalizeText(value));
  }

  String _normalizeText(String value) {
    return value.replaceAll(RegExp(r'\s+'), '');
  }

  Widget? _buildCorrectionCards(
    BuildContext context, {
    required String parseResult,
  }) {
    if (parseResult.isEmpty) return null;

    try {
      final dynamic decoded = jsonDecode(parseResult);
      if (decoded is! Map<String, dynamic>) return null;
      final parsed = VideoParseResp.fromJson(decoded);
      final data = parsed.data;
      if (data == null) return null;

      final widgets = <Widget>[];
      final hasStart = (data.startPicUrl ?? '').trim().isNotEmpty &&
          (data.startAnglePicList?.isNotEmpty ?? false);
      final hasEnd = (data.endPicUrl ?? '').trim().isNotEmpty &&
          (data.endAnglePicList?.isNotEmpty ?? false);

      if (hasStart) {
        widgets.add(
          _buildTwoColumnCard(
            context,
            mainImageUrl: data.startPicUrl!.trim(),
            subImageUrls: data.startAnglePicList ?? const <AnglePicList>[],
            startOrEnd: true,
          ),
        );
      }

      if (hasEnd) {
        if (widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: 8));
        }
        widgets.add(
          _buildTwoColumnCard(
            context,
            mainImageUrl: data.endPicUrl!.trim(),
            subImageUrls: data.endAnglePicList ?? const <AnglePicList>[],
            startOrEnd: false,
          ),
        );
      }

      if (widgets.isEmpty) return null;

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: widgets,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Widget _buildTwoColumnCard(
    BuildContext context, {
    required String mainImageUrl,
    required List<AnglePicList> subImageUrls,
    required bool startOrEnd,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = screenWidth * 0.86;
    final validItems = subImageUrls
        .where((e) => (e.picUrlList ?? const <String>[]).isNotEmpty)
        .toList();

    if (validItems.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: cardWidth,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A6F4DFC),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _networkImage(
                  _resolveUrl(mainImageUrl),
                  width: 94,
                  height: 94,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, right: 4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6F4DFC),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    startOrEnd ? '起点' : '终点',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              children: validItems.map((pic) {
                final picUrl = pic.picUrlList!.first;
                final text = (pic.descr ?? '').trim();
                return SizedBox(
                  width: 82,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _networkImage(
                          _resolveUrl(picUrl),
                          width: 64,
                          height: 64,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        text.isEmpty ? '-' : text,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF333333),
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _networkImage(
    String url, {
    required double width,
    required double height,
  }) {
    return Image.network(
      url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: const Color(0xFFE8EFFF),
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFF9CA3AF),
        ),
      ),
    );
  }

  String _resolveUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return value;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/')) {
      return '${RadishApi.baseUrl}$value';
    }
    return value;
  }
}

class _ActionDisplay {
  final String title;
  final List<String> tags;

  const _ActionDisplay({
    required this.title,
    required this.tags,
  });
}
