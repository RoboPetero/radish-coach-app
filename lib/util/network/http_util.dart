import 'dart:convert';
import 'package:dio/dio.dart' as dio;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:radish_coach_app/pages/login/login_page.dart';
import 'package:radish_coach_app/util/log_util.dart';
import 'package:synchronized/synchronized.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import '../../widgets/fullDialog.dart';
import '../device_util.dart';
import 'http_type.dart';

class MyHttpUtil {
  static int defaultConnectTimeout = 9900000;
  static int defaultSendTimeout = 9900000;
  static int defaultReceiveTimeout = 9900000;
  late dio.Dio _dio;
  late dio.BaseOptions options;
  final _refreshLock = Lock();
  final _maxRefreshAttempts = 1;
  int _refreshAttempts = 0;

  /// 单例模式
  factory MyHttpUtil() => _instance;
  static final MyHttpUtil _instance = MyHttpUtil._();

  /// 构造函数
  MyHttpUtil._() {
    Map<String, dynamic> defaultHeader = {
      "Accept": "application/json",
      "Content-Type": "application/json;charset=UTF-8",
    };
    options = dio.BaseOptions(
      connectTimeout: Duration(milliseconds: defaultConnectTimeout),
      sendTimeout: Duration(milliseconds: defaultSendTimeout),
      receiveTimeout: Duration(milliseconds: defaultReceiveTimeout),
      headers: defaultHeader,
    );
    _dio = dio.Dio(options);

    /// 处理日志打印
    handleLogger();

    /// 处理控制台日志打印
    handleConsoleLog();
  }

  /// 锁
  var lock = Lock();

  /// 设置Headers
  Future<void> _setHeaders(Map<String, dynamic>? dependHeader, {bool needToken = true}) async {
    Map<String, dynamic> headers = {
      "Accept": "application/json",
      "Content-Type": "application/json;charset=UTF-8",
    };
    if (needToken) {
      headers['User-Agent'] = MyDeviceUtil.userAgent;
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? accessToken = prefs.getString('accessToken');
      if (accessToken != null && accessToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $accessToken';
      }
      _dio.options.connectTimeout = Duration(milliseconds: defaultConnectTimeout);
      _dio.options.receiveTimeout = Duration(milliseconds: defaultReceiveTimeout);
    }
    dependHeader?.forEach((key, value) {
      headers[key] = value;
    });
    _dio.options.headers = headers;
  }

  /// get请求
  Future get(String url, {data, Map<String, dynamic>? dependHeader, dio.CancelToken? cancelToken, Options? options}) async {
    return await handleHttpType(MyHttpType.get, url, data: data, dependHeader: dependHeader, cancelToken: cancelToken, options: options);
  }

  Future downloadWithBytes({
    required String url,
  }) async {
    final rs = await _dio.get<List<int>>(
      url,
      options: dio.Options(
        responseType: dio.ResponseType.bytes,
      ),
    );
    return rs.data;
  }

  /// post请求
  Future post(String url,
      {data,
      Map<String, dynamic>? dependHeader,
      Function(int, int)? onSendProgress,
      dio.CancelToken? cancelToken,
      bool needToken = true,
      Options? options}) async {
    /// 加锁
    return await handleHttpType(MyHttpType.post, url,
        data: data, dependHeader: dependHeader, onSendProgress: onSendProgress, cancelToken: cancelToken, needToken: needToken, options: options);
  }

  /// put请求
  Future put(String url, {data, Map<String, dynamic>? dependHeader, Function(int, int)? onSendProgress, dio.CancelToken? cancelToken, Options? options}) async {
    /// 加锁

    return await handleHttpType(MyHttpType.put, url,
        data: data, dependHeader: dependHeader, onSendProgress: onSendProgress, cancelToken: cancelToken, options: options);
  }

  /// delete请求
  Future delete(String url,
      {data, Map<String, dynamic>? dependHeader, Function(int, int)? onSendProgress, dio.CancelToken? cancelToken, Options? options}) async {
    /// 加锁

    return await handleHttpType(MyHttpType.delete, url,
        data: data, dependHeader: dependHeader, onSendProgress: onSendProgress, cancelToken: cancelToken, options: options);
  }

  /// downLoad
  Future downLoad(
    String url,
    String? savePath, {
    Function(int, int)? onReceiveProgress,
    dio.CancelToken? cancelToken,
    bool needHead = false,
  }) async {
    try {
      Map<String, dynamic> headers = {};
      if (needHead) {
        headers['Accept'] = "application/json";
        headers['Content-Type'] = "application/json;charset=UTF-8";
      }
      _dio.options.headers = headers;
      _dio.options.connectTimeout = Duration(milliseconds: defaultConnectTimeout);
      _dio.options.receiveTimeout = Duration(milliseconds: defaultReceiveTimeout);
      _dio.options.sendTimeout = Duration(milliseconds: defaultSendTimeout);

      /// 处理日志打印
      handleLogger();

      dio.Response resp = await _dio.download(
        url,
        savePath,
        onReceiveProgress: onReceiveProgress,
        cancelToken: cancelToken,
      );
      return resp.data;
    } on dio.DioError catch (error) {
      debugPrint('downLoad url:$url,cancelToken:$cancelToken');
      debugPrint('downLoad error:${error.toString()}');
      _handleError(error);
    }
  }

