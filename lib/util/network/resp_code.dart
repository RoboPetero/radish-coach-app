import 'dart:convert';

class MyRespCode {
  static final success = MyRespCode(200, '成功');
  static final verifyTip = MyRespCode(220, '校验提示');
  static final netError = MyRespCode(301, '网络异常，请稍后重试');
  static final netCancel = MyRespCode(302, '网络请求已取消');
  static final formError = MyRespCode(400, '提交的表单有误');
  static final tokenError = MyRespCode(401, '未登录或者token失效，请重新登录');
  static final authForbidden = MyRespCode(403, '没有相关权限');
  static final tipError = MyRespCode(500, '提示错误');
  static final requestError = MyRespCode(501, '请求异常');
  static final serviceError = MyRespCode(503, '服务维护中...');
  static final faceError = MyRespCode(601, '识别失败');
  static final fileNotFound = MyRespCode(602, '文件不存在');
  static final downFileError = MyRespCode(603, '下载失败');
  static final approvalDiff = MyRespCode(605, '请使用审批人账号扫码审批');
  static final eSignOutOfDate = MyRespCode(-500401, 'E签宝token过期');
  static final retryRequest = MyRespCode(-2, 'Request needs to be retried with new token');

  late int code;
  late String message;

  MyRespCode(this.code, this.message);

  MyRespCode.fromJson(Map<String, dynamic> json) {
    code = json['code'];
    message = json['message'];
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'message': message,
      };

  @override
  String toString() {
    return jsonEncode(this);
  }
}
