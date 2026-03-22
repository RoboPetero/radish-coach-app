import 'dart:io';

import 'package:flutter/material.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

/// 设备信息相关
class MyDeviceUtil {
  static const _saveUuidKey = "_SAVE_UUID_KEY";

  static String? _userAgent;
  static String? _uniqueId;
  static String? pt;
  static String? _accessToken;
  static bool _isInitialized = false; // 添加初始化标志

  // 添加 getter 方法
  static bool get isInitialized => _isInitialized;


  /// ct=1:web, ct=2:android, ct=3:ios
  static int get ct => Platform.isIOS ? 3 : 2;

  /// fp：设备唯一编码
  // static String get fp => uniqueId;

  /// 获取user agent
  /// 如果未初始化，返回空字符串
  static String get userAgent {
    if (!_isInitialized) {
      debugPrint('警告: MyDeviceUtil 未初始化，返回空字符串');
      return '';
    }
    return _userAgent ?? '';
  }

  /// 设备唯一编码
  /// 如果未初始化，返回空字符串
  static String get uniqueId {
    if (!_isInitialized) {
      debugPrint('警告: MyDeviceUtil 未初始化，返回空字符串');
      return '';
    }
    return _uniqueId ?? '';
  }

  /// 初始化方法
  static Future<void> init() async {
    await _getUserAgent();
    await _getUniqueId();
    await _getAccessToken();
    _isInitialized = true; // 设置初始化标志
  }

  /// 获取user agent
  static Future<String> _getUserAgent() async {
    if (_userAgent != null) {
      return _userAgent!;
    }
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      _userAgent = (androidInfo.brand ?? '') + " " + (androidInfo.model ?? '') + "|" + "android" + (androidInfo.version.release ?? '') + "|" + "android";
    } else if (Platform.isIOS) {
      IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      _userAgent = (iosInfo.utsname.machine ?? '') + "|" + "ios" + (iosInfo.systemVersion ?? '') + "|" + "ios";
    } else {
      assert(false, '获取user agent失败，暂不支持该平台');
    }
    _userAgent ??= '';
    return _userAgent!;
  }

  /// 如果使用DeviceInfoPlugin获取不到uid，则使用uuid生成一个绑定设备的uid
  /// 如果不生成有效的uid，会影响退出登录功能
  static Future<String> _getUniqueId() async {
    if (_uniqueId != null) {
      return _uniqueId!;
    }
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      _uniqueId = androidInfo.id;
    } else if (Platform.isIOS) {
      IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      _uniqueId = iosInfo.identifierForVendor;
    } else {
      assert(false, '获取设备唯一ID失败，暂不支持该平台');
    }
    _uniqueId ??= await _getLocalUniqueId();
    return _uniqueId!;
  }

  /// 未获取到设备uid，则生成一个uid保存至设备中
  static Future<String> _getLocalUniqueId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    var uniqueId = prefs.getString(_saveUuidKey);
    debugPrint('获取设备唯一id失败，使用uuid来生成唯一id，uniqueId:$uniqueId');
    if (uniqueId == null || uniqueId.isEmpty) {
      var uuid = const Uuid();
      uniqueId = uuid.v4();
      await prefs.setString(_saveUuidKey, uniqueId);
    }
    return uniqueId;
  }

  static String get accessToken {
    return _accessToken ?? '';
  }

  static Future<String> _getAccessToken() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString('accessToken') ?? '';
    print('获取accessToken:$_accessToken');
    return _accessToken ?? '';
  }

  static Future<int> getLoginType() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final loginType = prefs.getInt('loginType') ?? -1;
    print('loginType:$loginType');
    return loginType;
  }

  static Future<String?> getWxOpenId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final wxOpenId = prefs.getString('wxOpenId') ?? "";
    print('wxOpenId:$wxOpenId');
    return wxOpenId;
  }

  static getHistoryPageTime() {
    DateTime now = DateTime.now();
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${twoDigits(now.month)}-${twoDigits(now.day)} '
        '${twoDigits(now.hour)}:${twoDigits(now.minute)}:${twoDigits(now.second)}';
  }

  static getCurrentTime() {
    DateTime now = DateTime.now();
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(now.hour)}:${twoDigits(now.minute)} '
        '${now.year}-${twoDigits(now.month)}-${twoDigits(now.day)}';
  }

  static String convertTimeFormat(String input) {
    print("input: ${input}");
    DateTime? parsedDate;

    // 尝试匹配格式1: "15:23 2025-01-22"
    final format1Regex = RegExp(r'^\d{2}:\d{2} \d{4}-\d{2}-\d{2}$');
    if (format1Regex.hasMatch(input)) {
      return input; // 已是目标格式，无需转换
    }

    // 尝试匹配格式2: "2025-05-27 10:25:13"
    final format2Regex = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');
    if (format2Regex.hasMatch(input)) {
      parsedDate = DateTime.tryParse(input);
      if (parsedDate != null) {
        return _formatTime(parsedDate);
      }
    }

    // 如果都不是匹配格式，尝试通用解析
    parsedDate = DateTime.tryParse(input);
    if (parsedDate != null) {
      return _formatTime(parsedDate);
    }

    // 如果无法识别，原样返回
    return input;
  }

  static String _formatTime(DateTime date) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(date.hour)}:${twoDigits(date.minute)} ${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';
  }

  static bool isVipEnd(String endTime) {
    if (endTime.isEmpty) {
      return true;
    }
    DateTime now = DateTime.now();
    DateTime end = DateTime.parse(endTime);
    return end.isBefore(now);
  }
}
