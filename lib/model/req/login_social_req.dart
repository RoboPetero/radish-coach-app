import 'dart:convert';
import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class LoginSocialReq {
  LoginSocialReq({
    required this.type,
    required this.state,
    required this.code,
  });

  factory LoginSocialReq.fromJson(Map<String, dynamic> jsonRes) {
    return LoginSocialReq(
      type: asT<String>(jsonRes['type']) ?? '',
      code: asT<String>(jsonRes['code']) ?? '',
      state: asT<String>(jsonRes['state']) ?? '',
    );
  }
  String type;
  String code;
  String state;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': type,
        'code': code,
        'state': state,
      };

  LoginSocialReq copy() {
    return LoginSocialReq(
      type: type,
      code: code,
      state: state,
    );
  }
}
