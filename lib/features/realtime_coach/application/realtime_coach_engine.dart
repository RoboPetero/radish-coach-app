import 'dart:math' as math;

import 'package:flutter_posetracker/flutter_posetracker.dart';
import 'package:radish_coach_app/model/resp/movement_angles_resp.dart';
import 'package:radish_coach_app/model/resp/movement_list_resp.dart';
import 'package:radish_coach_app/model/resp/movement_point_list_resp.dart';

class RealtimeCoachFrameOutcome {
  final int repCount;
  final bool repIncreased;
  final bool sideSelectionReset;
  final String? suggestion;
  final int? matchedStage;
  final bool matchedStageSupervisionPassed;
  final int expectedStage;
  final RealtimeCoachDebugSnapshot? debug;

  const RealtimeCoachFrameOutcome({
    required this.repCount,
    this.repIncreased = false,
    this.sideSelectionReset = false,
    this.suggestion,
    this.matchedStage,
    this.matchedStageSupervisionPassed = false,
    this.expectedStage = 0,
    this.debug,
  });
}

class RealtimeCoachDebugSnapshot {
  final String actionName;
  final int repCount;
  final int? matchedStage;
  final int expectedStage;
  final Map<String, double> angleReadings;
  final String? activeCue;

  const RealtimeCoachDebugSnapshot({
    required this.actionName,
    required this.repCount,
    required this.matchedStage,
    required this.expectedStage,
    required this.angleReadings,
    this.activeCue,
  });
}

class RealtimeCoachAngleRule {
  final int stagePoint;
  final int angleId;
  final String angleName;
  final double minAngle;
  final double maxAngle;
  final bool isKey;
  final String? smallerDesc;
  final String? biggerDesc;

  const RealtimeCoachAngleRule({
    required this.stagePoint,
    required this.angleId,
    required this.angleName,
    required this.minAngle,
    required this.maxAngle,
    required this.isKey,
    this.smallerDesc,
    this.biggerDesc,
  });
}

class RealtimeCoachPriorityRule {
  final String actionName;
  final String angleName;
  final double startMin;
  final double startMax;
  final double endMin;
  final double endMax;
  final int priority;

  const RealtimeCoachPriorityRule({
    required this.actionName,
    required this.angleName,
    required this.startMin,
    required this.startMax,
    required this.endMin,
    required this.endMax,
    required this.priority,
  });
}

class _RealtimeCoachCueCopy {
  final String biggerDesc;
  final String smallerDesc;

  const _RealtimeCoachCueCopy({
    required this.biggerDesc,
    required this.smallerDesc,
  });
}

class _RealtimeCoachPriorityCueOverrides {
  const _RealtimeCoachPriorityCueOverrides._();

  static const Map<String, _RealtimeCoachCueCopy> _entries =
      <String, _RealtimeCoachCueCopy>{
        '杠铃划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '杠铃划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '站姿哑铃划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '站姿哑铃划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '潘德雷划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '潘德雷划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        'T杆划船（窄）|大臂与小臂夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        'T杆划船（窄）|大臂与小臂夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '大小臂垂直',
          smallerDesc: '大小臂垂直',
        ),
        '哑铃划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '俯卧哑铃划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '俯卧哑铃划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃划船（手扶）|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃划船（手扶）|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '地雷杆单手划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '地雷杆单手划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '反手杠铃划船|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '反手杠铃划船|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '坐姿划船|大臂与小臂夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '坐姿划船|大臂与小臂夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '大小臂垂直',
          smallerDesc: '大小臂垂直',
        ),
        '绳索坐姿划船-单手|大臂与小臂夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '绳索坐姿划船-单手|大臂与小臂夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '大小臂垂直',
          smallerDesc: '大小臂垂直',
        ),
        '竖直器械坐姿划船|大臂与小臂夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '竖直器械坐姿划船|大臂与小臂夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '单手下拉|大臂与小臂夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '单手下拉|大臂与小臂夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '手臂弯一点',
          smallerDesc: '手臂张开点',
        ),
        '深蹲|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '深蹲|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃深蹲|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃深蹲|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃前蹲|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃前蹲|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃酒杯深蹲|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃酒杯深蹲|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '史密斯机深蹲|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '史密斯机深蹲|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '哑铃推肩|小臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '小臂垂直地面',
          smallerDesc: '小臂垂直地面',
        ),
        '哑铃推肩|小臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '小臂垂直地面',
          smallerDesc: '小臂垂直地面',
        ),
        '站姿哑铃推举|小臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '小臂垂直地面',
          smallerDesc: '小臂垂直地面',
        ),
        '站姿哑铃推举|小臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '小臂垂直地面',
          smallerDesc: '小臂垂直地面',
        ),
        '杠铃弯举|大臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '杠铃弯举|大臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '锤式弯举|大臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '锤式弯举|大臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '哑铃弯举|大臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '哑铃弯举|大臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '上斜锤式弯举|大臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '上斜锤式弯举|大臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '哑铃过头臂屈伸|大臂距离垂直还差|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '哑铃过头臂屈伸|大臂距离垂直还差|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂垂直地面',
          smallerDesc: '大臂垂直地面',
        ),
        '绳索弯举|大臂与躯干夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂贴紧身体',
          smallerDesc: '大臂贴紧身体',
        ),
        '绳索弯举|大臂与躯干夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂贴紧身体',
          smallerDesc: '大臂贴紧身体',
        ),
        '直杆器械弯举|大臂与躯干夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手肘下降点',
          smallerDesc: '手肘抬高点',
        ),
        '直杆器械弯举|大臂与躯干夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '手肘下降点',
          smallerDesc: '手肘抬高点',
        ),
        '背后二头单边弯举|大臂与躯干夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '大臂向前点',
          smallerDesc: '大臂向后点',
        ),
        '背后二头单边弯举|大臂与躯干夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '大臂向前点',
          smallerDesc: '大臂向后点',
        ),
        '平板哑铃臂屈伸|大臂与躯干夹角|1': _RealtimeCoachCueCopy(
          biggerDesc: '手肘下降点',
          smallerDesc: '手肘抬高点',
        ),
        '平板哑铃臂屈伸|大臂与躯干夹角|2': _RealtimeCoachCueCopy(
          biggerDesc: '手肘下降点',
          smallerDesc: '手肘抬高点',
        ),
        '早安|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '早安|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '地雷杆硬拉|躯干前倾角|1': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
        '地雷杆硬拉|躯干前倾角|2': _RealtimeCoachCueCopy(
          biggerDesc: '上身抬高点',
          smallerDesc: '上身降低点',
        ),
      };

  static _RealtimeCoachCueCopy? resolve({
    required String actionName,
    required String angleName,
    required int stagePoint,
  }) {
    final key = '${actionName.trim()}|${angleName.trim()}|$stagePoint';
    return _entries[key];
  }
}

class _RealtimeCoachSupervisionStageOverrides {
  const _RealtimeCoachSupervisionStageOverrides._();

  static const Set<String> _backStartOnlyTrunkLeanActions = <String>{
    '杠铃划船',
    '站姿哑铃划船',
    '潘德雷划船',
    '哑铃划船',
    '俯卧哑铃划船',
    '哑铃划船（手扶）',
    '地雷杆单手划船',
    '反手杠铃划船',
  };

  static bool shouldSkip({
    required String actionName,
    required RealtimeCoachAngleRule rule,
    required int stage,
  }) {
    if (stage != 2) {
      return false;
    }
    if (!rule.angleName.contains('躯干前倾')) {
      return false;
    }
    return _backStartOnlyTrunkLeanActions.contains(actionName.trim());
  }
}

class RealtimeCoachConfig {
  final String actionName;
  final Map<int, List<RealtimeCoachAngleRule>> rulesByStagePoint;
  // Angle 1 for realtime counting (start -> end).
  final int? primaryCountingAngleId;
  final Set<int> countingAngleIds;
  final Set<int> supervisionAngleIds;

  const RealtimeCoachConfig({
    required this.actionName,
    required this.rulesByStagePoint,
    this.primaryCountingAngleId,
    this.countingAngleIds = const <int>{},
    this.supervisionAngleIds = const <int>{},
  });

