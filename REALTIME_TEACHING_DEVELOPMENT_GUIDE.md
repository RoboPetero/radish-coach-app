# 实时教学开发说明

最后更新：2026-03-22

本文档的目标不是描述“理想设计”，而是描述**当前代码里的真实实现**，方便后续 AI 编程 agent 或人工开发者快速接手。

适用范围：
- 实时教学页内的本地提示播报
- 周计划场景下的组间/动作间休息
- 组间 60 秒休息内与 Coze realtime voice 的交互
- 进入下一组 / 下个动作的触发方式

不包含：
- 聊天主页周计划卡片生成逻辑
- 非实时教学的普通录视频流程

## 1. 关键文件

- `/D:/cursor1/Radish/Radish/Radish/radish-coach-app/lib/pages/realtime_teaching_entry_page.dart`
  - 实时教学入口页
  - 专门负责相机 / 相册权限请求，然后再进入 `VideoCollectPage`
- `/D:/cursor1/Radish/Radish/Radish/radish-coach-app/lib/pages/video_collect_page.dart`
  - 实时教学主页面
  - 训练提示、计数、休息、Coze realtime、切组逻辑都在这里
- `/D:/cursor1/Radish/Radish/Radish/radish-coach-app/lib/features/chat/application/services/coze_realtime_voice_chat_service.dart`
  - Coze realtime voice 房间服务
  - 负责创建音频房间、加入 RTC、收发文本事件、暴露音频活跃度回调
- `/D:/cursor1/Radish/Radish/Radish/radish-coach-app/lib/controllers/chat/tts.dart`
  - 本地播报控制器
  - 规则是“内置 mp3 优先，TTS 兜底”

## 2. 页面进入流程

当前实时教学的正确入口不是直接从主页 push `VideoCollectPage`，而是：

1. 聊天主页点击“实时教学”
2. 进入 `RealtimeTeachingEntryPage`
3. 入口页先请求相机权限
4. 相机权限通过后，再请求相册/存储权限
5. 权限流程结束后再 push `VideoCollectPage`

这样做的原因是：
- 系统权限弹窗不要压在聊天主页布局上
- 避免主页底部输入区、扫描按钮、权限弹窗叠在一起导致布局异常

注意：
- 麦克风权限**不是**在入口页申请
- 麦克风权限只在“组间 60 秒 Coze realtime 对话”启动前申请

## 3. 实时教学页的两类休息

`VideoCollectPage` 里有两种休息，相互独立：

- `setBreak`
  - 组间休息
  - 时长 60 秒
  - 只有这一种休息会启动 Coze realtime voice
- `actionBreak`
  - 动作间休息
  - 时长 180 秒
  - 不启动 Coze realtime
  - 更偏向“看下个动作教学提示/视频”

枚举定义在：
- `video_collect_page.dart` 中 `_TodayPlanRestPhase`

## 4. 训练内提示播报的真实架构

### 4.1 当前不是“完整 FIFO 队列”

当前实现不是传统意义上的长队列，而是：

- 1 个“正在播报”的 active request
- 1 个“最新计数”槽：`_stagedTrainingRepCount`
- 1 个“按文案去重后的提示 staging map”：`_stagedTrainingHintsByText`

这意味着：
- 当第 N 句正在播放时，第 N+1 / N+2 / N+N 期间产生的新提示，不会立刻播放
- 它们会先进入 staging 区
- 当前句播完之后，再统一组装下一句

这也意味着一个重要现实：
- **不是所有历史事件都会原样保留**
- 计数类只保留**最新一个尚未播出的 repCount**
- 提示类按文本去重，同文案只保留一份，且优先级取更高值

这套实现是有意为之，因为否则在高频动作里会出现严重滞后。

### 4.2 播放期间的“隐式聚合窗口”

现在没有写死 300ms / 500ms 的聚合窗口。

真实规则是：
- 当前句播放多久，staging 区就累积多久
- 当前句结束后，立刻从 staging 区取下一句

所以“数字 + 纠错/节奏提示”的拼合，不要求必须在同一帧出现，而是要求：
- 它们在上一句播放结束前进入 staging 区

## 5. 训练内提示优先级

优先级定义在 `video_collect_page.dart` 的 `_TrainingSpeechPriority`。

当前代码中的优先级从高到低是：

1. `frameSafety = 60`
   - 画面/识别安全类
   - 例如：
     - `请确保手臂在画面内`
     - `请确保腿部在画面内`
     - `未识别到全身`
     - `已识别，可以开始`
     - `欢迎回来`

