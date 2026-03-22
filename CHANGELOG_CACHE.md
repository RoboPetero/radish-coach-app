# 缓存优化改动记录

> 最后更新: 2026-02-27

## 七十八、全宽时间轴 + 人体存在检测 + 多项交互优化

### 变更

#### `lib/pages/video_collect_page.dart`

- **全宽单条时间轴**：替换3列时间轴为全屏宽度单条，同一时间只显示当前阶段（发力/停顿/回落）。
- **边缘泛光效果**：屏幕四周内发光，颜色随阶段变化，透明度随进度增强。
- **阶段切换闪光**：合格时同色闪光2次，不合格时红色闪光2次。
- **阶段提醒文字**：ZCOOL QingKe HuangYou字体，弹出+淡入淡出动画，显示0.5秒。
- **人体存在检测**：核心关键点（双肩+髋部+手肘+膝盖）检测，进入5帧确认/离开30帧确认。
  - 首次识别："已识别，可以开始"；再次："欢迎回来"；离开："未识别到全身"。
  - 首次进入后等待角1大幅度动作（≥15°）再开始计时，防止准备阶段误判。
- **角度关键点缺失提示**：当角度依赖的手臂/腿部关键点不可见时，语音提示"请确保手臂/腿部在画面内"。
- **语音优先级**：身体状态提示优先级高于时间轴提示，播报后3秒内压制低优先级语音。
- **角1/角2侧面锁定**：`_pickByConfidence`增加15%滞后阈值，防止追踪中左右手切换。
- **实时教学→录制上传**：点击拍摄按钮自动切换模式并开始录制；"纯拍摄"→"录制上传"。
- **录制读秒**：显示在拍摄按钮中间，按钮不移动。
- **语音用词**：向心→发力，离心→回落，顶峰太快→停顿太短，移除停顿超时限制。
- **"放松"→"回落"**全局替换。
- **计数数字**：增加0.2秒淡入淡出过渡。

#### `lib/features/realtime_coach/application/realtime_coach_engine.dart`

- `_pickByConfidence`增加`sideKey`参数和`_angleSideLock`映射，8个双侧角度计算方法全部接入。

#### `pubspec.yaml`

- 新增`google_fonts: ^6.2.1`依赖。

### 版本

- `1.2.11+14`（未变更版本号）

### APK

- 导出 `release` APK → `build/app/outputs/flutter-apk/app-v1.2.11-20260227-release.apk`

---

## 七十七、实时教学UI对齐Pencil设计 + 帧率优化

### 目标

- 实时教学页面 UI、字体、布局与 Pencil 设计稿("实时教学页面 v2")完全对齐；
- 修复骨骼识别双重节流 Bug，提升识别帧率和骨骼覆盖渲染帧率，解决拍摄卡顿。

### 变更

#### `pubspec.yaml`

- 新增 `google_fonts: ^6.2.1` 依赖，用于 Inter 和 JetBrains Mono 字体。

#### `lib/pages/video_collect_page.dart`

- **帧率优化**：
  - `_analysisTargetFps`: 15 → 24（骨骼识别目标帧率）；
  - `_overlayRenderTargetFps`: 8 → 20（骨骼覆盖渲染帧率）；
  - 修复双重节流 Bug：`_lastAnalyzeMs` 从分析结束后设置改为分析开始时设置，实际帧率不再被分析耗时拖累。
- **字体对齐 Pencil**：
  - 中心计数器改用 JetBrains Mono（fontSize 180, letterSpacing -8），添加紫色辉光 + 黑色投影；
  - 胶囊按钮、Timing 标签、角度图例等改用 Inter；
  - 角度数值改用 JetBrains Mono。
- **UI 布局对齐 Pencil**：
  - 模式切换胶囊居中放置，添加 BackdropFilter 毛玻璃；
  - 新手/进阶切换添加 BackdropFilter，位置调整至 top:112；
  - Timing 时间条位置调整至 top:52，格子高度 8→10；
  - 底部按钮改为 Material Icons + 紫色圆角背景（#6F4DFC），布局 spaceAround；
  - 拍摄按钮改为紫色圆环 + 实心圆设计，录制时变为方形。
- 移除不再使用的 `widgets/image.dart` 导入。
- 新增 `dart:ui` 和 `google_fonts` 导入。

### 版本

- `1.2.11+14`（未变更版本号）

### APK

- 导出 `release` APK → `build/app/outputs/flutter-apk/app-v1.2.11-20260227-release.apk`

---

## 七十六、修复区间切换点击无响应 + APK命名带版本日期

### 目标

- 修复实时教学页“宽松/严格”切换按钮点击无响应或看起来无变化的问题；
- 导出 APK 时文件名直接包含版本号与日期，便于分发和回溯。

### 变更

#### `lib/pages/video_collect_page.dart`

- 交互可点击性修复：
  - 将顶部提示层与中间装饰图层改为 `IgnorePointer`，避免覆盖层拦截“宽松/严格”控件点击事件。
- 切换状态展示修复：
  - 保留用户当前选择（宽松/严格）作为控件状态，不再被异步结果直接覆盖；
  - “实际生效偏好”继续独立显示，若严格未命中会明确提示回退宽松。

#### `lib/features/realtime_coach/application/realtime_coach_priority_rulebook.dart`

- 动作名匹配增强：
  - 动作名归一化升级为去除空白与符号（保留中英文与数字）；
  - 新增模糊兜底匹配（包含关系 + 长度差最小优先），降低因命名差异导致的规则未命中。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.11+14`

## 七十五、修复实时区间偏好切换不生效 + 增强生效反馈

### 目标

- 修复“宽松/严格”切换后规则可能未实际更新的问题；
- 在屏幕端增加明确的“当前生效区间”反馈，避免切换无感。

### 变更

#### `lib/pages/video_collect_page.dart`

- 区间切换逻辑增强：
  - 规则重建时不再只依赖单一动作名，改为多候选动作名匹配（`widget.actionName`、当前实时配置动作名、初始配置动作名）；
  - 解决部分场景动作名来源不一致导致切换失败或回退无提示的问题。
- 切换容错与提示完善：
  - 严格规则未命中时，明确提示“已回退宽松区间”；
  - 切换异常时保留当前配置并提示失败信息；
  - 统一维护“用户选择偏好”和“实际生效偏好”状态，避免 UI 与引擎状态不一致。
- 屏幕端新增实时反馈文案：
  - 显示“当前生效：宽松/严格”；
  - 同步展示角1起点/终点区间（便于肉眼确认切换后阈值是否变化）。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.10+13`

## 七十四、向心/离心进度条平滑动画 + 加粗显示

### 目标

- 解决进度条“一格一格跳动”的视觉顿挫感；
- 提升远距离可读性，让训练中更容易观察进度推进。

### 变更

#### `lib/pages/video_collect_page.dart`

- 向心/离心进度条渲染升级为平滑动画：
  - 使用 `TweenAnimationBuilder<double>` 对进度值做缓动过渡；
  - 动画时长 `260ms`，曲线 `easeOutCubic`，视觉更连贯。
- 进度条高度加粗：
  - `LinearProgressIndicator.minHeight` 从 `5` 提升到 `10`。
- 结果着色逻辑保持原策略：
  - 进度未满使用中性色；
  - 进度条跑满后再展示阶段红/绿结果色。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.9+12`

## 七十三、实时区间双偏好（宽松/严格）与新严格规则集

### 目标

- 支持在实时教学内一键切换“宽松区间 / 严格区间”两套角度规则；
- 保留原大区间作为“更容易达标”的训练偏好；
- 接入新版“最高精度”规则作为更严格偏好。

### 变更

#### `assets/realtime_rules/`

- 保留原规则文件（宽松）：
  - `movement_angle_ranges.tsv`（对应“大区间”版本）；
- 新增严格规则文件：
  - `movement_angle_ranges_strict.tsv`（对应“最高精度”版本）。

#### `lib/features/realtime_coach/application/realtime_coach_priority_rulebook.dart`

- 规则加载升级为双数据源：
  - `lenient` -> `movement_angle_ranges.tsv`
  - `strict` -> `movement_angle_ranges_strict.tsv`
- 新增偏好枚举：
  - `RealtimeCoachRulePreference.lenient`
  - `RealtimeCoachRulePreference.strict`
- `rulesForAction()` 新增偏好参数（默认 `lenient`）。

#### `lib/pages/video_collect_page.dart`

- 新增“区间偏好”切换控件（实时教学模式）：
  - `宽松`（更容易合格）
  - `严格`（更高标准）
- 切换偏好后立即重建当前动作实时规则、计数引擎与角度映射；
- 若严格规则缺失，自动回退到宽松规则，避免实时功能失效。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.8+11`

## 七十二、向心/离心时间条升级为角度进度条

### 目标

- 将向心与离心阶段改为更直观的“进度条”表现；
- 以角1目标区间作为进度参考，先跑满进度条，再展示红/绿结果颜色。

### 变更

#### `lib/pages/video_collect_page.dart`

- 时间轴 UI 升级：
  - `向心收缩1秒`、`离心放松2-5秒` 增加线性进度条；
  - `顶峰收缩1秒` 保持状态块展示；
- 进度计算口径：
  - 向心进度：按角1从起点区间向终点区间推进比例计算；
  - 离心进度：按角1从终点区间向起点区间回程比例计算；
- 颜色表现：
  - 进度未满时使用中性色进度；
  - 进度条跑满后，按该阶段判定结果显示红/绿；
- 不改核心计数逻辑：
  - 角1计数规则、三段时间规则与语音策略保持原有实现。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.7+10`

## 七十一、顶峰即时合格恢复 + 仅异常语音提醒

### 目标

- 恢复顶峰阶段“停留超过1秒即变绿”的即时反馈；
- 减少语音冲突：仅播报过快/过慢，不再播报“合格”；
- 明确离心计时口径：按角1终点区间离开到角1起点区间进入的耗时判定。

### 变更

#### `lib/pages/video_collect_page.dart`

- 顶峰判定修复：
  - 在顶峰阶段持续处于终点区间时，`>=1秒` 立即标记绿色合格（不再等到离心开始时才判绿）；
  - 顶峰超时（`>5秒`）仍判红并提示“顶峰太慢”。
- 语音提示策略调整：
  - 移除“向心合格 / 顶峰合格 / 离心合格”播报；
  - 保留异常提醒：`太快 / 太慢`；
  - 顶部提示文案仍同步最近语音提醒。
- 离心计时口径收敛到角1区间：
  - 读取角1在起点/终点阶段的区间范围；
  - 离心计时从“离开角1终点区间”开始，到“进入角1起点区间”结束；
  - 判定规则保持 `2~5秒` 合格。

#### `lib/controllers/chat/tts.dart`

- TTS 语速提升 20%：
  - `voiceSpeed: 0.20 -> 0.24`，缩短提示朗读时长。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.6+9`

## 七十、离心计时起点修正 + 三段语音节奏提示

### 目标

- 修复第三阶段离心常判不合格的问题；
- 在不改主计数逻辑前提下，增加三段节奏语音反馈。

### 变更

#### `lib/pages/video_collect_page.dart`

- 离心阶段计时修正：
  - 新增“终点最后命中时间”记录（`_timingLastEndSeenAtMs`）；
  - 从顶峰切离到离心阶段时，离心计时起点改为“最后一次命中终点的时刻”；
  - 修复了阶段判定直接从终点跳到起点时，离心时长被错误算短导致持续不合格的问题。
- 三段语音提示新增（本地 TTS）：
  - 向心：`向心合格 / 向心太快 / 向心太慢`
  - 顶峰：`顶峰合格 / 顶峰太快 / 顶峰太慢`
  - 离心：`离心合格 / 离心太快 / 离心太慢`
  - 增加语音冷却，避免连续重复播报。
- 计数提示联动：
  - 语音结果同步写入顶部提示文案（`_liveCue`），便于无声场景查看。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.5+8`

## 六十九、离心阶段时间窗修正（2-5秒合格）

### 目标

- 修正第三阶段“离心放松”判定，避免误解为必须 2 秒整；
- 明确按时间窗判定：`2.0s ~ 5.0s` 均为合格。

### 变更

#### `lib/pages/video_collect_page.dart`

- 第三阶段离心时间规则更新：
  - 由“`>= 2秒` 合格”调整为“`2秒~5秒` 合格”；
  - 新增上限常量：`_eccentricMaxMs = 5000`；
  - 判定条件：`_eccentricMinMs <= eccentricCost <= _eccentricMaxMs`；
- 时间轴文案同步：
  - `离心放松2秒` -> `离心放松2-5秒`。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.4+7`

## 六十八、预览帧率与分析帧率解耦（实时页防卡顿）

### 目标

- 保证相机预览维持手机正常流畅度；
- 将“分析频率”和“界面刷新频率”解耦，避免实时分析拖慢实景预览；
- 不改变现有计数逻辑与时间轴规则。

### 变更

#### `lib/pages/video_collect_page.dart`

- 帧率策略调整（仅实时教学页）：
  - 输入分析上限降为 `12fps`（降低分析负载）；
  - 实际分析频率设为 `10fps`（`_analysisTargetFps = 10`）；
  - 新增叠层刷新节流 `8fps`（`_overlayRenderTargetFps = 8`）；
- 更新触发优化：
  - 仅在状态变化（计数、状态灯、时间轴）或到达叠层刷新周期时触发 `setState`；
  - 非关键帧不再强制刷新叠层，减少 UI 线程压力；
- 保持规则不变：
  - 角1计数逻辑不变；
  - 三段时间轴规则不变（向心1秒/顶峰1秒/离心2秒）。

## 六十七、实时教学时间轴规则 + 卡顿优化（不改计数逻辑）

### 目标

- 进一步降低实时教学画面“卡顿感”，让人物动态更接近拍摄预览；
- 在顶部增加按训练节奏的三段时间轴判定；
- 保留现有计数能力，不改动作计数主逻辑。

### 变更

#### `lib/pages/video_collect_page.dart`

- 实时性能优化（仅实时教学页）：
  - 分析目标帧率提升至 `18fps`（`_analysisTargetFps: 12 -> 18`）；
  - Android 分析宽度调整为 `480`（降低单帧计算负担，提升动态连续性）；
- 新增三段时间轴规则（顶部展示）：
  - 第一段：`向心收缩1秒`（起点 -> 终点，要求 `<= 1s`）；
  - 第二段：`顶峰收缩1秒`（终点停留，要求 `>= 1s`）；
  - 第三段：`离心放松2秒`（终点 -> 起点，要求 `>= 2s`）；
  - 每段状态颜色：
    - 未执行：灰色；
    - 合格：绿色；
    - 不合格：红色；