  bool get isValid => rulesByStagePoint.isNotEmpty;
}

class RealtimeCoachThresholdTuning {
  const RealtimeCoachThresholdTuning._();

  // Keep the default tolerance conservative, then tune action by action.
  static const double globalToleranceDegrees = 4.0;
  static const double defaultSupervisionToleranceDegrees = 5.0;
  static const int defaultStageStableFrames = 2;
  static const int cuePersistentFrames = 2;
  static const int cueCooldownMs = 2500;
  // Lower confidence threshold improves robustness on mid/low-end devices.
  static const double minVisibleScore = 0.18;

  // Key format: "<动作名>|<角度名>|<point>".
  static const Map<String, double> minOffsetOverrides = <String, double>{
    // 深蹲：到底阶段允许更深，减少漏计数。
    '深蹲|大腿与小腿夹角|1': -2.0,
    '深蹲|大腿下蹲角|1': -2.0,
    // 杠铃划船：顶峰收缩时放宽肘角下限，减少漏计。
    '杠铃划船|大臂与小臂夹角|2': -3.0,
  };
  static const Map<String, double> maxOffsetOverrides = <String, double>{
    // 硬拉：顶峰阶段更偏向“站直”才计入闭环。
    '硬拉|躯干前倾角|2': -2.0,
    '硬拉|小腿前倾角|2': -1.0,
    // 杠铃划船：顶峰阶段大臂抬起角上限略放宽，适配不同臂长比例。
    '杠铃划船|大臂抬起角|2': 3.0,
  };
  static const Map<String, double> toleranceOverrides = <String, double>{
    // 深蹲膝角在移动端抖动较大，提升容差以降低假阴性。
    '深蹲|大腿与小腿夹角|1': 6.0,
    '深蹲|大腿与小腿夹角|2': 6.0,
    // 硬拉阶段切换主要依赖髋/躯干，容差略放宽。
    '硬拉|大腿与躯干夹角|2': 6.0,
    '硬拉|躯干前倾角|1': 6.0,
    // 杠铃划船：上肢角度更容易受拍摄角度影响，容差适当放宽。
    '杠铃划船|躯干前倾角|1': 6.0,
    '杠铃划船|躯干前倾角|2': 6.0,
    '杠铃划船|大臂抬起角|1': 8.0,
    '杠铃划船|大臂抬起角|2': 8.0,
    '杠铃划船|大臂与小臂夹角|2': 8.0,
    '杠铃划船|小臂距离垂直还差|1': 6.0,
    '杠铃划船|小臂距离垂直还差|2': 6.0,
  };

  // Default extra tolerance for all non-key angles (角2/角3/角4...).
  // Key format: "<动作名>|<角度名>|<point>".
  // Value means extra +/- degrees added after the base tuned range is built.
  static const Map<String, double> supervisionToleranceOverrides = <String, double>{};

  // Action-level override for stage debounce frames.
  // Increase this number if an action jitters too much on mobile camera.
  static const Map<String, int> stageStableFramesOverrides = <String, int>{};

  static int stageStableFramesForAction(String actionName) {
    final frames =
        stageStableFramesOverrides[actionName.trim()] ??
            defaultStageStableFrames;
    return frames < 1 ? 1 : frames;
  }

  static double supervisionToleranceFor({
    required String actionName,
    required String angleName,
    required int stagePoint,
  }) {
    final key = '$actionName|$angleName|$stagePoint';
    return supervisionToleranceOverrides[key] ??
        defaultSupervisionToleranceDegrees;
  }

  static ({double min, double max}) apply({
    required String actionName,
    required String angleName,
    required int stagePoint,
    required double minAngle,
    required double maxAngle,
  }) {
    final key = '$actionName|$angleName|$stagePoint';
    final tol = toleranceOverrides[key] ?? globalToleranceDegrees;
    final minOffset = minOffsetOverrides[key] ?? 0.0;
    final maxOffset = maxOffsetOverrides[key] ?? 0.0;

    final adjustedMin = minAngle - tol + minOffset;
    final adjustedMax = maxAngle + tol + maxOffset;
    return (min: adjustedMin, max: adjustedMax);
  }
}

class RealtimeCoachConfigFactory {
  const RealtimeCoachConfigFactory._();

  static RealtimeCoachConfig fromMovementDetail(
    MovementDetailResp detail, {
    String? fallbackActionName,
  }) {
    final actionName =
        (detail.name ?? fallbackActionName ?? '').trim().isEmpty
            ? 'unknown_action'
            : (detail.name ?? fallbackActionName ?? '').trim();
    final Map<int, List<RealtimeCoachAngleRule>> grouped = <int, List<RealtimeCoachAngleRule>>{};
    for (final MovementAnglesResp angle in detail.angles ?? const <MovementAnglesResp>[]) {
      final rawAngleName = (angle.angleName ?? '').trim();
      if (rawAngleName.isEmpty) {
        continue;
      }
      for (final MovementPointListResp point
          in angle.pointList ?? const <MovementPointListResp>[]) {
        final int? stagePoint = point.point;
        final double? rawMin = _parseDouble(point.minAngle);
        final double? rawMax = _parseDouble(point.maxAngle);
        if (stagePoint == null || rawMin == null || rawMax == null) {
          continue;
        }
        final normalizedMin = math.min(rawMin, rawMax);
        final normalizedMax = math.max(rawMin, rawMax);
        final tuned = RealtimeCoachThresholdTuning.apply(
          actionName: actionName,
          angleName: rawAngleName,
          stagePoint: stagePoint,
          minAngle: normalizedMin,
          maxAngle: normalizedMax,
        );
        final RealtimeCoachAngleRule rule = RealtimeCoachAngleRule(
          stagePoint: stagePoint,
          angleId: point.angleId ?? angle.angleId ?? -1,
          angleName: rawAngleName,
          minAngle: tuned.min,
          maxAngle: tuned.max,
          isKey: (point.isKey ?? 0) == 1,
          smallerDesc: angle.smallerDesc,
          biggerDesc: angle.biggerDesc,
        );
        grouped.putIfAbsent(stagePoint, () => <RealtimeCoachAngleRule>[]).add(rule);
      }
    }
    return RealtimeCoachConfig(actionName: actionName, rulesByStagePoint: grouped);
  }

