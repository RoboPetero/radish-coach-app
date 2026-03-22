import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class MovementPointListResp {
  MovementPointListResp({
    this.point,
    this.maxAngle,
    this.minAngle,
    this.isKey,
    this.angleName,
    this.angleId,
    this.angleDesc,
  });

  factory MovementPointListResp.fromJson(Map<String, dynamic> jsonRes) => MovementPointListResp(
    point: asT<int?>(jsonRes['point']),
    maxAngle: asT<String?>(jsonRes['max_angle']),
    minAngle: asT<String?>(jsonRes['min_angle']),
    isKey: asT<int?>(jsonRes['is_key']),
    angleName: asT<String?>(jsonRes['angle_name']),
    angleId: asT<int?>(jsonRes['angle_id']),
    angleDesc: asT<Map<String, dynamic>?>(jsonRes['angle_desc'])?.map((key, value) => MapEntry(key, value.toString())),
  );

  int? point;
  String? maxAngle;
  String? minAngle;
  int? isKey;
  String? angleName;
  int? angleId;
  Map<String, String>? angleDesc;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'point': point,
        'max_angle': maxAngle,
        'min_angle': minAngle,
        'is_key': isKey,
        'angle_name': angleName,
        'angle_id': angleId,
        'angle_desc': angleDesc,
      };

  MovementPointListResp copy() {
    return MovementPointListResp(
      point: point,
      maxAngle: maxAngle,
      minAngle: minAngle,
      isKey: isKey,
      angleName: angleName,
      angleId: angleId,
      angleDesc: angleDesc,
    );
  }
}
