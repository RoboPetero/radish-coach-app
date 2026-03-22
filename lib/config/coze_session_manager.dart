import 'dart:convert';

import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import 'package:radish_coach_app/controllers/my_controller.dart';

class CozeSessionManager {
  const CozeSessionManager._();

  static const String _persistentUserIdKey = 'coze_persistent_user_id';
  static const String _botConversationMapKey = 'coze_bot_conversation_map';

  /// Stable user_id for all Coze API calls.
  /// Priority: logged-in user.id > SharedPreferences fallback UUID.
  static Future<String> getCozeUserId() async {
    try {
      final myController = Get.find<MyController>();
      final user = myController.user;
      if (user != null && user.id != 0) {
        return user.id.toString();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    String? stored = prefs.getString(_persistentUserIdKey);
    if (stored != null && stored.trim().isNotEmpty) {
      return stored.trim();
    }
    final String newId = 'radish_${const Uuid().v4()}';
    await prefs.setString(_persistentUserIdKey, newId);
    return newId;
  }

  /// Load the persisted conversation_id for a specific bot.
  static Future<String?> getConversationId(String botId) async {
    final map = await _loadMap();
    final String? value = map[botId.trim()];
    return (value != null && value.trim().isNotEmpty) ? value.trim() : null;
  }

  /// Persist conversation_id for a specific bot.
  static Future<void> saveConversationId(
      String botId, String conversationId) async {
    final map = await _loadMap();
    map[botId.trim()] = conversationId.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_botConversationMapKey, json.encode(map));
  }

  static Future<Map<String, String>> _loadMap() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_botConversationMapKey);
    if (raw == null || raw.trim().isEmpty) return <String, String>{};
    try {
      final dynamic decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
            (key, value) => MapEntry(key.toString(), value.toString()));
      }
    } catch (_) {}
    return <String, String>{};
  }
}
