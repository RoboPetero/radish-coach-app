import 'dart:io';
import 'package:bot_toast/bot_toast.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class DevicePermissionUtil {
  ///相机权限申请
  static cameraPermissionReq(
      {required String purposeMsg,
      String deniedMsg = '相机权限被禁止，请到系统设置中授予相机权限'}) async {
    if (await Permission.camera.isGranted) {
      return true;
    }

    // 显示提示信息，10秒后自动隐藏
    BotToast.showText(
      //text: '便于您使用该功能相机进行拍摄用于动作分析',
      text: '用于为您提供动作建议时需要使用该权限的相关服务',
      duration: Duration(seconds: 5),
      align: Alignment.topCenter,
    );

    var permissionStatusCamera = await Permission.camera.request();
    if (permissionStatusCamera.isDenied ||
        permissionStatusCamera.isPermanentlyDenied) {
      BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
      return false;
    }
    return true;
  }

  ///内部存储权限申请
  static Future<bool> storagePermissionReq(
      {required String purposeMsg,
      String deniedMsg = '存储权限被禁止，请到系统设置中授予存储权限'}) async {
    // 先检查是否已经获得权限，如果已获得则直接返回true，不显示提示
    if (Platform.isAndroid) {
      final androidVersion = await DeviceInfoPlugin().androidInfo;
      if (androidVersion.version.sdkInt >= 33) {
        // Android 13及以上版本需要检查三个权限
        if (await Permission.photos.isGranted &&
            await Permission.videos.isGranted &&
            await Permission.audio.isGranted) {
          return true;
        }
      } else {
        // Android 13以下版本检查存储权限
        if (await Permission.storage.isGranted) {
          return true;
        }
      }
    } else if (Platform.isIOS) {
      if (await Permission.storage.isGranted) {
        return true;
      }
    }

    // 只有在没有权限时才显示提示信息
    BotToast.showText(
      text: '用于为您提供动作建议时需要使用该权限的相关服务',
      duration: Duration(seconds: 5),
      align: Alignment.topCenter,
    );

    if (Platform.isAndroid) {
      final androidVersion = await DeviceInfoPlugin().androidInfo;
      if (androidVersion.version.sdkInt >= 33) {
        if (await Permission.photos.isGranted &&
            await Permission.videos.isGranted &&
            await Permission.audio.isGranted) {
          return true;
        }

        ///从 Android 10 （API 29） 开始，storage权限已被标记为已弃用，并且自 Android 13 （API 33） 起已完全移除/停用
        ///改为三个权限
        PermissionStatus photos = await Permission.photos.request();
        PermissionStatus videos = await Permission.videos.request();
        PermissionStatus audio = await Permission.audio.request();
        if (videos == PermissionStatus.granted &&
            photos == PermissionStatus.granted &&
            audio == PermissionStatus.granted) {
          debugPrint("9999999");
          return PermissionStatus.granted.isGranted;
        } else {
          BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
          return PermissionStatus.permanentlyDenied.isGranted;
        }
      } else {
        if (await Permission.storage.isPermanentlyDenied) {
          BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
          return false;
        }
        if (await Permission.storage.isGranted) {
          return true;
        }

        if (!await Permission.storage.isGranted) {
          var permissionStatus = await Permission.storage.request();
          if (!permissionStatus.isGranted) {
            BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
            return false;
          }
        }
        return true;
      }
    } else if (Platform.isIOS) {
      if (await Permission.storage.isRestricted) {
        BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
        return false;
      }
      if (!await Permission.storage.isGranted) {
        var permissionStatus = await Permission.storage.request();
        if (!permissionStatus.isGranted) {
          return false;
        }
      }
    }
    return true;
  }

  ///手机外部存储权限申请(兼容Android 10以上）
  static Future<bool> requestStoragePermission(
      {required String purposeMsg,
      String deniedMsg = '存储权限被禁止，请到系统设置中授予存储权限'}) async {
    if (Platform.isAndroid) {
      final androidVersion = await DeviceInfoPlugin().androidInfo;
      bool isSDKAbove30 = (androidVersion.version.sdkInt) >= 30;
      if (isSDKAbove30) {
        if (await Permission.manageExternalStorage.isPermanentlyDenied) {
          BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
          return false;
        }
        if (!await Permission.manageExternalStorage.isGranted) {
          var manageExternalStorageStatus =
              await Permission.manageExternalStorage.request();
          if (!manageExternalStorageStatus.isGranted) {
            return false;
          }
        }
      } else {
        if (await Permission.storage.isPermanentlyDenied) {
          BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
          return false;
        }
        if (!await Permission.storage.isGranted) {
          var permissionStatus = await Permission.storage.request();
          if (!permissionStatus.isGranted) {
            return false;
          }
        }
      }
    } else {
      if (await Permission.storage.isRestricted) {
        BotToast.showText(text: deniedMsg, align: Alignment.topCenter);
        return false;
      }
      if (!await Permission.storage.isGranted) {
        var permissionStatus = await Permission.storage.request();
        if (!permissionStatus.isGranted) {
          return false;
        }
      }
    }
    return true;
  }

  ///手机外部存储权限申请(兼容Android 10以上）
  static Future<bool> isStoragePermissionGranted() async {
    if (Platform.isAndroid) {
      final androidVersion = await DeviceInfoPlugin().androidInfo;
      bool isSDKAbove30 = (androidVersion.version.sdkInt) >= 30;
      if (isSDKAbove30) {
        if (await Permission.manageExternalStorage.isPermanentlyDenied ||
            !await Permission.manageExternalStorage.isGranted) {
          return false;
        }
      } else {
        if (await Permission.storage.isPermanentlyDenied ||
            !await Permission.storage.isGranted) {
          return false;
        }
      }
    } else {
      if (await Permission.storage.isRestricted ||
          !await Permission.storage.isGranted) {
        return false;
      }
    }
    return true;
  }

  static Future<bool> microphonePermissionReq(
      {String purposeMsg = '需要访问麦克风'}) async {
    if (await Permission.microphone.isGranted) {
      return true;
    }

    // 显示提示信息，10秒后自动隐藏
    BotToast.showText(
      text: '用于为您提供语音聊天时需要使用该权限的相关服务',
      duration: Duration(seconds: 5),
      align: Alignment.topCenter,
    );

    final status = await Permission.microphone.request();
    if (status.isGranted) {
      return true;
    } else if (status.isDenied) {
      // 用户拒绝了权限请求
      return false;
    } else if (status.isPermanentlyDenied) {
      // 永久拒绝，跳转设置页面
      openAppSettings();
      return false;
    }
    return false;
  }
}
