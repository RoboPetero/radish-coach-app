import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class VideoParseReq {
  VideoParseReq({
    this.bbox,
    this.keypoints,
    this.keypointScores,
    this.worldLandmarks,
    this.poseFormat,
    this.trackingBackend,
    this.actionName,
  });

  factory VideoParseReq.fromJson(Map<String, dynamic> jsonRes) {
    final List<List<double>>? bbox =
    jsonRes['bbox'] is List ? <List<double>>[] : null;
    if (bbox != null) {
      for (final dynamic item0 in asT<List<dynamic>>(jsonRes['bbox'])!) {
        if (item0 != null) {
          final List<double> items1 = <double>[];
          for (final dynamic item1 in asT<List<dynamic>>(item0)!) {
            if (item1 != null) {
              tryCatch(() {
                items1.add(asT<double>(item1)!);
              });
            }
          }
          bbox.add(items1);
        }
      }
    }

    final List<List<List<double>>>? keypoints =
    jsonRes['keypoints'] is List ? <List<List<double>>>[] : null;
    if (keypoints != null) {
      for (final dynamic item0 in asT<List<dynamic>>(jsonRes['keypoints'])!) {
        if (item0 != null) {
          final List<List<double>> items1 = <List<double>>[];
          for (final dynamic item1 in asT<List<dynamic>>(item0)!) {
            if (item1 != null) {
              final List<double> items2 = <double>[];
              for (final dynamic item2 in asT<List<dynamic>>(item1)!) {
                if (item2 != null) {
                  tryCatch(() {
                    items2.add(asT<double>(item2)!);
                  });
                }
              }
              items1.add(items2);
            }
          }
          keypoints.add(items1);
        }
      }
    }

    final List<List<double>>? keypointScores =
    jsonRes['keypoint_scores'] is List ? <List<double>>[] : null;
    if (keypointScores != null) {
      for (final dynamic item0
      in asT<List<dynamic>>(jsonRes['keypoint_scores'])!) {
        if (item0 != null) {
          final List<double> items1 = <double>[];
          for (final dynamic item1 in asT<List<dynamic>>(item0)!) {
            if (item1 != null) {
              tryCatch(() {
                items1.add(asT<double>(item1)!);
              });
            }
          }
          keypointScores.add(items1);
        }
      }
    }
    final List<List<List<double>>>? worldLandmarks =
    jsonRes['world_landmarks'] is List ? <List<List<double>>>[] : null;
    if (worldLandmarks != null) {
      for (final dynamic item0 in asT<List<dynamic>>(jsonRes['world_landmarks'])!) {
        if (item0 != null) {
          final List<List<double>> items1 = <List<double>>[];
          for (final dynamic item1 in asT<List<dynamic>>(item0)!) {
            if (item1 != null) {
              final List<double> items2 = <double>[];
              for (final dynamic item2 in asT<List<dynamic>>(item1)!) {
                if (item2 != null) {
                  tryCatch(() {
                    items2.add(asT<double>(item2)!);
                  });
                }
              }
              items1.add(items2);
            }
          }
          worldLandmarks.add(items1);
        }
      }
    }
    return VideoParseReq(
      bbox: bbox,
      keypoints: keypoints,
      keypointScores: keypointScores,
      worldLandmarks: worldLandmarks,
      poseFormat: asT<String?>(jsonRes['pose_format']),
      trackingBackend: asT<String?>(jsonRes['tracking_backend']),
      actionName: asT<String?>(jsonRes['action_name']),
    );
  }

  List<List<double>>? bbox;
  List<List<List<double>>>? keypoints;
  List<List<double>>? keypointScores;
  List<List<List<double>>>? worldLandmarks;
  String? poseFormat;
  String? trackingBackend;
  String? actionName;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'bbox': bbox,
    'keypoints': keypoints,
    'keypoint_scores': keypointScores,
    if (worldLandmarks != null && worldLandmarks!.isNotEmpty)
      'world_landmarks': worldLandmarks,
    if ((poseFormat ?? '').trim().isNotEmpty) 'pose_format': poseFormat,
    if ((trackingBackend ?? '').trim().isNotEmpty)
      'tracking_backend': trackingBackend,
    'action_name': actionName,
  };

  VideoParseReq copy() {
    return VideoParseReq(
      bbox: bbox
          ?.map((List<double> e) => e.map((double e) => e).toList())
          .toList(),
      keypoints: keypoints
          ?.map((List<List<double>> e) => e
          .map((List<double> e) => e.map((double e) => e).toList())
          .toList())
          .toList(),
      keypointScores: keypointScores
          ?.map((List<double> e) => e.map((double e) => e).toList())
          .toList(),
      worldLandmarks: worldLandmarks
          ?.map((List<List<double>> e) => e
              .map((List<double> e) => e.map((double e) => e).toList())
              .toList())
          .toList(),
      poseFormat: poseFormat,
      trackingBackend: trackingBackend,
      actionName: actionName,
    );
  }
}
