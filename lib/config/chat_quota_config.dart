class ChatQuotaConfig {
  const ChatQuotaConfig._();

  /// Whether per-account chat quota is enabled.
  static const bool enabled = true;

  /// Max chat requests each account can start.
  ///
  /// Manual tuning entry:
  /// - Current debug value: 500
  /// - Update this number directly when needed.
  static const int maxConversationsPerAccount = 500;

  /// SharedPreferences key prefix for usage counters.
  static const String usageKeyPrefix = 'chat_quota_usage_v1_';
}
