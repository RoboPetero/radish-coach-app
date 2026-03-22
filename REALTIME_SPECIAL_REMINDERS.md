# 实时教学次数型提醒

> 这份文档只定义“哪些动作命中哪些提醒组、提醒文案池是什么、默认间隔是什么”。  
> 训练内播报优先级、数字拼合规则、鼓励词规则、`60` 秒组间休息 `Coze realtime` 规则，统一看 `REALTIME_VOICE_BROADCAST_RULES.md`。

## 代码入口

- 提醒组默认间隔：`lib/pages/video_collect_page.dart` 中的 `_specialReminderDefaultIntervalByGroup`
- 单动作覆盖间隔：`lib/pages/video_collect_page.dart` 中的 `_specialReminderIntervalOverrides`
- 动作名单：`lib/pages/video_collect_page.dart` 中的 `_specialReminderActionsByGroup`
- 文案池：`lib/pages/video_collect_page.dart` 中的 `_specialReminderMessagesByGroup`

## 当前提醒组

### 1. 背部安全 `backSafety`

- 默认间隔：每 `4` 次
- 文案池：
  - `不要塌腰`
  - `不要弓背`
  - `背部挺直`
  - `上背别弯`
  - `背部收紧`
- 当前动作：
  - 杠铃划船
  - 站姿哑铃划船
  - 潘德雷划船
  - 哑铃划船
  - 俯卧哑铃划船
  - 哑铃划船（手托）
  - 地雷杆单手划船
  - 反手杠铃划船
  - 前蹲
  - 深蹲
  - 杠铃箭步蹲（2种蹲法）
  - 哑铃深蹲
  - 哑铃前蹲
  - 哑铃酒杯深蹲
  - 哑铃箭步蹲
  - 哑铃相扑蹲
  - 哑铃保加利亚蹲
  - 史密斯机深蹲
  - 早安
  - 地雷杆硬拉

### 2. 膝盖对齐 `kneeAlignment`

- 默认间隔：每 `4` 次
- 文案池：
  - `膝盖要沿着脚尖方向运动`
- 当前动作：
  - 前蹲
  - 深蹲
  - 杠铃箭步蹲（2种蹲法）
  - 哑铃深蹲
  - 哑铃前蹲
  - 哑铃酒杯深蹲
  - 哑铃箭步蹲
  - 哑铃相扑蹲
  - 哑铃保加利亚蹲
  - 史密斯机深蹲

### 3. 小臂垂直 `forearmVertical`

- 默认间隔：每 `6` 次
- 文案池：
- `小臂保持垂直`
- 当前动作：
  - 杠铃划船
  - 站姿哑铃划船
  - 潘德雷划船
  - 俯卧杠铃划船
  - 哑铃划船
  - 俯卧哑铃划船
  - 哑铃划船（手托）
  - 反手杠铃划船
  - 阿诺德推肩
  - 窄距哑铃卧推
  - 哑铃卧推（锤式）

## 间隔覆盖格式

```dart
static const Map<String, int> _specialReminderIntervalOverrides = <String, int>{
  '深蹲|kneeAlignment': 3,
  '杠铃划船|forearmVertical': 5,
};
```

规则：
- key 固定为 `动作名|提醒组`
- value 表示该动作在该提醒组里“每完成 N 次提醒一次”
- 没命中覆盖时，回退到提醒组默认间隔
- 小于 `1` 的值，运行时会兜底成 `1`

## 修改约束

### 新增提醒组

1. 在 `_specialReminderActionsByGroup` 增加组名和动作列表。
2. 在 `_specialReminderMessagesByGroup` 增加对应文案池。
3. 在 `_specialReminderDefaultIntervalByGroup` 配置默认提醒间隔。
4. 如果有特殊动作频率，再补 `_specialReminderIntervalOverrides`。
5. 同步更新本文件和 `REALTIME_VOICE_BROADCAST_RULES.md`。

### 新增动作

1. 先判断动作是否应该归入已有提醒组。
2. 只把动作名加到对应组，避免重复造新逻辑。
3. 如果该动作频率和默认值不同，再补覆盖配置。

### 修改文案

1. 优先改文案池，不要把零散文案写死在播放流程里。
2. 多条文案要保持语义一致，只做表达轮换，不改变纠错目标。
