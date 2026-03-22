import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:radish_coach_app/model/req/order_detail_req.dart';
import 'package:radish_coach_app/model/req/order_update_req.dart';

import 'package:radish_coach_app/model/req/send_msg_code_req.dart';
import 'package:radish_coach_app/model/req/video_parse_req.dart';
import 'package:radish_coach_app/model/resp/pay_order.dart';
import 'package:radish_coach_app/model/resp/common_resp.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/model/resp/order_list_resp.dart';
import 'package:radish_coach_app/model/resp/spu_detail.dart';
import 'package:radish_coach_app/model/resp/submit_pay_order_resp.dart';
import 'package:radish_coach_app/model/resp/user_expired_time_resp.dart';
import 'package:radish_coach_app/util/network/http_util.dart';
import 'package:radish_coach_app/services/cache_service.dart';
import 'package:sprintf/sprintf.dart';

import '../model/req/feedback_req.dart';
import '../model/req/login_req.dart';
import '../model/req/login_social_req.dart';
import '../model/req/order_create_req.dart';
import '../model/req/submit_pay_order_req.dart';
import '../model/req/update_user_req.dart';
import '../model/resp/bind_social_resp.dart';
import '../model/resp/login_resp.dart';
import '../model/resp/movement_list_resp.dart';
import '../model/resp/order_create_resp.dart';
import '../model/resp/spu_page.dart';
import '../model/resp/update_mobile_resp.dart';
import '../model/resp/user_resp.dart';
import '../model/resp/video_parse_resp.dart';

class RadishApi {
  //port=8000
  // "/angle/analysis"
  static const String baseUrl = 'http://47.97.47.159:5000';
  static const String baseNewUrl = 'http://62.234.34.178:8000';
  static const String baseLocalUrl = 'http://43.138.8.98/app-api';

  ///登录 post
  static String loginUrl = '$baseLocalUrl/member/auth/sms-login';
  static String loginSocialUrl = '$baseLocalUrl/member/auth/social-login';
  static String bindSocialUrl = '$baseLocalUrl/member/social-user/bind';
  static String updateMobileUrl = '$baseLocalUrl/member/user/update-mobile';
  static String uploadImageUrl = '$baseLocalUrl/infra/file/upload';
  static String refreshTokenUrl = '$baseLocalUrl/member/auth/refresh-token';

  ///发送手机验证码
  static String sendMsgCodeUrl = '$baseLocalUrl/member/auth/send-sms-code';
  static String updateUserUrl = '$baseLocalUrl/member/user/update';
  static String getUserUrl = '$baseLocalUrl/member/user/get';
  static String getExpiredTimeUrl = '$baseLocalUrl/trade/order/getUserOrderEndtimeSummary';

  // TTS语音配置
  static String getValueByKey = '$baseLocalUrl/infra/config/get-value-by-key';

  // sku
  static String getSkuUrl = '$baseLocalUrl/product/spu/page';
  static String getSkuListUrl = '$baseLocalUrl/product/spu/list-by-ids';
  static String getSkuDetailUrl = '$baseLocalUrl/product/spu/get-detail';

  //订单
  static String orderCreateUrl = '$baseLocalUrl/trade/order/create';
  static String orderListUrl = '$baseLocalUrl/trade/order/page';
  static String orderUpdateUrl = '$baseLocalUrl/trade/order/update-paid';
  static String orderDetailUrl = '$baseLocalUrl/trade/order/get-detail';
  static String payOrderUrl = '$baseLocalUrl/pay/order/get';
  static String submitPayOrderUrl = '$baseLocalUrl/pay/order/submit';

  ///列表 post
  static String movementUrl = '$baseUrl/json/action/%s/%s';
  static String getMovementUrl = 'http://62.234.34.178:8099/ss/api/action/get';
  static String validateMovementUrl = 'http://62.234.34.178:8099/ss/api/action/validate';

  ///视频分析
  static String analysisUrl = '$baseUrl/ange/analysis';
  static String getMovementImageUrl = '$baseNewUrl/angle/analysis';
  static String getNoticeUrl = '$baseLocalUrl/system/notice/get';
  static String getNoticeAllUrl = '$baseLocalUrl/system/notice/page';

  ///举报反馈
  static String feedbackCreateUrl = '$baseLocalUrl/demo/issuses/create';

  static CacheService get _cache => CacheService.instance;

  static Future<MovementResp> defaultChatReq() async {
    return _cache.getOrFetch(
      'movement_default',
      fetcher: () async {
        var response = await MyHttpUtil().get(sprintf(movementUrl, [0, 0]));
        return MovementResp.fromJson(response);
      },
      ttl: CacheService.movementTTL,
    );
  }

  static Future<LoginResp> loginReq(LoginReq req) async {
    var response = await MyHttpUtil().post(loginUrl, data: req);
    return LoginResp.fromJson(response);
  }

