import 'package:radish_coach_app/util/device_util.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

/// Compile with:
/// flutter build apk --release --dart-define=RADISH_TEST_MODE=true
class AppTestMode {
  static const bool enabled =
      bool.fromEnvironment('RADISH_TEST_MODE', defaultValue: false);

  static const String mockAccessToken = 'radish_test_mode_access_token';
  static const String mockRefreshToken = 'radish_test_mode_refresh_token';
  static const int mockLoginType = 99;

  static const int mockUserId = 999999;
  static const String mockNickname = '测试体验账号';
  static const String mockMobile = '13800000000';
  static const int mockExperience = 9999;
  static const int mockUserLevel = 9;
  static const String mockUserLevelName = '测试会员';

  static const String mockVipExpireDate = '2099-12-31';
  static const int mockVipExpireDays = 9999;

  static Future<void> applySession() async {
    if (!enabled) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_agreed_privacy_policy', true);
    await prefs.setString('accessToken', mockAccessToken);
    await prefs.setString('refreshToken', mockRefreshToken);
    await prefs.setInt('loginType', mockLoginType);
    if (!MyDeviceUtil.isInitialized) {
      await MyDeviceUtil.init();
    }
  }
}
