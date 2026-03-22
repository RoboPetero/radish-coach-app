import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/features/workout_plan/application/workout_plan_parser.dart';
import '../util/sql/DatabaseHelper.dart';

class ChatHistoryController extends GetxController {
  final chatCategory = <Map<String, dynamic>>[].obs;
  final chatMessages = <Map<String, dynamic>>[].obs;
  final searchKeyword = ''.obs;
  final previewTextMap = <int, String>{}.obs;
  final thumbnailUrlMap = <int, String>{}.obs;

  Future<void> loadChatHistory() async {
    try {
      final categories = await DatabaseHelper().getCategories();
      chatCategory.value = categories.reversed.toList();
      previewTextMap.clear();
      thumbnailUrlMap.clear();

      await _loadMessagePreviews();
      _loadActionThumbnails();
    } catch (e) {
      debugPrint('加载聊天记录失败: $e');
    }
  }

  @override
  void onInit() {
    super.onInit();
  }

  Future<void> getMessagesByCategory(String category) async {
    try {
      final messages = await DatabaseHelper().getMessagesByCategory(category);
      chatMessages.value = messages
          .map((raw) => _sanitizeHistoryMessage(Map<String, dynamic>.from(raw)))
          .toList();
    } catch (e) {
      debugPrint('加载聊天记录失败: $e');
    }
  }

  Future<void> getMessagesByCategoryIds(List<int> categoryIds) async {
    final ids = categoryIds.where((id) => id > 0).toList();
    if (ids.isEmpty) {
      chatMessages.clear();
      return;
    }

    try {
      final merged = <Map<String, dynamic>>[];
      for (final id in ids.reversed) {
        final messages = await DatabaseHelper().getMessagesByCategory('$id');
        merged.addAll(
          messages.map(
            (raw) => _sanitizeHistoryMessage(Map<String, dynamic>.from(raw)),
          ),
        );
      }
      chatMessages.value = merged;
    } catch (e) {
      debugPrint('加载聚合聊天记录失败: $e');
    }
  }

  List<Map<String, dynamic>> get filteredChatCategory {
    final grouped = _groupedChatCategory();
    final keyword = searchKeyword.value.trim();
    if (keyword.isEmpty) {
      return grouped;
    }
    return grouped.where((chat) {
      final action = (chat['action_name'] ?? '').toString();
      final preview = (chat['preview'] ?? '').toString();
      return action.contains(keyword) || preview.contains(keyword);
    }).toList();
  }

  List<Map<String, dynamic>> _groupedChatCategory() {
    final grouped = <String, _ChatHistoryGroup>{};

    for (final chat in chatCategory) {
      final id = chat['id'] as int? ?? -1;
      final action = (chat['action_name'] ?? '').toString().trim();
      final actionKey = _groupingKey(action);
      final key = actionKey.isEmpty ? 'unknown_$id' : actionKey;
      final group = grouped.putIfAbsent(
        key,
        () => _ChatHistoryGroup(latestChat: Map<String, dynamic>.from(chat)),
      );
      if (id > 0) {
        group.categoryIds.add(id);
        final preview = (previewTextMap[id] ?? '').trim();
        if (preview.isNotEmpty &&
            preview != '暂无聊天内容' &&
            !group.previewCandidates.contains(preview)) {
          group.previewCandidates.add(preview);
        }
      }
    }

    return grouped.values.map((group) {
      final merged = Map<String, dynamic>.from(group.latestChat);
      merged['category_ids'] = group.categoryIds;
      merged['preview'] = group.previewCandidates.isEmpty
          ? '暂无聊天内容'
          : group.previewCandidates.take(2).join('；');
      return merged;
    }).toList();
  }

