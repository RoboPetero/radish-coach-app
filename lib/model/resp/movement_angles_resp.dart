import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

import 'movement_point_list_resp.dart';

class MovementAnglesResp {
  MovementAnglesResp({
    this.angleId,
    this.angleName,
    this.smallerDesc,
    this.biggerDesc,
    this.pointList,
  });

  factory MovementAnglesResp.fromJson(Map<String, dynamic> jsonRes) => MovementAnglesResp(
        angleId: asT<int?>(jsonRes['angle_id']),
        angleName: asT<String?>(jsonRes['angle_name']),
        smallerDesc: asT<String?>(jsonRes['smaller_desc']),
        biggerDesc: asT<String?>(jsonRes['bigger_desc']),
        pointList: List<MovementPointListResp>.from(
          (jsonRes['point_list'] as List).map(
                (e) => MovementPointListResp.fromJson(e as Map<String, dynamic>),
          ),
        ),
      );

  int? angleId;
  String? angleName;
  String? smallerDesc;
  String? biggerDesc;
  List<MovementPointListResp>? pointList;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'angle_id': angleId,
        'angle_name': angleName,
        'smaller_desc': smallerDesc,
        'bigger_desc': biggerDesc,
        'point_list': pointList,
      };

  MovementAnglesResp copy() {
    return MovementAnglesResp(
      angleId: angleId,
      angleName: angleName,
      smallerDesc: smallerDesc,
      biggerDesc: biggerDesc,
      pointList: pointList,
    );
  }
}