- 时间轴与计数状态灯并存：
  - 保留原“未就位 / 到起点 / 到终点+1”状态灯；
  - 时间轴仅做节奏监控，不改变原有计数触发逻辑。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.2+5`

### 构建验证

- `flutter build apk --release`
  - 构建成功，可用于真机节奏规则测试。

## 六十六、实时教学信息精简 + 顶部计数区重排 + 流畅度修复

### 目标

- 修复拍摄页实时教学“人物在画面中一顿一顿”的体感问题；
- 删除非必要调试信息，避免训练时视觉干扰；
- 将角1/角2监测、计数与“计数状态灯”集中放置到顶部区域，释放下方视野观察人物与骨骼点。

### 变更

#### `lib/pages/video_collect_page.dart`

- 提升实时分析目标帧率：
  - `_analysisTargetFps: 9 -> 12`（对应 `_analysisFrameIntervalMs` 同步变更）；
- 精简顶部模式面板：
  - 移除 `识别帧 / 命中 / 识别上限 / 最近命中 / 画面预览` 等调试信息；
  - 保留必要模式信息与“仅实时识别模式”设备提示；
- 调整计数展示布局：
  - 移除中部悬浮大计数层，避免遮挡人体和骨骼；
  - 将计数组件迁移到顶部模式面板中展示；
  - 保留“计数状态灯（未就位 / 到起点 / 到终点+1）”；
- 角度监测信息上移并压缩：
  - 在顶部同区域保留 `1号角 / 2号角` 的实时角度值；
  - 缩小角度卡片尺寸，降低遮挡并减少重绘开销；
- 视觉开销优化：
  - 减少过重阴影与大面积高频重绘样式，提升实时画面流畅体感。

### 版本

#### `pubspec.yaml`

- 版本号更新为：`1.2.1+4`

### 构建验证

- `flutter build apk --release`
  - 构建成功，可用于真机验证新布局与流畅度。

## 六十五、拍摄页实时教学开关 + 大字计数（前端实时）

### 目标

- 在进入摄像头后的拍摄页提供可直接切换的模式开关，降低模式理解成本；
- 实现“实时教学模式 / 纯拍摄模式”一键切换，并给出明显可见提醒；
- 在拍摄界面显示远距离可见的大号实时计数数字；
- 维持“上传/相册视频走旧后端分析”的既有流程，避免回归风险。

### 依赖变更

#### `pubspec.yaml`

- 新增依赖：
  - `google_mlkit_pose_detection: ^0.14.1`
- 用于在拍摄页做实时姿态关键点检测，并驱动本地计数引擎。

### 页面改造

#### `lib/pages/video_collect_page.dart`

- 新增模式枚举 `VideoCollectTrainingMode`：
  - `realtimeTeaching`
  - `pureRecording`
- 新增页面入参：
  - `realtimeCoachConfig`
  - `actionName`
- 顶部新增滑动分段开关（`CupertinoSlidingSegmentedControl`）：
  - 文案：`实时教学` / `纯拍摄`
  - 切换后展示顶部高对比提示条（绿色/紫色），强化模式感知。
- 模式条增强为常驻显著状态面板：
  - 明确展示当前模式（实时教学 / 纯拍摄）；
  - 明确展示联动策略（前端实时计算 / 上传后旧后端分析）；
  - 增加底部操作说明（左下相册上传、右下切换前后镜头），避免按钮语义混淆。
- 实时教学模式下新增拍摄页大字计数层：
  - 中央显示大号 `rep` 数字（远距离可见）；
  - 显示 `实时计数` 标签；
  - 有纠错建议时在计数下方显示提示文案。
- 接入 `CameraAwesomeBuilder.custom` 的 `onImageForAnalysis`：
  - 通过 ML Kit 实时识别姿态；
  - 映射关键点到 `RealtimeCoachEngine`；
  - 按帧更新计数与提示。
- 规则解析修复：
  - 修复 `RealtimeCoachPriorityRuleBook` 的 TSV 列映射错误（角度名称应读取第 4 列“文字描述”，不是第 5 列数值）；
  - 修复后可正确识别 `大臂与小臂夹角 / 躯干前倾角 / 大臂抬起角` 等角度名称与对应角度计算逻辑。
- 实时教学模式新增可视化叠层：
  - 显示人体骨骼关键点与骨架线；
  - 用红色标注优先级 1（计数角）；
  - 用蓝色标注优先级 2（监督角）；
  - 顶部同步显示 `1号角/2号角` 图例名称。
- 新增角度实时数值展示：
  - 在顶部图例实时显示 `1号角/2号角` 当前角度值（单位：度）；
  - 未检测到关键点时显示 `--` 并给出“未检测到人体骨骼”状态提示。
- 实时教学阶段接入自动语音会话（语音模式，无视频通话）：
  - 自动监听用户语音（无按钮轮次操作）；
  - 静音判停后自动触发 ASR 识别；
  - 自动调用 Coze `/v3/chat` 流式文本对话；
  - 自动触发 TTS 播报并在播报完成后恢复监听（循环）；
  - 模式面板新增实时语音状态提示（初始化/监听/识别/思考/播报）。
- 姿态识别稳定性优先修复（第一优先级）：
  - 将摄像头分析分辨率从 `300` 提升到 `720`，提高人体关键点检测成功率；
  - 下调可见性阈值（引擎阈值 `0.30 -> 0.18`，骨架绘制阈值更低），降低漏检；
  - 增加 Android 画布坐标变换（`getCanvasTransformation + applyTransformation`），修复部分机型前后镜头下骨架点位偏移/不显示；
  - 增加识别链路实时指标：识别帧数、命中次数、最近命中时间，便于现场快速判断是否在稳定识别；
  - 对“录制与分析并发能力弱”的机型增加提示文案。
- 根因定位与机型兜底修复（新增）：
  - 问题根因：部分 Android 机型不支持“视频录制 + 图像分析”并发，用 `SaveConfig.video + onImageForAnalysis` 时分析帧会被系统直接忽略（导致 `识别帧=0`，骨骼点无法显示）；
  - 兜底策略：实时教学且机型不支持并发时，自动切换到 `previewOnly` 识别模式（仅实时识别，不录制视频），优先保证骨骼点和角度实时统计；
  - UI 同步提示：明确显示“该机型已切换为仅实时识别模式”，避免用户误以为功能失效。
- 分步落地（先骨骼识别，后角度计算）：
  - 实时教学模式统一切换为 `previewOnly + onImageForAnalysis`（打开摄像头即开始识别骨骼）；
  - 移除“必须先点录制才开始识别”的隐式依赖，识别链路与录制链路解耦；
  - 增加 Camera 子树强制重建键（模式切换时重建相机实例），避免插件在同实例下不重新初始化导致识别回调不触发；
  - 中央按钮在实时教学下改为提示型交互（无需手动开始录制即可识别）。
- 语音功能阶段策略调整：
  - 按“姿态识别优先”要求，实时语音会话默认关闭，避免占用资源影响姿态链路稳定性；
  - Coze 实时语音会话保留代码框架，待姿态链路稳定后再继续完善并开启。
- 返回拍摄结果时新增字段：
  - `trainingMode`
  - `forceFrontendRealtime`
  - `realtimeRepCount`

### 首页联动

#### `lib/pages/home_page.dart`

- 动作选择后进入拍摄页时，透传 `realtimeCoachConfig` 到 `VideoCollectPage`；
- `recordVideo(...)` 增加可选参数 `realtimeCoachConfig`；
- 新增 getter：`realtimeCoachConfig => _realtimeCoachConfig`；
- 根据拍摄页返回的 `trainingMode` 选择分析管线：
  - `实时教学` → `AnalysisPipelineMode.localRealtimeOnly`
  - `纯拍摄` → `AnalysisPipelineMode.legacyServer`
- 增加 `forceFrontendRealtime` 强联动字段：
  - 实时教学模式强制前端计算；
  - 纯拍摄模式不启用前端实时计算。
- 相册/上传视频渠道保持旧逻辑：
  - 强制走 `AnalysisPipelineMode.legacyServer`（不受拍摄页开关影响）。

### 构建与验证

- `flutter analyze lib/pages/video_collect_page.dart`
  - 结论：No issues found。
- `flutter build apk --release`
  - 产物：`build/app/outputs/flutter-apk/app-release.apk`
  - 结论：构建成功，可用于真机测试。

## 一、新增文件

### `lib/services/cache_service.dart` — 全局内存缓存服务

- 基于 GetxService 的单例缓存，应用全生命周期有效
- 支持 TTL（过期时间）机制，过期自动清除
- 支持按 key / key 前缀批量失效
- 提供 `getOrFetch()` 便捷方法：缓存存在则直接返回，否则调用 fetcher 获取并缓存

**预设 TTL 常量：**

| 常量 | 时长 | 用于 |
|------|------|------|
| `userTTL` | 5 分钟 | 用户信息、VIP 到期时间 |
| `skuTTL` | 30 分钟 | 商品/SKU 列表 |
| `noticeTTL` | 24 小时 | 隐私政策、用户协议、VIP 权益公告、客服信息 |
| `movementTTL` | 24 小时 | 动作分类列表、动作详情、动作树 |
| `configTTL` | 12 小时 | TTS/ASR 配置（预留） |
| `orderTTL` | 2 分钟 | 订单列表 |

**缓存失效时机：**
- 退出登录 → `clearAll()`
- 注销账户 → `clearAll()`
- 支付成功 → `invalidateUser()` + 强制刷新
- 修改资料 → `invalidateUser()` + 强制刷新

---

## 二、修改的文件

### `main.dart`

- 新增 import: `cache_service.dart`, `my_controller.dart`
- 在 `main()` 中注册：
  - `Get.put(CacheService(), permanent: true)` — 全局缓存
  - `Get.put(MyController(), permanent: true)` — 用户 Controller 全局持久化，不再随页面销毁重建

---

### `lib/controllers/my_controller.dart`

- 新增 import: `cache_service.dart`
- `fetchUser()` 增加 `forceRefresh` 参数：
  - 默认先查缓存（key: `user_info`, `user_expiredTime`, `user_expiredDay`）
  - 缓存命中直接返回，不发网络请求
  - `forceRefresh=true` 时跳过缓存
- 新增 `refreshUser()` 方法：清除用户缓存 + 强制刷新（供支付成功、修改资料后调用）
- `clearUserData()` 增加缓存清除

---

### `lib/controllers/membership_controller.dart`

- 新增 import: `cache_service.dart`
- `onInit()` 中公告数据加载抽为 `_loadNotices()`：
  - 缓存 key: `membership_notices`，TTL 24 小时
  - 包含 4 组 VIP 权益标题+内容
- `getUser()` 不再重复调用 `RadishApi.getUser()`，改为复用 `MyController` 的缓存数据
- `getSku()` 增加缓存（key: `sku_spuList`, `sku_categoryId`），TTL 30 分钟
- 支付成功回调改为调用 `_myController.refreshUser()`

---

### `lib/controllers/settings_controller.dart`

- 新增 import: `cache_service.dart`
- `onInit()` 中隐私政策/用户协议加载改为缓存优先：
  - 缓存 key: `notice_privacy`, `notice_agreement`，TTL 24 小时
- `updateUser()` 中调用 `refreshUser()` 替代 `fetchUser()`
- `logoutUser()` 中增加 `CacheService.clearAll()`

---

### `lib/controllers/order_controller.dart`

- 新增 import: `cache_service.dart`
- `fetchOrders(-1)` 优先从 CacheService 读取缓存（key: `order_unpaid`, `order_paid`），TTL 2 分钟
- 首次网络请求成功后写入缓存
- 加载更多（`loadMore`）不受缓存影响，直接请求

---

### `lib/api/radish_api.dart` — 动作相关 API 缓存

- 新增 import: `cache_service.dart`, `get`
- 新增 `_cache` 静态 getter
- `defaultChatReq()` — 缓存 key: `movement_default`，TTL 24 小时
- `movementReq(level, parentId)` — 缓存 key: `movement_list_{level}_{parentId}`，TTL 24 小时
- `getMovementReqById(name)` — 缓存 key: `movement_detail_{name}`，TTL 24 小时
- `getMovementTreeByName(fullPath)` — 缓存 key: `movement_tree_{fullPath}`，TTL 24 小时
  - 内部调用的 `movementReq()` 也自动走缓存，避免多级嵌套重复请求

---

### `lib/pages/my_page.dart`

- Controller 注册从 `Get.put(MyController())` 改为 `Get.find<MyController>()`（复用全局实例）
- 退出登录时增加 `CacheService.clearAll()`
- 联系客服弹窗 `_showCustomerServiceDialog()`:
  - 通过 `CacheService.getOrFetch()` 缓存客服信息（key: `notice_customer_service`），TTL 24 小时
  - 增加 loading 转圈（请求期间显示 `CircularProgressIndicator`）

---

### `lib/pages/home_page.dart`

- Controller 注册从 `Get.put(MyController())` 改为 `Get.find<MyController>()`
- 2 处 `Image.network` → `CachedNetworkImage`，增加 placeholder 和 errorWidget

---

### `lib/pages/order_page.dart`

- 1 处 `Image.network` → `CachedNetworkImage`，增加 errorWidget

---

### `lib/pages/member_ship_page.dart`

- 无代码改动（MembershipController 的缓存逻辑在 controller 中实现）

---

### `lib/pages/setting_page.dart`

- 无代码改动（SettingsController 的缓存逻辑在 controller 中实现）

---

### `lib/pages/selector/movement_selector.dart`

- `CachedNetworkImage` 增加 `placeholder`（加载转圈）和 `errorWidget`（兜底默认图标）

---

### `lib/pages/chat/bubble.dart`

- 2 处 `CachedNetworkImage` 增加 `placeholder` 和 `errorWidget`

---

### `lib/pages/chat/bubble2.dart`

- 新增 import: `cached_network_image`
- 2 处 `Image.network` → `CachedNetworkImage`，增加 `placeholder` 和 `errorWidget`

---

### `lib/pages/chat/chat_history_page.dart`

- 聊天历史恢复（点击记录 → 加载动作树 → 返回）增加 loading 弹窗：
  - 请求期间显示全屏 `CircularProgressIndicator`
  - 完成/失败后自动关闭

---

## 三、Image.network 替换总览

以下位置的 `Image.network` 已全部替换为 `CachedNetworkImage`（磁盘+内存双层缓存）：

| 文件 | 位置 | 内容 |
|------|------|------|
| `home_page.dart` | 分析结果主图 | 94x94 |
| `home_page.dart` | 分析结果子图 | 64x64 |
| `bubble.dart` | 聊天气泡分析图 | 64x64 |
| `bubble2.dart` | 聊天历史分析主图 | 94x94 |
| `bubble2.dart` | 聊天历史分析子图 | 64x64 |
| `order_page.dart` | 订单商品图 | 自适应 |
| `movement_selector.dart` | 动作分类图标 | 自适应 |

---

## 四、Loading 指示器总览

| 页面/场景 | 类型 | 说明 |
|-----------|------|------|
| 聊天历史恢复 | 全屏转圈弹窗 | 点击历史记录 → 加载动作树期间 |
| 联系客服 | 全屏转圈弹窗 | 点击联系客服 → 获取内容期间 |
| 所有 CachedNetworkImage | 行内转圈 | 图片加载期间显示细线 CircularProgressIndicator |
| 动作选择器 | 已有 | 列表加载期间已有 CircularProgressIndicator |
| 会员页 | 已有 | isLoading 时已有 CircularProgressIndicator |
| 我的页面 | 已有 | isLoading 时已有 CircularProgressIndicator |
| 订单页 | 已有 | isLoading 时已有 CircularProgressIndicator |

---

## 五、缓存 Key 速查表

| Key 模式 | 数据 | TTL |
|----------|------|-----|
| `user_info` | 用户信息 UserResp | 5 分钟 |
| `user_expiredTime` | VIP 到期时间 | 5 分钟 |
| `user_expiredDay` | VIP 剩余天数 | 5 分钟 |
| `sku_spuList` | 商品 SKU 列表 | 30 分钟 |
| `sku_categoryId` | 商品分类 ID | 30 分钟 |
| `membership_notices` | VIP 权益公告 (4 组) | 24 小时 |
| `notice_privacy` | 隐私政策 | 24 小时 |
| `notice_agreement` | 用户协议 | 24 小时 |
| `notice_customer_service` | 客服信息 | 24 小时 |
| `order_unpaid` | 未支付订单列表 | 2 分钟 |
| `order_paid` | 已支付订单列表 | 2 分钟 |
| `movement_default` | 默认聊天动作 | 24 小时 |
| `movement_list_{level}_{parentId}` | 动作分类列表 | 24 小时 |
| `movement_detail_{name}` | 动作详情 | 24 小时 |
| `movement_tree_{fullPath}` | 动作分类树 | 24 小时 |

---

## 六、其他修复（同一轮改动）

### `submit_pay_order_resp.dart`
- `fromJson` 中 `jsonRes['data']` 增加 null 判断，修复支付失败时 `type 'Null' is not a subtype of type 'Map<String, dynamic>'` 错误

### `pay_order.dart`
- 同上，`json['data']` 增加 null 判断

### `FlutterPosetrackerPlugin.java`（flutter_posetracker 插件）
- `onAttachedToActivity` 中 `catch(Exception)` 改为 `catch(Throwable)`
- 不再 `throw new RuntimeException`，仅记录 warning 日志
- 修复 `libmmdeploy_java.so` 加载失败导致所有后续插件注册中断的问题
  - 受影响插件: shared_preferences, fluwx, tobias, tts_plugin, audioplayers 等

---

## 七、补充需求：动作选择后自动播放教学视频

### `lib/pages/home_page.dart`

- 在 `toMovementSelector()` 的 `onSelectedHandle` 中，用户选中动作后新增流程：
  1. 使用动作名调用 `RadishApi.getMovementReqById(...)`（通过 `HomePageController.getMovementReqById()`）
  2. 请求期间显示全屏 loading（`CircularProgressIndicator`）
  3. 若返回 `videoUrlStr` 非空，则自动进入 `VideoPlayerPage` 播放教学视频
  4. 视频页返回后，再进入“拍正面/侧面/背面”的 `MovementGuidePage`
- 移除原先在 `MovementGuidePage` 返回后才调用 `getMovementReqById` 的时机，改为“进入拍摄引导页之前”调用，满足业务要求。

---

## 八、支付下单稳定性与错误可观测性增强

### `lib/controllers/membership_controller.dart`

- `pay()` 增加前置校验：
  - `spuList` 为空或索引越界时，直接提示“会员套餐信息加载失败”
  - `_categoryId <= 0` 时会先补拉一次 `getSku()`
- 创建订单后，优先使用 `orderCreate` 返回的 `id/payOrderId`，避免 `getOrderDetail` 短时未同步导致 `payOrderId=0`。
- `getOrderDetail` 改为“可选补充”：
  - 成功则补全 `tradeNo/payPrice/productName`
  - 失败则回退到 `orderCreate` 数据继续支付流程，不阻断下单
- 创建订单失败时展示后端 `msg`，不再只显示固定文案

### `lib/pay/PaymentService.dart`

- `submitPayOrder` 失败时，弹窗优先显示后端返回的 `msg`；
- 若后端没有 `msg`，再回退为“创建订单失败”。

---

## 九、页面切换黑底视觉优化

### `lib/pages/home_page.dart`

- 打开“选择动作”页面的转场动画从 `Transition.fadeIn` 调整为 `Transition.cupertino`；
- 避免淡入过渡与透明背景叠加时出现黑色底闪屏。

### `lib/pages/selector/movement_selector.dart`

- `backgroundColor` 从 `Colors.transparent` 改为不透明 `Color(0xFFDFF1FF)`；
- 保证路由切换首帧即有稳定背景色，减少页面切换瞬间黑边/黑底暴露。

---

## 十、首页“选择动作”引导按钮动画优化

### `lib/pages/home_page.dart`

- 为首页左上角引导按钮（`AssetConfig.guideTip`）新增三阶段入场动画：
  1. **弹出放大**：0% → 120%，opacity 0 → 100%，`300ms`，`easeOut`
  2. **保持强调**：120% 保持 `500ms`
  3. **缩小归位**：120% → 95% → 100%，总 `400ms`，`easeInOut`
- 按钮最终尺寸调整为 `188 x 56`，圆角 `16`，并下移到不遮挡顶部“当前部位/动作”文案的位置。
- 新增按压反馈：点击时缩放到 `0.95x`。
- 动画改为“每次进入首页可见态时播放一次”，不再依赖“只播一次”的本地标记逻辑。
- 页面慢加载保护：若首页加载超过 `2s`，直接展示最终态按钮，跳过动画。
- 动画中断策略：动画播放中点击任意区域，会立即结束动画并归位到最终态，避免干扰用户操作。

---

## 十一、会员页文案回归与支付提示优化

### `lib/controllers/membership_controller.dart`

- 修复“会员权益卡片文案为空”问题：
  - 将权益标题/内容字段改为 `RxString`，保证异步加载后 UI 自动刷新；
  - `onInit()` 中改为 `await getUser(); await _loadNotices();`，避免加载时序不稳定；
  - `getNoticeAll` 返回长度兼容处理：
    - 列表长度 `>=6` 时沿用历史索引 `[2..5]`
    - 列表长度 `<6` 时回退使用前 4 条
  - 彻底避免因为接口返回条数差异导致的空白文案问题。

### `lib/pay/PaymentService.dart`

- 支付宝下单失败文案优化：
  - 当后端返回 `CUSTOM_ERROR` / 证书文件异常时，明确提示“支付宝通道暂不可用，请先选择微信支付”；
  - 其余情况仍显示后端原始 `msg`，便于排查。

---

## 十二、语音输入交互与视觉重构

### `lib/pages/chat/bottom_input_field.dart`

- 语音输入交互从“点按后底部弹层 + 完成/取消按钮”改为：
  - **点击麦克风进入语音输入后立即开始识别**
  - **点击弹层中的紫色话筒按钮，或下滑关闭弹层后自动结束并识别**
- 语音弹层视觉重构：
  - 深色渐变玻璃感面板 + 圆角顶部
  - 中央麦克风高亮圆形视觉焦点
  - 新增动态“声音波浪线”动画（实时律动条）
  - 新增“按压时麦克风外圈脉冲光晕”呼吸动画（双环扩散）
  - 增加提示文案：“进入后已开始识别，点话筒或下滑可结束”
- 取消原有“完成/取消”双按钮，减少操作步骤，提升连续输入体验。

### `lib/pages/chat/one_sentence_asr_controller.dart`

- 增加音频流安全关闭方法 `_closeStreamSafely()`；
- 修复重复开启/结束录音时可能触发的流重复关闭异常；
- 提升按住说话高频场景下的稳定性。

---

## 十三、微信支付兼容性增强（前端兜底）

### `lib/pay/PaymentService.dart`

- 微信支付下单新增多渠道兜底重试：
  - 依次尝试 `wx_app`、`wechat_app`、`wxpay_app`；
  - 兼容后端不同渠道编码配置，降低“微信不可用”概率。
- 微信支付参数解析增强：
  - 兼容 `appid/appId`、`partnerId/partnerid`、`prepayId/prepayid`、`packageValue/package`、`timestamp/timeStamp` 等字段差异。
- 调起微信前增加按 `appId` 重新注册微信 API 的兜底逻辑，避免注册参数与下单参数不一致导致无法拉起。
- 微信/支付宝证书类错误提示按通道分别输出，避免文案方向反转。

---

## 十四、首页引导按钮与语音体验回调优化

### `lib/pages/home_page.dart`

- 左上角“选择动作”引导按钮回调为早期稳定布局：
  - 位置 `left: 16, top: 96`；
  - 尺寸恢复为 `220 x 64`；
  - 图片 `fit` 改为 `BoxFit.contain`，避免显示不完整。

### `lib/pages/chat/bottom_input_field.dart`

- 语音结果展示时序优化：
  - 停止录音后先进入“识别中”，显示识别文本，再自动收起弹层；
  - 恢复并增强识别中/识别后文案可见性。
- 声浪线增强：
  - 使用实时音量驱动并放大振幅，提升高低音变化感；
  - 降低平滑抑制，响应更灵敏。

---

## 十五、聊天时间分组与长按复制能力

### `lib/pages/home_page.dart`

- 聊天时间显示改为微信式“汇总时间条”：
  - 首条消息显示；
  - 与上一条间隔 `>= 5` 分钟显示；
  - 跨天显示。
- 时间文案格式增强：
  - `今天 HH:mm`
  - `昨天 HH:mm`
  - `星期X HH:mm`
  - `上周X HH:mm`（周边界按“周一 00:00:00 ~ 周日 23:59:59”）
  - 更早日期回退为年月日格式。

### `lib/pages/chat/bubble.dart`

- 新增长按文本“复制”菜单项，支持一键复制消息内容。
- 时间从“每条消息底部”迁移为“消息上方时间条”，降低信息噪音。

---

## 十六、聊天气泡玻璃效果与可见性修复

### `lib/pages/chat/bubble.dart`

- 气泡新增毛玻璃与动态高光层（滚动/触摸时有轻微流动感）。
- 恢复气泡主色为业务原色：
  - 发送：`#4C66FD -> #724AFB`
  - 接收：`#FFFFFF`
- 修复文本可见性问题：
  - 仅在“确无文本”时才隐藏气泡；
  - 调整遮罩层级与覆盖方式，确保文本层始终在最上层；
  - 降低常态暗化与过强模糊，避免发灰与“被遮挡”观感。