  static RealtimeCoachConfig fromPriorityRules({
    required String actionName,
    required List<RealtimeCoachPriorityRule> rules,
  }) {
    final grouped = <int, List<RealtimeCoachAngleRule>>{};
    final countingIds = <int>{};
    final supervisionIds = <int>{};
    int? primaryCountingAngleId;
    int? firstSeenAngleId;

    for (final rule in rules) {
      final resolvedActionName = rule.actionName.trim().isEmpty
          ? actionName
          : rule.actionName.trim();
      final angleName = rule.angleName.trim();
      if (angleName.isEmpty) {
        continue;
      }
      final angleId = RealtimeCoachAngleIdResolver.resolve(angleName);
      firstSeenAngleId ??= angleId;
      final startCueOverride = _RealtimeCoachPriorityCueOverrides.resolve(
        actionName: resolvedActionName,
        angleName: angleName,
        stagePoint: 1,
      );
      final endCueOverride = _RealtimeCoachPriorityCueOverrides.resolve(
        actionName: resolvedActionName,
        angleName: angleName,
        stagePoint: 2,
      );

      final startMin = math.min(rule.startMin, rule.startMax);
      final startMax = math.max(rule.startMin, rule.startMax);
      final endMin = math.min(rule.endMin, rule.endMax);
      final endMax = math.max(rule.endMin, rule.endMax);

      final tunedStart = RealtimeCoachThresholdTuning.apply(
        actionName: actionName,
        angleName: angleName,
        stagePoint: 1,
        minAngle: startMin,
        maxAngle: startMax,
      );
      final tunedEnd = RealtimeCoachThresholdTuning.apply(
        actionName: actionName,
        angleName: angleName,
        stagePoint: 2,
        minAngle: endMin,
        maxAngle: endMax,
      );
      final isSupervisionRule = rule.priority != 1;
      final supervisionTolerance = isSupervisionRule
          ? RealtimeCoachThresholdTuning.supervisionToleranceFor(
              actionName: resolvedActionName,
              angleName: angleName,
              stagePoint: 1,
            )
          : 0.0;
      final supervisionToleranceForEnd = isSupervisionRule
          ? RealtimeCoachThresholdTuning.supervisionToleranceFor(
              actionName: resolvedActionName,
              angleName: angleName,
              stagePoint: 2,
            )
          : 0.0;
      final startMinWithTolerance = isSupervisionRule
          ? tunedStart.min - supervisionTolerance
          : tunedStart.min;
      final startMaxWithTolerance = isSupervisionRule
          ? tunedStart.max + supervisionTolerance
          : tunedStart.max;
      final endMinWithTolerance = isSupervisionRule
          ? tunedEnd.min - supervisionToleranceForEnd
          : tunedEnd.min;
      final endMaxWithTolerance = isSupervisionRule
          ? tunedEnd.max + supervisionToleranceForEnd
          : tunedEnd.max;

      grouped.putIfAbsent(1, () => <RealtimeCoachAngleRule>[]).add(
            RealtimeCoachAngleRule(
              stagePoint: 1,
              angleId: angleId,
              angleName: angleName,
              minAngle: startMinWithTolerance,
              maxAngle: startMaxWithTolerance,
              isKey: rule.priority == 1,
              smallerDesc: startCueOverride?.smallerDesc,
              biggerDesc: startCueOverride?.biggerDesc,
            ),
          );
      grouped.putIfAbsent(2, () => <RealtimeCoachAngleRule>[]).add(
            RealtimeCoachAngleRule(
              stagePoint: 2,
              angleId: angleId,
              angleName: angleName,
              minAngle: endMinWithTolerance,
              maxAngle: endMaxWithTolerance,
              isKey: rule.priority == 1,
              smallerDesc: endCueOverride?.smallerDesc,
              biggerDesc: endCueOverride?.biggerDesc,
            ),
          );

      if (rule.priority == 1) {
        countingIds.add(angleId);
        primaryCountingAngleId ??= angleId;
      } else {
        supervisionIds.add(angleId);
      }
    }

    // Keep engine available even if data only has priority=2.
    if (countingIds.isEmpty && supervisionIds.isNotEmpty) {
      countingIds.addAll(supervisionIds);
    }
    primaryCountingAngleId ??=
        countingIds.isNotEmpty ? countingIds.first : firstSeenAngleId;

    return RealtimeCoachConfig(
      actionName: actionName,
      rulesByStagePoint: grouped,
      primaryCountingAngleId: primaryCountingAngleId,
      countingAngleIds: countingIds,
      supervisionAngleIds: supervisionIds,
    );
  }

  static double? _parseDouble(String? raw) {
    if (raw == null) {
      return null;
    }
    return double.tryParse(raw.trim());
  }
}

class RealtimeCoachAngleIdResolver {
  const RealtimeCoachAngleIdResolver._();

  static const Map<String, int> _nameToId = <String, int>{
    '躯干前倾角': 2,
    '大腿下蹲角': 4,
    '小臂距离垂直还差': 5,
    '大臂抬起角': 6,
    '大臂与小臂夹角': 7,
    '大腿与小腿夹角': 9,
    '小腿前倾角': 10,
    '大腿与躯干夹角': 11,
    '小腿距离垂直还差': 18,
    '大臂距离垂直还差': 19,
    '两大腿夹角': 20,
    '大臂张开': 21,
    '两大臂夹角': 22,
    '大臂向后抬起': 23,
  };

  static int resolve(String angleName) {
    final normalized = angleName.trim();
    final mapped = _nameToId[normalized];
    if (mapped != null) {
      return mapped;
    }
    // Stable fallback id for unknown angle names.
    final hash = normalized.runes.fold<int>(0, (acc, rune) => (acc * 131 + rune) & 0x7fffffff);
    return 1000 + (hash % 7000);
  }
}

typedef RealtimeCoach2DAngleComputer = double? Function({
  required String angleName,
  required int angleId,
  required List<List<double>> points,
  required List<double> scores,
});

abstract class RealtimeCoachPoseAngleProvider {
  double? computeAngleByNameOrId({
    required String angleName,
    required int angleId,
    required List<List<double>> points,
    required List<double> scores,
    PosePersonFrame? posePerson,
  });
}

class RealtimeCoachPoseAngleProvider2D
    implements RealtimeCoachPoseAngleProvider {
  final RealtimeCoach2DAngleComputer _computer;

  const RealtimeCoachPoseAngleProvider2D(this._computer);

  @override
  double? computeAngleByNameOrId({
    required String angleName,
    required int angleId,
    required List<List<double>> points,
    required List<double> scores,
    PosePersonFrame? posePerson,
  }) {
    return _computer(
      angleName: angleName,
      angleId: angleId,
      points: points,
      scores: scores,
    );
  }
}

