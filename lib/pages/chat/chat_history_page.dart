import 'package:flutter/material.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:get/get.dart';

import '../../config/asset_config.dart';
import '../../controllers/chat_history_controller.dart';
import 'chat_history_detail_page.dart';

class ChatHistoryPage extends StatefulWidget {
  const ChatHistoryPage({super.key});

  @override
  State<ChatHistoryPage> createState() => _ChatHistoryPageState();
}

class _ChatHistoryPageState extends State<ChatHistoryPage> {
  late final ChatHistoryController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(ChatHistoryController());
    _controller.loadChatHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF333333)),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '历史记录',
          style: TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE8E0FF)),
                ),
                child: TextField(
                  onChanged: (value) => _controller.searchKeyword.value = value,
                  decoration: const InputDecoration(
                    hintText: '搜索动作或聊天记录...',
                    hintStyle: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                    prefixIcon: Icon(Icons.search, size: 20, color: Color(0xFF9CA3AF)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.only(top: 10),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Obx(() {
                final list = _controller.filteredChatCategory;
                if (list.isEmpty) {
                  return const Center(
                    child: Text(
                      '暂无聊天记录',
                      style: TextStyle(color: Color(0xFF9CA3AF)),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final chat = list[index];
                    final categoryId = chat['id'] as int? ?? -1;
                    final categoryIds = ((chat['category_ids'] as List?) ?? const [])
                        .map((e) => int.tryParse(e.toString()) ?? -1)
                        .where((id) => id > 0)
                        .toList();
                    if (categoryIds.isEmpty && categoryId > 0) {
                      categoryIds.add(categoryId);
                    }
                    final latestCategoryId =
                        categoryIds.isNotEmpty ? categoryIds.first : categoryId;
                    final actionPath = (chat['action_name'] ?? '').toString();
                    final actionDisplay = _resolveActionDisplay(actionPath);
                    final title = actionDisplay.title;
                    final tags = actionDisplay.tags;
                    final preview = (chat['preview'] ??
                            _controller.previewTextMap[latestCategoryId] ??
                            '暂无聊天内容')
                        .toString();
                    final time =
                        _formatWeChatStyleTime((chat['update_time'] ?? '').toString());
                    final thumbnailUrl = _controller.thumbnailUrlMap[latestCategoryId];

                    return _HistoryCard(
                      title: title,
                      preview: preview,
                      time: time,
                      tags: tags,
                      thumbnailUrl: thumbnailUrl,
                      onTap: () => _openHistoryDetail(
                        chat: chat,
                        categoryIds: categoryIds,
                        title: title,
                        tags: tags,
                        thumbnailUrl: thumbnailUrl,
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openHistoryDetail({
    required Map<String, dynamic> chat,
    required List<int> categoryIds,
    required String title,
    required List<String> tags,
    required String? thumbnailUrl,
  }) async {
    final String actionName = (chat['action_name'] ?? '').toString();
    final mergedCategoryIds = categoryIds.where((id) => id > 0).toSet().toList();
    if (mergedCategoryIds.isEmpty || actionName.isEmpty) return;

    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    try {
      await _controller.getMessagesByCategoryIds(mergedCategoryIds);
      final selectedMap = await RadishApi.getMovementTreeByName(actionName);

      if (Get.isDialogOpen ?? false) {
        Get.back();
      }

      if (!mounted) return;
      final detailResult = await Get.to(
        () => ChatHistoryDetailPage(
          actionName: actionName,
          displayTitle: title,
          tags: tags,
          thumbnailUrl: thumbnailUrl,
          primaryCategoryId: mergedCategoryIds.first,
          messages: List<Map<String, dynamic>>.from(_controller.chatMessages),
          selectedMovementItemMap: selectedMap,
        ),
      );
      if (detailResult != null) {
        Get.back(result: detailResult);
      }
    } catch (e) {
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }
      debugPrint('恢复聊天记录失败: $e');
    }
  }

  String _displayActionName(String actionPath) {
    return _resolveActionDisplay(actionPath).title;
  }

  List<String> _extractTags(String actionPath) {
    return _resolveActionDisplay(actionPath).tags;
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

  String _formatWeChatStyleTime(String rawTimestamp) {
    final dt = _parseCustomTimestamp(rawTimestamp);
    if (dt == null) return rawTimestamp;

    final now = DateTime.now();
    final minuteText = '${_twoDigits(dt.hour)}:${_twoDigits(dt.minute)}';
    final todayStart = DateTime(now.year, now.month, now.day);

    if (_isSameDay(dt, now)) {
      return '今天 $minuteText';
    }

    if (_isSameDay(dt, todayStart.subtract(const Duration(days: 1)))) {
      return '昨天 $minuteText';
    }

    if (_isSameDay(dt, todayStart.subtract(const Duration(days: 2)))) {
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

  DateTime? _parseCustomTimestamp(String timestamp) {
    final raw = timestamp.trim();
    if (raw.isEmpty) return null;

    final parts = raw.split(' ');
    if (parts.length == 2 && parts[0].contains(':') && parts[1].contains('-')) {
      return DateTime.tryParse('${parts[1]} ${parts[0]}');
    }

    final normalized = raw.replaceAll('/', '-');
    return DateTime.tryParse(normalized) ?? DateTime.tryParse('$normalized:00');
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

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

  String _twoDigits(int n) {
    return n.toString().padLeft(2, '0');
  }
}

class _HistoryCard extends StatelessWidget {
  final String title;
  final String preview;
  final String time;
  final List<String> tags;
  final String? thumbnailUrl;
  final VoidCallback onTap;

  const _HistoryCard({
    required this.title,
    required this.preview,
    required this.time,
    required this.tags,
    required this.thumbnailUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF0E9FF)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _buildThumbnail(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF333333),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            time,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                          height: 1.35,
                        ),
                      ),
                      if (tags.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: List.generate(tags.length, (index) {
                            return _HistoryTag(
                              text: tags[index],
                              index: index,
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    if (thumbnailUrl == null || thumbnailUrl!.isEmpty) {
      return Image.asset(
        AssetConfig.defaultMovementIcon,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallbackThumbnail(),
      );
    }

    return Image.network(
      thumbnailUrl!,
      width: 52,
      height: 52,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildFallbackThumbnail(),
    );
  }

  Widget _buildFallbackThumbnail() {
    return Container(
      width: 52,
      height: 52,
      color: const Color(0xFFE7EEFF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.fitness_center_rounded,
        size: 26,
        color: Color(0xFF6F4DFC),
      ),
    );
  }
}

class _HistoryTag extends StatelessWidget {
  final String text;
  final int index;

  const _HistoryTag({required this.text, required this.index});

  @override
  Widget build(BuildContext context) {
    final bg = index % 2 == 0 ? const Color(0xFFF3E8FF) : const Color(0xFFE8F5FF);
    final fg = index % 2 == 0 ? const Color(0xFF6F4DFC) : const Color(0xFF4A90D9);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: fg,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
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
