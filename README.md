# radish_coach_app

radish-coach-app

## 实时教学辅助角容错

实时教学中的 `角1` 作为 key 角负责计数与阶段切换，`角2/角3/角4...` 作为辅助角只在 key 角进入对应阶段时参与纠错。

- key 角不额外使用“辅助角容错”。
- 所有辅助角默认在原区间基础上增加 `±5°` 容错，用于降低拍摄角度、识别抖动带来的误报。
- 辅助角容错支持按 `动作名|角度名|阶段` 单独覆写。

当前实现位置：

- 基础区间与主容差：`lib/features/realtime_coach/application/realtime_coach_engine.dart` 中的 `RealtimeCoachThresholdTuning.apply()`
- 辅助角额外容错：`lib/features/realtime_coach/application/realtime_coach_engine.dart` 中的 `defaultSupervisionToleranceDegrees` 与 `supervisionToleranceOverrides`

覆写格式：

```dart
static const Map<String, double> supervisionToleranceOverrides = <String, double>{
  '杠铃划船|躯干前倾角|1': 7.0,
  '坐姿划船|大臂与小臂夹角|2': 3.0,
};
```

说明：

- key 格式固定为 `动作名|角度名|阶段`
- 阶段 `1` 表示起点，`2` 表示终点
- 数值表示该辅助角额外增加的 `±X°` 容错
- 若未命中覆写，则回退到默认 `±5°`

## 实时教学特殊提醒

实时教学还支持一类“次数型特殊提醒”：

- 这类提醒不属于角度引擎即时纠错，而是页面层基于动作完成次数触发。
- 默认按提醒组控制提醒间隔，目前背部安全、膝盖对齐默认每 `4` 次提醒一次，小臂垂直默认每 `6` 次提醒一次。
- 当前实现继续复用统一 TTS 出口，会和节奏提示、角度提示拼合成一条语音，避免抢播。

当前首批规则：

- 负重屈髋/划船/硬拉相关动作：背部提醒，文案池为 `不要塌腰`、`不要弓背`、`背部挺直`
- 深蹲相关动作：背部提醒 + 膝盖提醒，膝盖文案为 `膝盖要沿着脚尖方向运动`
- 划船/推肩/卧推动作：小臂垂直提醒，文案统一为 `小臂保持垂直`
- 深蹲类动作命中次数提醒时，会把背部和膝盖提醒拼成一句

当前实现位置：

- 提醒配置与间隔：`lib/pages/video_collect_page.dart` 中的 `_defaultSpecialReminderInterval`、`_specialReminderIntervalOverrides`
- 动作白名单与文案池：`lib/pages/video_collect_page.dart` 中的 `_specialReminderActionsByGroup`、`_specialReminderMessagesByGroup`
- 统一拼合播报：`lib/pages/video_collect_page.dart` 中的 `_mergeCoachVoiceText()`
- 完整维护文档：`REALTIME_SPECIAL_REMINDERS.md`

覆写格式：

```dart
static const Map<String, int> _specialReminderIntervalOverrides = <String, int>{
  '深蹲|kneeAlignment': 3,
  '杠铃划船|forearmVertical': 5,
};
```

说明：

- key 使用 `动作名|提醒组` 格式
- value 表示“该动作在该提醒组下每完成 N 次动作提醒一次”
- 若未命中覆写，则回退到对应提醒组的默认间隔

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
