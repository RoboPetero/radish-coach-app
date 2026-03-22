import 'dart:convert';
import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class SendMsgCodeReq {
  SendMsgCodeReq({
    this.mobile,
    this.scene,
  });

  factory SendMsgCodeReq.fromJson(Map<String, dynamic> jsonRes) {
    return SendMsgCodeReq(
      mobile: asT<String?>(jsonRes['mobile']),
      scene: asT<int?>(jsonRes['scene']),
    );
  }
  String? mobile;
  int? scene;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mobile': mobile,
        'scene': scene,
      };

  SendMsgCodeReq copy() {
    return SendMsgCodeReq(
      mobile: mobile,
      scene: scene,
    );
  }
}