  static Future<LoginResp> loginSocialReq(LoginSocialReq req) async {
    var response = await MyHttpUtil().post(loginSocialUrl, data: req);
    return LoginResp.fromJson(response);
  }

  static Future<BindSocialResp> bindSocialReq(LoginSocialReq req) async {
    var response = await MyHttpUtil().post(bindSocialUrl, data: req);
    return BindSocialResp.fromJson(response);
  }

  static Future<UpdateMobileResp> bindMobileReq(LoginReq req) async {
    var response = await MyHttpUtil().put(updateMobileUrl, data: req);
    return UpdateMobileResp.fromJson(response);
  }

  static Future<CommonResp> updateUser(UpdateUserReq req) async {
    var response = await MyHttpUtil().put(updateUserUrl, data: req);
    return CommonResp.fromJson(response);
  }

  static Future<UserResp> getUser() async {
    var response = await MyHttpUtil().get(getUserUrl);
    return UserResp.fromJson(response);
  }

  static Future<UserExpiredTimeResp> getUserExpiredTime() async {
    var response = await MyHttpUtil().get(getExpiredTimeUrl);
    return UserExpiredTimeResp.fromJson(response);
  }

  static Future<SpuPageResponse> getSku() async {
    var response = await MyHttpUtil().get(getSkuUrl, data: {
      "pageNo": 1,
      "pageSize": 10,
    });
    return SpuPageResponse.fromJson(response);
  }

  static Future<String?> getConfigValueByKey(String key) async {
    try {
      var response = await MyHttpUtil().get(getValueByKey, data: {"key": key});

      if (response['code'] == 0 && response['data'] != null) {
        print(" 配置获取 :" + response['data'].toString());

        return response['data'].toString();
      } else {
        print("获取配置失败: ${response['msg'] ?? '未知错误'}");
        return null;
      }
    } catch (e) {
      print("请求异常: $e");
      return null;
    }
  }

  static Future<SpuDetailResponse> getSkuDetail(int id) async {
    var response = await MyHttpUtil().get(getSkuDetailUrl, data: {"id": id});
    return SpuDetailResponse.fromJson(response);
  }

  static Future<OrderCreateResp> orderCreate(OrderCreateReq req) async {
    var response = await MyHttpUtil().post(orderCreateUrl, data: req.toJson());
    return OrderCreateResp.fromJson(response);
  }

  static Future<OrderUpdateResponse> orderUpdatePaid(OrderUpdateReq req) async {
    var response = await MyHttpUtil().post(orderUpdateUrl, data: req.toJson());
    return OrderUpdateResponse.fromJson(response);
  }

  static Future<OrderListResp> getOrderList(int pageNo, int status) async {
    OrderListParameter parameter = OrderListParameter(status: status, pageNo: pageNo, pageSize: 10);
    var response = await MyHttpUtil().get(orderListUrl, data: parameter.toJson());
    return OrderListResp.fromJson(response);
  }

  static Future<Order> getOrderDetail(int payOrderId) async {
    var response = await MyHttpUtil().get(orderDetailUrl, data: OrderDetailReq(orderId: payOrderId, sync: true).toJson());
    return Order.fromJson(response['data']);
  }

// 添加获取动作分类树的方法

// 修改 getMovementTreeByName 方法中的路径处理部分
  static Future<Map<int, MovementResp>?> getMovementTreeByName(String fullPath) async {
    final cached = _cache.get<Map<int, MovementResp>>('movement_tree_$fullPath');
    if (cached != null) return cached;

    try {
      final parts = fullPath.split('/');

      // 确保路径至少包含三级
      if (parts.length < 3) {
        print("路径格式错误: $fullPath");
        return null;
      }

      // 反转顺序以适应新的层级结构
      final level1Name = parts[0]; // 原本的第三级变为第一级
      final level2Name = parts[1]; // 第二级保持不变
      final level3Name = parts[2]; // 原本的第一级变为第三级

      print("查找动作树: 一级=$level1Name, 二级=$level2Name, 三级=$level3Name");

      // 获取所有一级动作
      List<MovementResp> level1List = await movementReq(level: 1, parentId: 100);

      for (var level1 in level1List) {
        // 一级名称不匹配则跳过
        if (level1.name != level1Name) continue;

        print("找到匹配的一级动作: ${level1.name}");

        // 获取当前一级下的二级动作
        List<MovementResp> level2List = await movementReq(level: 2, parentId: level1.id!);

        for (var level2 in level2List) {
          // 二级名称不匹配则跳过
          if (level2.name != level2Name) continue;

          print("找到匹配的二级动作: ${level2.name}");

          // 获取当前二级下的三级动作
          List<MovementResp> level3List = await movementReq(level: 3, parentId: level2.id!);

          for (var level3 in level3List) {
            if (level3.name == level3Name) {
              print("找到匹配的三级动作: ${level3.name}");
              final result = {1: level3, 2: level2, 3: level1};
              _cache.set('movement_tree_$fullPath', result, ttl: CacheService.movementTTL);
              return result;
            }
          }
        }
      }

      print("未找到匹配的动作树");
      return null;
    } catch (e) {
      print("获取动作分类树失败: $e");
      return null;
    }
  }

