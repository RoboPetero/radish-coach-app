import 'dart:convert';

import 'angle_pic_list.dart';

class VideoParseDetail {
  VideoParseDetail({
    this.actionId,
    this.actionName,
    this.startPicUrl,
    this.endPicUrl,
    this.startAnglePicList,
    this.endAnglePicList,
  });
  int? actionId;
  String? actionName;
  String? startPicUrl;
  String? endPicUrl;
  List<AnglePicList>? startAnglePicList;
  List<AnglePicList>? endAnglePicList;

  @override
  String toString() {
    return jsonEncode(this);
  }

  factory VideoParseDetail.fromJson(Map<String, dynamic> json) {
    return VideoParseDetail(
        actionName: json['action_name'],
        actionId: json['action_id'] as int?, // 修改为可空的int类型
        startPicUrl: json['start_pic_url'] as String? ?? '',
        endPicUrl: json['end_pic_url'] as String? ?? '',
        startAnglePicList: List<AnglePicList>.from(
        (json['start_angle_pic_list'] as List? ?? []).map(
          (e) => AnglePicList.fromJson(e as Map<String, dynamic>))),
        endAnglePicList: List<AnglePicList>.from(
        (json['end_angle_pic_list'] as List? ?? []).map(
              (e) => AnglePicList.fromJson(e as Map<String, dynamic>)),
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'action_name': actionName,
    'action_id': actionId,
    'start_pic_url': startPicUrl,
    'end_pic_url': endPicUrl,
    'start_angle_pic_list': startAnglePicList,
    'end_angle_pic_list': endAnglePicList,
  };
}