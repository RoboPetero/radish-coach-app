import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

import 'movement_angles_resp.dart';

class MovementDetailResp {
  int? id;
  String? name;
  String? description;
  int? type;
  String? opUser;
  List<MovementAnglesResp>? angles;
  String? videoUrlStr;
  Map<int, String>? point2PictureUrlMap;
  Object? member;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'description': description,
    'type': type,
    'op_user': opUser,
    'angles': angles,
    'videoUrlStr': videoUrlStr,
    'point2PictureUrlStr': point2PictureUrlMap,
    'member': member,
  };

  MovementDetailResp copy() {
    return MovementDetailResp(
      id: id,
      name: name,
      description: description,
      type: type,
      opUser: opUser,
      angles: angles,
      videoUrlStr: videoUrlStr,
      point2PictureUrlMap: point2PictureUrlMap,
      member: member,
    );
  }

  MovementDetailResp({
    this.id,
    this.name,
    this.description,
    this.type,
    this.opUser,
    this.angles,
    this.videoUrlStr,
    this.point2PictureUrlMap,
    this.member,
  });

  factory MovementDetailResp.fromJson(Map<String, dynamic> jsonRes) {
    print("jsonRes ${jsonRes['id']}");
    return MovementDetailResp(
      id: asT<int?>(jsonRes['id']),
      name: asT<String?>(jsonRes['name']),
      description: asT<String?>(jsonRes['description']),
      type: asT<int?>(jsonRes['type']),
      opUser: asT<String?>(jsonRes['op_user']),
      angles: List<MovementAnglesResp>.from(
        (jsonRes['angles'] as List).map(
              (e) => MovementAnglesResp.fromJson(e as Map<String, dynamic>),
        ),
      ),


      videoUrlStr: jsonRes['videoUrlList'][0],
      point2PictureUrlMap: () {
        final map = jsonRes['point2PictureUrlMap'] as Map<dynamic, dynamic>;

        return map.map((key, value) {
          print("point2PictureUrlMap $key $value");
          return MapEntry(int.tryParse(key) ?? 0, value.toString());
        });
      }(),
      member: asT<Object?>(jsonRes['member']),
    );
  }

  static String replaceLastOccurrence(String original, String from, String to) {
    final lastIndex = original.lastIndexOf(from);
    if (lastIndex == -1) return original;
    return original.replaceRange(lastIndex, lastIndex + from.length, to);
  }
}