class RealtimeCoachPoseAngleProvider3D
    implements RealtimeCoachPoseAngleProvider {
  static const double _sideSwitchHysteresis = 0.15;

  final bool _lockAngleSideUntilLost;
  final Map<String, bool> _angleSideLock = <String, bool>{};

  RealtimeCoachPoseAngleProvider3D({
    required bool lockAngleSideUntilLost,
  }) : _lockAngleSideUntilLost = lockAngleSideUntilLost;

  @override
  double? computeAngleByNameOrId({
    required String angleName,
    required int angleId,
    required List<List<double>> points,
    required List<double> scores,
    PosePersonFrame? posePerson,
  }) {
    if (posePerson == null || posePerson.worldLandmarks.isEmpty) {
      return null;
    }
    if (angleName.contains('躯干前倾')) {
      return _computeTrunkLean(posePerson);
    }
    if (angleName.contains('大腿下蹲角')) {
      return _computeThighSquat(posePerson);
    }
    if (angleName.contains('大腿与小腿夹角')) {
      return _computeKneeAngle(posePerson);
    }
    if (angleName.contains('小腿前倾') || angleName.contains('小腿距离垂直')) {
      return _computeShankLean(posePerson);
    }
    if (angleName.contains('大腿与躯干夹角')) {
      return _computeHipAngle(posePerson);
    }
    if (angleName.contains('小臂距离垂直')) {
      return _computeForearmVerticalDiff(posePerson);
    }
    if (angleName.contains('大臂距离垂直')) {
      return _computeUpperArmVerticalDiff(posePerson);
    }
    if (angleName.contains('大臂抬起角') || angleName.contains('大臂向后抬起')) {
      return _computeUpperArmRaise(posePerson);
    }
    if (angleName.contains('大臂与小臂夹角')) {
      return _computeUpperForearmAngle(posePerson);
    }
    if (angleName.contains('两大腿夹角')) {
      return _computeTwoThighAngle(posePerson);
    }
    if (angleName.contains('两大臂夹角') || angleName.contains('大臂张开')) {
      return _computeTwoUpperArmAngle(posePerson);
    }

    switch (angleId) {
      case 2:
        return _computeTrunkLean(posePerson);
      case 4:
        return _computeThighSquat(posePerson);
      case 5:
        return _computeForearmVerticalDiff(posePerson);
      case 6:
      case 23:
        return _computeUpperArmRaise(posePerson);
      case 7:
        return _computeUpperForearmAngle(posePerson);
      case 9:
        return _computeKneeAngle(posePerson);
      case 10:
      case 18:
        return _computeShankLean(posePerson);
      case 11:
        return _computeHipAngle(posePerson);
      case 19:
        return _computeUpperArmVerticalDiff(posePerson);
      case 20:
        return _computeTwoThighAngle(posePerson);
      case 21:
      case 22:
        return _computeTwoUpperArmAngle(posePerson);
      default:
        return null;
    }
  }

  double? _computeTrunkLean(PosePersonFrame posePerson) {
    final center = _centerSegmentToVertical(
      posePerson: posePerson,
      fromLeft: _MediaPipePoseIndex.leftHip,
      fromRight: _MediaPipePoseIndex.rightHip,
      toLeft: _MediaPipePoseIndex.leftShoulder,
      toRight: _MediaPipePoseIndex.rightShoulder,
      verticalUp: true,
    );
    return center?.value;
  }

  double? _computeThighSquat(PosePersonFrame posePerson) {
    final left = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.leftHip,
      to: _MediaPipePoseIndex.leftKnee,
      verticalUp: false,
    );
    final right = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.rightHip,
      to: _MediaPipePoseIndex.rightKnee,
      verticalUp: false,
    );
    return _pickByConfidence(left, right, sideKey: 'thighSquat3d');
  }

  double? _computeShankLean(PosePersonFrame posePerson) {
    final left = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.leftAnkle,
      to: _MediaPipePoseIndex.leftKnee,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.rightAnkle,
      to: _MediaPipePoseIndex.rightKnee,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'shankLean3d');
  }

  double? _computeKneeAngle(PosePersonFrame posePerson) {
    final left = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.leftHip,
      b: _MediaPipePoseIndex.leftKnee,
      c: _MediaPipePoseIndex.leftAnkle,
    );
    final right = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.rightHip,
      b: _MediaPipePoseIndex.rightKnee,
      c: _MediaPipePoseIndex.rightAnkle,
    );
    return _pickByConfidence(left, right, sideKey: 'knee3d');
  }

  double? _computeHipAngle(PosePersonFrame posePerson) {
    final left = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.leftShoulder,
      b: _MediaPipePoseIndex.leftHip,
      c: _MediaPipePoseIndex.leftKnee,
    );
    final right = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.rightShoulder,
      b: _MediaPipePoseIndex.rightHip,
      c: _MediaPipePoseIndex.rightKnee,
    );
    return _pickByConfidence(left, right, sideKey: 'hip3d');
  }

  double? _computeForearmVerticalDiff(PosePersonFrame posePerson) {
    final left = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.leftElbow,
      to: _MediaPipePoseIndex.leftWrist,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.rightElbow,
      to: _MediaPipePoseIndex.rightWrist,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'forearmVert3d');
  }

  double? _computeUpperArmRaise(PosePersonFrame posePerson) {
    final left = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.leftShoulder,
      to: _MediaPipePoseIndex.leftElbow,
      verticalUp: false,
    );
    final right = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.rightShoulder,
      to: _MediaPipePoseIndex.rightElbow,
      verticalUp: false,
    );
    return _pickByConfidence(left, right, sideKey: 'upperArmRaise3d');
  }

  double? _computeUpperForearmAngle(PosePersonFrame posePerson) {
    final left = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.leftShoulder,
      b: _MediaPipePoseIndex.leftElbow,
      c: _MediaPipePoseIndex.leftWrist,
    );
    final right = _joint(
      posePerson: posePerson,
      a: _MediaPipePoseIndex.rightShoulder,
      b: _MediaPipePoseIndex.rightElbow,
      c: _MediaPipePoseIndex.rightWrist,
    );
    return _pickByConfidence(left, right, sideKey: 'upperForearm3d');
  }

  double? _computeUpperArmVerticalDiff(PosePersonFrame posePerson) {
    final left = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.leftShoulder,
      to: _MediaPipePoseIndex.leftElbow,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      posePerson: posePerson,
      from: _MediaPipePoseIndex.rightShoulder,
      to: _MediaPipePoseIndex.rightElbow,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'upperArmVert3d');
  }

  double? _computeTwoThighAngle(PosePersonFrame posePerson) {
    final leftHip = _point(posePerson, _MediaPipePoseIndex.leftHip);
    final rightHip = _point(posePerson, _MediaPipePoseIndex.rightHip);
    final leftKnee = _point(posePerson, _MediaPipePoseIndex.leftKnee);
    final rightKnee = _point(posePerson, _MediaPipePoseIndex.rightKnee);
    if (leftHip == null ||
        rightHip == null ||
        leftKnee == null ||
        rightKnee == null) {
      return null;
    }
    final sh = (_visibilityAt(posePerson, _MediaPipePoseIndex.leftHip) +
            _visibilityAt(posePerson, _MediaPipePoseIndex.rightHip)) /
        2.0;
    final sk = (_visibilityAt(posePerson, _MediaPipePoseIndex.leftKnee) +
            _visibilityAt(posePerson, _MediaPipePoseIndex.rightKnee)) /
        2.0;
    if (sh < RealtimeCoachThresholdTuning.minVisibleScore ||
        sk < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final center = (
      (leftHip.$1 + rightHip.$1) / 2.0,
      (leftHip.$2 + rightHip.$2) / 2.0,
      (leftHip.$3 + rightHip.$3) / 2.0,
    );
    return _angleByThreePoints(leftKnee, center, rightKnee);
  }

  double? _computeTwoUpperArmAngle(PosePersonFrame posePerson) {
    final leftShoulder = _point(posePerson, _MediaPipePoseIndex.leftShoulder);
    final rightShoulder = _point(posePerson, _MediaPipePoseIndex.rightShoulder);
    final leftElbow = _point(posePerson, _MediaPipePoseIndex.leftElbow);
    final rightElbow = _point(posePerson, _MediaPipePoseIndex.rightElbow);
    if (leftShoulder == null ||
        rightShoulder == null ||
        leftElbow == null ||
        rightElbow == null) {
      return null;
    }
    final ss = (_visibilityAt(posePerson, _MediaPipePoseIndex.leftShoulder) +
            _visibilityAt(posePerson, _MediaPipePoseIndex.rightShoulder)) /
        2.0;
    final se = (_visibilityAt(posePerson, _MediaPipePoseIndex.leftElbow) +
            _visibilityAt(posePerson, _MediaPipePoseIndex.rightElbow)) /
        2.0;
    if (ss < RealtimeCoachThresholdTuning.minVisibleScore ||
        se < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final center = (
      (leftShoulder.$1 + rightShoulder.$1) / 2.0,
      (leftShoulder.$2 + rightShoulder.$2) / 2.0,
      (leftShoulder.$3 + rightShoulder.$3) / 2.0,
    );
    return _angleByThreePoints(leftElbow, center, rightElbow);
  }

  _MeasuredAngle? _segmentToVertical({
    required PosePersonFrame posePerson,
    required int from,
    required int to,
    required bool verticalUp,
  }) {
    final p1 = _point(posePerson, from);
    final p2 = _point(posePerson, to);
    if (p1 == null || p2 == null) {
      return null;
    }
    final s1 = _visibilityAt(posePerson, from);
    final s2 = _visibilityAt(posePerson, to);
    if (s1 < RealtimeCoachThresholdTuning.minVisibleScore ||
        s2 < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final vx = p2.$1 - p1.$1;
    final vy = p2.$2 - p1.$2;
    final vz = p2.$3 - p1.$3;
    final norm = math.sqrt(vx * vx + vy * vy + vz * vz);
    if (norm < 1e-6) {
      return null;
    }
    const refX = 0.0;
    final refY = verticalUp ? -1.0 : 1.0;
    const refZ = 0.0;
    final cosv = ((vx * refX) + (vy * refY) + (vz * refZ)) / norm;
    final angle = _safeAcosDegrees(cosv.abs());
    return _MeasuredAngle(value: angle, confidence: (s1 + s2) / 2.0);
  }

  _MeasuredAngle? _centerSegmentToVertical({
    required PosePersonFrame posePerson,
    required int fromLeft,
    required int fromRight,
    required int toLeft,
    required int toRight,
    required bool verticalUp,
  }) {
    final pFromLeft = _point(posePerson, fromLeft);
    final pFromRight = _point(posePerson, fromRight);
    final pToLeft = _point(posePerson, toLeft);
    final pToRight = _point(posePerson, toRight);
    if (pFromLeft == null ||
        pFromRight == null ||
        pToLeft == null ||
        pToRight == null) {
      return null;
    }
    final sFromLeft = _visibilityAt(posePerson, fromLeft);
    final sFromRight = _visibilityAt(posePerson, fromRight);
    final sToLeft = _visibilityAt(posePerson, toLeft);
    final sToRight = _visibilityAt(posePerson, toRight);
    if (sFromLeft < RealtimeCoachThresholdTuning.minVisibleScore ||
        sFromRight < RealtimeCoachThresholdTuning.minVisibleScore ||
        sToLeft < RealtimeCoachThresholdTuning.minVisibleScore ||
        sToRight < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final fromCenter = (
      (pFromLeft.$1 + pFromRight.$1) / 2.0,
      (pFromLeft.$2 + pFromRight.$2) / 2.0,
      (pFromLeft.$3 + pFromRight.$3) / 2.0,
    );
    final toCenter = (
      (pToLeft.$1 + pToRight.$1) / 2.0,
      (pToLeft.$2 + pToRight.$2) / 2.0,
      (pToLeft.$3 + pToRight.$3) / 2.0,
    );
    final vx = toCenter.$1 - fromCenter.$1;
    final vy = toCenter.$2 - fromCenter.$2;
    final vz = toCenter.$3 - fromCenter.$3;
    final norm = math.sqrt(vx * vx + vy * vy + vz * vz);
    if (norm < 1e-6) {
      return null;
    }
    const refX = 0.0;
    final refY = verticalUp ? -1.0 : 1.0;
    const refZ = 0.0;
    final cosv = ((vx * refX) + (vy * refY) + (vz * refZ)) / norm;
    final angle = _safeAcosDegrees(cosv.abs());
    final confidence = (sFromLeft + sFromRight + sToLeft + sToRight) / 4.0;
    return _MeasuredAngle(value: angle, confidence: confidence);
  }

  _MeasuredAngle? _joint({
    required PosePersonFrame posePerson,
    required int a,
    required int b,
    required int c,
  }) {
    final pa = _point(posePerson, a);
    final pb = _point(posePerson, b);
    final pc = _point(posePerson, c);
    if (pa == null || pb == null || pc == null) {
      return null;
    }
    final sa = _visibilityAt(posePerson, a);
    final sb = _visibilityAt(posePerson, b);
    final sc = _visibilityAt(posePerson, c);
    if (sa < RealtimeCoachThresholdTuning.minVisibleScore ||
        sb < RealtimeCoachThresholdTuning.minVisibleScore ||
        sc < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final angle = _angleByThreePoints(pa, pb, pc);
    if (angle == null) {
      return null;
    }
    return _MeasuredAngle(value: angle, confidence: (sa + sb + sc) / 3.0);
  }

  double? _pickByConfidence(
    _MeasuredAngle? left,
    _MeasuredAngle? right, {
    String? sideKey,
  }) {
    if (left == null && right == null) {
      return null;
    }
    if (left == null) {
      if (sideKey != null) _angleSideLock[sideKey] = false;
      return right!.value;
    }
    if (right == null) {
      if (sideKey != null) _angleSideLock[sideKey] = true;
      return left.value;
    }
    bool chooseLeft;
    if (sideKey != null && _angleSideLock.containsKey(sideKey)) {
      final wasLeft = _angleSideLock[sideKey]!;
      if (_lockAngleSideUntilLost) {
        chooseLeft = wasLeft;
      } else {
        final current = wasLeft ? left : right;
        final other = wasLeft ? right : left;
        chooseLeft = other.confidence > current.confidence + _sideSwitchHysteresis
            ? !wasLeft
            : wasLeft;
      }
    } else {
      chooseLeft = left.confidence >= right.confidence;
    }
    if (sideKey != null) {
      _angleSideLock[sideKey] = chooseLeft;
    }
    return chooseLeft ? left.value : right.value;
  }

  (double, double, double)? _point(PosePersonFrame posePerson, int index) {
    if (index < 0 || index >= posePerson.worldLandmarks.length) {
      return null;
    }
    final landmark = posePerson.worldLandmarks[index];
    return (landmark.x, landmark.y, landmark.z);
  }

  double _visibilityAt(PosePersonFrame posePerson, int index) {
    if (index < 0 || index >= posePerson.worldLandmarks.length) {
      return 0.0;
    }
    return posePerson.worldLandmarks[index].visibility ?? 0.0;
  }

  double? _angleByThreePoints(
    (double, double, double) a,
    (double, double, double) b,
    (double, double, double) c,
  ) {
    final v1x = a.$1 - b.$1;
    final v1y = a.$2 - b.$2;
    final v1z = a.$3 - b.$3;
    final v2x = c.$1 - b.$1;
    final v2y = c.$2 - b.$2;
    final v2z = c.$3 - b.$3;
    final n1 = math.sqrt(v1x * v1x + v1y * v1y + v1z * v1z);
    final n2 = math.sqrt(v2x * v2x + v2y * v2y + v2z * v2z);
    if (n1 < 1e-6 || n2 < 1e-6) {
      return null;
    }
    final cosv = ((v1x * v2x) + (v1y * v2y) + (v1z * v2z)) / (n1 * n2);
    return _safeAcosDegrees(cosv);
  }

  double _safeAcosDegrees(double value) {
    final clamped = value.clamp(-1.0, 1.0).toDouble();
    return math.acos(clamped) * 180.0 / math.pi;
  }
}

class _MediaPipePoseIndex {
  static const int nose = 0;
  static const int leftEye = 2;
  static const int rightEye = 5;
  static const int leftEar = 7;
  static const int rightEar = 8;
  static const int leftShoulder = 11;
  static const int rightShoulder = 12;
  static const int leftElbow = 13;
  static const int rightElbow = 14;
  static const int leftWrist = 15;
  static const int rightWrist = 16;
  static const int leftHip = 23;
  static const int rightHip = 24;
  static const int leftKnee = 25;
  static const int rightKnee = 26;
  static const int leftAnkle = 27;
  static const int rightAnkle = 28;
  static const int leftHeel = 29;
  static const int rightHeel = 30;
  static const int leftFootIndex = 31;
  static const int rightFootIndex = 32;
}

class RealtimeCoachEngine {
  final RealtimeCoachConfig _config;
  final List<int> _orderedStages;
  final int _stageStableFrames;
  final bool _lockAngleSideUntilLost;
  late final RealtimeCoachPoseAngleProvider2D _provider2d;
  late final RealtimeCoachPoseAngleProvider3D _provider3d;

  int _repCount = 0;
  int _confirmedStage = 0;
  int? _pendingStage;
  int _pendingStageFrames = 0;
  bool _firstStageReached = false;
  bool _pendingSideSelectionReset = false;
  String? _lastCueText;
  int _lastCueAtMs = 0;

  final Map<String, bool> _angleSideLock = <String, bool>{};

  RealtimeCoachEngine(
    this._config, {
    bool lockAngleSideUntilLost = false,
  }) : _orderedStages = _config.rulesByStagePoint.keys.toList()..sort(),
        _stageStableFrames =
            RealtimeCoachThresholdTuning.stageStableFramesForAction(
          _config.actionName,
        ),
        _lockAngleSideUntilLost = lockAngleSideUntilLost {
    _provider2d = RealtimeCoachPoseAngleProvider2D(_computeAngleByNameOrId2D);
    _provider3d = RealtimeCoachPoseAngleProvider3D(
      lockAngleSideUntilLost: _lockAngleSideUntilLost,
    );
  }

  int get repCount => _repCount;

  RealtimeCoachFrameOutcome processFrame({
    required List<List<double>> points,
    required List<double> scores,
    required int nowMs,
    PosePersonFrame? posePerson,
  }) {
    if (_orderedStages.length < 2) {
      return RealtimeCoachFrameOutcome(
        repCount: _repCount,
        expectedStage: 0,
      );
    }

    final measured = _measureAngles(
      points: points,
      scores: scores,
      posePerson: posePerson,
    );
    final matchedStage = _resolveMatchedStage(measured);
    final stageTransition = _updateStageState(matchedStage);
    final repIncreased = stageTransition.repIncreased;
    final sideSelectionReset = stageTransition.sideSelectionReset;
    final matchedStageViolation =
        matchedStage == null ? null : _findPrimaryViolation(matchedStage, measured);

    String? suggestion;
    final expectedStage = _expectedStage();
    final supervisionStage = stageTransition.enteredStage;
    if (supervisionStage != null) {
      final violation = _findPrimaryViolation(supervisionStage, measured);
      if (violation != null) {
        final nextCue = _buildCue(violation);
        if (nextCue.isNotEmpty &&
            (nextCue != _lastCueText ||
                nowMs - _lastCueAtMs >=
                    RealtimeCoachThresholdTuning.cueCooldownMs)) {
          suggestion = nextCue;
          _lastCueText = nextCue;
          _lastCueAtMs = nowMs;
        }
      }
    }

    return RealtimeCoachFrameOutcome(
      repCount: _repCount,
      repIncreased: repIncreased,
      sideSelectionReset: sideSelectionReset,
      suggestion: suggestion,
      matchedStage: matchedStage,
      matchedStageSupervisionPassed:
          matchedStage != null && matchedStageViolation == null,
      expectedStage: expectedStage,
      debug: RealtimeCoachDebugSnapshot(
        actionName: _config.actionName,
        repCount: _repCount,
        matchedStage: matchedStage,
        expectedStage: expectedStage,
        angleReadings: _toNamedAngles(measured),
        activeCue: suggestion,
      ),
    );
  }

  int _firstStage() => _orderedStages.first;

  int _secondStage() => _orderedStages.last;

  int _expectedStage() {
    if (_confirmedStage == _firstStage()) {
      return _secondStage();
    }
    return _firstStage();
  }

  _StageTransitionResult _updateStageState(int? matchedStage) {
    if (matchedStage == null) {
      _pendingStage = null;
      _pendingStageFrames = 0;
      return const _StageTransitionResult();
    }
    if (_pendingStage != matchedStage) {
      _pendingStage = matchedStage;
      _pendingStageFrames = 1;
      return const _StageTransitionResult();
    }
    _pendingStageFrames += 1;
    if (_pendingStageFrames < _stageStableFrames) {
      return const _StageTransitionResult();
    }
    if (_confirmedStage == matchedStage) {
      return const _StageTransitionResult();
    }

    _confirmedStage = matchedStage;
    if (_confirmedStage == _firstStage()) {
      final shouldResetSideSelection = _pendingSideSelectionReset;
      if (shouldResetSideSelection) {
        _pendingSideSelectionReset = false;
        _resetAngleSideSelection();
      }
      _firstStageReached = true;
      return _StageTransitionResult(
        enteredStage: _confirmedStage,
        sideSelectionReset: shouldResetSideSelection,
      );
    }
    if (_confirmedStage == _secondStage() && _firstStageReached) {
      _repCount += 1;
      _firstStageReached = false;
      _pendingSideSelectionReset = true;
      return _StageTransitionResult(
        repIncreased: true,
        enteredStage: _confirmedStage,
      );
    }
    return const _StageTransitionResult();
  }

  void _resetAngleSideSelection() {
    _angleSideLock.clear();
  }

  int? _resolveMatchedStage(Map<int, double> measured) {
    int? bestStage;
    double? bestDistance;
    for (final stage in _orderedStages) {
      final rules = _rulesForCounting(stage);
      if (rules.isEmpty) {
        continue;
      }

      int visibleCount = 0;
      bool allSatisfied = true;
      double distanceSum = 0.0;
      for (final rule in rules) {
        final current = measured[rule.angleId];
        if (current == null) {
          continue;
        }
        visibleCount += 1;
        if (current < rule.minAngle || current > rule.maxAngle) {
          allSatisfied = false;
          break;
        }
        final center = (rule.minAngle + rule.maxAngle) / 2.0;
        distanceSum += (current - center).abs();
      }
      if (!allSatisfied) {
        continue;
      }
      final minVisibleRequired =
          math.max(1, (rules.length * 0.6).ceil());
      if (visibleCount < minVisibleRequired) {
        continue;
      }
      final avgDistance = distanceSum / visibleCount;
      if (bestDistance == null || avgDistance < bestDistance) {
        bestDistance = avgDistance;
        bestStage = stage;
      }
    }
    return bestStage;
  }

  _StageViolation? _findPrimaryViolation(
    int stage,
    Map<int, double> measured,
  ) {
    final rules = _rulesForSupervision(stage);
    if (rules.isEmpty) {
      return null;
    }

    _StageViolation? primary;
    for (final rule in rules) {
      final current = measured[rule.angleId];
      if (current == null) {
        continue;
      }
      if (current >= rule.minAngle && current <= rule.maxAngle) {
        continue;
      }
      final isTooHigh = current > rule.maxAngle;
      final deviation = isTooHigh ? (current - rule.maxAngle) : (rule.minAngle - current);
      if (primary == null || deviation > primary.deviation) {
        primary = _StageViolation(
          rule: rule,
          currentValue: current,
          isTooHigh: isTooHigh,
          deviation: deviation,
        );
      }
    }
    return primary;
  }

  List<RealtimeCoachAngleRule> _rulesForCounting(int stage) {
    final rules =
        _config.rulesByStagePoint[stage] ?? const <RealtimeCoachAngleRule>[];
    if (rules.isEmpty) {
      return const <RealtimeCoachAngleRule>[];
    }
    final primaryId = _config.primaryCountingAngleId;
    if (primaryId != null) {
      final primary = rules.where((rule) => rule.angleId == primaryId).toList();
      if (primary.isNotEmpty) {
        return primary;
      }
    }
    if (_config.countingAngleIds.isNotEmpty) {
      final selected = rules
          .where((rule) => _config.countingAngleIds.contains(rule.angleId))
          .toList();
      if (selected.isNotEmpty) {
        return selected;
      }
    }
    final keyRules = rules.where((r) => r.isKey).toList();
    if (keyRules.isNotEmpty) {
      return keyRules;
    }
    return rules;
  }

  List<RealtimeCoachAngleRule> _rulesForSupervision(int stage) {
    final rules =
        _config.rulesByStagePoint[stage] ?? const <RealtimeCoachAngleRule>[];
    if (rules.isEmpty) {
      return const <RealtimeCoachAngleRule>[];
    }
    final filteredRules = rules
        .where(
          (rule) => !_RealtimeCoachSupervisionStageOverrides.shouldSkip(
            actionName: _config.actionName,
            rule: rule,
            stage: stage,
          ),
        )
        .toList();
    if (filteredRules.isEmpty) {
      return const <RealtimeCoachAngleRule>[];
    }
    if (_config.supervisionAngleIds.isNotEmpty) {
      return filteredRules
          .where((rule) => _config.supervisionAngleIds.contains(rule.angleId))
          .toList();
    }
    final keyRules = filteredRules.where((r) => r.isKey).toList();
    if (keyRules.isNotEmpty) {
      return keyRules;
    }
    return filteredRules;
  }

  String _buildCue(_StageViolation violation) {
    final rule = violation.rule;
    if (violation.isTooHigh) {
      final text = (rule.biggerDesc ?? '').trim();
      if (text.isNotEmpty) {
        return text;
      }
      return '${rule.angleName}偏大，稍微收一点';
    }
    final text = (rule.smallerDesc ?? '').trim();
    if (text.isNotEmpty) {
      return text;
    }
    return '${rule.angleName}偏小，稍微加一点';
  }

  Map<int, double> _measureAngles({
    required List<List<double>> points,
    required List<double> scores,
    PosePersonFrame? posePerson,
  }) {
    final Map<int, double> result = <int, double>{};
    final Map<int, String> angleIdToName = <int, String>{};
    for (final rules in _config.rulesByStagePoint.values) {
      for (final rule in rules) {
        angleIdToName[rule.angleId] = rule.angleName;
      }
    }
    for (final entry in angleIdToName.entries) {
      final value = _computeAngleByNameOrId(
        angleName: entry.value,
        angleId: entry.key,
        points: points,
        scores: scores,
        posePerson: posePerson,
      );
      if (value != null) {
        result[entry.key] = value;
      }
    }
    return result;
  }

  Map<String, double> _toNamedAngles(Map<int, double> measured) {
    final named = <String, double>{};
    final angleIdToName = <int, String>{};
    for (final rules in _config.rulesByStagePoint.values) {
      for (final rule in rules) {
        angleIdToName[rule.angleId] = rule.angleName;
      }
    }
    for (final entry in measured.entries) {
      final angleName = angleIdToName[entry.key] ?? '角度';
      named['$angleName(${entry.key})'] = entry.value;
    }
    return named;
  }

  double? _computeAngleByNameOrId({
    required String angleName,
    required int angleId,
    required List<List<double>> points,
    required List<double> scores,
    PosePersonFrame? posePerson,
  }) {
    final worldValue = _provider3d.computeAngleByNameOrId(
      angleName: angleName,
      angleId: angleId,
      points: points,
      scores: scores,
      posePerson: posePerson,
    );
    if (worldValue != null) {
      return worldValue;
    }
    return _provider2d.computeAngleByNameOrId(
      angleName: angleName,
      angleId: angleId,
      points: points,
      scores: scores,
      posePerson: posePerson,
    );
  }

  double? _computeAngleByNameOrId2D({
    required String angleName,
    required int angleId,
    required List<List<double>> points,
    required List<double> scores,
  }) {
    if (angleName.contains('躯干前倾')) {
      return _computeTrunkLean(points, scores);
    }
    if (angleName.contains('大腿下蹲角')) {
      return _computeThighSquat(points, scores);
    }
    if (angleName.contains('大腿与小腿夹角')) {
      return _computeKneeAngle(points, scores);
    }
    if (angleName.contains('小腿前倾') || angleName.contains('小腿距离垂直')) {
      return _computeShankLean(points, scores);
    }
    if (angleName.contains('大腿与躯干夹角')) {
      return _computeHipAngle(points, scores);
    }
    if (angleName.contains('小臂距离垂直')) {
      return _computeForearmVerticalDiff(points, scores);
    }
    if (angleName.contains('大臂距离垂直')) {
      return _computeUpperArmVerticalDiff(points, scores);
    }
    if (angleName.contains('大臂抬起角')) {
      return _computeUpperArmRaise(points, scores);
    }
    if (angleName.contains('大臂与小臂夹角')) {
      return _computeUpperForearmAngle(points, scores);
    }
    if (angleName.contains('两大腿夹角')) {
      return _computeTwoThighAngle(points, scores);
    }
    if (angleName.contains('两大臂夹角') || angleName.contains('大臂张开')) {
      return _computeTwoUpperArmAngle(points, scores);
    }
    if (angleName.contains('大臂向后抬起')) {
      return _computeUpperArmRaise(points, scores);
    }

    switch (angleId) {
      case 2:
        return _computeTrunkLean(points, scores);
      case 4:
        return _computeThighSquat(points, scores);
      case 5:
        return _computeForearmVerticalDiff(points, scores);
      case 6:
        return _computeUpperArmRaise(points, scores);
      case 7:
        return _computeUpperForearmAngle(points, scores);
      case 9:
        return _computeKneeAngle(points, scores);
      case 10:
      case 18:
        return _computeShankLean(points, scores);
      case 11:
        return _computeHipAngle(points, scores);
      case 19:
        return _computeUpperArmVerticalDiff(points, scores);
      case 20:
        return _computeTwoThighAngle(points, scores);
      case 21:
      case 22:
        return _computeTwoUpperArmAngle(points, scores);
      case 23:
        return _computeUpperArmRaise(points, scores);
      default:
        return null;
    }
  }

  double? _computeTrunkLean(List<List<double>> points, List<double> scores) {
    final center = _centerSegmentToVertical(
      points: points,
      scores: scores,
      fromLeft: 11,
      fromRight: 12,
      toLeft: 5,
      toRight: 6,
      verticalUp: true,
    );
    return center?.value;
  }

  double? _computeThighSquat(List<List<double>> points, List<double> scores) {
    final left = _segmentToVertical(
      points: points,
      scores: scores,
      from: 11,
      to: 13,
      verticalUp: false,
    );
    final right = _segmentToVertical(
      points: points,
      scores: scores,
      from: 12,
      to: 14,
      verticalUp: false,
    );
    return _pickByConfidence(left, right, sideKey: 'thighSquat');
  }

  double? _computeShankLean(List<List<double>> points, List<double> scores) {
    final left = _segmentToVertical(
      points: points,
      scores: scores,
      from: 15,
      to: 13,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      points: points,
      scores: scores,
      from: 16,
      to: 14,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'shankLean');
  }

  double? _computeKneeAngle(List<List<double>> points, List<double> scores) {
    final left = _joint(
      points: points,
      scores: scores,
      a: 11,
      b: 13,
      c: 15,
    );
    final right = _joint(
      points: points,
      scores: scores,
      a: 12,
      b: 14,
      c: 16,
    );
    return _pickByConfidence(left, right, sideKey: 'knee');
  }

  double? _computeHipAngle(List<List<double>> points, List<double> scores) {
    final left = _joint(
      points: points,
      scores: scores,
      a: 5,
      b: 11,
      c: 13,
    );
    final right = _joint(
      points: points,
      scores: scores,
      a: 6,
      b: 12,
      c: 14,
    );
    return _pickByConfidence(left, right, sideKey: 'hip');
  }

  double? _computeForearmVerticalDiff(
      List<List<double>> points, List<double> scores) {
    final left = _segmentToVertical(
      points: points,
      scores: scores,
      from: 7,
      to: 9,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      points: points,
      scores: scores,
      from: 8,
      to: 10,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'forearmVert');
  }

  double? _computeUpperArmRaise(
      List<List<double>> points, List<double> scores) {
    final left = _segmentToVertical(
      points: points,
      scores: scores,
      from: 5,
      to: 7,
      verticalUp: false,
    );
    final right = _segmentToVertical(
      points: points,
      scores: scores,
      from: 6,
      to: 8,
      verticalUp: false,
    );
    return _pickByConfidence(left, right, sideKey: 'upperArmRaise');
  }

  double? _computeUpperForearmAngle(
      List<List<double>> points, List<double> scores) {
    final left = _joint(
      points: points,
      scores: scores,
      a: 5,
      b: 7,
      c: 9,
    );
    final right = _joint(
      points: points,
      scores: scores,
      a: 6,
      b: 8,
      c: 10,
    );
    return _pickByConfidence(left, right, sideKey: 'upperForearm');
  }

  double? _computeUpperArmVerticalDiff(
      List<List<double>> points, List<double> scores) {
    final left = _segmentToVertical(
      points: points,
      scores: scores,
      from: 5,
      to: 7,
      verticalUp: true,
    );
    final right = _segmentToVertical(
      points: points,
      scores: scores,
      from: 6,
      to: 8,
      verticalUp: true,
    );
    return _pickByConfidence(left, right, sideKey: 'upperArmVert');
  }

  double? _computeTwoThighAngle(
      List<List<double>> points, List<double> scores) {
    final leftHip = _point(points, 11);
    final rightHip = _point(points, 12);
    final leftKnee = _point(points, 13);
    final rightKnee = _point(points, 14);
    if (leftHip == null ||
        rightHip == null ||
        leftKnee == null ||
        rightKnee == null) {
      return null;
    }
    final sh = (_score(scores, 11) + _score(scores, 12)) / 2.0;
    final sk = (_score(scores, 13) + _score(scores, 14)) / 2.0;
    if (sh < RealtimeCoachThresholdTuning.minVisibleScore ||
        sk < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final center = ((leftHip.$1 + rightHip.$1) / 2.0, (leftHip.$2 + rightHip.$2) / 2.0);
    return _angleByThreePoints(leftKnee, center, rightKnee);
  }

  double? _computeTwoUpperArmAngle(
      List<List<double>> points, List<double> scores) {
    final leftShoulder = _point(points, 5);
    final rightShoulder = _point(points, 6);
    final leftElbow = _point(points, 7);
    final rightElbow = _point(points, 8);
    if (leftShoulder == null ||
        rightShoulder == null ||
        leftElbow == null ||
        rightElbow == null) {
      return null;
    }
    final ss = (_score(scores, 5) + _score(scores, 6)) / 2.0;
    final se = (_score(scores, 7) + _score(scores, 8)) / 2.0;
    if (ss < RealtimeCoachThresholdTuning.minVisibleScore ||
        se < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }
    final center = (
      (leftShoulder.$1 + rightShoulder.$1) / 2.0,
      (leftShoulder.$2 + rightShoulder.$2) / 2.0
    );
    return _angleByThreePoints(leftElbow, center, rightElbow);
  }

  double? _angleByThreePoints(
    (double, double) a,
    (double, double) b,
    (double, double) c,
  ) {
    final v1x = a.$1 - b.$1;
    final v1y = a.$2 - b.$2;
    final v2x = c.$1 - b.$1;
    final v2y = c.$2 - b.$2;
    final n1 = math.sqrt(v1x * v1x + v1y * v1y);
    final n2 = math.sqrt(v2x * v2x + v2y * v2y);
    if (n1 < 1e-6 || n2 < 1e-6) {
      return null;
    }
    final cosv = ((v1x * v2x) + (v1y * v2y)) / (n1 * n2);
    return _safeAcosDegrees(cosv);
  }

  _MeasuredAngle? _segmentToVertical({
    required List<List<double>> points,
    required List<double> scores,
    required int from,
    required int to,
    required bool verticalUp,
  }) {
    final p1 = _point(points, from);
    final p2 = _point(points, to);
    if (p1 == null || p2 == null) {
      return null;
    }
    final s1 = _score(scores, from);
    final s2 = _score(scores, to);
    if (s1 < RealtimeCoachThresholdTuning.minVisibleScore ||
        s2 < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }

    final vx = p2.$1 - p1.$1;
    final vy = p2.$2 - p1.$2;
    final norm = math.sqrt(vx * vx + vy * vy);
    if (norm < 1e-6) {
      return null;
    }
    const refX = 0.0;
    final refY = verticalUp ? -1.0 : 1.0;
    final cosv = ((vx * refX) + (vy * refY)) / norm;
    final angle = _safeAcosDegrees(cosv.abs());
    return _MeasuredAngle(value: angle, confidence: (s1 + s2) / 2.0);
  }

  _MeasuredAngle? _centerSegmentToVertical({
    required List<List<double>> points,
    required List<double> scores,
    required int fromLeft,
    required int fromRight,
    required int toLeft,
    required int toRight,
    required bool verticalUp,
  }) {
    final pFromLeft = _point(points, fromLeft);
    final pFromRight = _point(points, fromRight);
    final pToLeft = _point(points, toLeft);
    final pToRight = _point(points, toRight);
    if (pFromLeft == null ||
        pFromRight == null ||
        pToLeft == null ||
        pToRight == null) {
      return null;
    }
    final sFromLeft = _score(scores, fromLeft);
    final sFromRight = _score(scores, fromRight);
    final sToLeft = _score(scores, toLeft);
    final sToRight = _score(scores, toRight);
    if (sFromLeft < RealtimeCoachThresholdTuning.minVisibleScore ||
        sFromRight < RealtimeCoachThresholdTuning.minVisibleScore ||
        sToLeft < RealtimeCoachThresholdTuning.minVisibleScore ||
        sToRight < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }

    final fromCenter = (
      (pFromLeft.$1 + pFromRight.$1) / 2.0,
      (pFromLeft.$2 + pFromRight.$2) / 2.0,
    );
    final toCenter = (
      (pToLeft.$1 + pToRight.$1) / 2.0,
      (pToLeft.$2 + pToRight.$2) / 2.0,
    );

    final vx = toCenter.$1 - fromCenter.$1;
    final vy = toCenter.$2 - fromCenter.$2;
    final norm = math.sqrt(vx * vx + vy * vy);
    if (norm < 1e-6) {
      return null;
    }
    const refX = 0.0;
    final refY = verticalUp ? -1.0 : 1.0;
    final cosv = ((vx * refX) + (vy * refY)) / norm;
    final angle = _safeAcosDegrees(cosv.abs());
    final confidence = (sFromLeft + sFromRight + sToLeft + sToRight) / 4.0;
    return _MeasuredAngle(value: angle, confidence: confidence);
  }

  _MeasuredAngle? _joint({
    required List<List<double>> points,
    required List<double> scores,
    required int a,
    required int b,
    required int c,
  }) {
    final pa = _point(points, a);
    final pb = _point(points, b);
    final pc = _point(points, c);
    if (pa == null || pb == null || pc == null) {
      return null;
    }
    final sa = _score(scores, a);
    final sb = _score(scores, b);
    final sc = _score(scores, c);
    if (sa < RealtimeCoachThresholdTuning.minVisibleScore ||
        sb < RealtimeCoachThresholdTuning.minVisibleScore ||
        sc < RealtimeCoachThresholdTuning.minVisibleScore) {
      return null;
    }

    final v1x = pa.$1 - pb.$1;
    final v1y = pa.$2 - pb.$2;
    final v2x = pc.$1 - pb.$1;
    final v2y = pc.$2 - pb.$2;
    final n1 = math.sqrt(v1x * v1x + v1y * v1y);
    final n2 = math.sqrt(v2x * v2x + v2y * v2y);
    if (n1 < 1e-6 || n2 < 1e-6) {
      return null;
    }
    final cosv = ((v1x * v2x) + (v1y * v2y)) / (n1 * n2);
    final angle = _safeAcosDegrees(cosv);
    return _MeasuredAngle(value: angle, confidence: (sa + sb + sc) / 3.0);
  }

  static const double _sideSwitchHysteresis = 0.15;

  double? _pickByConfidence(
    _MeasuredAngle? left,
    _MeasuredAngle? right, {
    String? sideKey,
  }) {
    if (left == null && right == null) {
      return null;
    }
    if (left == null) {
      if (sideKey != null) _angleSideLock[sideKey] = false;
      return right!.value;
    }
    if (right == null) {
      if (sideKey != null) _angleSideLock[sideKey] = true;
      return left.value;
    }
    bool chooseLeft;
    if (sideKey != null && _angleSideLock.containsKey(sideKey)) {
      final wasLeft = _angleSideLock[sideKey]!;
      if (_lockAngleSideUntilLost) {
        chooseLeft = wasLeft;
      } else {
        final current = wasLeft ? left : right;
        final other = wasLeft ? right : left;
        chooseLeft = other.confidence > current.confidence + _sideSwitchHysteresis
            ? !wasLeft
            : wasLeft;
      }
    } else {
      chooseLeft = left.confidence >= right.confidence;
    }
    if (sideKey != null) _angleSideLock[sideKey] = chooseLeft;
    return chooseLeft ? left.value : right.value;
  }

  (double, double)? _point(List<List<double>> points, int index) {
    if (index < 0 || index >= points.length) {
      return null;
    }
    final p = points[index];
    if (p.length < 2) {
      return null;
    }
    return (p[0], p[1]);
  }

  double _score(List<double> scores, int index) {
    if (index < 0 || index >= scores.length) {
      return 0.0;
    }
    return scores[index];
  }

  double _safeAcosDegrees(double value) {
    final clamped = value.clamp(-1.0, 1.0).toDouble();
    return math.acos(clamped) * 180.0 / math.pi;
  }
}

class _MeasuredAngle {
  final double value;
  final double confidence;

  const _MeasuredAngle({
    required this.value,
    required this.confidence,
  });
}

class _StageViolation {
  final RealtimeCoachAngleRule rule;
  final double currentValue;
  final bool isTooHigh;
  final double deviation;

  const _StageViolation({
    required this.rule,
    required this.currentValue,
    required this.isTooHigh,
    required this.deviation,
  });
}

class _StageTransitionResult {
  final bool repIncreased;
  final bool sideSelectionReset;
  final int? enteredStage;

  const _StageTransitionResult({
    this.repIncreased = false,
    this.sideSelectionReset = false,
    this.enteredStage,
  });
}