2. `movementSafety = 50`
   - 动作安全类
   - 例如：
     - `不要塌腰`
     - `不要弓背`
     - `背部挺直`
     - `上背别弯`
     - `背部收紧`
     - `膝盖要沿着脚尖方向运动`

3. `angle = 40`
   - 角度类提示
   - 也包含“特殊周期提醒”被归并后的内容
   - 例如：
     - `上身抬高点`
     - `上身降低点`
     - `手肘抬高点`
     - `小臂保持垂直`

4. `count = 35`
   - 计数类
   - 注意：计数不是普通 hint，它是单独的“必保留片段”

5. `timing = 30`
   - 节奏类
   - 例如：
     - `顶峰收缩久一点`
     - `回落慢一点`
     - `回落快一点`

6. `success = 10`
   - `正确`
   - 最低优先级

### 5.1 一个关键细节

虽然 `count` 的数值低于 `angle/movementSafety`，但实际句子构造是：

- 如果存在待播计数
- 就以“计数句”为主句
- 再把最多 2 条高优先级 hint 拼在后面

所以用户听到的结果通常是：
- `6个，上身降低点`
- `6个，不要塌腰`
- `还有2个，顶峰收缩久一点`

而不是把数字完全丢掉。

### 5.2 frameSafety 的特殊性

`frameSafety` 不会和数字拼合。

当前逻辑是：
- 先优先消费 `frameSafety` 提示
- 它们以 standalone 形式单独播
- 播完后再回到计数/其他提示

这是刻意设计的，因为识别/入镜安全优先级最高。

## 6. 计数类提示规则

### 6.1 普通计数

函数：
- `_buildRepCountPromptText(int repCount)`

规则：
- 非周计划场景：
  - `1..10` -> `1个` 到 `10个`
  - `11+` -> 直接数字，例如 `11`
- 周计划场景：
  - 如果已达到目标 reps -> `结束`
  - 倒数第 1 个 -> `还有1个`
  - 倒数第 2 个 -> `还有2个`
  - 其它仍按上面的普通计数规则

注意：
- `还有2个 / 还有1个 / 结束` 已经被视为计数类内容
- 它们和普通数字一样，都会进入同一套训练播报 staging 逻辑

### 6.2 数字后最多拼 2 条提示

函数：
- `_buildRepSpeechText(...)`
- `_pickTopTrainingHints(...)`

当前规则：
- 数字后最多拼 2 条 hint
- 超过 2 条的，多余内容直接丢弃

例如：
- `6个，上身降低点`
- `6个，上身降低点，顶峰收缩久一点`

不会出现：
- `6个，上身降低点，顶峰收缩久一点，不要塌腰，小臂保持垂直`

### 6.3 鼓励词规则

函数：
- `_chooseEncouragementPrompt(int repCount)`

当前规则：
- `repCount < 6` 时不出现
- 周计划场景里，如果已经进入倒数 2 次及以后，不出现
- 25% 概率出现
- 只在“数字后面没有拼其它提示”时才有机会出现

鼓励词池目前是：
- `加油`
- `非常好`
- `继续`
- `坚持一下`

## 7. 特殊周期提醒

当前维护在 `video_collect_page.dart` 顶部：
- `_specialReminderActionsByGroup`
- `_specialReminderMessagesByGroup`
- `_specialReminderDefaultIntervalByGroup`

分组目前有三类：

1. `backSafety`
   - 背部安全类
   - 默认每 4 次触发一次

2. `kneeAlignment`
   - 膝盖方向类
   - 默认每 4 次触发一次

3. `forearmVertical`
   - 小臂垂直类
   - 默认每 6 次触发一次

### 7.1 文案归一化

当前代码里做了一个重要归一化：
- 如果底层吐出 `小臂垂直地面`
- 最终会统一成 `小臂保持垂直`

原因：
- 现有音频资源和产品口径统一到了 `小臂保持垂直`

## 8. 训练内提示的真实组句流程

### 8.1 事件进入 staging

训练过程中，提示来源主要有三类：

- 节奏提示
- 角度提示
- 特殊周期提醒

它们先被 `_collectTrainingSpeechHints(...)` 收集成 hint 列表，再进入 staging。

### 8.2 当前句播放完后的下一句组装规则

函数：
- `_consumeNextTrainingSpeechRequest()`

真实规则如下：