  /// 处理日志打印
  void handleLogger() {
    if (/**BaseService.to!.envType != MyEnvType.prod ||*/ kDebugMode) {
      _dio.interceptors.add(PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseHeader: true,
        responseBody: true,
        error: true,
        compact: true,
        maxWidth: 100,
      ));
    }
  }

  /// 处理控制台日志打印
  void handleConsoleLog() {
    if (/**BaseService.to!.envType != MyEnvType.prod ||*/ kDebugMode) {
      _dio.interceptors.add(dio.InterceptorsWrapper(onResponse: (dio.Response response, dio.ResponseInterceptorHandler handler) {
        try {
          String url = response.requestOptions.path;
          String method = response.requestOptions.method;
          dynamic params;
          if (response.requestOptions.method != 'GET') {
            params = response.requestOptions.data;
          } else {
            params = response.requestOptions.queryParameters;
          }
          String jsonQ = json.encode(params);
          Logger().d('请求地址-正确：$url \n请求方法：$method \n请求参数：$jsonQ \n请求结果：${response.data?.toString()}');
          // Logger(printer: PrettyPrinter(lineLength: 120)).d(
          //     '请求地址：$url \n请求方法：$method \n请求参数：$jsonQ \n请求结果：${response.data is String ? response.data?.toString() : ''}');
          // MyLogUtil.logError(
          //     '\n请求地址：$url \n请求方法：$method \n请求参数：$jsonQ \n请求结果：${response.data is String ? json.encode(response.data) : ''}');
        } catch (e) {
          Logger().d('网络请求打印至控制台错误：$e');
        }
        handler.next(response);
      }, onError: (dio.DioError error, dio.ErrorInterceptorHandler handler) {
        try {
          String url = error.requestOptions.path;
          String method = error.requestOptions.method;
          dynamic params;
          if (error.requestOptions.method != 'GET') {
            params = error.requestOptions.data;
          } else {
            params = error.requestOptions.queryParameters;
          }
          String jsonQ = json.encode(params);
          Logger().d('\n请求地址-错误：$url \n请求方法：$method \n请求参数：$jsonQ \n请求结果：$error');
          MyLogUtil.logError('\n请求地址：$url \n请求方法：$method \n请求参数：$jsonQ \n请求结果：$error');
        } catch (e) {
          Logger().d('网络请求打印至控制台错误：$e');
        }
        handler.next(error);
      }));
    }
  }

  /// 具体处理http请求
  Future handleHttpType(MyHttpType httpType, String url,
      {data,
      Map<String, dynamic>? dependHeader,
      Function(int, int)? onSendProgress,
      dio.CancelToken? cancelToken,
      bool needToken = true,
      Options? options}) async {
    try {
      int requestTime = DateTime.now().millisecondsSinceEpoch;
      await _setHeaders(dependHeader, needToken: needToken);
      dio.Response resp;
      try {
        resp = await _executeRequest(httpType, url, data, onSendProgress, cancelToken, options);
      } on DioException {
        rethrow;
      }
      if (needToken && resp.data is Map && resp.data.containsKey('code') && resp.data['code'] == 401) {
        await refreshToken();
        await _setHeaders(dependHeader, needToken: needToken);
        resp = await _executeRequest(httpType, url, data, onSendProgress, cancelToken, options);
      }

      /// 处理http状态码
      await _handleHttpStatus(url, resp);
      MyLogUtil.logError("$httpType$url wasteTime:${DateTime.now().millisecondsSinceEpoch - requestTime}ms");

      ///如果是流式返回，不进行解析(临时处理）
      if (options?.responseType == ResponseType.stream) {
        return resp.data;
      }

      /// 解析response
      return _parseResponse(resp);
    } on dio.DioError catch (e) {
      debugPrint('$url : $httpType error: ${e.toString()}');
      if (e is ErrorCode) {
        Get.dialog(ConfirmationDialog(
          content: e.message!,
          title: "提示",
          isOneButton: true,
          confirmText: "确定",
          onConfirm: () {
            Get.to(() => LoginPage());
          },
        ));
        return;
      }
      _handleError(e);
    }
  }

  Future<dio.Response> _executeRequest(
      MyHttpType httpType, String url, data, Function(int p1, int p2)? onSendProgress, CancelToken? cancelToken, Options? options) async {
    MyLogUtil.logError('cancelToken' "$cancelToken");
    switch (httpType) {
      case MyHttpType.get:
        return await _dio.get(url, queryParameters: data, cancelToken: cancelToken, options: options);
      case MyHttpType.post:
        if (!url.contains("/pay/order/submit")) {
          return await _dio.post(url, data: data, onSendProgress: onSendProgress, cancelToken: cancelToken, options: options);
        }
        return await _dio.post(url, data: data, queryParameters: null, onSendProgress: onSendProgress, cancelToken: cancelToken, options: options);
      case MyHttpType.put:
        return await _dio.put(url, data: data, onSendProgress: onSendProgress, cancelToken: cancelToken, options: options);
      case MyHttpType.delete:
        return await _dio.delete(url, data: data, cancelToken: cancelToken, options: options);
    }
  }

  /// 处理http状态码
  Future<void> _handleHttpStatus(String url, dio.Response resp) async {
    if (resp.statusCode == null || resp.data == null) {
      throw ErrorCode.netError;
    }
    if (resp.statusCode == HttpStatusCode.success.code) {
      return;
    }
    if (resp.statusCode == HttpStatusCode.error404.code) {
      throw ErrorCode.requestError;
    } else if (resp.statusCode == HttpStatusCode.error500.code ||
        resp.statusCode == HttpStatusCode.error501.code ||
        resp.statusCode == HttpStatusCode.error502.code ||
        resp.statusCode == HttpStatusCode.error503.code ||
        resp.statusCode == HttpStatusCode.error504.code ||
        resp.statusCode == HttpStatusCode.error505.code) {
      throw ErrorCode.serviceError;
    } else {
      throw ErrorCode.netError;
    }
  }

  /// 解析response
  dynamic _parseResponse(dio.Response response) {
    var resJson;
    if (response.data is String) {
      resJson = json.decode(response.data);
    } else if (response.data is Map) {
      resJson = response.data;
    } else if (response.data is List) {
      resJson = response.data;
    }
    return resJson;
  }

  /// 处理error
  void _handleError(dio.DioError error) {
    if (error.type == dio.DioErrorType.cancel) {
      throw ErrorCode.cancelError;
    }
    Get.dialog(ConfirmationDialog(
      content: ErrorCode.netError.message,
      title: "提示",
      isOneButton: true,
      confirmText: "确定",
    ));
  }

  // 获取保存的 Token
  Future<Map<String, String>> _getSavedTokens() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'accessToken': prefs.getString('accessToken') ?? '',
      'refreshToken': prefs.getString('refreshToken') ?? '',
    };
  }

  // 刷新 Token 的核心方法
  Future<void> refreshToken() async {
    await _refreshLock.synchronized(() async {
      try {
        if (_refreshAttempts >= _maxRefreshAttempts) {
          await _clearTokens();
          throw DioException(requestOptions: RequestOptions(path: ''), error: ErrorCode.tokenError);
        }
        _refreshAttempts++;

        final tokens = await _getSavedTokens();
        final refreshToken = tokens['refreshToken']!;

        // 使用独立实例避免循环携带 Header
        final tempDio = Dio();
        final response = await tempDio.post(
          'http://43.138.8.98/app-api/member/auth/refresh-token',
          queryParameters: {'refreshToken': refreshToken},
          options: Options(headers: {'No-Auth': 'true'}, contentType: 'application/json'),
        );
        if (response.statusCode == 200) {
          final newTokens = RefreshTokenResponse.fromJson(response.data['data']);
          await _saveTokens(newTokens);
          _refreshAttempts = 0; // 重置计数器
        } else if (response.statusCode == 401) {
          await _clearTokens();
          throw DioException(
            requestOptions: response.requestOptions,
            response: response,
            error: 'Refresh token expired',
          );
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 401) {
          await _clearTokens();
        }
        rethrow;
      } catch (e) {
        await _clearTokens();
        rethrow;
      }
    });
  }

  // 保存 Token 到本地
  Future<void> _saveTokens(RefreshTokenResponse tokens) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accessToken', tokens.accessToken);
    await prefs.setString('refreshToken', tokens.refreshToken);
  }

  // 清除 Token
  Future<void> _clearTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
    await prefs.remove('refreshToken');
  }
}

class RefreshTokenResponse {
  final String accessToken;
  final String refreshToken;
  final int expiresTime;

  RefreshTokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresTime,
  });

  factory RefreshTokenResponse.fromJson(Map<String, dynamic> json) {
    return RefreshTokenResponse(
      accessToken: json['accessToken'] ?? '',
      refreshToken: json['refreshToken'] ?? '',
      expiresTime: json['expiresTime'] ?? 0,
    );
  }
}