---

## 十七、大改动分层方案（长期运营与整体优化）

### `ARCHITECTURE_LAYERING_PLAN.md`（新增）

- 新增完整分层改造蓝图文档，覆盖以下内容：
  - 架构目标/非目标；
  - 当前高风险耦合点；
  - 目标分层（presentation / application / domain / data / core）；
  - 目录演进建议（增量迁移，不一次性重写）；
  - 子系统拆分策略（聊天主链路、支付、语音、历史记录）；
  - 6 周分阶段迁移计划（含每阶段验收标准）；
  - 长期运营策略（可观测性、质量门禁、发布回滚）；
  - 代码治理准则与迁移期必要备注。

### 分层改造实施约定（本轮决议）

- 采用“先立规则再迁移”的方式，避免边改边继续叠加耦合。
- 每个阶段必须满足：
  - 可编译；
  - 核心链路可回归；
  - 可回滚；
  - 修改日志同步更新。
- 优先级顺序：
  1. `P0` 聊天主链路拆分（从 `HomePageController` 抽离用例与仓储边界）
  2. `P0` 支付链路治理（通道策略、回调隔离、可追踪日志）
  3. `P1` 语音链路解耦与稳定性治理
  4. `P1` 历史记录与时间策略统一

### 备注

- 本节为“今天大更新”之前的架构基线记录，后续所有大改动以该文档为准推进，并持续在本日志追加阶段执行结果与风险余量。

---

## 十八、分层改造阶段 1（`core/result + core/logging + traceId`）首批落地

### 新增基础能力（Core）

- 新增 `lib/core/error/app_error.dart`：
  - 定义统一错误模型 `AppError` 与错误类型 `AppErrorType`（`validation/network/business/...`）；
  - 支持保留 `code`、`cause`、`stackTrace`、`context`，便于后续跨层传递与问题定位。
- 新增 `lib/core/result/app_result.dart`：
  - 定义统一结果模型 `AppResult<T>`；
  - 区分 `AppSuccess<T>` / `AppFailure<T>`，用于替代“异常 + null + magic code”混用方式。
- 新增 `lib/core/logging/trace_id.dart`：
  - 提供轻量 `TraceId.newId()`，用于链路级请求追踪。
- 新增 `lib/core/logging/app_logger.dart`：
  - 提供结构化日志入口（`info/warn/error`）；
  - 默认输出 `level/feature/action/traceId/data` 结构，便于后续统一接日志平台。

### 首批接入链路

#### `lib/pay/PaymentService.dart`

- 支付主链路接入 `traceId`：
  - 在 `initiatePayment` 入口生成并保存 `currentTraceId`；
  - 微信回调、下单、拉起 SDK、成功/失败标记均打点并带 `traceId`。
- 微信下单兜底重试流程接入统一结果模型：
  - 新增 `_submitPayOrderSafe(...) -> AppResult<SubmitPayOrderResp>`；
  - `_submitWechatPayOrderWithFallback(...)` 基于 `AppResult` 进行多通道失败聚合，保留明确错误文案。
- 支付宝下单流程接入统一结果模型：
  - 使用 `_submitPayOrderSafe(...)` 统一处理后端失败与异常；
  - 保持原业务提示逻辑不变（证书异常提示、后端原文提示）。

#### `lib/pages/home_page.dart`

- 聊天/分析主链路首批接入 `traceId` 与结构化日志：
  - `toAnalysisMovement()` 入口生成 `analysisTraceId`；
  - 分析失败、异常场景写入结构化日志；
  - 将 `analysisTraceId` 透传到 `chatReq(...)`，形成“分析 -> 聊天”同链路追踪。
- `chatReq(...)` 增加可选 `traceId` 参数（兼容老调用）：
  - 在发起请求、建立流、流结束、错误事件、异常等关键节点统一打点。

### 阶段结果

- 本阶段实现了“可运行、可回滚”的基础设施首批落地：
  - 未改动现有接口协议；
  - 未改变既有核心交互路径；
  - 重点补齐统一结果模型与链路追踪能力，为下一阶段抽离 use case/repository 做准备。

---

## 十九、分层改造阶段 2（聊天主链路首批 `use case + repository` 抽离）

### 目标

- 在不改动现有 UI 解析逻辑与交互结果的前提下，将聊天流式请求从 `HomePageController` 中抽离；
- 建立 `presentation -> application -> domain -> data` 的最小闭环，作为后续继续迁移的模板。

### 新增文件

#### `lib/features/chat/domain/repositories/chat_stream_repository.dart`

- 定义聊天流仓储接口 `ChatStreamRepository`：
  - `createChatCompletionStream(...) -> Future<AppResult<Stream<String>>>`
  - 统一输入：`ChatReq`、`apiKey`、`traceId`
  - 统一输出：`AppResult`（成功/失败）

#### `lib/features/chat/data/repositories/chat_stream_repository_impl.dart`

- 提供仓储实现 `ChatStreamRepositoryImpl`：
  - 使用 `MyHttpUtil().post(...)` 调用 `chat/completions` 流式接口；
  - 成功时将 `ResponseBody.stream` 统一解码为 `Stream<String>`；
  - 失败时返回 `AppFailure(AppError...)`，并附带 `traceId` 与上下文。

#### `lib/features/chat/application/usecases/start_chat_stream_use_case.dart`

- 新增用例 `StartChatStreamUseCase`：
  - 承接控制器调用，转发到 domain repository；
  - 统一打点 `use_case_start_stream`，形成应用层入口。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增：
  - `_startChatStreamUseCase = StartChatStreamUseCase(ChatStreamRepositoryImpl())`
- `chatReq(...)` 改造：
  - 删除直接 `MyHttpUtil + ResponseType.stream` 请求逻辑；
  - 改为调用 `_startChatStreamUseCase(...)` 获取 `AppResult<Stream<String>>`；
  - 在失败分支统一走 `_handleChatError` + toast；
  - 成功分支保持原有流监听与 UI 拼接逻辑不变（含 `handleResponseStream`）。

### 阶段结果

- 已完成聊天主链路“首批可运行抽离”：
  - 请求职责从页面控制器移至 `features/chat/data`；
  - 调度职责收敛到 `features/chat/application`；
  - 页面层保留 UI 状态处理与渲染相关逻辑，职责边界更清晰。

---

## 二十、分层改造阶段 2 第二批（流解析器下沉到 application）

### 目标

- 将聊天流的 payload 解析逻辑从 `HomePageController` 进一步下沉到 `application` 层；
- 控制器仅保留 UI 状态、消息拼接和失败兜底，继续减轻页面层复杂度。

### 新增文件

#### `lib/features/chat/application/services/chat_stream_payload_parser.dart`

- 新增 `ChatStreamPayloadParser`：
  - 负责流式响应分段缓冲与解析（`data: ...` JSON 段）；
  - 对外提供 `consume(payload)` 返回本次新增内容片段列表；
  - 提供 `reset()`，用于新会话开始/异常结束时清理缓冲状态；
  - 解析异常时写结构化日志（带 `traceId`）。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增解析器依赖：
  - `_chatStreamPayloadParser = ChatStreamPayloadParser()`
- `chatReq(...)` 调整：
  - 新请求开始时调用 `reset()`，防止跨会话残留；
  - 流结束 / 错误 / `chatFail` 时调用 `reset()`，避免脏缓冲影响下一次对话；
  - `handleResponseStream(...)` 调用增加 `traceId` 透传。
- 删除控制器中的旧解析实现：
  - 移除 `chatBuffer` 字段；
  - 移除 `_processLine()` 与 `parseBuffer()`；
  - `handleResponseStream(...)` 改为调用 application 层解析器并仅负责更新 `chatList`。

### 阶段结果

- 聊天主链路中的“流解析职责”已从页面层迁出，控制器复杂度继续下降；
- 现有聊天 UI 拼接行为保持不变，属于“内部重构、外部行为稳定”的增量改造。

---

## 二十一、分层改造阶段 2 第三批（流结束收尾/落库下沉）

### 目标

- 将聊天流结束后“收尾并落库”的业务逻辑从页面控制器迁移到 use case；
- 页面层仅保留状态切换和分支判断，减少直接依赖数据库细节。

### 新增文件

#### `lib/features/chat/domain/repositories/chat_history_repository.dart`

- 新增 `ChatHistoryRepository` 接口，定义“完成态聊天记录保存”能力。

#### `lib/features/chat/data/repositories/chat_history_repository_impl.dart`

- 新增 `ChatHistoryRepositoryImpl`：
  - 基于 `DatabaseHelper.saveChatToDatabase(...)` 实现落库；
  - 保留既有落库结构（`{"status": "completed"}`、`videoPath: ''`）确保兼容历史数据读取。

#### `lib/features/chat/application/usecases/finalize_chat_stream_use_case.dart`

- 新增 `FinalizeChatStreamUseCase`：
  - 统一封装聊天流结束后的持久化动作；
  - 返回 `AppResult<void>`，便于页面层做统一成功/失败处理；
  - 在失败时记录结构化日志并保留上下文（`actionId/actionName`）。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_finalizeChatStreamUseCase = FinalizeChatStreamUseCase(ChatHistoryRepositoryImpl())`
- 在 `decodedData == "data: [DONE]"` 分支：
  - 删除直接调用 `dbHelper.saveChatToDatabase(...)`；
  - 改为调用 `_finalizeChatStreamUseCase(...)`；
  - 失败时仅记录 warn 日志，不改变当前用户交互路径（避免引入行为回归）。

### 阶段结果

- 聊天主链路中“流结束后的业务收尾”已下沉到 application/data 层；
- `HomePageController` 继续变薄，数据库访问边界更清晰，为后续把剩余历史逻辑迁到 `features/chat` 做好了基础。

---

## 二十二、分层改造阶段 2 第四批（动作名策略与落库条件策略下沉）

### 目标

- 将“动作名拼接规则”和“是否需要落库规则”从页面层抽离为 application 层策略；
- 避免同一业务规则在多个方法中重复维护，降低后续改动风险。

### 新增文件

#### `lib/features/chat/application/usecases/build_chat_finalize_context_use_case.dart`

- 新增 `BuildChatFinalizeContextUseCase`，统一生成 `ChatFinalizeContext`：
  - `actionName`：根据动作名列表逆序拼接（无动作时回退 `请选择动作`）；
  - `shouldPersist`：复用既有规则（用户消息为 `你是谁` 时跳过落库）。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_buildChatFinalizeContextUseCase = BuildChatFinalizeContextUseCase()`
- 新增私有方法 `_selectedMovementNames()`：
  - 统一提取当前已选择动作的名称列表，供策略用例使用。
- `[DONE]` 分支改造：
  - 删除控制器中的动作名拼接与硬编码 `chatRequest != "你是谁"` 判断；
  - 改为调用 `BuildChatFinalizeContextUseCase` 返回 `actionName/shouldPersist`；
  - 再将结果传给 `_finalizeChatStreamUseCase(...)`。
- `saveChatRecord(...)` 同步接入策略用例：
  - 与 `[DONE]` 分支使用同一套落库条件规则，避免分叉。

### 阶段结果

- 动作名与落库条件两条业务规则已集中到 application 层；
- 页面层逻辑进一步收敛为“组装参数 + 调用用例 + UI 状态处理”，符合分层迁移预期。

---

## 二十三、分层改造阶段 2 第五批（`saveChatRecord` 更新逻辑下沉）

### 目标

- 将页面层 `saveChatRecord(...)` 中的数据库更新行为迁移至 `features/chat`；
- 让控制器不再直接调用 `dbHelper.updateChatInDatabase(...)`，进一步收敛数据访问边界。

### 新增文件

#### `lib/features/chat/application/usecases/update_chat_record_use_case.dart`

- 新增 `UpdateChatRecordUseCase`：
  - 负责“聊天记录更新”场景的应用层编排；
  - 按既有逻辑计算 `parseResult`（错误时 `{"error": "解析失败"}`）；
  - 返回 `AppResult<void>`，并输出结构化日志。

### 接口与实现扩展

#### `lib/features/chat/domain/repositories/chat_history_repository.dart`

- 新增 `updateChatRecord(...)` 抽象方法，定义消息记录更新能力。

#### `lib/features/chat/data/repositories/chat_history_repository_impl.dart`

- 实现 `updateChatRecord(...)`，内部转调 `DatabaseHelper.updateChatInDatabase(...)`。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_updateChatRecordUseCase = UpdateChatRecordUseCase(ChatHistoryRepositoryImpl())`
- `saveChatRecord(...)` 改造：
  - 删除直接 `dbHelper.updateChatInDatabase(...)`；
  - 改为调用 `_updateChatRecordUseCase(...)`；
  - 落库失败时记录 warn 日志，不改变现有页面交互流程。

### 阶段结果

- 页面层已移除 `saveChatRecord` 的直接数据库写入调用；
- 聊天历史“新增 + 更新”两类落库动作均已进入 `features/chat` 的 repository/usecase 体系。

---

## 二十四、分层改造阶段 2 第六批（`toAnalysisMovement` 更新逻辑下沉）

### 目标

- 将 `toAnalysisMovement` 中剩余的 `updateChatInDatabase(...)` 调用迁移至 `features/chat`；
- 持续减少页面控制器直接操作数据库的场景，统一更新入口。

### 新增文件

#### `lib/features/chat/application/usecases/update_analysis_record_use_case.dart`

- 新增 `UpdateAnalysisRecordUseCase`：
  - 负责分析记录更新（支持自定义 `parseResult/serverMessage/videoPath`）；
  - 返回 `AppResult<void>` 并记录结构化日志。

### 接口与实现复用

#### `lib/features/chat/domain/repositories/chat_history_repository.dart`

- 复用上一批新增的 `updateChatRecord(...)` 抽象能力作为分析更新入口。

#### `lib/features/chat/data/repositories/chat_history_repository_impl.dart`

- 复用 `updateChatRecord(...)` 实现承接分析记录更新，不新增额外 DB 访问路径。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_updateAnalysisRecordUseCase = UpdateAnalysisRecordUseCase(ChatHistoryRepositoryImpl())`
- 在 `toAnalysisMovement()` 中：
  - 解析失败分支：删除直接 `dbHelper.updateChatInDatabase(...)`，改为 `_updateAnalysisRecordUseCase(...)`；
  - 解析成功分支：删除直接 `dbHelper.updateChatInDatabase(...)`，改为 `_updateAnalysisRecordUseCase(...)`；
  - 两个分支落库失败时记录 warn 日志，不改变既有交互流程。

### 阶段结果

- `toAnalysisMovement` 的记录更新已迁移到 `features/chat` 用例层；
- 页面层 DB 直接更新调用进一步收缩，为后续继续抽离“初始写入（saveWithId）”做好铺垫。

---

## 二十五、分层改造阶段 2 第七批（`saveChatToDatabaseWithId` 初始写入下沉）

### 目标

- 将 `toAnalysisMovement` 中“分析开始时初始写入并返回 ID”的逻辑从页面层迁移至 `features/chat`；
- 进一步去除 `HomePageController` 对 `DatabaseHelper` 的直接依赖。

### 新增文件

#### `lib/features/chat/application/usecases/start_analysis_record_use_case.dart`

- 新增 `StartAnalysisRecordUseCase`：
  - 统一创建分析开始记录（`{"status":"processing"}` + `"视频分析请求"` + `"分析中..."`）；
  - 返回结构化结果 `AnalysisRecordIds(actionId, messageId)`；
  - 输出结构化日志并返回 `AppResult<AnalysisRecordIds>`。

### 接口与实现扩展

#### `lib/features/chat/domain/repositories/chat_history_repository.dart`

- 新增 `saveChatWithGeneratedActionId(...)` 抽象方法，定义“写入并返回分类/消息 ID”能力。

#### `lib/features/chat/data/repositories/chat_history_repository_impl.dart`

- 实现 `saveChatWithGeneratedActionId(...)`，内部复用 `DatabaseHelper.saveChatToDatabaseWithId(...)`。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_startAnalysisRecordUseCase = StartAnalysisRecordUseCase(ChatHistoryRepositoryImpl())`
- 在 `toAnalysisMovement()` 中：
  - 删除直接 `dbHelper.saveChatToDatabaseWithId(...)`；
  - 改为调用 `_startAnalysisRecordUseCase(...)`，并使用 `AnalysisRecordIds` 继续后续流程；
  - 初始化记录失败时统一日志 + toast 提示并安全返回。
- 移除页面层 `DatabaseHelper` 直接依赖：
  - 删除 `DatabaseHelper` import；
  - 删除 `HomePageController` 中 `dbHelper` 字段。

### 阶段结果

- `toAnalysisMovement` 的“初始写入 + 更新写入”均已进入 `features/chat` 的 use case/repository 通道；
- `HomePageController` 已不再持有 `DatabaseHelper` 实例，分层边界进一步清晰。

---

## 二十六、分层改造阶段 2 第八批（分析上下文与请求构建下沉）

### 目标

- 将 `toAnalysisMovement` 中“动作名拼接 / apiKey 提取 / ChatReq 构建”等流程编排逻辑下沉到 application 用例；
- 让控制器更多承担状态控制职责，减少领域规则散落在页面层。

### 新增文件

#### `lib/features/chat/application/usecases/prepare_analysis_context_use_case.dart`

- 新增 `PrepareAnalysisContextUseCase`，统一输出 `AnalysisContext`：
  - `actionName`：动作名逆序拼接（空时回退 `请选择动作`）；
  - `apiKey`：从动作映射读取频道 key；
  - `selectedMovementCount`：用于日志与监控。
- 当未选择动作时返回 `AppFailure(AppError.validation)`，页面层可直接复用失败文案。

#### `lib/features/chat/application/usecases/build_analysis_chat_request_use_case.dart`

- 新增 `BuildAnalysisChatRequestUseCase`：
  - 统一构建分析后发给大模型的 `ChatReq`（`variables/messages` 结构固定化）；
  - 避免控制器中散落请求对象拼装细节。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_prepareAnalysisContextUseCase = PrepareAnalysisContextUseCase()`
  - `_buildAnalysisChatRequestUseCase = BuildAnalysisChatRequestUseCase()`
- `toAnalysisMovement()` 改造：
  - 入口先调用 `_prepareAnalysisContextUseCase(...)`，失败时统一日志 + toast 并返回；
  - 初始记录创建沿用上一批 `_startAnalysisRecordUseCase(...)`；
  - 分析成功后 `ChatReq` 构建改为 `_buildAnalysisChatRequestUseCase(...)`；
  - 发起聊天时使用 `analysisContext.apiKey`，去除控制器内联提取逻辑。

### 阶段结果

- `toAnalysisMovement` 的动作上下文准备与请求构建已下沉到 application 层；
- 页面层逻辑进一步收敛为“调用用例 + 状态处理 + UI 反馈”，链路分层更加稳定。

---

## 二十七、分层改造阶段 2 第九批（分析结果分支决策下沉）

### 目标

- 将 `toAnalysisMovement` 中“解析成功/失败分支判定 + 分支结果载荷组装”下沉到 application 用例；
- 继续缩小控制器内的条件分支体积，提升流程可读性与可测试性。

### 新增文件

#### `lib/features/chat/application/usecases/resolve_analysis_parse_outcome_use_case.dart`

- 新增 `ResolveAnalysisParseOutcomeUseCase`：
  - 输入 `VideoParseResp`，输出统一分支结果模型 `AnalysisParseOutcome`；
  - 失败分支：`AnalysisParseFailure`（对话框文案 + 失败落库载荷）；
  - 成功分支：`AnalysisParseSuccess`（成功落库载荷 + 后续聊天摘要）。
- 保留原有失败落库格式（`{"error": "解析失败", "message": "`）以兼容历史行为。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增依赖：
  - `_resolveAnalysisParseOutcomeUseCase = ResolveAnalysisParseOutcomeUseCase()`
- `toAnalysisMovement()` 改造：
  - 获取解析结果后，先调用 `_resolveAnalysisParseOutcomeUseCase(...)`；
  - 失败分支的对话框文案、记录更新参数改为读取 `AnalysisParseFailure`；
  - 成功分支的记录更新参数与聊天摘要改为读取 `AnalysisParseSuccess`；
  - 控制器不再直接拼装“解析分支载荷”细节。