1. 先看有没有 `frameSafety` 提示
   - 有则优先播 standalone
   - 不和数字合并

2. 如果没有 `frameSafety`，再看有没有 `stagedRepCount`
   - 有则构造“数字句”
   - 数字后拼最多 2 条非 `frameSafety` hint
   - 若无 hint，再尝试拼鼓励词

3. 如果没有计数，但还有其它 hint
   - 播 standalone hint
   - 也是最多 2 条

### 8.3 一个很重要的现实约束

当前实现中，**只有最新 repCount 会被保留**。

也就是说：
- 如果上一句还在播放
- 用户这期间连续做了多次动作
- 最终不会补播一长串历史数字
- 只会保留最新一个未播计数

这是当前实现的真实行为，后续 agent 不要误以为它是完整 FIFO。

## 9. `正确` 的触发与定位

函数：
- `_emitTimingCycleSuccessVoice()`

当前逻辑里：
- `正确` 只是一个普通的 success hint
- 它不会直接插队成最高优先级
- 它的优先级最低

这符合当前产品口径：
- 教学以纠错为主
- `正确` 可以存在，但可以被更重要提示覆盖

如果当次同时存在计数：
- 也可能形成 `6个，正确`
- 但只会在没有更高优先级提示时出现

## 10. 训练开始时的播报

实时教学页初始化后，会独立触发开始播报：

- UI 提示：`{正/侧/背}面向镜头`
- 语音提示：`{动作名}训练开始，请{正/侧/背}面向镜头`

这条开始播报是独立触发的，不走训练中的 staging 队列。

原因：
- 它发生在真正训练开始前
- 监控与动作提示还没进入正常运行阶段

## 11. 本地语音：mp3 优先，TTS 兜底

实现文件：
- `lib/controllers/chat/tts.dart`

入口仍然是：
- `MyTTSController.instance.synthesize(text)`

但内部真实规则是：

1. 先查 `assets/audio/realtime_voice_female/` 有没有对应 mp3
2. 如果整句直接命中，就直接播 mp3
3. 如果整句没命中，就尝试把句子拆分成多个 segment
4. 如果所有 segment 都能命中 mp3，就顺序播放多段 mp3
5. 只要有任一 segment 命不中，就整体回退到 TTS

### 11.1 这对训练播报意味着什么

例如：
- `6个，上身降低点`

只要：
- `6个.mp3`
- `上身降低点.mp3`

都存在，就可以走本地拼接播放，不走 TTS。

### 11.2 当前训练播报串行化方式

训练内的每一句都会：

1. 调 `MyTTSController.instance.synthesize(...)`
2. 再调 `waitForPlaybackComplete(timeout: 8s)`
3. 等待当前播放完成或超时
4. 才消费 staging 区的下一句

所以训练内本地播报是串行的，不是并发的。

## 12. 组间 60 秒休息与 Coze realtime 的互动方式

### 12.1 只有组间休息才会启动 Coze realtime

入口：
- `_beginTodayPlanRest(...)`

如果 phase 是 `setBreak`：
- 先整理本组问题日志
- 启动 60 秒倒计时
- 拉起 Coze realtime voice

如果 phase 是 `actionBreak`：
- 不拉起 Coze realtime

### 12.2 启动 Coze realtime 前会做什么

函数：
- `_startSetBreakRealtimeSession()`

真实流程：

1. 检查当前是不是组间休息
2. 解析当前动作名对应的 Coze bot id
3. 请求麦克风权限
4. 停掉本地 TTS，避免与 realtime 冲突
5. 读取用户选择的 `voiceId`
6. 读取 `cozeUserId`
7. 调 `CozeRealtimeVoiceChatService.start(...)`

### 12.3 问题日志是何时发给 Coze 的

当前代码不是等 Coze 先问候。

真实行为是：
- realtime 连接成功后
- 前端立即调用 `_dispatchSetBreakIntroPromptIfNeeded()`
- 直接把当前组的问题日志 + 总结提示发给 Coze

也就是说，**问题日志由前端主动注入**，不是等 Coze 自己猜。

### 12.4 发给 Coze 的首条 prompt 内容

函数：
- `_buildSetBreakIntroPrompt()`

真实意图是：
- 告诉 Coze：用户刚做完一组
- 附上这一组的问题日志
- 先用简短自然的话总结本组最需要改进的点
- 再和用户自然聊一会
- 暂时不要主动问“是否进入下一组”
- 等前端后面再通知它进入确认阶段

