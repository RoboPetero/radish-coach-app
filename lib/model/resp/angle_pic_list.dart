import 'dart:convert';

class AnglePicList {
  AnglePicList({
    this.angleId,
    this.angleName,
    this.descr,
    this.picUrlList,
  });
  int? angleId;
  String? angleName;
  String? descr;
  List<String>? picUrlList;


  @override
  String toString() {
    return jsonEncode(this);
  }

  factory AnglePicList.fromJson(Map<String, dynamic> json) {
    print("json['pic_url_list'] ${json['pic_url_list']}");
    return AnglePicList(
      angleId: json['angle_id'] as int?, // 修改为可空的int类型
      angleName: json['angle_name'], // LoginData.fromJson(json['data'] as Map<String, dynamic>? ?? {}),
      descr: json['descr'],
      picUrlList: List<String>.from(
        (json['pic_url_list'] as List? ?? []).map(
              (e) => e.toString()).toList(),
        ),
      );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'angle_id': angleId,
    'angle_name': angleName,
    'descr': descr,
    'pic_url_list': picUrlList,
  };
}