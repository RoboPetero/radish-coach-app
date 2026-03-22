import 'package:get/get.dart';
import 'package:radish_coach_app/config/chat_quota_config.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatQuotaStatus {
  final bool enabled;
  final int used;
  final int limit;
  final String accountKey;

  const ChatQuotaStatus({
    required this.enabled,
    required this.used,
    required this.limit,
    required this.accountKey,
  });

  bool get isExceeded => enabled && used >= limit;

  int get remaining {
    if (!enabled) {
      return 1 << 30;
    }
    final value = limit - used;
    return value < 0 ? 0 : value;
  }
}

class ChatQuotaService {
  Future<ChatQuotaStatus> getStatus() async {
    if (!ChatQuotaConfig.enabled) {
      return const ChatQuotaStatus(
        enabled: false,
        used: 0,
        limit: 0,
        accountKey: 'disabled',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final accountKey = await _resolveAccountKey(prefs);
    final key = '${ChatQuotaConfig.usageKeyPrefix}$accountKey';
    final used = prefs.getInt(key) ?? 0;
    return ChatQuotaStatus(
      enabled: true,
      used: used,
      limit: ChatQuotaConfig.maxConversationsPerAccount,
      accountKey: accountKey,
    );
  }

  Future<ChatQuotaStatus> increaseUsage() async {
    if (!ChatQuotaConfig.enabled) {
      return const ChatQuotaStatus(
        enabled: false,
        used: 0,
        limit: 0,
        accountKey: 'disabled',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final accountKey = await _resolveAccountKey(prefs);
    final key = '${ChatQuotaConfig.usageKeyPrefix}$accountKey';
    final current = prefs.getInt(key) ?? 0;
    final next = current + 1;
    await prefs.setInt(key, next);
    return ChatQuotaStatus(
      enabled: true,
      used: next,
      limit: ChatQuotaConfig.maxConversationsPerAccount,
      accountKey: accountKey,
    );
  }

  Future<String> _resolveAccountKey(SharedPreferences prefs) async {
    if (Get.isRegistered<MyController>()) {
      final controller = Get.find<MyController>();
      final userId = controller.user?.id ?? 0;
      if (userId > 0) {
        await prefs.setInt('chat_quota_user_id', userId);
        return 'uid_$userId';
      }
    }

    final cachedUserId = prefs.getInt('chat_quota_user_id') ?? 0;
    if (cachedUserId > 0) {
      return 'uid_$cachedUserId';
    }

    final accessToken = (prefs.getString('accessToken') ?? '').trim();
    if (accessToken.isNotEmpty) {
      return 'token_${_stableHash(accessToken)}';
    }
    return 'guest';
  }

  String _stableHash(String value) {
    int hash = 5381;
    for (final code in value.codeUnits) {
      hash = ((hash << 5) + hash + code) & 0x7fffffff;
    }
    return hash.toRadixString(16);
  }
}
