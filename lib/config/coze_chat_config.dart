class CozeChatConfig {
  const CozeChatConfig._();

  // Temporary local fallback to avoid missing dart-define during build.
  static const String _embeddedServiceToken =
      'sat_sLx33g9fcSzGm51FBYcvBorIcB3kTVgzbZMGv2Xs1vaku0GzNgxxCBGWRwdZrmWd';

  /// Coze API base url, usually https://api.coze.cn or https://api.coze.com
  static const String apiBaseUrl =
      String.fromEnvironment('COZE_BASE_URL', defaultValue: 'https://api.coze.cn');

  /// Personal access token (PAT) for Coze Open API.
  static const String apiToken =
      String.fromEnvironment('COZE_API_TOKEN', defaultValue: '');

  /// Service access token (SAT) for Coze Open API.
  static const String serviceToken =
      String.fromEnvironment('COZE_SERVICE_TOKEN', defaultValue: _embeddedServiceToken);

  /// Prefer SAT when both are provided; fallback to PAT.
  static String get authToken {
    final String sat = serviceToken.trim();
    if (sat.isNotEmpty) {
      return sat;
    }
    return apiToken.trim();
  }

  /// Optional default bot id when action-level bot id is unavailable.
  static const String defaultBotId =
      String.fromEnvironment('COZE_DEFAULT_BOT_ID', defaultValue: '');
}