  String _groupingKey(String actionPath) {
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

  Future<void> _loadMessagePreviews() async {
    for (final chat in chatCategory) {
      final int id = chat['id'] as int? ?? -1;
      if (id <= 0) continue;

      try {
        final messages = await DatabaseHelper().getMessagesByCategory('$id');
        if (messages.isEmpty) {
          previewTextMap[id] = '暂无聊天内容';
          continue;
        }

        previewTextMap[id] = _pickPreviewText(messages);
      } catch (e) {
        debugPrint('加载聊天预览失败(id=$id): $e');
      }
    }
  }

  String _pickPreviewText(List<Map<String, dynamic>> messages) {
    final summarySet = <String>{};
    for (final raw in messages) {
      final message = Map<String, dynamic>.from(raw);
      final summary = _extractAnalysisSummary(
        (message['action_parse'] ?? '').toString(),
      );
      if (summary.isNotEmpty) {
        summarySet.add(_normalizeText(summary));
      }
    }

    for (final raw in messages.reversed) {
      final message = Map<String, dynamic>.from(raw);
      final serverMsg = WorkoutPlanParser.stripPlanTags(
        (message['server_message'] ?? '').toString(),
      ).trim();
      final parseSummary = _extractAnalysisSummary(
        (message['action_parse'] ?? '').toString(),
      );
      if (serverMsg.isNotEmpty &&
          !_shouldHideServerPreview(
            serverMsg,
            parseSummary: parseSummary,
            autoPromptSummaries: summarySet,
          )) {
        return serverMsg;
      }
      final userMsg = (message['user_message'] ?? '').toString().trim();
      if (userMsg.isNotEmpty &&
          !_shouldHideUserPreview(
            userMsg,
            autoPromptSummaries: summarySet,
          )) {
        return userMsg;
      }
    }
    return '暂无聊天内容';
  }

  Map<String, dynamic> _sanitizeHistoryMessage(Map<String, dynamic> message) {
    final sanitized = Map<String, dynamic>.from(message);
    sanitized['server_message'] = WorkoutPlanParser.stripPlanTags(
      (sanitized['server_message'] ?? '').toString(),
    );
    return sanitized;
  }

  bool _shouldHideUserPreview(
    String text, {
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '视频分析请求') return true;
    return autoPromptSummaries.contains(_normalizeText(value));
  }

  bool _shouldHideServerPreview(
    String text, {
    required String parseSummary,
    required Set<String> autoPromptSummaries,
  }) {
    final value = text.trim();
    if (value.isEmpty) return false;
    if (value == '分析中...') return true;
    final normalized = _normalizeText(value);
    if (parseSummary.isNotEmpty &&
        normalized == _normalizeText(parseSummary)) {
      return true;
    }
    return autoPromptSummaries.contains(normalized);
  }

  String _extractAnalysisSummary(String parseRaw) {
    final raw = parseRaw.trim();
    if (raw.isEmpty) return '';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return '';
      final summary = (decoded['summary'] ?? '').toString().trim();
      return summary;
    } catch (_) {
      return '';
    }
  }

  String _normalizeText(String value) {
    return value.replaceAll(RegExp(r'\s+'), '');
  }

  Future<void> _loadActionThumbnails() async {
    for (final chat in chatCategory) {
      final int id = chat['id'] as int? ?? -1;
      final actionName = (chat['action_name'] ?? '').toString();
      if (id <= 0 || actionName.isEmpty) continue;

      try {
        final selectedMap = await RadishApi.getMovementTreeByName(actionName);
        final icon = _extractIcon(selectedMap);
        if (icon.isEmpty) continue;

        thumbnailUrlMap[id] = icon.startsWith('http')
            ? icon
            : '${RadishApi.baseUrl}$icon';
      } catch (e) {
        debugPrint('加载动作缩略图失败(id=$id): $e');
      }
    }
  }

  String _extractIcon(Map<int, MovementResp>? selectedMap) {
    if (selectedMap == null || selectedMap.isEmpty) return '';
    for (final key in const [1, 2, 3]) {
      final icon = selectedMap[key]?.icon?.trim() ?? '';
      if (icon.isNotEmpty) return icon;
    }
    return '';
  }
}

class _ChatHistoryGroup {
  _ChatHistoryGroup({required this.latestChat});

  final Map<String, dynamic> latestChat;
  final List<int> categoryIds = <int>[];
  final List<String> previewCandidates = <String>[];
}
