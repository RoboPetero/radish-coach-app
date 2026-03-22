import 'dart:convert';
import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class LoginReq {
  LoginReq({
    this.mobile,
    this.code,
  });

  factory LoginReq.fromJson(Map<String, dynamic> jsonRes) {
    return LoginReq(
      mobile: asT<String?>(jsonRes['account']),
      code: asT<String?>(jsonRes['verificationCode']),
    );
  }
  String? mobile;
  String? code;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mobile': mobile,
        'code': code,
      };

  LoginReq copy() {
    return LoginReq(
      mobile: mobile,
      code: code,
    );
  }
}
