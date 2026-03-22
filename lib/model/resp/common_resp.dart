import 'dart:convert';

class CommonResp {
  CommonResp({
    this.code,
    required this.data,
    this.msg,
  });

  factory CommonResp.fromJson(Map<String, dynamic> jsonRes) {
    return CommonResp(
      code: jsonRes['code'],
      data: jsonRes['data']==null?false:true,
      msg: jsonRes['msg'],
    );
  }

  int? code;
  bool data;
  String? msg;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'data': data,
        'msg': msg,
      };

  CommonResp copy() {
    return CommonResp(
      code: code,
      data: data,
      msg: msg,
    );
  }
}