### 阶段结果

- 解析分支业务规则已迁移到 application 层，`toAnalysisMovement` 的流程逻辑进一步简化；
- 页面层继续收敛为“编排调用 + UI 反馈”，分层边界更加一致。

---

## 二十八、分层改造阶段 2 第十批（`toAnalysisMovement` 编排用例下沉）

### 目标

- 将 `toAnalysisMovement` 里“多步编排”进一步下沉到单一 orchestration use case；
- 让页面层以“执行结果”驱动 UI，减少控制器内部的流程分支与细节耦合。

### 新增文件

#### `lib/features/chat/domain/repositories/movement_analysis_repository.dart`

- 新增 `MovementAnalysisRepository` 接口，抽象动作解析能力：
  - `analyzeMovement(VideoParseReq) -> Future<VideoParseResp>`

#### `lib/features/chat/data/repositories/movement_analysis_repository_impl.dart`

- 新增 `MovementAnalysisRepositoryImpl`：
  - 内部调用 `RadishApi.getMovementImage(...)`；
  - 作为解析能力的 data 层实现。

#### `lib/features/chat/application/usecases/run_movement_analysis_use_case.dart`

- 新增 `RunMovementAnalysisUseCase`（编排用例）：
  - 串联 `prepare/startRecord/parse/resolve/update/buildChatReq` 全流程；
  - 输出统一结果模型：
    - `RunMovementAnalysisSuccess`（`actionId/apiKey/chatRequest/parseResp`）
    - `RunMovementAnalysisFailure`（`toast/dialog/是否重置加载/是否标记解析失败`）
  - 统一处理异常并打结构化日志。

### 接入改造

#### `lib/pages/home_page.dart`

- `toAnalysisMovement()` 改造为“调用编排用例 + 响应结果”：
  - 删除控制器中大量分支细节；
  - 成功时仅负责设置状态并调用 `chatReq(...)`；
  - 失败时按返回指令执行 `toChatLoadingError`、toast、dialog 等 UI 反馈。
- 新增引入：
  - `RunMovementAnalysisUseCase`
  - `MovementAnalysisRepositoryImpl`

### 阶段结果

- `toAnalysisMovement` 从“业务实现体”转向“结果驱动编排入口”，控制器复杂度显著下降；
- 解析流程从数据访问到分支决策已完整落在 `features/chat` 用例链路，分层一致性进一步提升。

---

## 二十九、分层改造阶段 2 第十一步（失败 UI 处理收敛与稳定性修正）

### 目标

- 收敛 `toAnalysisMovement` 中的失败 UI 反馈逻辑，减少内联判断重复；
- 修正失败分支中潜在的重复错误处理顺序问题，提升稳定性。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增失败处理辅助方法：
  - `_handleRunMovementAnalysisFailure(...)`
  - 统一处理失败结果中的 `parseResp`、loading 错误态、toast 与 dialog。
- `toAnalysisMovement()` 调整：
  - 失败分支改为统一委托给 `_handleRunMovementAnalysisFailure(...)`；
  - 成功分支保持“设置状态 + 调用 `chatReq(...)`”不变。
- `toChatLoadingError()` 增加空值保护：
  - 当 `toAddChat` 为空时不再直接传入 `_handleChatError(...)`；
  - 改为安全重置必要状态，避免极端情况下空对象导致异常。
- `RunMovementAnalysisUseCase` 使用方式优化：
  - 改为 `HomePageController` 持有 `_runMovementAnalysisUseCase` 实例，避免每次调用重复组装依赖。

### 阶段结果

- 失败 UI 分支由“多处散落”收敛为“单点入口”，`toAnalysisMovement` 进一步精简；
- 解析失败场景下的错误处理顺序更可控，减少潜在空引用风险。

---

## 三十、分层改造阶段 2 第十二步（失败 UI 映射器下沉）

### 目标

- 将 `RunMovementAnalysisFailure` 到 UI 展示语义（toast/dialog/空值归一化）的映射抽离出控制器；
- 让控制器只消费标准化 UI 模型，减少展示判断细节。

### 新增文件

#### `lib/features/chat/presentation/mappers/run_movement_analysis_failure_ui_mapper.dart`

- 新增 `RunMovementAnalysisFailureUiMapper`：
  - 将 `RunMovementAnalysisFailure` 映射为 `RunMovementAnalysisFailureUiModel`；
  - 对可选文案做 `trim + empty -> null` 归一化；
  - 提供 `shouldShowToast / shouldShowDialog` 语义字段，简化调用侧判断。

### 接入改造

#### `lib/pages/home_page.dart`

- `HomePageController` 新增：
  - `_runMovementAnalysisFailureUiMapper = RunMovementAnalysisFailureUiMapper()`
- `_handleRunMovementAnalysisFailure(...)` 改造：
  - 使用 mapper 产出的 UI 模型替代内联字符串判断；
  - 统一使用 `uiModel` 驱动 `toChatLoadingError`、toast、dialog。

### 阶段结果

- 失败展示逻辑进一步从控制器下沉到专用映射层；
- 页面层代码可读性提升，后续调整文案/展示策略可在 mapper 中集中迭代。

---

## 三十一、分层改造阶段 2 第十三步（分析结果应用流程再收敛）

### 目标

- 将 `toAnalysisMovement` 中“结果分发 + 成功处理”流程进一步拆分，减少入口方法体长度；
- 保持“入口调度 / 成功处理 / 失败处理”职责边界清晰，便于后续回归验证与冻结。

### 接入改造

#### `lib/pages/home_page.dart`

- 新增 `_applyRunMovementAnalysisOutcome(...)`：
  - 统一分发 `RunMovementAnalysisOutcome` 到成功/失败处理分支。
- 新增 `_handleRunMovementAnalysisSuccess(...)`：
  - 统一处理成功路径中的 `parseResp`、`actionId`、`chatReq` 调用。
- `toAnalysisMovement()` 继续瘦身：
  - 保留“调用编排用例 + 交给 `_apply...`”的入口结构，不再直接承载成功分支细节。

### 阶段结果

- `toAnalysisMovement` 入口逻辑更聚焦，阅读成本进一步下降；
- 阶段 2 聊天主链路改造进入收尾状态，后续重点转为回归验证与冻结。

---

## 三十二、分层改造阶段 2 收口（回归验证与冻结基线）

### 回归验证结果

- 自动化检查（基于当前最新代码）：
  - `flutter analyze lib/pages/home_page.dart lib/features/chat --no-fatal-infos --no-fatal-warnings`
    - 结论：无新增 error，输出为既有历史 info/warning；
  - `flutter test`
    - 结论：`All tests passed`。
- 关键链路验证范围（本轮改造覆盖）：
  - 动作分析入口 `toAnalysisMovement`（上下文准备、记录创建、解析分支、后续聊天请求）；
  - 聊天流创建与解析（stream repository + payload parser）；
  - 聊天历史记录新增/更新（repository + usecase）。

### 冻结基线（阶段 2）

- 基线目标达成：
  - 聊天主链路核心流程已形成 `presentation -> application -> domain -> data -> core` 的稳定通道；
  - `HomePageController` 中原先的大段网络/解析/落库细节已基本迁移到 `features/chat`；
  - 页面层主要保留：触发入口、状态同步、UI 反馈。
- 冻结范围：
  - `features/chat/application/usecases/*`
  - `features/chat/data/repositories/*`
  - `features/chat/domain/repositories/*`
  - `features/chat/presentation/mappers/*`
  - `pages/home_page.dart` 中聊天主链路入口与结果应用逻辑。

### 进入下一阶段建议

- 阶段 2 结束后，优先转入阶段 3（支付链路治理）或并行开展阶段 3/4 的抽象层统一；
- 若继续优化聊天侧，建议以“新增测试覆盖 + 清理历史 warning”为主，避免在冻结基线上引入大范围结构变化。

---

## 三十三、分层改造阶段 3 第一批（支付下单策略与用例抽离）

### 目标

- 先从支付链路中的“下单通道策略 + 通道重试逻辑”下沉，减少 `PaymentService` 内部策略细节；
- 保持微信/支付宝原有业务行为不变，先建立 `features/payment` 最小分层骨架。

### 新增文件

#### `lib/features/payment/domain/policies/payment_channel_policy.dart`

- 新增 `PaymentChannelPolicy`：
  - 微信渠道策略：`wx_app -> wechat_app -> wxpay_app`；
  - 支付宝渠道策略：`alipay_app`。

#### `lib/features/payment/domain/repositories/payment_order_repository.dart`

- 定义支付下单仓储接口 `PaymentOrderRepository`：
  - `submitPayOrder(payOrderId, channelCode, traceId)`。

#### `lib/features/payment/data/repositories/payment_order_repository_impl.dart`

- 实现 `PaymentOrderRepositoryImpl`：
  - 使用 `RadishApi.submitPayOrder(...)`；
  - 输出 `AppResult<SubmitPayOrderResp>`，统一异常到 `AppFailure`。

#### `lib/features/payment/application/usecases/submit_pay_order_with_policy_use_case.dart`

- 新增 `SubmitPayOrderWithPolicyUseCase`：
  - 基于 `PaymentChannelPolicy` 依次尝试候选 channel；
  - 返回统一结果 `SubmitPayOrderWithPolicyResult(response/triedCodes/errorMessage)`；
  - 记录候选通道失败日志。

### 接入改造

#### `lib/pay/PaymentService.dart`

- 新增依赖：
  - `_submitPayOrderWithPolicyUseCase = SubmitPayOrderWithPolicyUseCase(...)`
- 微信/支付宝下单流程改造：
  - `_wechatPay(...)` 与 `_alipay(...)` 的下单步骤改为调用统一用例；
  - 保留既有提示文案策略（例如证书异常分支）与 SDK 调起流程；
  - 下单失败场景统一读取 `errorMessage + triedCodes` 进行日志与提示。
- 删除已被替代的旧实现：
  - `submitPayOrder(...)`
  - `_submitPayOrderSafe(...)`
  - `_submitWechatPayOrderWithFallback(...)`
  - `_WechatSubmitResult`（旧结果对象）

### 阶段结果

- 支付链路首批“策略 + 下单重试”已迁入 `features/payment`；
- `PaymentService` 继续作为稳定入口，但内部策略耦合已降低；
- 为下一批支付治理（回调一致性、防重入、网关抽象）打下可迭代基础。

### 验证结果

- `flutter analyze lib/pay/PaymentService.dart lib/features/payment --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `flutter test`
  - 结论：`All tests passed`。

---

## 三十四、分层改造阶段 3 第二批（支付 SDK 网关抽离）

### 目标

- 将微信/支付宝 SDK 直接调用从 `PaymentService` 下沉到 `features/payment` 网关层；
- 保持支付行为一致，先完成“调用链抽象”而不改动业务入口与文案策略。

### 新增文件

#### `lib/features/payment/domain/gateways/wechat_payment_gateway.dart`

- 新增微信网关抽象：
  - `WechatPaymentGateway`（安装检测、注册 API、监听回调、调起支付）；
  - `WechatPaymentLaunchPayload`（统一微信调起参数载体）；
  - `WechatPaymentGatewayResult`（统一微信回调结果载体）。

#### `lib/features/payment/domain/gateways/alipay_payment_gateway.dart`

- 新增支付宝网关抽象：
  - `AlipayPaymentGateway`（安装检测、发起支付）。

#### `lib/features/payment/data/gateways/wechat_payment_gateway_impl.dart`

- 新增微信网关实现 `WechatPaymentGatewayImpl`：
  - 封装 `Fluwx` 注册、支付调起与支付回调订阅；
  - 对外输出统一结果结构，避免上层依赖 SDK 响应类型。

#### `lib/features/payment/data/gateways/alipay_payment_gateway_impl.dart`

- 新增支付宝网关实现 `AlipayPaymentGatewayImpl`：
  - 封装 `Tobias` 安装检测与支付调用；
  - 统一返回 `Map<String, dynamic>`，兼容动态返回结构。

### 接入改造

#### `lib/pay/PaymentService.dart`

- 移除对 `fluwx` / `tobias` SDK 的直接依赖；
- 引入 `_wechatGateway` / `_alipayGateway`，由网关层承接：
  - 微信安装检查、`registerApi`、`pay` 调起、回调监听；
  - 支付宝安装检查与 `pay` 调起；
- 保持原有支付链路行为不变：
  - 下单仍通过 `SubmitPayOrderWithPolicyUseCase`；
  - 错误提示策略、支付成功回调逻辑、日志 trace 逻辑保持一致。

### 阶段结果

- 支付入口层（`PaymentService`）与 SDK 细节进一步解耦；
- 为下一步“支付回调一致性治理（防重复/并发隔离）”提供了清晰的网关边界。

### 验证结果

- `flutter analyze lib/pay/PaymentService.dart lib/features/payment --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `flutter test`
  - 结论：`All tests passed`。

---

## 三十五、分层改造阶段 3 第三批（支付回调一致性治理与并发隔离）

### 目标

- 治理支付主链路中的并发重入与回调重复处理问题；
- 确保同一支付会话仅被落单一次终态（成功/失败），避免状态互相覆盖。

### 新增文件

#### `lib/features/payment/application/services/payment_session_guard.dart`

- 新增 `PaymentSession` 与 `PaymentSessionGuard`：
  - 建立“单活跃支付会话”模型（sessionId / method / payOrderId / traceId）；
  - 支持会话生命周期：`begin -> markAwaitingExternalCallback -> markResolved -> finish`；
  - 增加会话超时清理（处理中 3 分钟，外部支付回调等待 30 分钟）。

### 接入改造

#### `lib/pay/PaymentService.dart`

- 引入 `_paymentSessionGuard`，将支付流程改为“先抢占会话，再执行支付”；
- 对并发发起支付做隔离：
  - 若已有活跃会话，则拒绝新的 `initiatePayment`，并给出提示文案；
  - 记录并发拒绝日志（含请求订单与活跃订单信息）。
- 对微信回调做一致性治理：
  - 仅在存在活跃微信会话时消费回调；
  - 无活跃会话或会话不匹配时视为 stale callback 并忽略。
- 成功/失败收口为统一终态方法：
  - `_finalizePaymentSuccess(...)`
  - `_finalizePaymentFailure(...)`
  - 两者内部通过 `markResolved` 实现幂等，防止同一会话被重复终态化。
- 调整 trace 透传：
  - `_handlePaymentSuccess(...)` 与 `_handlePaymentFailure(...)` 支持显式 `traceId`，避免并发覆盖日志链路。

### 阶段结果

- 支付链路完成“防重复提交 + 并发隔离 + 回调幂等”治理；
- 阶段 3（支付链路治理）按计划完成三批落地，具备可冻结基线。

### 验证结果

