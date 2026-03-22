import 'dart:io';
import 'package:flutter/material.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

class ImageUploader {
  static final Dio _dio = Dio();

  /// 检查并请求权限
  static Future<bool> _checkPermission() async {
    final status = await Permission.photos.status;
    if (status.isDenied) {
      final result = await Permission.photos.request();
      return result.isGranted;
    }
    return status.isGranted;
  }

  /// 选择图片
  static Future<List<File>> pickImages({
    int maxFiles = 9,
    RequestType requestType = RequestType.image,
  }) async {
    if (!await _checkPermission()) {
      throw Exception('Permission denied');
    }

    final List<AssetEntity>? result = await AssetPicker.pickAssets(
      BuildContext as BuildContext,
      pickerConfig: AssetPickerConfig(
        maxAssets: maxFiles,
        requestType: requestType,
        specialPickerType: SpecialPickerType.wechatMoment,
        selectedAssets: [],
        themeColor: Colors.blue,
        textDelegate: const AssetPickerTextDelegate(),
      ),
    );

    if (result == null || result.isEmpty) return [];

    // 转换 AssetEntity 为 File
    List<File> files = [];
    for (final asset in result) {
      final file = await _convertAssetToFile(asset);
      if (file != null) files.add(file);
    }

    return files;
  }

  /// 将 AssetEntity 转换为 File
  static Future<File?> _convertAssetToFile(AssetEntity asset) async {
    try {
      final file = await asset.file;
      if (file == null) return null;

      // 如果是iOS的HEIC格式需要转换
      if (path.extension(file.path).toLowerCase() == '.heic') {
        return await _convertHeicToJpg(file);
      }

      return file;
    } catch (e) {
      print('转换失败: $e');
      return null;
    }
  }

  /// 转换HEIC为JPG
  static Future<File> _convertHeicToJpg(File heicFile) async {
    final dir = await getTemporaryDirectory();
    final jpgPath = path.join(dir.path, '${DateTime.now().millisecondsSinceEpoch}.jpg');
    // final command = 'magick convert "${heicFile.path}" "$jpgPath"';
    await Process.run('convert', [heicFile.path, jpgPath]);
    return File(jpgPath);
  }

  /// 上传文件到服务器
  static Future<void> uploadFiles(List<File> files, String uploadUrl) async {
    try {
      List<MultipartFile> multipartFiles = [];

      for (final file in files) {
        final multipartFile = await MultipartFile.fromFile(
          file.path,
          filename: path.basename(file.path), // 逗号结尾
        ); // 正确闭合括号
        multipartFiles.add(multipartFile); // 添加分号
      }

            final formData = FormData.fromMap({
            'files': multipartFiles,
            'timestamp': DateTime.now().toString(),
            });

        final response = await _dio.post(
          uploadUrl,
          data: formData,
          onSendProgress: (sent, total) {
            final progress = (sent / total * 100).toStringAsFixed(1);
            print('上传进度: $progress%');
          },
        );

        if (response.statusCode == 200) {
          print('上传成功: ${response.data}');
        } else {
          throw Exception('上传失败: ${response.statusCode}');
        }
      } on DioException catch (e) {
      throw Exception('上传错误: ${e.message}');
    }
  }
}