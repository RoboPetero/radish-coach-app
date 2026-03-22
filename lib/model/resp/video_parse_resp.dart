import 'dart:convert';
import 'package:radish_coach_app/model/resp/video_parse_detail.dart';

class VideoParseResp {
  VideoParseResp({
    required this.code,
    this.msg,
    this.data,
    this.summary,
  });
  int code;
  String? msg;
  VideoParseDetail? data;
  String? summary;

  @override
  String toString() {
    return jsonEncode(this);
  }

  factory VideoParseResp.fromJson(Map<String, dynamic> json) {
    return VideoParseResp(
      code: json['code'] as int? ?? -1, // 添加默认值处理
      data: json['data'] != null ? VideoParseDetail.fromJson(json['data']) : null, // LoginData.fromJson(json['data'] as Map<String, dynamic>? ?? {}),
      msg: json['msg'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'code': code,
    'msg': msg,
    'data': data,
    'summary': summary,
  };
}