- `flutter analyze lib/pay/PaymentService.dart lib/features/payment --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `flutter test`
  - 结论：`All tests passed`。

---

## 三十六、分层改造阶段 3 收口（冻结基线与回归清单）

### 冻结范围

- `lib/features/payment/**`
- `lib/pay/PaymentService.dart`

### 收口补充

- 增加 `PaymentSessionGuard` 可测试时钟注入，便于稳定验证超时分支；
- 新增守卫单测：`test/features/payment/application/services/payment_session_guard_test.dart`；
- 清理支付链路文档顺序，形成阶段 3 三批 + 收口的连续记录。

### 建议回归清单（手工）

- 微信支付：未安装微信 / 下单失败 / 拉起失败 / 成功回调 / 重复点击支付；
- 支付宝支付：未安装支付宝 / 证书异常分支 / 支付失败 / 支付成功；
- 并发场景：同订单重复触发、不同订单同时触发、回调晚到与重复回调。

### 验证结果

- `flutter analyze lib/features/payment/application/services/payment_session_guard.dart lib/pay/PaymentService.dart test/features/payment/application/services/payment_session_guard_test.dart --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `flutter test test/features/payment/application/services/payment_session_guard_test.dart`
  - 结论：All tests passed；
- `flutter test`
  - 结论：All tests passed。

---

## 三十七、分层改造阶段 4 第一批（语音会话管理边界抽离）

### 目标

- 将 ASR 会话生命周期（init/start/stop/result/error）从语音输入 UI 中抽离；
- 在保持当前语音交互行为不变的前提下，建立 `features/voice` 的最小分层骨架。

### 新增文件

#### `lib/features/voice/domain/repositories/asr_session_repository.dart`

- 定义语音会话仓储接口 `AsrSessionRepository`：
  - 生命周期：`init/start/stopAndRecognize/dispose/isRecording`；
  - 事件绑定：`onResult/onError/onVolumeLevel` 回调。

#### `lib/features/voice/data/repositories/asr_session_repository_impl.dart`

- 新增 `AsrSessionRepositoryImpl`：
  - 封装当前 `MyOneSentenceASRController`；
  - 由 data 层承接 ASR 控制器调用，UI 层不再直接操作底层控制器。

#### `lib/features/voice/application/services/voice_input_session_orchestrator.dart`

- 新增 `VoiceInputSessionOrchestrator` 与 `VoiceInputSessionStage`：
  - 状态机：`idle -> recording -> recognizing -> idle`；
  - 对外暴露会话编排能力（`start/stopAndRecognize`）；
  - 统一转发识别结果、错误、音量变化给页面层。

### 接入改造

#### `lib/pages/chat/bottom_input_field.dart`

- 从直接依赖 `MyOneSentenceASRController` 改为依赖 `VoiceInputSessionOrchestrator`；
- 保持原有用户行为不变：
  - 点击麦克风进入即开始识别；
  - 点击话筒或下滑弹层结束识别；
  - 识别文本回填、波浪动画、识别中/识别后提示文案保持一致。
- 将 UI 状态收敛到编排层阶段回调：
  - `recording`：展示录音中态并驱动动画；
  - `recognizing`：展示“正在识别”态；
  - `idle`：回落为空闲态并重置音量显示。

### 测试补充

#### `test/features/voice/application/services/voice_input_session_orchestrator_test.dart`

- 新增语音会话编排单测：
  - 正常开始/停止/识别结果状态迁移；
  - 录音启动失败回落到 `idle`；
  - 错误回调触发后状态重置。

### 阶段结果

- 语音链路完成第一批“会话管理边界”抽离；
- UI 与 ASR 会话状态机分离，为下一批 `features/voice` 用例化改造提供稳定入口。

### 验证结果

- `flutter analyze lib/features/voice lib/pages/chat/bottom_input_field.dart test/features/voice/application/services/voice_input_session_orchestrator_test.dart --no-fatal-infos --no-fatal-warnings`
  - 结论：无新增 error/warning（存在历史 `withOpacity` deprecation info）；
- `flutter test test/features/voice/application/services/voice_input_session_orchestrator_test.dart`
  - 结论：All tests passed；
- `flutter test`
  - 结论：All tests passed。

---

## 三十八、分层改造阶段 4 第二批（权限与错误策略下沉）

### 目标

- 将语音启动前权限判断从页面层下沉到 `features/voice`；
- 将语音错误显示策略改为可复用 mapper，统一“静默/弹窗”决策；
- 把语音启动/结束失败策略收口到 use case，页面层只处理 UI 渲染。

### 新增文件

#### `lib/features/voice/domain/repositories/voice_permission_repository.dart`

- 定义麦克风权限仓储接口：`ensureMicrophonePermission(...)`。

#### `lib/features/voice/data/repositories/voice_permission_repository_impl.dart`

- 新增权限仓储实现 `VoicePermissionRepositoryImpl`：
  - 复用 `DevicePermissionUtil.microphonePermissionReq(...)`；
  - data 层承接权限能力，页面层不再直接依赖工具类。

#### `lib/features/voice/application/usecases/ensure_microphone_permission_use_case.dart`

- 新增权限用例 `EnsureMicrophonePermissionUseCase`：
  - 统一权限检查日志；
  - 返回 `AppResult<bool>`；
  - 无权限时统一错误码：`VOICE_MIC_PERMISSION_DENIED`。

#### `lib/features/voice/application/usecases/start_voice_input_session_use_case.dart`

- 新增启动用例 `StartVoiceInputSessionUseCase`：
  - 编排“权限检查 + 会话启动”；
  - 输出统一结果 `StartVoiceInputSessionOutcome`；
  - 失败类型统一：`permissionDenied / sessionBusy / recorderUnavailable`。

#### `lib/features/voice/application/usecases/stop_voice_input_session_use_case.dart`

- 新增结束用例 `StopVoiceInputSessionUseCase`：
  - 封装结束识别动作；
  - 非录音态触发结束时统一记录可观测日志。

#### `lib/features/voice/presentation/mappers/voice_input_error_ui_mapper.dart`

- 新增错误映射器 `VoiceInputErrorUiMapper`：
  - 对“未检测到音频数据 / 麦克风权限类错误”做静默处理；
  - 其他异常统一映射为“语音识别失败，请重新尝试”弹窗文案。

### 接入改造

#### `lib/features/voice/application/services/voice_input_session_orchestrator.dart`

- `start()` 改为返回显式状态 `VoiceInputStartStatus`：
  - `started / busy / failedToRecord`；
- `stopAndRecognize()` 改为返回 `bool`，用于表达是否实际进入停止流程。

#### `lib/pages/chat/bottom_input_field.dart`

- 移除页面层直接权限判断（不再直接调用 `DevicePermissionUtil`）；
- 改为通过：
  - `StartVoiceInputSessionUseCase`
  - `StopVoiceInputSessionUseCase`
  - `VoiceInputErrorUiMapper`
- 保持用户行为不变（进入即识别、点话筒/下滑结束、结果回填与波浪线显示逻辑不变）。

#### `lib/core/error/app_error.dart`

- 增加 `AppError.permission(...)` 工厂，支撑权限失败的统一错误表达。

### 测试补充

#### `test/features/voice/application/services/voice_input_session_orchestrator_test.dart`

- 更新编排器测试以适配显式状态返回；
- 新增 busy 场景验证。

#### `test/features/voice/application/usecases/start_voice_input_session_use_case_test.dart`

- 新增启动用例测试：
  - 权限拒绝；
  - 录音器启动失败；
  - 正常启动成功。

#### `test/features/voice/presentation/mappers/voice_input_error_ui_mapper_test.dart`

- 新增错误映射测试：
  - 空错误静默；
  - 无音频错误静默；
  - 通用错误映射为统一弹窗文案。

### 阶段结果

- 语音链路第二批完成“权限策略 + 错误策略 + 启停失败策略”下沉；
- 页面层进一步收敛为 UI 交互与状态展示，业务决策迁入 `features/voice`。

### 验证结果

- `flutter analyze lib/features/voice lib/pages/chat/bottom_input_field.dart lib/core/error/app_error.dart test/features/voice --no-fatal-infos --no-fatal-warnings`
  - 结论：无新增 error/warning（存在历史 `withOpacity` deprecation info）；
- `flutter test test/features/voice`
  - 结论：All tests passed；
- `flutter test`
  - 结论：All tests passed。

---

## 六十四、阶段 8 第七批（升级处理结果回填 + ACK/处理闭环看板）

### 目标

- 将 ACK 回执升级为“可回填处理结果”的闭环记录；
- 输出升级处理时效统计，区分 ACK 时效与处理闭环时效；
- 将闭环时效接入周复盘门禁，避免长期未收口问题堆积。

### 脚本改造

#### `tools/new_owner_ack_entry.ps1`

- 参数扩展：
  - `-HandlingStatus`
  - `-HandledBy`
  - `-HandledAt`
  - `-HandlingNote`
- 能力扩展：
  - 支持升级处理状态回填（open/in_progress/blocked/mitigated/resolved/wont_fix）；
  - 对 resolved/mitigated/wont_fix 支持自动补齐处理时间。

#### `tools/update_weekly_review_reports.ps1`

- ACK/处理闭环扩展：
  - 基于 `WEEKLY_OWNER_ACK_STATE.json` 计算处理闭环指标（open/critical open/overdue open/handle latency）；
  - 在 `WEEKLY_OWNER_ACK_TRACKER.md` 增加升级处理闭环告警、开放升级项、处理时序；
  - 在 `WEEKLY_REVIEW_METRICS.json` 新增 `ownerEscalation` 指标；
  - 在周复盘汇总/责任人视图补充闭环信号摘要。

#### `tools/run_weekly_review_gate.ps1`

- 参数扩展：
  - `-MaxUnresolvedEscalations`
  - `-MaxCriticalUnresolvedEscalations`
  - `-MaxOverdueUnresolvedEscalations`
  - `-MaxCriticalResolveMinutes`
  - `-FailOnEscalationSeverity`
- 门禁扩展：
  - 读取 `metrics.ownerEscalation` 并执行闭环时效门禁判定。

### 策略更新

#### `release-records/WEEKLY_OWNER_ACK_POLICY.json`

- 新增处理闭环相关策略：
  - `maxUnresolvedEscalations`
  - `maxCriticalUnresolvedEscalations`
  - `maxOverdueUnresolvedEscalations`
  - `maxCriticalResolveMinutes`
  - `resolveSlaMinutesBySeverity`

#### `release-records/WEEKLY_REVIEW_GATE_POLICY.json`

- 新增闭环门禁阈值：
  - `maxUnresolvedEscalations`
  - `maxCriticalUnresolvedEscalations`
  - `maxOverdueUnresolvedEscalations`
  - `maxCriticalResolveMinutes`
  - `failOnEscalationSeverity`

### 文档更新

- `release-records/README.md`：补充 ACK 回执回填与闭环说明；
- `RELEASE_GATE_CHECKLIST.md`：补充闭环门禁项与回填命令说明；
- `ARCHITECTURE_LAYERING_PLAN.md`：阶段 8（第七批）完成，阶段 8 收口。

### 阶段结果

- 阶段 8 第七批完成：
  - ACK 从“确认收到”升级为“处理闭环可追踪”；
  - 闭环时效可统计、可告警、可门禁。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
- `powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1`
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/non-existent.md" -SkipFullTest -SkipConsistencyCheck -SkipExternalNotification -SkipAlertArchive`
- `powershell -ExecutionPolicy Bypass -File tools/new_owner_ack_entry.ps1 -Owner "owner-demo" -Severity warning -Status acknowledged -TrackingId "demo-1" -StateFile "release-records/test_owner_ack_state.json"`

---

## 六十三、阶段 8 第六批（责任人 ACK 回执 + 升级处理时效统计）

### 目标

- 为周复盘责任人链路增加 ACK 回执沉淀与时效统计；
- 将 ACK 时效信号纳入周复盘质量门禁，形成可机检约束；
- 在周门禁失败通知中优先附带 ACK 上下文，提升升级处置效率。

### 新增文件

#### `tools/new_owner_ack_entry.ps1`

- 新增责任人 ACK 回执记录脚本：
  - 支持新增或更新 ACK 条目（按 `AckId` 幂等）；
  - 支持 `pending/acknowledged/resolved/dismissed` 状态；
  - 写入 `release-records/WEEKLY_OWNER_ACK_STATE.json`。

#### `release-records/WEEKLY_OWNER_ACK_POLICY.json`

- 新增 ACK 时效策略文件：
  - `maxAckMinutesBySeverity`
  - `maxPendingAcks`
  - `maxOverduePendingAcks`
  - `minOnTimeAckRatePercent`
  - `maxCriticalAckMinutes`
  - `escalationTargets`

#### `release-records/WEEKLY_OWNER_ACK_STATE.json`

- 新增 ACK 状态存储文件：
  - `updatedAt`
  - `entries`

### 脚本改造

#### `tools/update_weekly_review_reports.ps1`

- 参数扩展：
  - `-OwnerAckPolicyFile`
  - `-OwnerAckStateFile`
  - `-OwnerAckTrackerFile`
- 能力扩展：
  - 新增 `WEEKLY_OWNER_ACK_TRACKER.md`；
  - 统计 ACK 回执时效（pending/overdue/on-time/late/critical latency）；
  - 在 `WEEKLY_REVIEW_METRICS.json` 新增 `ownerAck` 指标；
  - 在 `WEEKLY_REVIEW_SUMMARY.md` 与 `WEEKLY_REVIEW_OWNER_VIEW.md` 输出 ACK 信号摘要。

#### `tools/run_weekly_review_gate.ps1`

- 参数扩展：
  - `-MaxPendingOwnerAcks`
  - `-MaxOverduePendingOwnerAcks`
  - `-MinOwnerAckOnTimeRatePercent`
  - `-MaxCriticalAckMinutes`
  - `-FailOnOwnerAckSeverity`
- 门禁扩展：
  - 读取 `metrics.ownerAck`；
  - 对 ACK 时效阈值执行自动判定并输出到 `WEEKLY_REVIEW_GATE_RESULT.md`。

#### `tools/run_release_gate.ps1`

- 周门禁失败通知增强：
  - 通知上下文优先附带 `WEEKLY_OWNER_ACK_TRACKER.md`；
  - 若 ACK 台账不存在，回退到 `WEEKLY_OWNER_SLA_ALERTS.md` 与门禁结果文件。
- 输出补充：
  - 新增 ACK 台账/策略/状态路径输出。

#### `tools/update_release_reports.ps1`

- 看板与周复盘输入工件补充：
  - 新增 ACK 台账/策略/状态链接；
  - 调用 `update_weekly_review_reports.ps1` 时透传 ACK 参数。

#### `tools/send_release_alert.ps1`

- 上下文状态提取增强：
  - 支持从附加文件读取 `Owner ACK severity`。

### 策略更新

#### `release-records/WEEKLY_REVIEW_GATE_POLICY.json`

- 新增 ACK 门禁阈值：
  - `maxPendingOwnerAcks`
  - `maxOverduePendingOwnerAcks`
  - `minOwnerAckOnTimeRatePercent`
  - `maxCriticalAckMinutes`
  - `failOnOwnerAckSeverity`

### 文档更新

- `release-records/README.md`：补充 ACK 台账、策略、状态与命令示例；
- `RELEASE_GATE_CHECKLIST.md`：补充 ACK 工件、策略与门禁说明；
- `ARCHITECTURE_LAYERING_PLAN.md`：阶段 8（第六批）进度与下一阶段建议更新。

### 阶段结果

- 阶段 8 第六批完成：
  - 责任人 ACK 回执、时效统计、门禁判定与通知上下文联动全部打通；
  - 周复盘责任闭环从“发现问题”升级为“响应时效可度量 + 可约束”。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
  - 结论：成功生成 `WEEKLY_OWNER_ACK_TRACKER.md` 与扩展指标；
- `powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1`
  - 结论：ACK 门禁阈值判定正常；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：看板与周复盘输入已接入 ACK 工件链接；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/non-existent.md" -SkipFullTest -SkipConsistencyCheck -SkipExternalNotification -SkipAlertArchive`
  - 结论：在预期失败路径下可观察到 ACK 工件路径输出；
- `powershell -ExecutionPolicy Bypass -File tools/new_owner_ack_entry.ps1 -Owner "owner-demo" -Severity warning -Status acknowledged -TrackingId "demo-1" -StateFile "release-records/test_owner_ack_state.json"`
  - 结论：ACK 条目写入与状态更新能力正常（测试文件已清理）。

---

## 六十二、阶段 8 第五批（责任人 SLA 与升级策略联动）

### 目标

- 将周复盘 owner 视图升级为可执行的 SLA 监控；
- 将 owner SLA 违约接入周复盘质量门禁；
- 门禁失败通知优先附带 owner 责任上下文，便于值班升级。

### 脚本改造

#### `tools/update_weekly_review_reports.ps1`

- 参数扩展：
  - `-OwnerSlaPolicyFile`（默认 `release-records/WEEKLY_OWNER_SLA_POLICY.json`）
  - `-OwnerSlaAlertFile`（默认 `release-records/WEEKLY_OWNER_SLA_ALERTS.md`）
- 能力扩展：
  - 新增 owner SLA 策略读取与默认策略初始化；
  - 新增 `WEEKLY_OWNER_SLA_ALERTS.md`（含策略快照、触发告警、升级建议）；
  - 在 `WEEKLY_REVIEW_METRICS.json` 新增 `ownerSla` 指标快照；
  - `WEEKLY_REVIEW_SUMMARY.md`/`WEEKLY_REVIEW_OWNER_VIEW.md` 增加 owner SLA 信号摘要。

#### `tools/run_weekly_review_gate.ps1`

- 参数扩展：
  - `-MaxOwnersWithSlaBreach`
  - `-MaxCriticalOwnerSlaBreach`
  - `-FailOnOwnerSlaSeverity`
- 门禁扩展：
  - 读取 `metrics.ownerSla` 并执行 owner SLA 违约阈值判定；
  - 将 owner SLA 阈值与指标快照输出到 `WEEKLY_REVIEW_GATE_RESULT.md`。

#### `tools/run_release_gate.ps1`

- 周门禁失败通知联动：
  - 若存在 `WEEKLY_OWNER_SLA_ALERTS.md`，作为通知上下文优先附带；
  - 新增 owner SLA 报告/策略路径输出。

#### `tools/update_release_reports.ps1`

- 输出联动：
  - 周复盘输入工件列表与看板链接新增 owner SLA 报告/策略；
  - 调用 `update_weekly_review_reports.ps1` 时透传 owner SLA 参数。

### 新增/更新文件

- 新增：`release-records/WEEKLY_OWNER_SLA_POLICY.json`
- 新增（脚本生成）：`release-records/WEEKLY_OWNER_SLA_ALERTS.md`
- 更新：`release-records/WEEKLY_REVIEW_GATE_POLICY.json`（新增 owner SLA 门禁阈值）

### 文档更新

- `release-records/README.md`：补充 owner SLA 报告/策略说明与通知联动说明；
- `RELEASE_GATE_CHECKLIST.md`：补充 owner SLA 报告、策略与执行要点；
- `ARCHITECTURE_LAYERING_PLAN.md`：阶段 8（第五批）进度更新。

### 阶段结果

- 阶段 8 第五批完成：
  - owner 责任维度从“可见”升级为“可门禁”；
  - 周门禁失败通知具备 owner SLA 上下文，升级路径可执行。

### 验证建议

- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
- `powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1`
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md"`

---

## 六十一、阶段 8 第四批（周门禁失败自动通知 + 责任人视图）

### 目标

- 在周复盘质量门禁失败时自动触发外部通知尝试；
- 增加按 owner 的行动项聚合视图，提升责任可见性；
- 将周门禁相关产物统一纳入发版看板与流程出口。

### 脚本改造

#### `tools/send_release_alert.ps1`

- 参数扩展：
  - `-AlertScope`
  - `-AdditionalSummary`
  - `-AdditionalFile`
- 能力扩展：
  - 支持 scope/context 进入消息正文、payload、状态事件；
  - 支持基于附加文件内容提取上下文状态（如 `Gate status`）。

#### `tools/update_weekly_review_reports.ps1`

- 参数扩展：
  - `-OwnerViewFile`（默认 `release-records/WEEKLY_REVIEW_OWNER_VIEW.md`）。
- 能力扩展：
  - 新增 `WEEKLY_REVIEW_OWNER_VIEW.md`；
  - 按 owner 聚合 Total/Open/In-progress/Blocked/Done/Overdue/P0 指标；
  - 输出 owner 维度紧急行动项列表。

#### `tools/run_release_gate.ps1`

- 周门禁失败通知：
  - 当 `run_weekly_review_gate.ps1` 失败时，调用 `send_release_alert.ps1` 触发强制通知尝试；
  - 通知附带 `WEEKLY_REVIEW_GATE_RESULT.md` 上下文。
- 输出补充：
  - 新增 `Weekly owner view` 路径输出。

#### `tools/update_release_reports.ps1`

- 看板链接补充：
  - `WEEKLY_REVIEW_OWNER_VIEW.md`。
- 周复盘输入工件补充：
  - 将 owner 视图纳入周复盘输入工件列表。

### 文档更新

#### `release-records/README.md`

- 增加 `WEEKLY_REVIEW_OWNER_VIEW.md` 说明；
- 增加“周门禁失败自动通知尝试”说明。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.6` 与 `6.10` 增加 owner 视图入口；
- 增加周门禁失败自动通知说明。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 8（第四批）”完成项；
- 下一阶段建议更新为“阶段 8（第五批）：责任人 SLA 与升级策略联动”。

### 阶段结果

- 阶段 8 第四批完成：
  - 周门禁失败自动通知链路打通；
  - owner 责任视图落地；
  - 周门禁产物在门禁输出与看板链接中完成接入。

### 验证建议

- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
  - 预期：生成 `WEEKLY_REVIEW_OWNER_VIEW.md`；
- `powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1`
  - 预期：生成 `WEEKLY_REVIEW_GATE_RESULT.md`；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md"`
  - 预期：周门禁失败场景触发自动通知尝试（需配置通知渠道）。

---

## 六十、阶段 8 第三批（行动项逾期告警 + 周复盘质量门禁）

### 目标

- 为周复盘行动项增加自动逾期告警视图；
- 输出机读指标，支持门禁脚本自动判定；
- 将周复盘质量门禁接入发版门禁流程，并支持强约束开关。

### 新增文件

#### `tools/run_weekly_review_gate.ps1`

- 新增周复盘质量门禁脚本：
  - 读取 `WEEKLY_REVIEW_METRICS.json`；
  - 读取门禁策略 `WEEKLY_REVIEW_GATE_POLICY.json`；
  - 生成门禁结果 `WEEKLY_REVIEW_GATE_RESULT.md`；
  - 返回门禁退出码（通过/失败）。

#### `release-records/WEEKLY_REVIEW_GATE_POLICY.json`

- 新增周复盘门禁策略文件：
  - `maxLatestReviewAgeDays`
  - `maxMissingDecision`
  - `maxMissingConfidence`
  - `maxReviewsWithoutActions`
  - `maxOverdueActions`
  - `maxOverdueP0Actions`
  - `failOnOverdueSeverity`
  - `requireAtLeastOneWeeklyReview`

### 脚本改造

#### `tools/update_weekly_review_reports.ps1`

- 参数扩展：
  - `-OverdueAlertFile`（默认 `release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md`）
  - `-MetricsFile`（默认 `release-records/WEEKLY_REVIEW_METRICS.json`）
  - `-OverdueWarningThreshold` / `-OverdueCriticalThreshold` / `-OverdueP0CriticalThreshold`
- 能力扩展：
  - 新增逾期告警报告 `WEEKLY_REVIEW_OVERDUE_ALERTS.md`；
  - 新增机读指标 `WEEKLY_REVIEW_METRICS.json`；
  - 增强汇总输出（缺失决策/缺失信心/无行动项统计）。

#### `tools/update_release_reports.ps1`

- 看板链接补充：
  - `WEEKLY_REVIEW_OVERDUE_ALERTS.md`
  - `WEEKLY_REVIEW_METRICS.json`
  - `WEEKLY_REVIEW_GATE_POLICY.json`
  - `WEEKLY_REVIEW_GATE_RESULT.md`
- 首次运行无门禁结果时自动初始化 `WEEKLY_REVIEW_GATE_RESULT.md` 占位文件。

#### `tools/run_release_gate.ps1`

- 参数扩展：
  - `-SkipWeeklyReviewQualityGate`
  - `-RequireWeeklyReviewQualityGatePass`
- 流程扩展：
  - 在报告刷新后执行 `run_weekly_review_gate.ps1`；
  - 支持将周复盘质量门禁作为强约束（失败即阻断）。
- 输出扩展：
  - `WEEKLY_REVIEW_OVERDUE_ALERTS.md`
  - `WEEKLY_REVIEW_METRICS.json`
  - `WEEKLY_REVIEW_GATE_POLICY.json`
  - `WEEKLY_REVIEW_GATE_RESULT.md`

### 文档更新

#### `release-records/README.md`

- 增加周复盘逾期告警/指标/门禁策略/门禁结果说明；
- 增加 `tools/run_weekly_review_gate.ps1` 命令与强约束示例。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.6` 与 `6.10` 补充周复盘逾期告警、指标快照与门禁产物；
- 增加周复盘质量门禁命令与 `run_release_gate` 强约束参数说明。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 8（第三批）”完成项；
- 下一阶段建议更新为“阶段 8（第四批）：门禁失败自动通知 + 责任人视图”。

### 阶段结果

- 阶段 8 第三批完成：
  - 行动项逾期告警落地；
  - 周复盘质量门禁落地；
  - 发版门禁可选择将周复盘质量门禁作为强约束。

### 验证建议

- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
  - 预期：生成 `WEEKLY_REVIEW_OVERDUE_ALERTS.md` 与 `WEEKLY_REVIEW_METRICS.json`；
- `powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1`
  - 预期：生成 `WEEKLY_REVIEW_GATE_RESULT.md` 并输出门禁结果；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -RequireWeeklyReviewQualityGatePass`
  - 预期：周复盘质量门禁失败时阻断发版门禁。

---

## 五十九、阶段 8 第二批（周复盘自动汇总 + 行动项追踪台账）

### 目标

- 将周复盘结论从“手工分散记录”升级为“自动聚合视图”；
- 建立跨周行动项统一台账，支持状态与逾期追踪；
- 提供标准化复盘记录生成脚本，降低填写门槛与格式漂移。

### 新增文件

#### `tools/update_weekly_review_reports.ps1`

- 新增周复盘汇总脚本：
  - 扫描 `release-records/weekly-reviews/` 与 `release-records/retrospectives/`；
  - 自动生成 `release-records/WEEKLY_REVIEW_SUMMARY.md`；
  - 自动生成 `release-records/WEEKLY_ACTION_TRACKER.md`；
  - 自动聚合决策分布、复盘条数、行动项状态与逾期计数。

#### `tools/new_weekly_review_record.ps1`

- 新增周复盘记录生成脚本：
  - 基于 `WEEKLY_REVIEW_OUTPUT_TEMPLATE.md` 生成周复盘记录；
  - 自动回填 `Week window`、`Review completed at`、关联输入/归档路径；
  - 默认输出到 `release-records/weekly-reviews/`。

#### `tools/new_alert_retrospective_record.ps1`

- 新增异常复盘记录生成脚本：
  - 基于 `ALERT_RETROSPECTIVE_TEMPLATE.md` 生成复盘记录；
  - 自动回填 `Retrospective ID`、`Review date` 与关联路径；
  - 默认输出到 `release-records/retrospectives/`。

#### `release-records/weekly-reviews/README.md`

- 新增周复盘目录说明与推荐流程。

#### `release-records/retrospectives/README.md`

- 新增异常复盘目录说明与推荐流程。

### 模板更新

#### `release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`

- `Action Items` 表新增 `Status` 列（`open/in_progress/done/blocked`）。

#### `release-records/ALERT_RETROSPECTIVE_TEMPLATE.md`

- `Actions` 表新增 `Status` 列（`open/in_progress/done/blocked`）。

### 脚本接入改造

#### `tools/update_release_reports.ps1`

- 在主报告更新后自动调用 `update_weekly_review_reports.ps1`；
- `RELEASE_DASHBOARD.md` 报告链接补充：
  - `WEEKLY_REVIEW_SUMMARY.md`
  - `WEEKLY_ACTION_TRACKER.md`。

#### `tools/run_release_gate.ps1`

- 门禁刷新报告后自动调用周复盘汇总脚本；
- 门禁输出新增：
  - `Weekly review summary`
  - `Weekly action tracker`。

### 文档更新

#### `release-records/README.md`

- 新增周复盘汇总与行动项台账说明；
- 新增三条脚本命令（复盘记录生成、异常复盘生成、汇总刷新）。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.10` 增加周复盘汇总与行动项台账入口；
- 增加相关命令示例与执行说明。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 8（第二批）”完成项；
- 下一阶段建议更新为“阶段 8（第三批）：复盘行动项逾期告警 + 周复盘质量门禁”。

### 阶段结果

- 阶段 8 第二批完成：
  - 周复盘结论自动汇总落地；
  - 行动项追踪台账落地；
  - 复盘记录生成脚本落地并接入现有报告/门禁流程。

### 验证建议

- `powershell -ExecutionPolicy Bypass -File tools/new_weekly_review_record.ps1 -Version "v0.1.0-stage8b2" -Reviewer "qa" -DryRun`
  - 预期：输出周复盘记录目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/new_alert_retrospective_record.ps1 -RetrospectiveId "stage8b2" -Facilitator "owner" -DryRun`
  - 预期：输出异常复盘记录目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1`
  - 预期：生成/更新 `WEEKLY_REVIEW_SUMMARY.md` 与 `WEEKLY_ACTION_TRACKER.md`；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -SkipFullTest`
  - 预期：门禁输出包含周复盘汇总与行动项台账路径。

---

## 五十八、阶段 8 第一批（告警归档 + 复盘模板 + 周复盘输入输出规范）

### 目标

- 为每次门禁运行沉淀可追溯的告警快照归档；
- 建立“周复盘输入 -> 周复盘输出 -> 异常复盘”的模板化闭环；
- 将归档动作接入发版门禁默认流程，减少手工遗漏。

### 新增文件

#### `tools/archive_release_alerts.ps1`

- 新增告警归档脚本：
  - 读取 `DECISION_HINT.md`、`RISK_ANOMALY_ALERTS.md`、`ALERT_NOTIFICATION_STATE.json`；
  - 生成归档快照文件到 `release-records/alert-archives/`；
  - 自动重建 `release-records/ALERT_ARCHIVE_INDEX.md`。

#### `release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`

- 新增周复盘输出模板：
  - 周决策、Top 风险、阈值调优结论、行动项与下周重点。

#### `release-records/ALERT_RETROSPECTIVE_TEMPLATE.md`

- 新增异常复盘模板：
  - 事件摘要、时间线、根因分析、行动项、验证计划。

#### `release-records/alert-archives/README.md`

- 新增归档目录说明：
  - 命名规范、最小内容、索引文件说明。

### 脚本改造

#### `tools/update_release_reports.ps1`

- 新增参数：
  - `-WeeklyReviewInputFile`
  - `-AlertArchiveIndexFile`
- 能力扩展：
  - 生成 `release-records/WEEKLY_REVIEW_INPUT.md`（周复盘输入快照）；
  - 初始化 `ALERT_ARCHIVE_INDEX.md` 占位内容（首次运行无归档时）；
  - 在 `RELEASE_DASHBOARD.md` 报告链接补充：
    - `WEEKLY_REVIEW_INPUT.md`
    - `WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`
    - `ALERT_RETROSPECTIVE_TEMPLATE.md`
    - `ALERT_ARCHIVE_INDEX.md`。

#### `tools/run_release_gate.ps1`

- 参数扩展：
  - `-SkipAlertArchive`
- 能力扩展：
  - 门禁完成后默认调用 `archive_release_alerts.ps1` 生成告警归档；
  - 支持通过 `-SkipAlertArchive` 临时跳过归档；
  - 门禁输出新增周复盘与归档相关文件路径提示。

### 文档更新

#### `release-records/README.md`

- 推荐流程加入“告警归档快照”步骤；
- 新增“告警归档与周复盘”章节与执行命令。

#### `RELEASE_GATE_CHECKLIST.md`

- 新增 `6.10`“告警归档与周复盘输入输出”；
- 补充归档脚本与 `-SkipAlertArchive` 使用示例。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 8（第一批）”完成项；
- 下一阶段建议更新为“阶段 8（第二批）：周复盘结论自动汇总 + 行动项追踪台账”。

### 阶段结果

- 阶段 8 第一批完成：
  - 告警快照归档能力落地；
  - 周复盘输入输出模板落地；
  - 归档流程接入门禁默认执行路径。

### 验证建议

- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 预期：生成/更新 `WEEKLY_REVIEW_INPUT.md` 与看板新链接；
- `powershell -ExecutionPolicy Bypass -File tools/archive_release_alerts.ps1 -ReleaseRecordPath "release-records/<your-record>.md"`
  - 预期：生成快照并更新 `ALERT_ARCHIVE_INDEX.md`；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -SkipFullTest`
  - 预期：门禁完成后自动执行告警归档（不加 `-SkipAlertArchive` 时）。

---

## 五十七、阶段 7 第二批（通知去重 + 静默窗口 + 升级矩阵）

### 目标

- 为外部告警通知增加去重与静默窗口策略，降低噪声；
- 持久化通知发送/抑制状态，便于追溯与调参；
- 补齐值班轮值升级矩阵模板，完善值班治理资料。

### 新增文件

#### `release-records/ALERT_NOTIFICATION_STATE.json`

- 新增通知状态文件：
  - 最近发送指纹记录；
  - 通知事件历史（发送/抑制原因）；
  - 当前策略快照（去重窗口、静默窗口）。

#### `release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md`

- 新增轮值与升级矩阵模板：
  - L1/L2/L3/L4 责任角色；
  - 分级触发条件与 SLA；
  - 通知模式与策略映射建议。

### 脚本改造

#### `tools/send_release_alert.ps1`

- 参数扩展：
  - `-NotificationStateFile`
  - `-ForceNotify`
- 策略能力扩展（读取 `ALERT_NOTIFICATION_POLICY.json`）：
  - `dedupWindowMinutes`
  - `stateMaxEntries`
  - `quietHours.enabled/start/end/allowCriticalDuringQuietHours`
- 行为增强：
  - 同指纹告警在去重窗口内自动抑制；
  - 静默窗口内默认抑制，critical 信号可按策略穿透；
  - 每次执行写入 `ALERT_NOTIFICATION_STATE.json`；
  - `-DryRun` 输出“会发送/会抑制”判定与原因。

#### `tools/run_release_gate.ps1`

- 参数扩展：
  - `-ForceExternalNotification`
- 通知调用透传：
  - 将 `-ForceExternalNotification` 透传至 `send_release_alert.ps1 -ForceNotify`；
- 门禁输出补充：
  - `ALERT_NOTIFICATION_STATE.json`
  - `ONCALL_ESCALATION_MATRIX_TEMPLATE.md`

#### `tools/update_release_reports.ps1`

- 看板链接补充：
  - `ALERT_NOTIFICATION_STATE.json`
  - `ONCALL_ESCALATION_MATRIX_TEMPLATE.md`

### 配置与文档更新

#### `release-records/ALERT_NOTIFICATION_POLICY.json`

- 增加策略字段：
  - `dedupWindowMinutes`
  - `stateMaxEntries`
  - `quietHours`（enabled/start/end/allowCriticalDuringQuietHours）。

#### `release-records/README.md`

- 增加通知状态文件说明；
- 补充去重窗口、静默窗口配置说明；
- 增加 `ForceNotify` 预演命令示例；
- 增加升级矩阵模板入口。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.9` 增加通知状态与升级矩阵入口；
- 增加去重/静默窗口策略说明与 `ForceNotify` 命令示例。

#### `RELEASE_ONCALL_SOP.md`

- 增加对升级矩阵模板的引用。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 7（第二批）”完成项；
- 下一阶段建议切换为“阶段 8（第一批）：告警归档与复盘模板”。

### 阶段结果

- 阶段 7 第二批完成：
  - 通知去重与静默窗口策略落地；
  - 通知状态可追溯；
  - 值班升级矩阵模板落地。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/send_release_alert.ps1 -EmailTo "owner@example.com" -NotifyMode always -ForceNotify -DryRun`
  - 结论：DryRun 正常输出通知判定与预览内容；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：报告链路正常，新增链接可见；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -?`
  - 结论：门禁脚本参数解析正常（含强制通知参数）。

---

## 五十六、阶段 7 第一批（外部通知接入 + 值班 SOP）

### 目标

- 将风险异常告警对接到外部通知通道（Webhook / 邮件草稿）；
- 提供可配置的通知策略，避免默认误触发；
- 沉淀值班处置 SOP，统一告警后的响应动作。

### 新增文件

#### `tools/send_release_alert.ps1`

- 新增外部通知脚本：
  - 读取 `DECISION_HINT.md` 与 `RISK_ANOMALY_ALERTS.md`；
  - 支持 `NotifyMode`：
    - `always`
    - `on_anomaly`
    - `on_hold_or_high_risk`
  - 支持 Webhook 推送；
  - 支持邮件草稿（调用 `tools/open_mail_with_attachment.ps1`）。
- 默认读取通知策略文件：
  - `release-records/ALERT_NOTIFICATION_POLICY.json`
- 支持 `-DryRun` 预演。

#### `release-records/ALERT_NOTIFICATION_POLICY.json`

- 新增通知策略配置：
  - `enabled`
  - `notifyMode`
  - `webhookUrl`
  - `emailTo`
  - `subjectPrefix`
  - `emailAttachmentPath`

#### `RELEASE_ONCALL_SOP.md`

- 新增发版告警值班 SOP：
  - T+10/T+30 处置动作；
  - 升级策略（P0/P1/P2）；
  - 关闭条件与常用命令。

### 脚本改造

#### `tools/run_release_gate.ps1`

- 参数扩展：
  - `-NotifyWebhookUrl`
  - `-NotifyEmailTo`
  - `-NotifyMode`
  - `-SkipExternalNotification`
- 门禁完成后可选触发外部通知；
- 门禁输出补充风险异常与风险历史入口（第十四批基础上保持）。

### 文档更新

#### `release-records/README.md`

- 增加通知策略说明与通知命令示例；
- 明确通知默认关闭（`enabled=false`）。

#### `RELEASE_GATE_CHECKLIST.md`

- 新增 `6.9`“外部告警通知与值班处置”；
- 补充通知命令示例与 SOP 入口。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 7（第一批）”完成项；
- 下一阶段建议更新为“阶段 7（第二批）：通知去重 + 静默窗口 + 轮值升级矩阵”。

### 阶段结果

- 阶段 7 第一批完成：
  - 外部通知能力落地（Webhook + 邮件草稿）；
  - 通知策略可配置且默认安全关闭；
  - 值班 SOP 落地，形成告警闭环流程。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/send_release_alert.ps1 -DryRun`
  - 结论：成功输出预演通知内容；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：报告链路正常，通知脚本读取依赖文件正常；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -?`
  - 结论：门禁脚本参数解析正常（含通知参数）。

---

## 五十五、阶段 6 第十四批（风险历史序列 + 环比告警）

### 目标

- 将风险评分结果持久化为历史序列，支持连续趋势观测；
- 输出周环比、版本环比、运行环比，识别风险突变；
- 在报表与门禁入口中补齐风险异常告警视图。

### 脚本改造

#### `tools/update_release_reports.ps1`

- 参数扩展：
  - 新增 `-RiskHistoryFile`（默认 `release-records/RISK_SCORE_HISTORY.json`）；
  - 新增 `-RiskAnomalyFile`（默认 `release-records/RISK_ANOMALY_ALERTS.md`）；
  - 新增风险异常阈值参数：
    - `-RiskHistoryMaxEntries`
    - `-RiskSpikeThreshold`
    - `-WeeklyRiskDeltaAlertThreshold`
    - `-VersionRiskDeltaAlertThreshold`
- 能力新增：
  - 将每次运行的风险评分写入 `RISK_SCORE_HISTORY.json`；
  - 计算并输出：
    - 当前周均风险与上一周均风险；
    - 最新版本均风险与上一版本均风险；
    - 相邻运行风险分变化；
  - 基于阈值触发异常告警并生成 `RISK_ANOMALY_ALERTS.md`。
- 报告增强：
  - `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md`、`DECISION_HINT.md`、`RELEASE_DASHBOARD.md`、`TUNING_SUGGESTIONS.md`
  - 以上报告均补充风险历史与异常告警信息。

#### `tools/run_release_gate.ps1`

- 门禁输出新增：
  - `Risk anomaly alerts: .../RISK_ANOMALY_ALERTS.md`
  - `Risk score history: .../RISK_SCORE_HISTORY.json`

### 文档更新

#### `release-records/README.md`

- “日报与趋势”补充 `RISK_ANOMALY_ALERTS.md` 与 `RISK_SCORE_HISTORY.json`；
- “风险评分规则”补充周环比/版本环比/运行环比说明。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.6` 补充风险异常与风险历史入口；
- 明确风险评分输出包含多维环比指标。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 6（第十四批）”完成项；
- 下一阶段建议更新为阶段 7（第一批）：外部通知 + 值班处置 SOP。

### 阶段结果

- 阶段 6 第十四批完成：
  - 风险评分具备历史序列能力；
  - 风险突变告警能力落地；
  - 报表与门禁可直接查看风险历史与异常状态。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：新增 `RISK_SCORE_HISTORY.json` 与 `RISK_ANOMALY_ALERTS.md` 成功生成；
- 0 记录场景：
  - 结论：风险分、环比指标与异常告警输出占位内容，不阻塞报告生成；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -?`
  - 结论：脚本参数解析正常，门禁输出路径已补齐。

---

## 五十四、阶段 6 第十三批（策略差异报告 + 风险评分接入）

### 目标

- 产出可追踪的策略差异报告，明确“基线策略 -> 当前策略”的变更影响；
- 建立统一风险评分规则（`0-100`），补充阈值告警之外的量化判断；
- 将风险分与策略差异接入日报/趋势/决策提示/看板。

### 脚本改造

#### `tools/update_release_reports.ps1`

- 参数扩展：
  - 新增 `-PolicyDiffFile`（默认 `release-records/POLICY_CHANGE_DIFF.md`）。
- 新增策略差异报告能力：
  - 自动读取最新 `policy-change-review-*.md` 与 `tuning-comparison-*.md`；
  - 生成 `release-records/POLICY_CHANGE_DIFF.md`；
  - 输出阈值字段差异表（Baseline/Current/Delta/Status/Weight）；
  - 输出策略影响分（`policyImpactScore`）与规则说明。
- 新增风险评分规则（`v1`）：
  - 分项：告警强度、失败率、连续失败、当日失败/待定、critical 连续运行、策略影响分；
  - 统一产出：
    - `riskScore`（0-100）
    - `riskLevelByScore`
    - `riskLevel`（结合告警硬约束与评分等级）。
- 报告增强：
  - `INDEX.md` 增加 Risk Scoring Snapshot；
  - `DAILY_SUMMARY.md` 增加 Risk Scoring；
  - `TREND_REPORT.md` 增加 Risk Scoring；
  - `DECISION_HINT.md` 增加 Risk Scoring 与 Policy Diff Snapshot；
  - `RELEASE_DASHBOARD.md` 增加 Risk Scoring 分解；
  - `TUNING_SUGGESTIONS.md` 增加 risk score 与 policy diff 视角。

#### `tools/new_policy_change_review_record.ps1`

- 新增基线阈值 metadata：
  - `Baseline Threshold Consecutive Fail`
  - `Baseline Threshold Failure Rate Percent`
  - `Baseline Threshold Failure Rate Window`
  - `Baseline Threshold Min Samples`
  - `Baseline Threshold Daily Fail`
  - `Baseline Threshold Daily Pending`
  - `Baseline Warning Escalation Runs`
  - `Baseline Hold Critical Runs`
- 为后续策略差异自动比对提供稳定解析源。

#### `tools/run_release_gate.ps1`

- 门禁输出新增：
  - `Policy change diff report: .../POLICY_CHANGE_DIFF.md`

### 文档更新

#### `release-records/README.md`

- “日报与趋势”章节新增 `POLICY_CHANGE_DIFF.md`；
- 新增“风险评分规则”说明（评分口径与适用边界）。

#### `RELEASE_GATE_CHECKLIST.md`

- `6.6` 新增策略差异报告入口；
- 补充风险评分（0-100）在发版判断中的辅助作用说明。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 6（第十三批）”完成项；
- 下一阶段建议更新为“第十四批：风险评分历史序列 + 周环比/版本环比 + 异常突变告警”。

### 阶段结果

- 阶段 6 第十三批完成：
  - 策略差异报告落地；
  - 风险评分规则落地；
  - 报表与门禁入口完成联动。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/new_policy_change_review_record.ps1 -Version "v0.1.0-stage13" -ChangeReason "stage13 dryrun" -DryRun`
  - 结论：脚本可执行，输出预期目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：成功生成/更新 `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md`、`DECISION_HINT.md`、`RELEASE_DASHBOARD.md`、`TUNING_SUGGESTIONS.md`、`POLICY_CHANGE_DIFF.md`；
- 空数据场景校验：
  - `riskScore=0/100`、`policyImpactScore=0`、`POLICY_CHANGE_DIFF.md` 正常输出占位内容。

---

## 五十三、阶段 6 第十二批（策略治理记录机检接入）

### 目标

- 将“策略评审记录 + 调优前后对比记录”纳入一致性校验脚本；
- 为门禁提供可选治理校验开关与强约束参数；
- 在文档中补齐治理强校验命令，形成可执行闭环。

### 脚本改造

#### `tools/validate_release_records.ps1`

- 参数扩展：
  - 新增目录参数：
    - `-PolicyReviewDir`（默认 `release-records/policy-reviews`）
    - `-TuningComparisonDir`（默认 `release-records/tuning-comparisons`）
  - 新增治理校验参数：
    - `-CheckPolicyGovernance`
    - `-RequirePolicyReview`
    - `-RequireTuningComparison`
- 能力新增：
  - 按 `Version` 关联并校验策略评审记录；
  - 按 `Version` 关联并校验调优前后对比记录；
  - 校验记录 metadata 完整性、章节完整性、版本一致性；
  - 校验对比记录中的 `Related Review Record` 引用有效性；
  - 校验治理记录中的关键引用文件路径可解析。

#### `tools/run_release_gate.ps1`

- 参数扩展并透传到一致性校验：
  - `-CheckPolicyGovernance`
  - `-RequirePolicyReview`
  - `-RequireTuningComparison`
- 保持默认行为不变：未开启治理参数时，不强制策略治理记录。

### 文档更新

#### `RELEASE_GATE_CHECKLIST.md`

- 在 `6.8` 一致性校验说明中补充治理校验开关说明；
- 增加策略调优强约束示例命令（含 `-RequirePolicyReview` 与 `-RequireTuningComparison`）。

#### `release-records/README.md`

- 在“一致性校验”章节补充治理校验参数语义与使用场景。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 执行进度快照新增“阶段 6（第十二批）”完成项；
- 下一阶段建议更新为“第十三批：策略变更 diff 报告 + 风险评分规则接入日报”。

### 阶段结果

- 阶段 6 第十二批完成：
  - 策略治理记录纳入机检范围；
  - 门禁支持治理校验开关透传；
  - 文档具备治理强约束执行指引。

### 验证结果

- 基础校验：
  - `powershell -ExecutionPolicy Bypass -File tools/validate_release_records.ps1`
  - 结论：脚本可执行，在 0 记录场景正常跳过。
- 强约束反例验证（缺失治理记录）：
  - `validate_release_records.ps1 -CheckPolicyGovernance -RequirePolicyReview -RequireTuningComparison`
  - 结论：正确报错（缺失 policy-reviews / tuning-comparisons 目录）。
- 强约束正例验证（补齐治理记录后）：
  - 生成临时 `smoke-record` + `policy-change-review` + `tuning-comparison`；
  - 再次执行强约束校验；
  - 结论：errors=0（仅保留未强制的 traceability warning）。
- 验证完成后清理临时验证记录文件。

---

## 五十二、阶段 6 第十一批（策略评审模板 + 回滚规则 + 前后对比记录）

### 目标

- 为阈值策略调优建立“先评审、可回滚、可对比”的治理闭环；
- 提供可执行脚本，降低策略变更记录的人工成本；
- 将治理入口接入门禁文档与发版输出，避免直接裸改策略文件。

### 新增文件

#### `release-records/POLICY_CHANGE_REVIEW_TEMPLATE.md`

- 新增策略变更评审模板；
- 固定记录项包含：变更原因、基线指标、验证计划、回滚条件与评审结论。

#### `release-records/POLICY_ROLLBACK_RULES.md`

- 新增策略回滚规则；
- 明确回滚触发条件、执行步骤、回滚后验证清单与记录要求。

#### `release-records/TUNING_BEFORE_AFTER_TEMPLATE.md`

- 新增调优前后对比模板；
- 用于记录阈值调整前后决策码/风险等级/关键指标变化。

#### `tools/new_policy_change_review_record.ps1`

- 新增评审记录生成脚本；
- 自动读取 `ALERT_POLICY.json` 与 `DECISION_HINT.md`，预填基线阈值与决策快照；
- 支持 `-DryRun` / `-OpenFile`，输出到 `release-records/policy-reviews/`。

#### `tools/new_tuning_comparison_record.ps1`

- 新增前后对比记录生成脚本；
- 自动读取 `DECISION_HINT.md` 预填调优前指标；
- 支持关联评审记录 `-RelatedReviewRecord`，输出到 `release-records/tuning-comparisons/`。

### 脚本改造

#### `tools/update_release_reports.ps1`

- 在 `TUNING_SUGGESTIONS.md` 中新增治理下一步提示：
  - 先生成策略评审记录；
  - 调优后生成前后对比记录。
- 在 `RELEASE_DASHBOARD.md` 的报告导航中补充：
  - `POLICY_CHANGE_REVIEW_TEMPLATE.md`
  - `POLICY_ROLLBACK_RULES.md`
  - `TUNING_BEFORE_AFTER_TEMPLATE.md`

#### `tools/run_release_gate.ps1`

- 门禁输出新增治理入口路径：
  - 策略评审模板；
  - 回滚规则；
  - 调优前后对比模板。

### 文档更新

#### `release-records/README.md`

- 在推荐流程中增加“策略调整先评审、再对比”的步骤；
- 新增“策略变更评审与前后对比”章节，给出两条生成命令。

#### `RELEASE_GATE_CHECKLIST.md`

- 新增 `6.7`“策略变更评审与回滚规则（阈值调优必做）”；
- 将一致性校验章节顺延为 `6.8`，保持编号连续。

#### `ARCHITECTURE_LAYERING_PLAN.md`

- 进度快照新增“阶段 6（第十一批）”完成项；
- 下一阶段建议更新为“第十二批：将评审/对比记录接入一致性校验脚本”。

### 阶段结果

- 阶段 6 第十一批完成：
  - 策略治理三模板落地；
  - 两个记录生成脚本落地并可执行；
  - 门禁与报告已暴露治理入口，具备流程约束基础。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/new_policy_change_review_record.ps1 -Version "v0.1.0-stage11" -ChangeReason "stage11 validation" -DryRun`
  - 结论：成功输出评审记录目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/new_tuning_comparison_record.ps1 -Version "v0.1.0-stage11" -DryRun`
  - 结论：成功输出前后对比记录目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：六类报告均成功生成，新增治理入口内容可见。

---

## 五十一、阶段 6 第十批（发布看板与阈值调优建议）

### 目标

- 将告警与决策信息聚合到单页看板，降低发布前信息检索成本；
- 自动生成阈值调优建议，给出可执行的策略调整参考；
- 在门禁输出中补充看板与调优报告入口。

### 脚本改造

#### `tools/update_release_reports.ps1`

- 在原有四类报告基础上新增两类产物：
  - `release-records/RELEASE_DASHBOARD.md`
  - `release-records/TUNING_SUGGESTIONS.md`
- 看板能力：
  - 汇总决策码、风险等级、核心指标与最近记录；
  - 提供报告导航（Index/Daily/Trend/Decision/Tuning）。
- 调优建议能力：
  - 基于当前窗口失败率、连续失败、当日 pending/fail 状态生成建议；
  - 输出建议策略片段示例（JSON）。

#### `tools/run_release_gate.ps1`

- 在门禁完成后新增输出：
  - `Release dashboard: .../RELEASE_DASHBOARD.md`
  - `Release tuning suggestions: .../TUNING_SUGGESTIONS.md`
- 保持原有 `Decision code` / `Risk level` 输出。

### 文档更新

#### `release-records/README.md`

- 增加看板与调优建议文件说明；
- 增加策略文件说明（`ALERT_POLICY.json` / `ALERT_STATE.json`）。

#### `RELEASE_GATE_CHECKLIST.md`

- 在“发布日报与趋势统计”中补齐看板与调优建议说明；
- 保持阈值参数与策略文件的操作入口说明。

### 阶段结果

- 阶段 6 第十批完成：
  - 发布看板能力落地；
  - 阈值调优建议能力落地；
  - 门禁输出可直接跳转到看板与调优报告。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：成功生成 `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md`、`DECISION_HINT.md`、`RELEASE_DASHBOARD.md`、`TUNING_SUGGESTIONS.md`；
- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.1.0-stage10" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：记录生成后自动刷新全部六类报告；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest`
  - 结论：门禁通过，终端输出 Decision + Dashboard + Tuning 报告入口；
- 清理临时记录后回归：
  - 6 类报告在 0 记录场景下正常输出占位内容。

---

## 五十、阶段 6 第九批（策略化告警与自动升级）

### 目标

- 支持按环境/渠道维度进行告警阈值配置（`debug/release` + 设备分组）；
- 为告警增加“连续触发自动升级”策略；
- 统一报告生成脚本入口，降低维护复杂度。

### 新增文件

#### `release-records/ALERT_POLICY.json`

- 新增告警策略配置文件：
  - `defaultThresholds`（全局默认阈值）；
  - `buildTypeOverrides`（按 `debug/release` 覆盖）；
  - `deviceGroupRules`（按设备匹配规则覆盖，如 emulator/physical）；
  - `escalationPolicy`（告警升级策略阈值）。

#### `release-records/ALERT_STATE.json`

- 新增告警状态文件，用于保存：
  - 连续告警运行次数；
  - 连续 critical 运行次数；
  - 各规则连续触发次数（`ruleStreaks`）。

### 脚本改造

#### `tools/update_release_reports.ps1`（新增）

- 新增统一报告脚本（替代历史索引脚本调用入口）：
  - 扫描并聚合发布记录；
  - 读取 `ALERT_POLICY.json` 并按 buildType/deviceGroup 选择阈值；
  - 读取/更新 `ALERT_STATE.json`，实现 warning->critical 自动升级；
  - 输出四类报告：
    - `release-records/INDEX.md`
    - `release-records/DAILY_SUMMARY.md`
    - `release-records/TREND_REPORT.md`
    - `release-records/DECISION_HINT.md`

#### `tools/new_release_smoke_record.ps1`

- 将索引刷新入口切换为 `tools/update_release_reports.ps1`。

#### `tools/run_release_gate.ps1`

- 将门禁后报告刷新入口切换为 `tools/update_release_reports.ps1`；
- 保持门禁后输出 `Decision code` 与 `Risk level`。

### 文档更新

#### `release-records/README.md`

- 更新索引刷新命令为 `tools/update_release_reports.ps1`；
- 增加决策码说明（`hold_release` / `cautious_release` / `continue_release`）；
- 增加阈值参数说明与策略化配置入口说明。

#### `RELEASE_GATE_CHECKLIST.md`

- 将索引刷新命令与阈值自定义示例切换为 `tools/update_release_reports.ps1`；
- 保持“日报 + 趋势 + 决策提示”联动说明。

### 阶段结果

- 阶段 6 第九批完成：
  - 告警阈值可按 buildType/deviceGroup 配置；
  - 告警升级可跨次运行自动累积；
  - 报告生成流程统一收口到 `update_release_reports.ps1`。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1`
  - 结论：四类报告均可正常生成；
- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.9-stage9" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：记录生成后自动刷新四类报告；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest`
  - 结论：门禁通过，终端输出决策提示；
- 清理临时记录后回归：
  - 四类报告在 0 记录场景下正常输出。

---

## 四十九、阶段 6 第八批（阈值告警与发版决策提示）

### 目标

- 在日报/趋势基础上加入可配置阈值告警；
- 产出统一“发版决策提示”文件，降低人工判断成本；
- 将决策提示接入发版门禁输出，形成可见反馈。

### 脚本改造

#### `tools/update_release_record_index.ps1`

- 新增阈值参数：
  - `-ConsecutiveFailThreshold`（默认 `2`）；
  - `-FailureRateThresholdPercent`（默认 `50`）；
  - `-FailureRateWindowSize`（默认 `5`）；
  - `-MinSamplesForFailureRate`（默认 `3`）；
  - `-DailyFailThreshold`（默认 `1`）；
  - `-DailyPendingThreshold`（默认 `1`）。
- 新增告警评估与决策结果：
  - 关键告警：连续失败超阈值、窗口失败率超阈值；
  - 预警告警：当日失败数/待定数超阈值；
  - 决策码：`hold_release` / `cautious_release` / `continue_release`。
- 新增输出文件：
  - `release-records/DECISION_HINT.md`（决策码、风险等级、建议动作、触发告警、规则快照）。
- 扩展原报告内容：
  - `DAILY_SUMMARY.md` 增加 Decision Hint 与 Triggered Alerts；
  - `TREND_REPORT.md` 增加 Decision Hint、Alert Rules Snapshot、Triggered Alerts。

#### `tools/run_release_gate.ps1`

- 在执行索引刷新后读取并输出 `DECISION_HINT.md` 中的：
  - `Decision code`
  - `Risk level`
- 让门禁流程终端输出直接展示发版决策提示。

### 文档更新

#### `release-records/README.md`

- 增加 `DECISION_HINT.md` 说明；
- 增加决策码语义说明（`hold/cautious/continue`）；
- 增加阈值参数说明，便于按团队策略调整。

#### `RELEASE_GATE_CHECKLIST.md`

- 在“发布日报与趋势统计”中增加决策码说明；
- 补充阈值参数自定义命令示例。

### 阶段结果

- 阶段 6 第八批完成：
  - 阈值告警能力落地；
  - 发版决策提示文件落地；
  - 门禁输出可直接看到决策码与风险等级。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_release_record_index.ps1`
  - 结论：成功生成/更新 `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md`、`DECISION_HINT.md`；
- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.8-stage8" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：`daily-pending` 告警触发，决策码变为 `cautious_release`；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest`
  - 结论：门禁通过且终端输出 `Decision code` 与 `Risk level`；
- 回归验证（清理临时记录后）：
  - 决策码回落为 `continue_release`，报告输出正常。

---

## 四十八、阶段 6 第七批（发布日报与跨版本趋势统计）

### 目标

- 基于现有发版索引自动生成“当日发布摘要”；
- 增加跨版本趋势统计，便于识别发布质量走势；
- 不增加新操作负担，复用现有索引刷新入口自动产出报告。

### 脚本改造

#### `tools/update_release_record_index.ps1`

- 在原有 `INDEX.md` 生成基础上扩展两个报告输出：
  - `release-records/DAILY_SUMMARY.md`：
    - 当日记录总数；
    - 当日 `passed/failed/pending` 统计；
    - 当日记录清单（版本、构建类型、门禁结果、失败步骤、文件路径）。
  - `release-records/TREND_REPORT.md`：
    - 全量总览统计；
    - 按版本趋势（总数/通过/失败/待定/最新构建时间）；
    - 最近 7 天趋势；
    - 失败步骤分布（从 `Gate Failure Step` 聚合）。
- 兼容空数据场景（无记录时输出占位行，不报错）。

### 文档更新

#### `release-records/README.md`

- 新增“日报与趋势”章节：
  - `release-records/DAILY_SUMMARY.md`
  - `release-records/TREND_REPORT.md`
- 说明由 `update_release_record_index.ps1` 自动生成。

#### `RELEASE_GATE_CHECKLIST.md`

- 新增“发布日报与趋势统计”小节；
- 明确日报/趋势报告由索引脚本自动生成，可作为发版前快速观察面板。

### 阶段结果

- 阶段 6 第七批完成：
  - 发版日报能力落地；
  - 跨版本趋势统计能力落地；
  - 全部接入现有自动流程，无需新增独立人工步骤。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/update_release_record_index.ps1`
  - 结论：成功生成 `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md`；
- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.7-stage7" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：生成记录后自动刷新三类报告；
- 回归验证（清理临时记录后）：
  - 三类报告均可在“0 记录”场景下正常输出占位内容。

---

## 四十七、阶段 6 第六批（一致性校验与失败处置手册）

### 目标

- 在发版前补齐“验收记录 + 回溯清单”的一致性校验能力；
- 将回溯清单生成流程脚本化，降低手工维护成本；
- 沉淀常见失败场景处置手册，统一失败处理动作。

### 新增文件

#### `tools/validate_release_records.ps1`

- 新增发版记录一致性校验脚本：
  - 支持校验单条记录（`-ReleaseRecordPath`）或全量记录；
  - 校验 metadata 完整性（Version/Gate Result/Gate Executed At 等）；
  - 校验门禁字段逻辑（`passed/failed/pending`）；
  - 校验关键章节存在性（`## 1` / `## 2` / `## 6`）；
  - 校验回溯清单关联（支持 `-RequireTraceability` 强制要求）。

#### `tools/new_release_traceability_record.ps1`

- 新增回溯清单生成脚本：
  - 从验收记录读取 metadata；
  - 基于 `RELEASE_TRACEABILITY_TEMPLATE.md` 生成回溯文件；
  - 输出到 `release-records/traceability/`；
  - 文件命名：`traceability-<version>-<yyyymmdd-HHmmss>.md`。

#### `release-records/traceability/README.md`

- 新增回溯清单目录说明：
  - 命名规范；
  - 生成命令；
  - 归档建议。

#### `RELEASE_FAILURE_PLAYBOOK.md`

- 新增发布失败处置手册：
  - 失败分级（P0/P1/P2）；
  - 常见失败场景与修复路径；
  - 失败后最小记录要求；
  - 放行规则。

### 脚本接入改造

#### `tools/run_release_gate.ps1`

- 新增参数：
  - `-SkipConsistencyCheck`：跳过一致性校验；
  - `-RequireTraceability`：一致性校验时强制要求回溯清单存在；
- 门禁完成后自动执行 `validate_release_records.ps1`（默认启用）。

### 文档更新

#### `release-records/README.md`

- 将流程升级为“生成验收记录 -> 发版门禁 -> 生成回溯 -> 一致性校验 -> 刷新索引 -> 归档”；
- 增加一致性校验说明与强校验建议。

#### `RELEASE_GATE_CHECKLIST.md`

- 增加“生成回溯清单”命令；
- 增加“一致性校验（发版前建议执行）”章节；
- 增加失败处置手册入口（`RELEASE_FAILURE_PLAYBOOK.md`）。

#### `RELEASE_TRACEABILITY_TEMPLATE.md`

- 增加“来源验收记录（metadata）”字段，强化回溯关联。

### 阶段结果

- 阶段 6 第六批完成：
  - 发版前一致性校验能力落地；
  - 回溯清单生成脚本落地；
  - 失败处置手册落地并纳入门禁文档。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.6-stage6" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：验收记录生成成功，索引自动刷新；
- `powershell -ExecutionPolicy Bypass -File tools/new_release_traceability_record.ps1 -ReleaseRecordPath "release-records/<generated-record>.md"`
  - 结论：回溯清单生成成功；
- `powershell -ExecutionPolicy Bypass -File tools/validate_release_records.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -RequireTraceability`
  - 结论：Validation passed；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest -RequireTraceability`
  - 结论：Stage gate passed，且一致性校验通过。

---

## 四十六、阶段 6 第五批（版本索引与失败发版样例）

### 目标

- 建立按版本号快速检索的发版记录索引；
- 将索引刷新接入记录生成与发版门禁流程；
- 提供失败发版样例，统一失败场景的记录格式。

### 新增文件

#### `tools/update_release_record_index.ps1`

- 新增发版记录索引脚本：
  - 扫描 `release-records/` 下 `smoke-record-*.md`；
  - 解析 metadata（`Version` / `Build Time` / `Gate Result` 等）；
  - 生成 `release-records/INDEX.md`；
  - 输出汇总统计（总数、passed/failed/pending）；
  - 提供 `Version Summary` 便于按版本快速定位。

#### `release-records/INDEX.md`

- 新增索引文件（由脚本生成）：
  - 记录明细表（版本、构建类型、门禁状态、文件路径）；
  - 版本汇总段（每个版本的通过/失败/待定计数）。

#### `release-records/examples/failed-smoke-record-sample.md`

- 新增失败验收记录样例，演示：
  - 门禁失败步骤填写；
  - 链路勾选与阻塞问题描述；
  - 发版不通过结论写法。

#### `release-records/examples/failed-traceability-sample.md`

- 新增失败回溯清单样例，演示：
  - 验收记录关联；
  - 异常处置与阻塞发布结论；
  - 灰度/回滚策略在失败场景下的填写方式。

### 脚本接入改造

#### `tools/new_release_smoke_record.ps1`

- 新增 `-SkipIndexUpdate` 参数；
- 默认在生成记录后自动调用 `update_release_record_index.ps1` 刷新索引。

#### `tools/run_release_gate.ps1`

- 在发版门禁执行后自动刷新索引；
- 保留原门禁退出码，确保失败状态不被吞掉。

### 文档更新

#### `release-records/README.md`

- 增加索引与检索说明（`release-records/INDEX.md`）；
- 补充失败样例入口；
- 将推荐流程升级为“生成记录 -> 强约束门禁 -> 刷新索引 -> 回填 -> 归档”。

#### `RELEASE_GATE_CHECKLIST.md`

- 增加索引刷新命令示例；
- 明确脚本默认自动刷新索引；
- 增加失败样例参考路径。

#### `RELEASE_TRACEABILITY_TEMPLATE.md`

- 增加“索引记录（`release-records/INDEX.md`）”字段，强化回溯链路关联。

### 阶段结果

- 阶段 6 第五批完成：
  - 版本级索引落地；
  - 索引刷新接入发版流程；
  - 失败发版样例落地，可直接复用。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.3-stage6" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：记录生成成功，索引自动刷新；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest`
  - 结论：Stage gate passed，索引自动刷新；
- `powershell -ExecutionPolicy Bypass -File tools/update_release_record_index.ps1`
  - 结论：索引可手动重建。

---

## 四十五、阶段 6 第四批（发版记录强约束与回溯清单）

### 目标

- 将“每次发版必须附带验收记录”从文档约定升级为脚本强约束；
- 让门禁结果自动回写到验收记录，减少手工漏填；
- 增加版本发布回溯清单模板，补齐版本级追踪信息。

### 脚本改造

#### `tools/run_stage_gate.ps1`

- 新增参数：
  - `-ReleaseRecordPath`：传入验收记录路径（支持相对/绝对路径）；
  - `-RequireReleaseRecord`：开启后必须提供有效记录文件；
- 新增门禁记录回写逻辑：
  - 自动写入/更新 `Gate Script`；
  - 自动写入/更新 `Gate Executed At`；
  - 自动写入/更新 `Gate Result`（`passed/failed`）；
  - 自动写入/更新 `Gate Failure Step`（失败步骤或 `none`）。

#### `tools/run_release_gate.ps1`

- 新增发版门禁入口脚本：
  - 必须传入 `-ReleaseRecordPath`；
  - 内部调用 `run_stage_gate.ps1` 并强制启用 `-RequireReleaseRecord`；
  - 作为“发版前执行门禁”的推荐统一入口。

#### `tools/new_release_smoke_record.ps1`

- 扩展自动填充 metadata，新增默认字段：
  - `Gate Script: tools/run_stage_gate.ps1`
  - `Gate Executed At: pending`
  - `Gate Result: pending`
  - `Gate Failure Step: none`

### 新增文件

#### `RELEASE_TRACEABILITY_TEMPLATE.md`

- 新增版本发布回溯清单模板，覆盖：
  - 版本与构建信息；
  - 门禁与验收记录关联；
  - 聊天/支付/语音关键回归结论；
  - 异常处置、灰度与回滚策略。

### 文档更新

#### `RELEASE_GATE_CHECKLIST.md`

- 将执行建议升级为发版执行要求；
- 增加 `run_release_gate.ps1` 强约束命令示例；
- 补充门禁回写 metadata 说明；
- 增加版本回溯清单要求（`RELEASE_TRACEABILITY_TEMPLATE.md`）。

#### `release-records/README.md`

- 将流程更新为“生成记录 -> 强约束门禁 -> 确认回写 -> 回填勾选 -> 归档”；
- 增加发版约束说明（禁止脱离验收记录直接执行发版门禁）。

### 阶段结果

- 阶段 6 第四批完成：
  - 发版门禁实现记录文件强绑定；
  - 验收记录具备自动回写机制；
  - 版本回溯清单模板落地。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version "v0.0.2-stage6" -BuildType release -Tester "qa" -Verifier "owner" -Device "emulator-5554" -OsVersion "Android 14"`
  - 结论：成功生成验收记录文件；
- `powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<generated-record>.md" -SkipFullTest`
  - 结论：Stage gate passed；
- 验收记录 metadata 校验：
  - `Gate Result: passed`
  - `Gate Executed At` 已回写
  - `Gate Failure Step: none`

---

## 四十四、阶段 6 第三批（验收模板流程接入与归档规范）

### 目标

- 将 `RELEASE_SMOKE_RECORD_TEMPLATE.md` 接入可执行流程，而不是仅保留静态模板；
- 建立发布验收记录的归档目录与命名规范；
- 确保门禁清单可直接指导“生成记录 -> 跑门禁 -> 回填归档”。

### 新增文件

#### `tools/new_release_smoke_record.ps1`

- 新增验收记录生成脚本：
  - 输入版本号、构建类型、提测/验收人、设备信息；
  - 根据 `RELEASE_SMOKE_RECORD_TEMPLATE.md` 生成当次记录文件；
  - 自动写入 metadata 头部（Version / Build Time / Tester / Gate Result 等）；
  - 支持 `-DryRun` 预演与 `-OpenFile` 打开生成文件。

#### `release-records/README.md`

- 新增归档目录说明：
  - 文件命名规则：`smoke-record-<version>-<yyyymmdd-HHmmss>-<buildType>.md`；
  - 归档流程建议：生成记录 -> 跑门禁 -> 回填结论 -> 留档。

### 文档更新

#### `RELEASE_GATE_CHECKLIST.md`

- 增加“验收记录生成与归档”章节：
  - 给出 `new_release_smoke_record.ps1` 使用命令；
  - 明确归档规范与失败发版记录保留要求。

### 阶段结果

- 阶段 6 第三批完成：
  - 验收模板已接入脚本化流程；
  - 归档目录与命名规范已落地；
  - 发布门禁与手工验收记录形成闭环。

### 验证结果

- `./tools/new_release_smoke_record.ps1 -Version 'v0.0.0' -DryRun`
  - 结论：脚本执行成功，输出预期目标路径；
- `powershell -ExecutionPolicy Bypass -File tools/run_stage_gate.ps1 -SkipFullTest`
  - 结论：Stage gate passed。

---

## 四十三、阶段 6 第二批（历史 info 清理与门禁基线更新）

### 目标

- 清理 `home_page.dart` 中存量 `print` 与 `WillPopScope` deprecation 等历史 info；
- 让核心链路 analyze 达到 `No issues found`；
- 更新发布门禁文档中的诊断基线说明。

### 代码清理

#### `lib/pages/home_page.dart`

- `print(...)` 改为结构化日志 `AppLogger`（生命周期、返回键、重新分析、流式分片、相册保存等）；
- `WillPopScope` 迁移为 `PopScope` + `onPopInvokedWithResult`；
- 保持原交互行为：拦截系统返回后仍执行 `_moveToBack()`；
- 修复阶段 6 第一批引入的可空传递细节：
  - `toAddChat` 初始化与添加列表改为显式 `loadingChat`；
  - `toAddChat` 空安全访问改为局部非空变量保护。

#### `lib/pages/chat/bottom_input_field.dart`

- 继续完成 `withOpacity(...) -> withValues(alpha: ...)` 的兼容清理（去除相关 deprecation info）。

### 文档与脚本更新

#### `RELEASE_GATE_CHECKLIST.md`

- 将门禁说明更新为“核心链路 analyze 目标 `No issues found`”；
- 将当前诊断基线更新为“已清零（核心链路）”。

#### `tools/run_stage_gate.ps1`

- 调整 analyze 后提示文案为中性说明：按门禁文档执行基线策略。

### 阶段结果

- 核心链路 analyze 结果从“有历史 info”收敛为 `No issues found`；
- 阶段 6 第二批完成了“历史 info 清理 + 门禁基线升级”。

### 验证结果

- `flutter analyze lib/pages/home_page.dart --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `flutter analyze lib/features/chat lib/features/payment lib/features/voice lib/pages/home_page.dart lib/pay/PaymentService.dart lib/pages/chat/bottom_input_field.dart --no-fatal-infos --no-fatal-warnings`
  - 结论：No issues found；
- `powershell -ExecutionPolicy Bypass -File tools/run_stage_gate.ps1`
  - 结论：Stage gate passed；
- `flutter test`
  - 结论：All tests passed。

---

## 三十九、分层改造阶段 4 第三批（语音 UI 状态模型与 ViewModel 抽离）

### 目标

- 进一步收敛 `bottom_input_field.dart` 内部状态分支；
- 抽离语音 UI 状态模型与 ViewModel，使页面仅消费统一状态对象；
- 保持语音交互行为不变（进入即识别、点击/下滑结束、结果回填）。

### 新增文件

#### `lib/features/voice/presentation/viewmodels/voice_input_ui_view_model.dart`

- 新增 `VoiceInputUiState`：
  - 统一维护 `isRecording / isWaitingRecognize / resultText / voiceLevel`；
  - 提供 `statusTitle` 与 `resultDisplayText` 两个 UI 只读派生字段。
- 新增 `VoiceInputUiViewModel`：
  - 状态变更入口：`resetForStart / applyStage / applyResult / applyVolume`；
  - 内置音量平滑算法（与旧页面逻辑一致）。

### 接入改造

#### `lib/pages/chat/bottom_input_field.dart`

- 引入 `VoiceInputUiViewModel` 并监听状态变化，统一触发 UI 刷新；
- 移除页面内分散状态字段：
  - `isRecording`
  - `_waitingRecognize`
  - `resultText`
  - `_voiceLevel`
- 将以下逻辑改为通过 ViewModel 驱动：
  - 会话阶段变化（recording/recognizing/idle）
  - 识别结果展示与文案
  - 音量波浪线动态幅度
- 保留原有交互动作和视觉输出，不改业务时序。

### 测试补充

#### `test/features/voice/presentation/viewmodels/voice_input_ui_view_model_test.dart`

- 新增 ViewModel 单测：
  - 阶段状态迁移；
  - 识别结果文本与开始前重置；
  - 音量平滑与边界保护。

### 阶段结果

- 语音链路第三批完成“UI 状态模型与 ViewModel”抽离；
- 页面层状态分支显著收敛，后续可继续抽离底部弹层展示策略与提示文案策略。

### 验证结果

- `flutter analyze lib/features/voice lib/pages/chat/bottom_input_field.dart test/features/voice --no-fatal-infos --no-fatal-warnings`
  - 结论：无新增 error/warning（存在历史 `withOpacity` deprecation info）；
- `flutter test test/features/voice`
  - 结论：All tests passed；
- `flutter test`
  - 结论：All tests passed。

---

## 四十四、实时骨架偏左根因修复（预览偏移语义校正）

### 根因定位

- 实时页此前将 `AnalysisPreview.offset` 直接当作“预览左上角坐标”用于画布平移；
- 在 `CameraPreviewFit.fitHeight` 场景下，该字段语义更接近“尺寸差值量”，并非可直接作为 top-left；
- 直接使用会导致横向平移放大（表现为骨架整体偏左，且与人体宽度/位置难以重叠）。

### 修复

#### `lib/pages/video_collect_page.dart`

- `_PoseOverlayPainter.paint()` 中预览原点恢复为“按画布与预览尺寸求半差居中”：
  - `((canvasSize - previewSize) / 2)`；
- 不再使用 `currentPreview.offset` 作为直接平移量。

### 结果

- 纠正了 `fitHeight` 条件下的系统性左偏来源；
- 与当前前置镜头默认策略、2号角脊柱中线策略保持兼容。

---

## 四十三、实时教学骨架对齐修复（前置镜头默认 + 预览偏移对齐）

### 目标

- 修复实时教学中“骨架方向正确但与人体不重叠（横向偏移/缩放不一致）”问题；
- 实时教学默认启用前置镜头，符合远距离自我训练场景；
- 保持 2 号角（脊柱中线）逻辑不回退。

### 对齐修复

#### `lib/pages/video_collect_page.dart`

- 将骨架画布基准位移从“手工居中计算”改为使用 `AnalysisPreview.offset`：
  - 原实现：`(size - previewSize) / 2`；
  - 新实现：`currentPreview.offset`；
  - 目的：与 camerawesome 真实预览裁剪/定位保持一致，避免 `fitHeight` 场景的横向错位和比例偏差。
- 保持 `convertFromImage + getCanvasTransformation` 作为唯一坐标映射链路，不再叠加额外补偿变换。

### 摄像头默认策略调整

#### `lib/pages/video_collect_page.dart`

- 新增 `sensorConfig` 并在相机构建时显式传入：
  - 实时教学模式默认 `SensorPosition.front`；
  - 纯拍摄模式默认 `SensorPosition.back`。
- `CameraCharacteristics.isVideoRecordingAndImageAnalysisSupported(...)` 探测由后置改为前置，避免能力提示与实际模式不一致。
- 实时教学提示文案补充“默认前置镜头”。

### 阶段结果

- 方向保持竖向前提下，预览空间与骨架绘制空间改为同源偏移；
- 实时教学默认前置镜头已生效；
- 2 号角继续为脊柱中线计算与绘制。

---

## 四十二、阶段 6 第一批（历史诊断清理 + 手工验收模板）

### 目标

- 清理一批低风险历史诊断项（优先 `home_page.dart` 的 warning 与格式类问题）；
- 提供标准化“发布手工验收记录模板”，便于每次发版留痕与回溯。

### 代码清理

#### `lib/pages/home_page.dart`

- 清理低风险诊断项：
  - 删除无用 import（`cached_network_image`）；
  - 修复 `if` 单行无花括号风格问题；
  - 清理无用局部变量 `isUseCommonChat`；
  - 将 `isEmpty` 取反改为 `isNotEmpty`；
  - 移除恒真空判断（`_ttsController != null`）；
  - 调整 `toAddChat` 空安全类型与相关调用，修复可空访问问题；
  - 清理字符串插值冗余花括号；
  - 修复 `const` 建议项。
- 结果：
  - 消除该文件中的历史 warning（保留存量 info，如 `print` 与 `WillPopScope` deprecation）。

#### `lib/pages/chat/bottom_input_field.dart`

- 将历史 `withOpacity(...)` 调整为 `withValues(alpha: ...)`，清理相关 deprecation info。

### 新增文件

#### `RELEASE_SMOKE_RECORD_TEMPLATE.md`

- 新增发布手工验收记录模板：
  - 基础信息；
  - 自动化门禁结果；
  - 聊天/支付/语音手工验收勾选项；
  - 阻塞问题、风险余量与结论。

### 门禁脚本回归

#### `tools/run_stage_gate.ps1`

- 执行并通过一键门禁；
- 在分析步骤输出中补充“历史非阻塞诊断按基线追踪”的提示语。

### 阶段结果

- 阶段 6 第一批完成：
  - 历史 warning 减量并回归通过；
  - 发布手工验收模板落地；
  - 自动化门禁脚本再次验证通过。

### 验证结果

- `flutter analyze lib/features/chat lib/features/payment lib/features/voice lib/pages/home_page.dart lib/pay/PaymentService.dart lib/pages/chat/bottom_input_field.dart --no-fatal-infos --no-fatal-warnings`
  - 结论：无 error/warning，保留历史 info；
- `powershell -ExecutionPolicy Bypass -File tools/run_stage_gate.ps1`
  - 结论：Stage gate passed；
- `flutter test`
  - 结论：All tests passed。

---

## 四十一、全链路阶段性收口（统一发布门禁清单）

### 目标

- 将聊天 + 支付 + 语音三条主链路收敛到统一的发布门禁；
- 提供可复用的一键门禁脚本，降低每次发版前手工拼装命令成本；
- 形成“自动化门禁 + 手工冒烟 + 冻结基线 + 诊断基线”统一文档。

### 新增文件

#### `RELEASE_GATE_CHECKLIST.md`

- 新增统一发布门禁清单，包含：
  - 自动化门禁命令（analyze + 定向测试 + 全量测试）；
  - 手工冒烟清单（聊天/支付/语音）；
  - 冻结基线范围；
  - 当前已知诊断基线备注（历史 warning/info 说明）。

#### `tools/run_stage_gate.ps1`

- 新增一键门禁脚本：
  - 顺序执行 analyze、payment+voice 定向测试、全量测试；
  - 任一步失败即中断并返回非 0；
  - 支持 `-SkipFullTest` 快速模式。

### 文档更新

- 更新 `ARCHITECTURE_LAYERING_PLAN.md` 的执行进度建议，准备进入“全链路统一回归门禁”阶段；
- 统一记录“历史诊断项按基线追踪”的收口策略，避免与新增问题混淆。

### 阶段结果

- 三条主链路已具备统一收口入口：
  - 文档化验收标准；
  - 脚本化自动门禁；
  - 明确的冻结与诊断基线说明。

### 验证结果

- `powershell -ExecutionPolicy Bypass -File tools/run_stage_gate.ps1`
  - analyze：通过（含历史非阻塞诊断输出）；
  - `flutter test test/features/payment test/features/voice`：通过；
  - `flutter test`：通过；
  - 结论：Stage gate passed。

---

## 四十、分层改造阶段 4 第四批（语音链路收口与冻结基线）

### 目标

- 补齐语音启动失败场景的 UI 反馈策略；
- 完成语音链路阶段性收口（失败场景补全 + 回归清单 + 冻结基线）。

### 新增文件

#### `lib/features/voice/presentation/mappers/voice_input_start_failure_ui_mapper.dart`

- 新增启动失败 UI 映射器 `VoiceInputStartFailureUiMapper`：
  - `permissionDenied`：静默（权限工具已提供用户提示）；
  - `sessionBusy`：toast（`语音识别处理中，请稍候`）；
  - `recorderUnavailable`：dialog（`语音功能暂不可用，请稍后重试`）。

#### `test/features/voice/presentation/mappers/voice_input_start_failure_ui_mapper_test.dart`

- 新增启动失败映射单测，覆盖静默/toast/dialog 三类分支。

### 接入改造

#### `lib/pages/chat/bottom_input_field.dart`

- 在 `StartVoiceInputSessionUseCase` 失败返回后接入 `VoiceInputStartFailureUiMapper`；
- 页面侧统一按映射结果执行反馈：
  - `MyToastUtil.showToast(...)`
  - `Get.dialog(ConfirmationDialog(...))`
- 保持原有语音交互时序不变。

#### `test/features/voice/application/usecases/start_voice_input_session_use_case_test.dart`

- 补充 `sessionBusy` 场景测试，验证重复启动时失败类型一致性。

### 语音链路回归清单（手工）

- 权限路径：首次拒绝、永久拒绝、已授权三种路径；
- 启动路径：正常启动、重复快速点击（busy）、录音器不可用；
- 识别路径：有音频成功回填、无音频静默结束、识别异常弹窗；
- 结束路径：点击话筒结束、下滑弹层结束、结束后文本展示与关闭时序。

### 冻结基线（语音）

- `lib/features/voice/**`
- `lib/pages/chat/bottom_input_field.dart`

### 阶段结果

- 语音链路四批改造完成并收口：
  - 会话边界抽离
  - 权限/错误/启停策略下沉
  - UI 状态 ViewModel 抽离
  - 启动失败反馈补全与冻结基线建立

### 验证结果

- `flutter analyze lib/features/voice lib/pages/chat/bottom_input_field.dart test/features/voice --no-fatal-infos --no-fatal-warnings`
  - 结论：无新增 error/warning（存在历史 `withOpacity` deprecation info）；
- `flutter test test/features/voice`
  - 结论：All tests passed；
- `flutter test`
  - 结论：All tests passed。