## 13. 问题日志 / 问题总结是怎么生成的

### 13.1 两套数据源

当前问题日志来自两部分：

1. `_currentSetIssueCounts`
   - 记录本组里实际播出过的训练问题文案次数
   - 例如：
     - `顶峰收缩久一点 x3`
     - `上身降低点 x2`

2. `_realtimeIssueLogs`
   - 记录更细颗粒度的“某次动作出现了什么问题”
   - 主要由节奏周期分析写入
   - 例如：
     - 第 4 次：顶峰收缩太短、卸力太快

### 13.2 哪些提示会计入问题总结

函数：
- `_recordSpokenTrainingHints(...)`

当前代码里：
- `success` 不计入
- `frameSafety` 不计入
- 其余播出的 hint 都会记入本组问题统计

也就是说：
- `正确` 不会进入本组问题总结
- `请确保手臂在画面内` 这类入镜安全提示也不会进入本组问题总结

### 13.3 组总结何时冻结

函数：
- `_finalizeCurrentSetIssueSummaryIfNeeded()`

触发时机：
- 进入组间休息时

它会把：
- 当前动作名
- 当前组数
- 当前组的问题计数

固化成一条 `_RealtimeIssueSummaryEntry`。

### 13.4 发给 Coze 的报告长什么样

函数：
- `_buildCurrentSetIssueReportText()`

格式上大致包含：
- 动作名
- 第几组
- 问题总结（按次数排序）
- 详细问题日志（按 rep 顺序）

## 14. Coze realtime 服务当前暴露的能力

实现文件：
- `coze_realtime_voice_chat_service.dart`

当前服务可以提供：

- 连接状态变化
- assistant 文本开始
- assistant 文本增量
- assistant 文本完成
- 用户说话开始
- 用户转写完成
- assistant 音频活跃事件
- user 音频活跃事件
- 错误回调

### 14.1 关键事实：休息结束判断不是靠 assistant 文本完成

当前前端判断“Coze / 用户是否还在说话”，依赖的是：

- RTC 本地音频活跃度
- RTC 远端音频活跃度
- active speaker 回调

不是依赖：
- `assistantTextCompleted`

这点非常重要，因为：
- 文本返回完 != 远端声音已经播完

### 14.2 `sendText(...)` 的真实实现

`sendText(text)` 不是普通 HTTP 聊天，而是通过 realtime room 发送：

- `input_text_buffer.append`
- `input_text_buffer.complete`

所以：
- 前端可以主动注入 prompt
- 但它仍然是在当前 realtime 会话中进行，不是单独开一个文字会话

## 15. 组间休息何时结束，以及如何进入下一组

### 15.1 当前使用的是“58 秒确认窗口 + 60 秒硬超时 + 2 秒静默判断”

关键常量：
- `58s`：进入允许确认窗口
- `60s`：硬超时
- `2000ms`：静默阈值

### 15.2 静默的定义

函数：
- `_isSetBreakConversationSilent(int nowMs)`

判断条件：
- assistant 最近 2 秒没有音频活跃
- user 最近 2 秒没有音频活跃

只有两个都满足，才算静默。

### 15.3 58 秒前

前端只做正常倒计时和监控，不让 Coze 确认切组。

### 15.4 58 秒到 60 秒之间

如果已经静默：
- 前端让 Coze 发确认

如果没有静默：
- 继续等待
- 不会强行打断当前对话

### 15.5 到 60 秒时的两种情况

#### 情况 A：到 60 秒且双方已静默 >= 2 秒

前端会**直接进入下一组**，不需要用户确认。

这是当前代码里的真实逻辑。

#### 情况 B：到 60 秒但仍在对话

前端不会直接切组，而是：

1. 标记已超时
2. 等待当前对话进入静默
3. 静默后让 Coze 发“是否进入下一组”的确认
4. 只有用户明确回答继续指令，前端才真正切组

### 15.6 用户说了什么才算“继续”

函数：
- `_isContinueCommand(...)`

当前白名单：
- `继续`
- `继续吧`
- `下一组`
- `进入下一组`
- `开始下一组`

当前拒绝片段：
- `不继续`
- `先不继续`
- `现在不继续`
- `我不想继续`
- `继续聊`
- `继续说`
- `继续休息`

额外限制：
- 去空格后长度不能超过 8 个字

这套设计的目的，是避免用户自然聊天里带了“继续”两个字就误切组。

### 15.7 切到下一组后前端做什么

函数：
- `_advanceToNextSetFromSetBreak()`

