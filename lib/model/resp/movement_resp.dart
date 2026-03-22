import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

const List<String> freeActionList = [
  "杠铃划船",
  "哑铃划船",
  "宽距下拉",
  "深蹲",
  "硬拉",
  "哑铃深蹲",
  "哑铃推肩",
  "侧平举",
  "前平举",
  "杠铃弯举",
  "哑铃过头臂屈伸",
  "杠铃臀冲",
  "哑铃臀冲",
  "卷腹",
  "上斜哑铃卧推",
  "哑铃飞鸟",
  "杠铃卧推",
];

const Map<String, String> movementToCaptureAngle = {
  // 背面
  '宽距下拉': '背面',
  '坐姿器械双边下拉': '背面',
  '引体向上': '背面',
  '引体向上（辅助）': '背面',
  '反手引体向上': '背面',
  '面拉': '背面',
  '窄距下拉': '背面',

  // 正面
  '站姿哑铃推举': '正面',
  '阿诺德推肩': '正面',
  '平板上斜侧平举': '正面',
  '侧平举': '正面',
  '半俯身侧平举': '正面',
  '俯身飞鸟': '正面',
  '俯身器械飞鸟': '正面',
  '哑铃直立划船': '正面',
  '集中弯举': '正面',
  '器械内收': '正面',
  '器械侧踢': '正面',
  '器械夹胸': '正面',
  '龙门架夹胸': '正面',
  '哑铃飞鸟': '正面',
/*
  '器械十字夹胸': '正面', // 注意：这里原图是正面，但之前写错了
*/

  // 侧面（默认）
  '下斜器械夹胸': '侧面',
  '上斜杠铃卧推': '侧面',
  '上斜哑铃卧推': '侧面',
  '俯身驴踢': '侧面',
  '前平举': '侧面',
  '杠铃划船': '侧面',
  '站姿哑铃划船': '侧面',
  '潘德雷划船': '侧面',
  '俯卧杠铃划船': '侧面',
  'T杆划船（窄）': '侧面',
  '哑铃划船': '侧面',
  '俯卧哑铃划船': '侧面',
  '哑铃划船（手扶）': '侧面',
  '绳索直臂下压': '侧面',
  '地雷杆单手划船': '侧面',
  'V-bar下拉': '侧面',
  '坐姿划船': '侧面',
  '铁杆直臂下压': '侧面',
  '绳索坐姿划船-单手': '侧面',
  '竖直器械坐姿划船': '侧面',
  '单手下拉': '侧面',
  '史密斯辅助引体': '侧面',
  '前蹲': '侧面',
  '深蹲': '侧面',
  '杠铃罗马尼亚硬拉': '侧面',
  '硬拉': '侧面',
  '杠铃箭步蹲': '侧面',
  '杠铃直腿硬拉': '侧面',
  '哑铃深蹲': '侧面',
  '罗马尼亚硬拉': '侧面',
  '哑铃前蹲': '侧面',
  '哑铃酒杯深蹲': '侧面',
  '哑铃箭步蹲': '侧面',
  '哑铃直腿硬拉': '侧面',
  '哑铃相扑蹲': '侧面',
  '哑铃保加利亚蹲': '侧面',
  '腿弯举': '侧面',
  '史密斯机深蹲': '侧面',
  '腿举': '侧面',
  '坐姿腿屈伸': '侧面',
  '坐姿髋外展': '侧面',
  '坐姿髋内收': '侧面',
  '坐姿杠铃推举': '侧面',
  '站姿杠铃推举': '侧面',
  '哑铃推肩': '侧面',
  '杠铃俯身提拉': '侧面',
  '平板哑铃提拉': '侧面',
  '蝴蝶机反向飞鸟': '侧面',
  '杠铃弯举': '侧面',
  '锤式弯举': '侧面',
  '哑铃弯举': '侧面',
  '上斜锤式弯举': '侧面',
  '绳索弯举': '侧面',
  '直杆器械弯举': '侧面',
  '背后二头单边弯举': '侧面',
  '窄距卧推': '侧面',
  '平板哑铃臂屈伸': '侧面',
  '哑铃过头臂屈伸': '侧面',
  '绳索过头臂屈伸': '侧面',
  '绳索臂屈伸': '侧面',
  '器械臂屈伸': '侧面',
  '早安': '侧面',
  '地雷杆硬拉': '侧面',
  '杠铃臀冲': '侧面',
  '哑铃臀冲': '侧面',
  '地雷杆罗马尼亚硬拉': '侧面',
  '器械直腿硬拉': '侧面',
  '单腿哑铃硬拉': '侧面',
  '站姿驴踢': '侧面',
  '卷腹': '侧面',
  '器械跪姿卷腹': '侧面',
  '平板支撑': '侧面',
  '悬挂抬腿': '侧面',
  '杠铃片夹胸': '侧面',
  '反手杠铃划船': '侧面',
  '器械飞鸟': '侧面',
  '双杠臂屈伸': '侧面',
  '史密斯机卧推': '侧面',
  '窄距哑铃卧推': '侧面',
  '哑铃卧推（锤式）': '侧面',
  '抬腿杠铃卧推': '侧面',
  '杠铃卧推': '侧面',
  '暂停卧推': '侧面',
};

/// 前端规范名 → 后端实际存储名。
/// 仅当后端存储名与前端规范名不一致时需要在此注册。
const Map<String, String> _canonicalToBackendName = {
  '哑铃过头臂屈伸': '哑铃过头臂曲伸',
};

/// 将前端规范名转为后端可识别的查询名。
String toBackendQueryName(String canonicalName) {
  return _canonicalToBackendName[canonicalName] ?? canonicalName;
}

class MovementResp {
  MovementResp({
    this.apikey,
    this.icon,
    this.id,
    this.name,
    this.equip,
    this.captureAngle,
    this.parentId,
    this.videoUrl,
    this.member,
  });

  factory MovementResp.fromJson(Map<String, dynamic> jsonRes) {
    var name = asT<String?>(jsonRes['name']);
    if ((name ?? '').trim() == '哑铃过头臂曲伸') {
      name = '哑铃过头臂屈伸';
    }

    // 使用映射表获取 captureAngle，如果未定义则使用 JSON 中的值
    //优先从映射表获取，而不是依赖 JSON 数据。
    final String? captureAngleFromMap = movementToCaptureAngle[name ?? ''];
    final String? captureAngle = captureAngleFromMap ?? asT<String?>(jsonRes['captureAngle']);

    return MovementResp(
      apikey: asT<String?>(jsonRes['apikey']),
      icon: asT<String?>(jsonRes['icon']),
      id: asT<int?>(jsonRes['id']),
      name: name,
      equip: asT<String?>(jsonRes['equip']),
      captureAngle: captureAngle,
      parentId: asT<int?>(jsonRes['parentId']),
      videoUrl: 'https://vjs.zencdn.net/v/oceans.mp4',
      member: freeActionList.contains(name) ? 0 : 1,
    );
  }

  String? apikey;
  String? icon;
  String? videoUrl;
  int? id;
  String? name;
  String? equip;
  String? captureAngle;
  int? parentId;
  int? member;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'apikey': apikey,
        'icon': icon,
        'videoUrl': videoUrl,
        'id': id,
        'name': name,
        'equip': equip,
        'captureAngle': captureAngle,
        'parentId': parentId,
        'member': member,
      };

  MovementResp copy() {
    return MovementResp(
      apikey: apikey,
      icon: icon,
      videoUrl: videoUrl,
      id: id,
      name: name,
      equip: equip,
      captureAngle: captureAngle,
      parentId: parentId,
      member: member,
    );
  }
}