  static Future<SubmitPayOrderResp> submitPayOrder(SubmitPayOrderReq req) async {
    var response = await MyHttpUtil().post(submitPayOrderUrl, data: req.toJson());
    return SubmitPayOrderResp.fromJson(response);
  }

  static Future<PayOrder> getPayOrder(int payOrderId) async {
    var response = await MyHttpUtil().get(payOrderUrl, data: OrderDetailReq(orderId: payOrderId, sync: true));
    return PayOrder.fromJson(response);
  }

  static Future<CommonResp> sendMsgCodeReq(SendMsgCodeReq req) async {
    var response = await MyHttpUtil().post(sendMsgCodeUrl, data: req);
    return CommonResp.fromJson(response);
  }

  static Future<String?> analysisReq(VideoParseReq req) async {
    var response = await MyHttpUtil().post(analysisUrl, data: req);
    return response?['message'];
  }

  static Future<VideoParseResp> getMovementImage(VideoParseReq req) async {
    var response = await MyHttpUtil().post(getMovementImageUrl, data: req);
    return VideoParseResp.fromJson(response);
  }

  static Future<List<MovementResp>> movementReq({
    required int level,
    required int parentId,
  }) async {
    final cacheKey = 'movement_list_${level}_$parentId';
    return _cache.getOrFetch(
      cacheKey,
      fetcher: () async {
        var response = await MyHttpUtil().get(sprintf(movementUrl, [level, parentId]));
        var bodyParts = (response as List).map((json) {
          return MovementResp.fromJson(json);
        }).toList();
        return bodyParts;
      },
      ttl: CacheService.movementTTL,
    );
  }

  static Future<MovementDetailResp> getMovementReqById({
    String? name,
  }) async {
    final cacheKey = 'movement_detail_$name';
    return _cache.getOrFetch(
      cacheKey,
      fetcher: () async {
        final queryName = toBackendQueryName(name ?? '');
        var response = await MyHttpUtil().get(getMovementUrl, data: {"name": queryName});
        return MovementDetailResp.fromJson(response['data']);
      },
      ttl: CacheService.movementTTL,
    );
  }

  static Future<String?> uploadImage(String imagePath) async {
    try {
      final file = File(imagePath);
      final fileName = file.path.split('/').last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: fileName,
          contentType: MediaType('image', 'jpeg'),
        ),
      });

      final response = await MyHttpUtil().post(
        uploadImageUrl,
        data: formData,
      );
      if (response != null && response['code'] == 0) {
        return response['data'] as String;
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  static Future<NoticeAllResp> getNoticeAll() async {
    var response = await MyHttpUtil().get(getNoticeAllUrl, data: {"pageNo": 1, "pageSize": 10});
    var result = NoticeAllResp.fromJson(response);
    print("result $result");
    return NoticeAllResp.fromJson(response);
  }

  static Future<NoticeResp> getNotice(int id) async {
    var response = await MyHttpUtil().get(getNoticeUrl, data: {"id": id});
    return NoticeResp.fromJson(response['data']);
  }

  /// 提交举报反馈
  static Future<CommonResp> submitFeedback(FeedbackReq req) async {
    var response = await MyHttpUtil().post(feedbackCreateUrl, data: req.toJson());
    return CommonResp.fromJson(response);
  }

  /// 注销用户账户
  static Future<CommonResp> logoutUser() async {
    // 定义注销用户接口URL
    String logoutUserUrl = '$baseLocalUrl/member/user/logoutUser';

    var response = await MyHttpUtil().delete(logoutUserUrl);
    return CommonResp.fromJson(response);
  }
}

class NoticeAllResp {
  int code;
  List<NoticeResp> list;
  String? msg;

  NoticeAllResp({
    required this.code,
    required this.list,
    this.msg,
  });

  factory NoticeAllResp.fromJson(Map<String, dynamic> jsonRes) {
    print(jsonRes['data']['list']);
    return NoticeAllResp(
      code: jsonRes['code'],
      list: List<NoticeResp>.from(
        (jsonRes['data']['list'] as List? ?? []).map((e) => NoticeResp.fromJson(e as Map<String, dynamic>)).toList().reversed,
      ),
      msg: jsonRes['msg'] ?? "",
    );
  }
}

class NoticeResp {
  int id;
  String title;
  int type;
  String content;

  NoticeResp({
    required this.id,
    required this.title,
    required this.type,
    required this.content,
  });

  factory NoticeResp.fromJson(Map<String, dynamic> jsonRes) {
    return NoticeResp(
      id: jsonRes['id'],
      title: jsonRes['title'] ?? "",
      type: jsonRes['type'],
      content: jsonRes['content'],
    );
  }

  @override
  String toString() {
    return jsonEncode(this);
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
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresTime: json['expiresTime'] as int,
    );
  }
}