真实行为：

1. 更新监控状态
2. 停掉组间 realtime
3. 清理组间休息状态
4. `setIndex += 1`
5. 重置本组完成态 / 休息态显示
6. 重新启动训练开始倒计时

## 16. 动作间休息 180 秒的结束方式

`actionBreak` 不走 Coze realtime。

结束方式是：
- 普通倒计时结束后
- 直接进入下个动作

如果有教学视频/提示资源，会优先准备下个动作的提示素材。

## 17. 手动按钮与休息状态

当前底部四按钮 UI 与实时教学页保持一致，没有单独的“蓝色大跳过按钮”。

### 17.1 第一个主按钮

真实文案规则：

- 非休息态且当前动作后面还有下一组：`休息`
- 组间休息态且还能继续下一组：`开始第N组`
- 其它情况：`下一组`

点击行为：

- 非休息态时点击：
  - 启动手动 60 秒组间休息
  - 会像正常组间休息一样拉起 Coze realtime
  - 也会把当前组问题日志发给 Coze
- 组间休息态时点击：
  - 直接跳过当前组休，进入下一组

### 17.2 第二个主按钮

`下个动作`

点击行为：
- 非休息态：跳到下个动作
- 休息态：从当前休息直接进入下个动作

## 18. 切组监控面板

当前组间 60 秒休息 UI 里有一个开发向监控区，标题是：
- `切组监控`

它用于排查“为什么没进入下一组”。

当前显示字段包括：
- `elapsed / remain / window`
- `connected / starting / silent2s / awaiting`
- `timeout / needConfirm / introSent`
- `assistantQuiet / userQuiet`
- `lastDecision`
- `lastTranscript`

后续如果 agent 继续排查切组问题，应先看这里，不要盲猜。

## 19. 未来开发时最容易误判的点

### 19.1 不要把 assistant 文本完成，当成 assistant 声音播完

休息结束逻辑依赖的是 RTC 音频活跃度，不是文本回调。

### 19.2 当前训练播报不是完整事件队列

它是：
- active playback
- latest staged repCount
- deduped staged hints

不是任意长度 FIFO。

### 19.3 frameSafety 当前不会和数字拼合

如果未来要改成：
- `6个，请确保手臂在画面内`

需要改 `_consumeNextTrainingSpeechRequest()` 的消费顺序，不是只改优先级常量。

### 19.4 训练开始播报是独立通道

`{动作名}训练开始，请{正/侧/背}面向镜头`
不走训练中的 staging 队列。

### 19.5 手动“休息”按钮会触发真实的组间休息流程

不是单纯改一个 UI 状态。

它会：
- 进入 60 秒组休
- 汇总问题日志
- 启动 Coze realtime

## 20. 建议后续 agent 接手时优先看的函数

如果要改训练内播报：
- `_collectTrainingSpeechHints`
- `_pickTopTrainingHints`
- `_consumeNextTrainingSpeechRequest`
- `_buildRepCountPromptText`
- `_buildRepSpeechText`
- `_emitRepCountVoice`
- `_emitHighPriorityVoice`
- `_emitTimingCycleSuccessVoice`

如果要改休息 / 切组 / Coze realtime：
- `_beginTodayPlanRest`
- `_startSetBreakRealtimeSession`
- `_dispatchSetBreakIntroPromptIfNeeded`
- `_handleSetBreakRealtimeTranscript`
- `_evaluateSetBreakRealtimeState`
- `_advanceToNextSetFromSetBreak`
- `CozeRealtimeVoiceChatService.start`
- `CozeRealtimeVoiceChatService.sendText`

如果要改本地 mp3 / TTS：
- `MyTTSController.synthesize`
- `_resolveBuiltinPromptAssets`
- `_splitBuiltinPromptText`
- `waitForPlaybackComplete`

## 21. 当前实现的真实结论

一句话总结当前真实实现：

- 训练内提示已经是“播放中累积，播完后组句”的 staging 机制
- 计数是必保留片段，最多拼 2 条提示
- 组间 60 秒休息会接入 Coze realtime voice，并立即发送本组问题日志
- 58 秒进入确认窗口，60 秒超时，静默 2 秒时由前端决定是否直进下一组或让 Coze 确认
- 休息结束是否切组，前端依赖 RTC 音频活跃度判断，不依赖 assistant 文本完成事件

如果以后要继续开发，建议先以本文为准，再对照代码，不要只看旧对话结论。
