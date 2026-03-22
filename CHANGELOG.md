## 2026-03-18 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260318-02-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按要求重新导出最新 release 包，并将 APK 文件名调整为“日期后追加编号”的规则，避免同日多次导出时与旧包混淆。

## 2026-03-18 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260318-release.apk`
- Modified: `lib/services/local_profile_service.dart`, `lib/pages/initial_profile_setup_page.dart`, `lib/pages/home_page.dart`, `lib/pages/setting_page.dart`, `lib/controllers/settings_controller.dart`, `CHANGELOG.md`
- Notes: 新增首次登录 6 步信息采集流程（性别、年龄、身高、体重、体脂率、伤病情况），采用 iOS 风格滚轮选择与多选伤病页；数据当前先保存在前端本地，并同步接入“我的-设置”页，后续可平滑切到后端按账号首登状态校验。

## 2026-03-18 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260318-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学计数反馈改为到达终点时优先打断当前教练语音并仅播报中间数字；返回起点时播放系统 `click` 音效，同时保留中间计数数字动画。

## 2026-03-17 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260317-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/features/realtime_coach/application/realtime_coach_engine.dart`, `CHANGELOG.md`
- Notes: 调整实时教学语音反馈时机：`正确` 不再在顶峰收缩达标时立即播报，而是改为整轮动作完成后仅在顶峰收缩、离心以及辅助角度都合格时播报；顶峰收缩不足文案改为“顶峰收缩久一点”；同时每次计数增长补充明确的系统点击音效。

## 2026-03-17 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260317-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/features/realtime_coach/application/realtime_coach_engine.dart`, `README.md`, `../.cursor/skills/app-dev-minimal-change/SKILL.md`, `CHANGELOG.md`
- Notes: 实时教学补充辅助角可配置容错与次数型特殊提醒：非 key 角默认增加 `±5°` 容错并支持按动作/角度/阶段覆写；新增每 4 次动作触发一次的安全提醒，首批覆盖负重屈髋/划船/深蹲相关动作，提醒文案会与现有节奏提示、角度提示统一拼合为单条 TTS 播报。

## 2026-03-16 v1.2.11 (24)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 调整背部曲率计算时机：起点瞬间不再直接跑人体分割与曲率提取，而是先异步截取起点帧快照，延后 2 秒再仅处理这张起点帧，避免起点瞬间卡顿，同时不拿后续最新帧替代起点帧。

## 2026-03-15 v1.2.11 (23)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 背部曲线显示改为更直观的归一化“背部曲率 %”，不再使用受拍摄距离影响的 `px` 值；同时将背部曲线从屏幕中间竖直示意线改回基于人物当前背部方向的贴合/平行显示，并加入边界保护，避免跑出人物区域和屏幕外侧。

## 2026-03-15 v1.2.11 (22)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修正实时教学页细节问题：放宽计数数字显示区域并压缩双位数间距；3D 小骨架纠正朝向并为角1/角2增加颜色高亮（角1 `#BFFF00`，角2使用 App 主色 `#6F4DFC`）；移除圆背/含胸/塌腰监测行；同时补强背部曲线更新时机，在保留旧线直到新线出现的前提下，支持下一轮动作正常替换第二条线。

## 2026-03-15 v1.2.11 (21)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 调整背部弧线保留策略：同一轮实时教学里旧弧线不再因空帧、人体短暂丢失或单次抽检失败而消失，而是保持显示到下一条有效弧线出现后再替换；仅在新一轮开始录制或离开侧面模式时清空，便于连续观察对比。

## 2026-03-15 v1.2.11 (20)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 继续压低实时教学中的绘制负担：将 MediaPipe 3D 小骨架监控面板从主姿态 `_poseOverlayTick` 中拆出，改为独立 `_pose3DMonitorTick` 驱动，并将显示刷新限制为低频只消费最新姿态结果；数据计算链路保持不变，不等待 3D 骨架逐帧绘制完成。

## 2026-03-15 v1.2.11 (19)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 进一步压低背部监测带来的重绘成本：背部曲线抽检改为仅在角1进入动作起点时单帧触发；同时将背部曲线层从主姿态 `_poseOverlayTick` 中拆出，改为独立 `_backCurveOverlayTick` 驱动，避免主姿态 overlay 高频刷新时连带重绘背部曲线层。

## 2026-03-15 v1.2.11 (18)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`
- Notes: 实时教学页解耦刷新优化：将实时分析路径的页面级 setState 替换为分区 ValueNotifier（_realtimeUiTick / _flashTick）局部刷新，消除整页 rebuild；_triggerFlash 闪光不再触发全页重建；_recordTimer 在实时模式跳过 setState；为 EdgeGlow / TopBar / 3DMonitor / BottomBar 补充 RepaintBoundary；缓存 TextPainter 测量结果避免每帧重复 layout。

## 2026-03-15 v1.2.11 (17)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修复侧面背部曲线实验导致的实时卡顿回归：将分割与曲线提取从主姿态识别链路中解耦为独立异步低频任务，避免阻塞实时计数与 UI；同时将背部曲线绘制从多点路径简化为起点/中点/终点 3 点二次弧线，降低计算与渲染开销。

## 2026-03-15 v1.2.11 (16)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `pubspec.yaml`, `pubspec.lock`, `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 在仅保留 MediaPipe 主链路的前提下，新增侧面动作专用的端侧人体分割实验：接入 `google_mlkit_selfie_segmentation`，低频提取人体 mask，并在实时教学页根据侧面人体外轮廓拟合背部曲线后直接叠加绘制；右上角 3D 面板同步显示背部曲线弧度，便于真机验证“分割轮廓法”对背部形态表达的效果。

## 2026-03-15 v1.2.11 (15)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `../flutter_posetracker/lib/pose_protocol.dart`, `../flutter_posetracker/lib/flutter_posetracker.dart`, `../flutter_posetracker/android/build.gradle`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/MediaPipePoseBridge.java`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/Utils.java`, `../flutter_posetracker/ios/flutter_posetracker.podspec`, `../flutter_posetracker/ios/Classes/FlutterPosetrackerPlugin.swift`, `lib/features/pose_tracking/application/pose_frame_adapter.dart`, `lib/features/realtime_coach/application/realtime_coach_engine.dart`, `lib/pages/video_collect_page.dart`, `lib/pages/home_page.dart`, `lib/model/req/video_parse_req.dart`, `lib/pages/chat/bubble.dart`, `CHANGELOG.md`
- Notes: 实时教学迁移到 MediaPipe 3D 主链路并保留 MMDeploy 回退；Flutter 侧新增统一姿态协议适配层，计数引擎优先使用 3D world landmarks 计算关键角度；实时教学页移除全屏 2D 骨架叠加，改为右上角 3D 小骨架 + 圆背/含胸/塌腰骨盆代偿监控面板，便于真机直接测试 3D 姿态表现。

## 2026-03-15 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 重做背部曲线可视化表达：取消误导性的参考弦线和偏移辅助线主显示，仅保留沿背部外轮廓绘制的加粗平滑曲线，并将标签改为“弧度 X°”，使 0° 直线基准更直观。

## 2026-03-15 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 提升背部曲线可视化鲁棒性：将曲线显示从“计数完成瞬间抽检”拆为独立低频刷新链路，只要当前处于侧面实时教学且人体可见，就定期尝试更新背部曲线；这样不再依赖刚好踩中计数完成帧，适配动作过程中的动态姿态变化。

## 2026-03-15 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 放宽实时教学背部曲线的显示条件：侧面动作仍按抽检节奏运行，但只要原生侧扫到背部轮廓就先显示曲线，不再要求 reliable 才可视化；同时放宽前置侧身门槛，适配背部杠铃划船等 3/4 侧身姿态。报警逻辑仍继续依赖 reliable 判定，避免误报。

## 2026-03-15 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 在实时教学侧面背部弧度抽检基础上新增曲线可视化：仅保留最近一次有效背部曲线结果，下一次检测自动覆盖上一条；在覆盖层中绘制加粗背部轮廓线、弦线、最大外凸辅助线，并在曲线外缘显示角度数值，方便远距离观察调试。

## 2026-03-15 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `../flutter_posetracker/lib/flutter_posetracker.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 在实时教学共享页面增加侧面动作背部弧度抽检预警；仅在侧面机位且第 1/4/7... 次动作完成后触发一次原生 OpenCV 小 ROI 检测，检测到背部弧度偏大时在页面顶部提示“请挺胸收背”，同时保持日程入口和动作列表入口进入的实时教学页面行为一致。

## 2026-03-15 v1.2.11 (100)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/features/realtime_coach/application/realtime_coach_engine.dart`, `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 按测试需求导出当前 release APK，不继续调整计数逻辑；本次包内包含实时教学侧别追踪刷新时机调整，便于先做真机验证后再决定是否继续优化 secondStage 判定灵敏度。

## 2026-03-13 v1.2.11 (98)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260313-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 按测试需求导出最新 release APK；构建阶段修复 `showCupertinoDialog` 上下文类型冲突（改为 `this.context`），确保可成功打包。

## 2026-03-13 v1.2.11 (97)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260313-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求导出最新 release APK，并统一产物到 `build/app/outputs/apk` 目录。

## 2026-03-15 v1.2.11 (99)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `lib/pages/chat/one_sentence_asr_controller.dart`, `lib/features/voice/application/services/voice_input_session_orchestrator.dart`, `CHANGELOG.md`
- Notes: 修复"按住说话"长按后提示"语音识别处理中，请稍候"无法启动的问题：(1) 编排层新增 forceResetToIdle()，当 start 返回 busy 时自动强制重置状态并重试一次；(2) 移除 ASR 控制器内部的重复 Permission.microphone.request() 调用（权限已由上层 EnsureMicrophonePermissionUseCase 统一处理），避免部分设备上二次权限请求卡死；(3) 异常 catch 块也主动调用 forceResetToIdle() 防止状态残留。

## 2026-03-15 v1.2.11 (98)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `lib/pages/chat/one_sentence_asr_controller.dart`, `lib/features/voice/application/services/voice_input_session_orchestrator.dart`, `CHANGELOG.md`
- Notes: 语音输入交互重构为微信"按住说话"模式：点击麦克风切换输入框为长按录音按钮，长按开始录音并弹出波浪柱面板，松手自动停止并识别，结果填入输入框后自动切回文字模式；同时修复底部面板不刷新的根因（showModalBottomSheet 独立 Widget 树导致 setState 无法触发面板重建，改用 AnimatedBuilder + Listenable.merge 驱动面板实时刷新）；ASR 控制器增加 onProgress 分贝回调驱动音量、5 秒无信号超时保护、初始化竞态兜底与 3 秒远程配置超时。

## 2026-03-14 v1.2.11 (97)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/chat/one_sentence_asr_controller.dart`, `CHANGELOG.md`
- Notes: 导出 APK 过程中修复语音识别日志埋点对 `OneSentenceASRParams.binary_data` 进行 getter 访问导致的编译失败，改为记录已采集音频字节数后重新构建并导出 release 包。

## 2026-03-12 v1.2.11 (96)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/pages/home_page.dart`
- Notes: 针对运动规划师回复重复/内部消息泄漏再次从头排查后重构显示链路：新增 `_workoutPlanRawSseBuffer` 完整缓存原始 SSE 块，`_extractWorkoutPlanVisibleReplyFromRawSse` 从该缓存按结构化规则提取可见文本（仅保留 assistant + answer，优先 completed、delta 回退，过滤 `{"` 开头内部 JSON，屏蔽 follow_up/verbose/knowledge），再在 `_handleWorkoutPlanFromBufferedReply` 中使用该可见文本做 stripPlanTags 与展示；PLAN 写入仍保持独立 direct SSE content 捕获链路不变，确保“只隐藏 JSON + 直接生成计划”与规则一致。

## 2026-03-11 v1.2.11 (89)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260311-release.apk`
- Modified: `lib/features/workout_plan/presentation/workout_plan_page.dart`, `lib/features/workout_plan/application/workout_plan_controller.dart`, `lib/features/workout_plan/data/workout_plan_repository.dart`, `lib/pages/video_collect_page.dart`
- Notes: 周计划与实时教学多项增强：(1) 每个动作行增加 40×40 圆角缩略图（从 API point2PictureUrlMap 异步加载，带缓存和占位图），行高和字号增大；(2) 月历休息日灰色背景 + 灰边框 + 灰字明显区分训练日；(3) 组数×个数改为可点击编辑，弹出 iOS 风格 CupertinoPicker 滚轮（1-99），修改后询问同步未来计划；(4) 替换动作和添加动作改用 MovementSelector 全屏页面（可看大 GIF 图区分动作），替代原纯文字列表；(5) 实时教学从仅限"今日计划"扩展为本周任意一天，点击任意日的动作均可进入实时教学并自动连续执行该日所有动作，完成后自动停止不跨日。新增 planDay 参数全链路传递（VideoCollectPage → _loadTodayPlanContext → _checkInCompletedExercise）。

## 2026-03-11 v1.2.11 (88)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260311-release.apk`
- Modified: `lib/pages/chat/chat.dart`, `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 周计划卡片视觉升级与位置优化：(1) 内容展示从线性文本改为 7 天网格化布局，每天一个独立彩色标签（按训练部位配色），未安排训练的天数显示为「休息」；(2) 卡片不再固定在聊天列表末尾，而是作为 Chat 消息按时间顺序嵌入对话流，新消息自然排在卡片之后。Chat 模型新增 workoutPlanTitle、workoutPlanDays 字段。

## 2026-03-11 v1.2.11 (87)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复 PLAN 内容无法写入运动周计划的真正根因（经诊断 toast 确认）：运动规划 Bot 使用深度思考模型（DeepSeek-R1 等），SSE 流的时序为 delta(reasoning_content,content为空) → event:done → conversation.message.completed(content含[PLAN])。之前代码在 listener callback 检测到 done 信号时立即调用 _handleWorkoutPlanFromBufferedReply 并清空 buffer，但此时 completed 事件（携带 PLAN 的最终回复）尚未到达，导致 buffer 为空解析失败。修复方式：将 _handleWorkoutPlanFromBufferedReply 和 _resetWorkoutPlanStreamState 从 listener callback 的 done 分支移至 onDone 回调（HTTP 连接真正关闭后），确保所有 SSE 事件（包括 done 之后的 completed）都已处理完毕再解析计划。同时移除诊断 toast。

## 2026-03-10 v1.2.11 (84)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 彻底重构运动规划 Bot 的 PLAN 内容捕获机制：放弃依赖 SSE 事件解析器（ChatStreamPayloadParser）提取 content 字段的方式（该方式受类型过滤、delta 缓冲、事件格式差异等多重因素影响容易丢失数据），改为直接逐行解析原始 SSE 数据中的 data: 行，用 json.decode 提取每行的 content 字段值，无条件追加到 _workoutPlanRawReplyBuffer；WorkoutPlanParser.tryParse 在累积的 buffer 中用正则找到 [PLAN]...[/PLAN] 标签并解析 JSON。此方式完全绕过 SSE 解析器的所有过滤逻辑，确保无论 Coze 返回何种 SSE 封装格式、type 值或事件类型，PLAN 内容都能被捕获。

## 2026-03-10 v1.2.11 (83)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复 PLAN 内容无法写入的根本原因：SSE 解析器依赖消息的 content 字段提取内容，但运动规划 Bot 的 PLAN 消息可能封装在非标准字段中（如 data 而非 content），导致解析器输出为空、原始缓冲区始终没有 PLAN 数据。新增绕过解析器的直接兜底机制——在 SSE 原始流数据中直接检测 [PLAN]/[/PLAN] 标签，命中时将原始数据追加到缓冲区；WorkoutPlanParser.tryParse 的正则可在原始 SSE 文本中找到 [PLAN]...[/PLAN] 标签并提取 JSON（含多级转义解码容错），确保无论 SSE 封装格式如何变化都能捕获计划内容。

## 2026-03-10 v1.2.11 (82)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `CHANGELOG.md`
- Notes: 修复 PLAN 内容无法写入运动周计划：_cozeInternalTypes 黑名单对 raw 解析器（allowAnyAssistantType: true）也生效，导致运动规划 Bot 的非 answer 类型 SSE 消息（可能携带 PLAN 内容）被直接拒绝、从未进入原始缓冲区。修复方式：黑名单加 !allowAnyAssistantType 守卫，仅对显示用的默认解析器生效；raw 解析器恢复原有的宽松类型策略，靠 delta 缓冲机制和 content startsWith 检查过滤内部 JSON（如 knowledge_recall），同时放行 [PLAN] 开头的合法计划内容。

## 2026-03-10 v1.2.11 (81)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `CHANGELOG.md`
- Notes: 修复 build 80 的 delta 缓冲机制误伤 PLAN 内容：PLAN 消息的 delta 流先发 [PLAN]（正常输出），再发 {"title":...（以 {" 开头被误判为内部 JSON 而屏蔽了整个 messageId）。修复方式：仅对每个 messageId 的首个 delta 做 JSON 检测（isFirstDelta 守卫），一旦首个 delta 已正常输出（如 [PLAN]），后续 delta 即使以 { 开头也不再触发缓冲/屏蔽，保证 PLAN JSON 体完整进入原始缓冲区并被 WorkoutPlanParser 正确解析保存。

## 2026-03-10 v1.2.11 (80)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师聊天窗口显示 Coze 内部 JSON（knowledge_recall 等）的根本原因：运动规划 Bot 的 SSE 流中内部数据的 type 字段可能为 answer 而非 knowledge，导致之前的类型黑名单和单条 content 检查均失效（因为 delta 事件每次只发几个字符的碎片，无法匹配 startsWith 模式）。新增按 messageId 的 delta 内容缓冲机制——当 delta 内容以 { 开头时先缓冲不输出，积累到 2 字符后若为 {" 开头则判定为 JSON 对象并屏蔽该 messageId 的所有后续 delta 和 completed 事件；非 JSON 内容则立即 flush 缓冲正常显示。同时对 completed-only 消息直接检查完整 content 是否以 {" 开头并拦截。

## 2026-03-10 v1.2.11 (79)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师聊天窗口泄漏 Coze 内部消息（knowledge_recall/verbose 等原始 JSON 直接显示）及 PLAN 内容未写入运动周计划的问题：在 ChatStreamPayloadParser 中新增 Coze 内部消息类型黑名单（knowledge、knowledge_recall、verbose、function_call、tool_response、tool_output、follow_up），无论 allowAnyAssistantType 开关状态一律拦截；同时增加 content 层面的 {"msg_type": 特征检测兜底，防止 type 字段缺失或为 answer 时内部 JSON 仍泄漏到 UI 和原始 buffer。

## 2026-03-10 v1.2.11 (78)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `lib/features/workout_plan/application/workout_plan_parser.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师纯 PLAN 回复不触发前端反馈：放宽 planner 原始流解析（命中 PLAN 标签时绕过类型/content_type 限制，并支持非 message 事件/嵌套 JSON 回收），同时增强 PLAN 内 JSON 的转义解码容错，确保周计划可被解析保存并正确触发反馈卡片。

## 2026-03-10 v1.2.11 (77)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/features/workout_plan/application/workout_plan_parser.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师计划更正失败：bot 返回新计划时先清除"应用到今后所有计划"标记，避免旧自定义计划覆盖新计划导致更正无效、摘要卡片与详情页数据不一致；同时将 PLAN 标签正则改为大小写不敏感，兼容 bot 返回小写标签的情况。

## 2026-03-09 v1.2.11 (76)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/features/workout_plan/presentation/workout_plan_page.dart`, `CHANGELOG.md`
- Notes: K线交互升级：支持长按锁定选中点、抬手自动恢复最新点；新增锁定状态标记与周/月图例（上涨/下跌），并可通过点击/滑动查看单日开收高低与涨跌值。

## 2026-03-09 v1.2.11 (75)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/features/workout_plan/presentation/workout_plan_page.dart`, `CHANGELOG.md`
- Notes: 热量 K 线新增图例与交互明细：周/月统计区域增加上涨/下跌图例与“点击/滑动查看详情”提示；支持触摸查看单日开收高低和涨跌值，并在图中显示选中参考线。

## 2026-03-09 v1.2.11 (74)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/features/workout_plan/presentation/workout_plan_page.dart`, `CHANGELOG.md`
- Notes: 在周计划与月计划统计区域新增热量 K 线可视化（周 K 线展示周一到周日趋势，月 K 线展示当月逐日趋势），并保留当日/周累计/月累计热量指标用于对照。

## 2026-03-09 v1.2.11 (73)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/features/workout_plan/data/workout_plan_repository.dart`, `lib/features/workout_plan/application/workout_plan_controller.dart`, `lib/features/workout_plan/presentation/workout_plan_page.dart`, `CHANGELOG.md`
- Notes: 周/月计划新增热量统计：周计划头部增加当日消耗与本周累计；月计划汇总卡增加当日消耗与本月累计；数据层新增日期区间日志查询并在控制层补充周日志加载，确保统计随实时教学热量更新。

## 2026-03-09 v1.2.11 (72)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/features/workout_plan/data/workout_plan_repository.dart`, `CHANGELOG.md`
- Notes: 导出 APK 过程中修复构建阻塞问题：移除 `WorkoutPlanRepository` 中重复的动作编辑方法定义，确保 release 包可成功打出。

## 2026-03-09 v1.2.11 (71)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复会话连续性：handleResponseStream 中一旦捕获到 conversation_id 就立即写入 CozeSessionManager（fire-and-forget），chatReq 发送前始终优先从持久化存储读取（不依赖内存缓存），彻底消除 `_latestConversationId` 内存时序问题。

## 2026-03-09 v1.2.11 (70)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/config/coze_session_manager.dart` (新增), `lib/pages/home_page.dart`, `lib/features/workout_plan/application/workout_plan_parser.dart`, `CHANGELOG.md`
- Notes: 用户会话全持久化：新增 CozeSessionManager，user_id 优先用登录用户 ID、兜底用 SharedPreferences 持久 UUID；每个 Bot 的 conversation_id 按 botId 分别存储到 SharedPreferences，所有 Bot（包括运动规划师和动作教学 Bot）均享受跨重启/重装的会话延续；清理 WorkoutPlanParser 中的旧 conversation_id 逻辑。

## 2026-03-09 v1.2.11 (69)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 彻底修复运动规划师会话 ID 不连续：删除多余的 `_latestWorkoutPlanConversationId` 独立缓存，运动规划 Bot 回归和动作教学 Bot 完全一致的 `_latestConversationId` 单链路；SharedPreferences 仅在 `_latestConversationId` 为空时（如 App 冷启动）做兜底恢复。

## 2026-03-09 v1.2.11 (68)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 进一步修复运动规划师会话 ID 不统一：将该 Bot 的会话缓存与通用 `_latestConversationId` 解耦，发送阶段优先复用运动规划专用会话；流结束阶段增加 `response -> latest -> request` 三层兜底后再持久化，避免与其他 Bot 会话串用导致后台会话 ID 变化。

## 2026-03-09 v1.2.11 (67)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260309-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师对话 `conversation_id` 持久化竞态：在流结束时等待本地保存完成，再发起下一次对话，避免后台会话 ID 频繁跳变；随后导出最新 release 包。

## 2026-03-08 v1.2.11 (66)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260308-release.apk`
- Modified: `lib/features/workout_plan/` (多个文件), `lib/pages/video_collect_page.dart`
- Notes: 运动计划页面重构为「本周/本月」双 Tab 结构；本月 Tab 新增 iOS 风格月历视图，展示训练部位、完成状态（完成/1/5）和热量；勾选动作时自动同步每日记录；实时教学结束时将热量写入日志；周计划中点击动作名称可直接进入动作教学+实时教学。

## 2026-03-08 v1.2.11 (65)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260308-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/features/workout_plan/application/workout_plan_parser.dart`
- Notes: 未选择动作时左上角显示"运动规划师"；运动规划 Bot 的 conversation_id 通过 SharedPreferences 独立持久化，切换动作后回来仍可延续对话上下文。

## 2026-03-08 v1.2.11 (64)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260308-release.apk`
- Modified: `lib/features/workout_plan/` (新增), `lib/pages/my_page.dart`, `lib/pages/home_page.dart`
- Notes: 新增运动计划功能：Coze 运动规划 Bot（7614824811906596905）返回带 [PLAN] 标签的结构化训练计划后自动解析存储；"我的"页面新增运动计划入口卡片并显示完成进度；运动计划详情页支持按训练日分组、勾选完成；未选择动作时默认接入运动规划 Bot。

## 2026-03-07 v1.2.11 (63)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修复实时教学页热量显示细节：主计数恢复居中位置、右侧热量数字去除干扰数字并改为 `#BFFF00`、动作名匹配时机优化并增加 MET 兜底，避免热量长期显示为 0；随后重新导出 release 包。

## 2026-03-07 v1.2.11 (62)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/config/asset_config.dart`, `assets/lottie/numbers.json`, `lib/pages/setting_page.dart`, `CHANGELOG.md`
- Notes: 实时教学主页在计数数字右侧新增 `numbers` 动效并实时显示训练热量（下方显示“大卡”，文字使用主色）；同时设置页改为年龄单位“岁”、移除“已选择音色”文案并去掉滚轮弹窗文字下划线视觉。

## 2026-03-07 v1.2.11 (61)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/setting_page.dart`, `lib/controllers/settings_controller.dart`, `CHANGELOG.md`
- Notes: 在“我的-设置”页新增运动信息设置（性别、身高、年龄、体重、体脂率、训练强度）并采用 iOS 风格滚轮选择；同时将实时语音音色选择改为同款滚轮弹窗并统一主色视觉，完成 release 包导出。

## 2026-03-06 v1.2.11 (60)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/features/realtime_coach/application/realtime_coach_engine.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 实时教学页新增“侧别锁定实验开关”，在实时计数引擎与优先角度高亮中统一启用“锁定已选左右侧，直到该侧丢失才切换”，用于抑制大臂/大腿动作中的左右跳变抖动；同时保持可一键回滚并重新导出 release 包。

## 2026-03-06 v1.2.11 (59)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学页新增开场 5 秒倒计时：倒计时期间中央计数区仅显示倒计时动画并隐藏计数数字，骨骼识别继续运行但不进行角1计数，左侧进度条小球待倒计时结束后再开始移动；随后导出 release 包用于测试。

## 2026-03-06 v1.2.11 (58)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学页开场新增一次性 TTS 播报“XX训练开始，请正/侧/背面向镜头”，并保持顶部角度提示文案显示 5 秒；随后导出最新 release 包。

## 2026-03-06 v1.2.11 (57)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 基于截图对比进一步修正放大按钮位置：移除额外右下偏移并将视觉溢出锚点改为中心对齐，保证保持输入框原布局的同时，让机器人按钮回到原始中心位放大显示。

## 2026-03-06 v1.2.11 (56)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 机器人按钮放大方案升级为跨机型自适配：视觉尺寸改为“按屏幕短边计算 + 最小/最大阈值约束”，并追加右下偏移修正，避免在不同屏幕比例下出现偏左上或覆盖输入框的问题。

## 2026-03-06 v1.2.11 (55)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 修复机器人按钮放大后的锚点偏移问题，将视觉溢出对齐从 `topLeft` 调整为 `bottomRight`，保证聊天框位置不变的同时让按钮回到预期右下角区域。

## 2026-03-06 v1.2.11 (54)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 修复机器人按钮放大导致聊天输入区被挤压的问题：改为“布局占位固定为历史尺寸 + 视觉层溢出放大”方案，使聊天框大小与位置恢复原状，同时保留按钮放大与回滚开关。

## 2026-03-06 v1.2.11 (53)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 在已放大的基础上将聊天主页右下角机器人按钮再放大 1 倍（`_actionScanSizeEnlarged: 124 -> 248`），并保留尺寸回滚开关后重新导出 release 包。

## 2026-03-06 v1.2.11 (52)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 为聊天主页右下角机器人按钮新增“放大尺寸回滚开关”，默认启用放大并保留历史尺寸与渲染比例常量，便于单点回滚后快速对比验证；随后重新导出 release 包。

## 2026-03-06 v1.2.11 (51)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 按视觉反馈进一步放大并居中裁剪右下机器人 Lottie，隐藏底部状态预览栏；同时新增“每次 Coze 文字气泡弹出触发 jump”事件信号，并保持 `jump > alert > thinking > idle` 状态优先级后重新导出 release 包。

## 2026-03-06 v1.2.11 (50)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260306-release.apk`
- Modified: `lib/pages/chat/bottom_input_field.dart`, `lib/pages/home_page.dart`, `lib/config/asset_config.dart`, `assets/lottie/ai_robo.json`, `CHANGELOG.md`
- Notes: 聊天页右下角“动作扫描”按钮替换为机器人 Lottie，并新增 `jump > alert > thinking > idle` 状态优先级与触发规则（发送消息/实时语音触发 alert、等待回复或骨骼识别触发 thinking、点击触发 jump）；同时裁剪底部预览区并放大渲染，恢复 idle 视觉尺寸后导出 release 包复测。

## 2026-03-05 v1.2.11 (49)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260305-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学页默认切换为进阶模式；新手模式关闭左侧计时条小球与计时判定，仅保留角1起终点达标链路；同时移除进度条顶部“停顿/红灯”和入场绿色提示，并将“未识别到全身”提示放大并移动到屏幕中部区域。

## 2026-03-05 v1.2.11 (48)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260305-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复主页切换动作后历史记录分割延迟问题：动作切换时立即重置会话分割上下文并在聊天时间戳区域插入“已选择XX动作”标记，确保新动作对话不再写入旧动作历史。

## 2026-03-05 v1.2.11 (47)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260305-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复文本聊天到实时语音的上下文衔接，增强 `conversation_id` 在流式返回中的提取与兜底解析，确保创建语音房间时可稳定携带该字段。

## 2026-03-05 v1.2.11 (46)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260305-release.apk`
- Modified: `lib/features/chat/application/services/coze_realtime_voice_chat_service.dart`, `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 实时语音链路新增用户语音转写事件处理并在主页聊天中显示，随后将用户转写与助手回复成对写入历史记录后导出最新 release 包。

## 2026-03-05 v1.2.11 (45)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260305-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按需求直接执行 release 构建，并将最新 APK 按版本号与日期规范导出到统一目录。

## 2026-03-04 v1.2.11 (44)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260304-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按需求执行 release 构建并导出最新 APK 到统一目录。

## 2026-03-04 v1.2.11 (43)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260304-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求执行 release 构建并导出到统一 APK 目录。

## 2026-03-04 v1.2.11 (42)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260304-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求执行 release 构建并导出到统一 APK 目录。

## 2026-03-04 v1.2.11 (41)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260304-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求再次执行 release 构建并导出到统一 APK 目录。

## 2026-03-04 v1.2.11 (40)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260304-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求再次执行 release 构建并导出到统一 APK 目录。

## 2026-03-03 v1.2.11 (39)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260303-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 再次导出 APK 时修复实时语音增量文本刷新的静态常量访问编译错误，随后完成 release 构建并导出。

## 2026-03-03 v1.2.11 (38)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260303-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求再次执行 release 构建并覆盖导出最新 APK，供真机复测。

## 2026-03-03 v1.2.11 (37)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260303-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按测试需求复用最新成功构建产物并按规范导出到统一 APK 目录。

## 2026-03-02 v1.2.11 (36)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复上传视频叠层同步逻辑导致的“短暂播放后卡住”问题：移除暂停追帧状态机，改为仅动态降速追帧，并将渲染取帧从“历史帧”改为“就近帧”，避免UI停摆。

## 2026-03-02 v1.2.11 (35)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复上传视频叠层同步策略中的暂停恢复死锁，避免视频与骨骼“动一下后停住”，并导出 release 包用于复测。

## 2026-03-02 v1.2.11 (34)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 上传视频骨骼叠层新增自适应同步（落后时降速/短暂停追帧后恢复），并将上传分析采样步长调整为 frameSkipCount=10，进一步缩小视频与骨骼时间差后导出 release 包复测。

## 2026-03-02 v1.2.11 (33)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复重新识别/重新上传时视频不重播的bug（同路径早返回），以及骨骼点初始偏移（视频先于骨骼播放）。视频改为等待首帧骨骼数据到达后才 seekTo(0)+play()，确保完全同步。

## 2026-03-02 v1.2.11 (32)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 修复骨骼点播放与视频不同步问题：frameSkipCount 从 1 改为 8（输出约 3.75fps 源帧率），同时移除原生层跳过帧的无效 sleep，使分析速度跟上 2x 播放。

## 2026-03-02 v1.2.11 (31)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 上传视频骨骼叠层改为按 `frameTimeMs` 与播放器进度对齐渲染，上传分析改为不跳帧（frameSkipCount=1），并将播放器改为单次播放不循环，避免骨骼与人物动作脱节及持续占用资源后导出 release 包复测。

## 2026-03-02 v1.2.11 (30)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260302-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 上传视频展示改为 2x `video_player` 播放并仅绘制最新骨骼点叠层，移除上传链路 `bitmap` 预览传输以降低主线程开销，同时保持姿态识别计算与结果汇总链路不变后导出 release 包复测。

## 2026-03-01 v1.2.11 (29)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/video_collect_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/PoseData.java`, `CHANGELOG.md`
- Notes: 采用方向C将骨骼结果传输改为轻量数组并解耦UI刷新后，导出 release 包用于上传视频检测速度与帧率复测。

## 2026-03-01 v1.2.11 (28)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 修正上传分析速度方向误配，恢复 speed=2.0 与 targetOutputFps=30，并将预览位图推送降频（每3个处理帧推送1次）减少无关开销，提升整体处理速度后重新导出 release 包。

## 2026-03-01 v1.2.11 (27)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 按最新调参反馈将上传分析通道播放参数从 2.0 调整为 0.5（目标30fps保持不变），用于验证“时长倍速与速度倍速”方向假设后导出 release 包。

## 2026-03-01 v1.2.11 (26)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 按需求将上传分析通道从“2倍速+20fps”切换为“2倍速+30fps”目标，以提升压缩时长场景下的识别帧密度后重新导出 release 包。

## 2026-03-01 v1.2.11 (25)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/lib/flutter_posetracker.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 上传视频分析通道切到“20秒压缩为10秒 + 目标20fps”策略（speed=2.0、targetOutputFps=20），并由插件根据视频实际fps动态计算采样步长，兼顾速度与识别帧密度。

## 2026-03-01 v1.2.11 (24)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/widgets/my_image_widget.dart`, `lib/pages/video_player_page.dart`, `../flutter_posetracker/lib/flutter_posetracker.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 按“上传分析优先准确率”要求将上传视频通道改为更高识别采样（frameSkip=2）并适度放慢播放节奏（speed=0.85），同时保留后台线程解耦与预览节流，重新导出 release 包供体验验证。

## 2026-03-01 v1.2.11 (23)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 上传视频分析链路改为后台单线程执行并引入会话取消机制，预览图改为间隔帧推送且 Flutter 端增加100ms节流与无拷贝更新，降低分析期间页面掉帧后重新导出 release 包。

## 2026-03-01 v1.2.11 (22)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `../flutter_posetracker/android/src/main/java/com/kxgcc/flutter_posetracker/FlutterPosetrackerPlugin.java`, `CHANGELOG.md`
- Notes: 实时教学链路做最小性能优化（识别降频到24fps、输入宽度降到360、打开相册期间暂停识别）并将逐帧推理改为后台单线程 latest-frame-wins 队列，降低主线程阻塞后重新导出 release 包。

## 2026-03-01 v1.2.11 (21)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 基于“按信息来源过滤而非关键词过滤”修正后重新导出 release 包，供历史与主页显示逻辑联测。

## 2026-03-01 v1.2.11 (20)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/controllers/chat_history_controller.dart`, `lib/pages/chat/chat_history_page.dart`, `lib/pages/chat/chat_history_detail_page.dart`, `CHANGELOG.md`
- Notes: 历史会话链路补齐（仅隐藏前端自动提示词、保留 Coze 回复）、时间标签规则统一到主页，并在历史详情新增视频缩略图与可继续对话输入区后导出 release 包供联测。

## 2026-03-01 v1.2.11 (19)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/chat/bubble.dart`, `CHANGELOG.md`
- Notes: 历史记录恢复主聊天时改为复用顶部视频区并自动恢复视频预览，避免视频回退到旧气泡布局导致位置尺寸变化；同步移除旧视频气泡播放按钮并统一“重新识别”样式后重新导出 release 包。

## 2026-03-01 v1.2.11 (18)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/chat/chat_history_page.dart`, `lib/pages/chat/chat_history_detail_page.dart`, `CHANGELOG.md`
- Notes: 历史卡片改为先进入独立详情页浏览，新增“恢复到主聊天”按钮后才回填主页会话，避免误触直接覆盖当前主页 agent。

## 2026-03-01 v1.2.11 (17)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/chat/chat_history_page.dart`, `lib/controllers/chat_history_controller.dart`, `CHANGELOG.md`
- Notes: 聊天历史页改为动作会话卡片列表（含搜索、最近消息预览、动作缩略图回退），保持本地数据库存储与原有会话恢复链路，并完成 release 自检打包导出。

## 2026-03-01 v1.2.11 (16)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 根据验收反馈微调顶部“教学/历史/我的”文案位置、将分析时间改为屏幕中轴居中显示，并上移输入框使其与动作扫描顶部对齐后重新导出 release 包。

## 2026-03-01 v1.2.11 (15)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260301-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 导出 release 包时修复 `MediaQuery` 调用的 `context` 名称冲突，确保构建通过并按规范命名输出到 APK 目录。

## 2026-02-28 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/chat/bubble.dart`, `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 按用户复测反馈修正聊天页与 `pencil-new.pen` 的差异（气泡样式、右下扫描尺寸、左下话筒、发送飞机图标、动作名滚动速度与完整显示）并重新导出 release 包。

## 2026-02-28 v1.2.11 (13)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/chat/bubble.dart`, `lib/pages/chat/bottom_input_field.dart`, `CHANGELOG.md`
- Notes: 将聊天界面按 `pencil-new.pen` 完整同步到代码（含 DM Sans/Inter 字体与顶部动作名自动横向滚动），并导出 release 安装包验证效果。

## 2026-02-28 v1.2.11 (12)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260228-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按默认 release 流程重新导出 APK，并将产物统一放到 build/app/outputs/apk 目录。

## 2026-02-28 v1.2.11 (11)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/config/coze_chat_config.dart`, `CHANGELOG.md`
- Notes: 为排查上传视频后 Coze 偶发鉴权失败，增加 COZE_SERVICE_TOKEN 内置兜底并重新导出 release 包验证。

## 2026-02-28 v1.2.11 (10)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 将实时识别输入帧率提升至 60fps、目标识别帧率提升至 45fps，并重新导出 release 包用于性能对比测试。

## 2026-02-28 v1.2.11 (9)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学页按标注收敛界面信息（移除顶部阶段文案、右侧角度播报、识别框角标签、侧边条底部发力/卸力字样），识别帧率恢复到 30fps，并修复计数变化特效为数字本体脉冲发光。

## 2026-02-28 v1.2.11 (8)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 基于最新实时教学页面调整重新导出 release 包，按版本号与日期规则命名用于真机复测。

## 2026-02-28 v1.2.11 (7)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修复顶部模式头像显示、移除进度条中间多余元素，重构目标球为“发力1.5s上行→顶端等待→识别到卸力后下行2s”，并提升可见度与流畅度后导出验证包。

## 2026-02-28 v1.2.11 (6)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修复卸力结束后可能出现的监测空档，改为回到起点即立即进入下一轮发力监测，并导出最新 release 包用于验证。

## 2026-02-28 v1.2.11 (5)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 重新导出最新 release 安装包供页面动效改动验证，产物按版本号与日期标准命名。

## 2026-02-28 v1.2.11 (4)
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`
- Notes: 导出 APK 前修复实时教学计数组件的括号闭合错误，确保 release 构建可通过并按标准命名产物。

## 2026-02-28 v1.2.11 (3)
- Exported `release` APK to `build/app/outputs/flutter-apk/app-v1.2.11-20260228-release.apk`
- Modified: (none)
- Notes: 按默认 release 流程重新导出 APK 并重命名。

## 2026-02-28 v1.2.11 (2)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-app-v1.2.11-20260228-release.apk`
- Modified: `lib/pages/video_collect_page.dart`
- Notes: 实时教学页进度条重构——紫蓝渐变填充（#38BDF8→#3B82F6→#7C3AED 下→上）、高度改为屏幕60%上下居中、顶部红绿灯+停顿标签、底部发力/卸力标签、边框色改为 #818CF8、动画改用 Curves.easeInOut 240ms。

## 2026-02-28 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260228-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按默认 release 流程导出并将 APK 重命名为包含版本号和日期的标准文件名。

## 2026-02-27 v1.2.11
- Exported `release` APK to `build/app/outputs/flutter-apk/app-v1.2.11-20260227-release.apk`
- Modified: `lib/pages/video_collect_page.dart`
- Notes: 提升实时教学叠层刷新到 40fps，修复骨骼像素对齐并增加人体边框内骨骼绘制，同时统一发力/回落阶段的颜色与边缘泛光表现。

## 2026-02-27 v1.2.11
- Exported `release` APK to `build/app/outputs/flutter-apk/app-v1.2.11-20260227-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 二次修复骨骼与人物对齐（统一预览居中映射、引入 bbox 边框映射）、相机改为 16:9 + fitWidth 减少前置偏位，并按 `pencil-new.pen` 调整顶部文字/中部提示与计数位置字号及动画平滑度。

## 2026-03-07 v1.2.11 (14)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 实时教学页热量显示改为锚定右侧数字区域下层槽位（保留主计数居中不偏移），并重新导出 release 包用于真机确认。

## 2026-03-07 v1.2.11 (15)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修复 previewOnly 实时模式未启动计时导致 kcal 恒为 0 的问题，进入实时页后自动启动计时链路并重新导出 release 包验证。

## 2026-03-07 v1.2.11 (16)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 右侧热量显示改为完整使用 `numbers.json` 原始 Lottie 作为数字主体（移除绿色文本覆盖与局部裁切），先对齐原素材效果后再做数值映射细化。

## 2026-03-07 v1.2.11 (17)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 将 Lottie 三位数字文本层改为按实时 kcal 绑定（替换素材预览数字），并恢复右侧数字槽位裁切定位以对齐目标展示区域。

## 2026-03-07 v1.2.11 (18)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 右侧数字组件左移并下调可视区域以避免顶部裁切；数字色改为橄榄绿；热量单位由大卡改为千焦并按 `kJ = kcal * 4.2` 计算与展示。

## 2026-03-07 v1.2.11 (19)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260307-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 将右侧数字展示扩展为四位（0000~9999），并进一步左移与下调显示窗口以兼顾完整可见和对齐位置。

## 2026-03-10 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/chat/bubble.dart`, `lib/pages/chat/chat.dart`, `CHANGELOG.md`
- Notes: 主页聊天新增“30 秒未收到 Coze 内容时在发送气泡左侧显示重发 icon 并支持点击重发”逻辑，同时修复构建期 `MediaQuery` 上下文解析冲突后重新导出 release 包。

## 2026-03-10 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `CHANGELOG.md`
- Notes: 修复运动规划师回复中仅包含内部 plan 指令时的流结束时序：`onDone` 增加缓冲兜底解析与落库，避免误判失败导致周计划未保存、主页摘要卡片不显示。

## 2026-03-10 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260310-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `CHANGELOG.md`
- Notes: 运动规划师链路新增原始流内容累积兜底（不依赖严格 answer 过滤）并将超时阈值调整为 60 秒，修复后台已返回 PLAN 但前端未写入计划/未显示卡片的问题。

## 2026-03-11 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260311-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 导出 release 包过程中修复实时教学页今日计划休息逻辑里的未定义提示调用，确保构建通过并生成可测试安装包。

## 2026-03-11 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260311-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/pages/video_player_page.dart`, `CHANGELOG.md`
- Notes: 今日计划休息栏新增下一个动作名与动图预览；动作间休息新增“看教学视频”入口并在教学视频页显示同步倒计时（到 0 不自动返回），导出 release 包用于联动流程验证。

## 2026-03-12 v1.2.11 (95)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/pages/home_page.dart`
- Notes: 换用显示层兜底方案彻底修复运动规划师内容重复/内部 JSON/follow_up 泄漏：之前的 parser 层修复（_postDoneAnswerDelivered、messageId 去重）未生效，说明 `event: done` 与后续 completed 事件在同一 SSE 块内到达，parser 的 `_done` 标记在处理完全部事件后才有意义。本次在 `handleResponseStream` 的 workout plan bot 路径增加三层防护：(1) 对 mergedContent 先用 _cleanWorkoutPlanDisplayText 移除 `{"msg_type":...}` 内部 JSON；(2) 对比 lastMessage 已有文本与新内容的前缀，如果 80 字符匹配则判定为 completed 事件重复了 delta 内容，直接丢弃；(3) 对拼接后的 combined 文本做 _stripSelfDuplicatedContent 自重检测（在 combined 中查找首 80 字符的第二次出现，截断重复段落），兜住单块内 delta+completed 同时输出导致的自身重复。这三步在显示层直接剥离污染内容，不依赖 parser 的时序或 messageId 准确性。

## 2026-03-12 v1.2.11 (94)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/features/chat/application/services/chat_stream_payload_parser.dart`, `lib/pages/home_page.dart`
- Notes: 彻底修复运动规划师聊天内容重复和内部消息泄漏的根因：之前的 streamCompletedInChunk 守卫仅对跨块场景有效，但 event:done 和后续 completed 事件常在同一 SSE 块内到达，handleResponseStream 在守卫生效前就已处理整块。本次在 ChatStreamPayloadParser 层面修复：(1) 新增 _postDoneAnswerDelivered 标记，_done 后仅放行第一个通过 answer 过滤的 completed 事件（支持深度思考模型的最终回复），之后所有事件直接丢弃，从源头阻断 verbose/follow_up/重复 answer 进入显示层；(2) 新增 _processedCompletedIds 集合对 completed 事件按 messageId 去重，防止同 ID 事件被处理两次。保留 home_page 的 streamCompletedInChunk 守卫和 _cleanWorkoutPlanDisplayText 作为跨块安全网。

## 2026-03-12 v1.2.11 (93)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/pages/home_page.dart`
- Notes: 修复 build 92 中 PLAN 不生成的问题：恢复原始缓冲区无过滤捕获（遵循规则"PLAN 内容捕获使用独立的直接 SSE data 行提取，不依赖任何解析器"），确保所有 content 字段无条件进入 _workoutPlanRawReplyBuffer；将内部 JSON 清理改为显示层处理——新增 _cleanWorkoutPlanDisplayText 方法，在 _handleWorkoutPlanFromBufferedReply 中对 stripPlanTags 后的文本移除 {"msg_type":...} 等内部消息，避免 knowledge_recall/verbose 内容污染聊天气泡；保留 streamCompletedInChunk 守卫防止 done 后的 SSE 事件重复渲染。

## 2026-03-12 v1.2.11 (92)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/pages/home_page.dart`
- Notes: 修复运动规划师聊天内容重复显示和内部消息泄漏：(1) 在 `event: done` 后对后续 SSE 事件加 `streamCompletedInChunk` 守卫，阻止 `conversation.message.completed` 等事件被 reset 后的显示解析器当作新内容再次渲染（根因：深度思考模型的 delta 事件 content 为空，完整回复仅在 done 之后的 completed 事件中到达，但此时 parser 已 reset 丢失 messageId 跟踪）；(2) 原始缓冲区捕获增加过滤，跳过 `role=user`（用户问题回显）和 `{"` 开头的内部 JSON（knowledge_recall/verbose/generate_answer_finish），避免 `stripPlanTags` 产出的显示文本混入非 answer 内容。

## 2026-03-12 v1.2.11 (91)
- Exported `release` APK to `build/app/outputs/apk/release/radish-coach-v1.2.11-20260312-release.apk`
- Modified: `lib/pages/home_page.dart`, `lib/pages/selector/movement_selector.dart`, `lib/features/workout_plan/presentation/workout_plan_page.dart`
- Notes: (1) App 启动/回到前台时检查周计划中今日是否有未完成动作，有则弹窗展示各动作完成状态并询问是否开启/继续今日计划；(2) 动作选择一级列表新增"运动规划师"入口（视觉沿用部位卡片风格），点击后清空已选动作回到规划师模式；(3) 周计划添加/替换动作场景通过 showPlannerEntry=false 屏蔽规划师入口；(4) 修复 package:path 的 context 变量与 Widget BuildContext 命名冲突导致的编译错误。

## 2026-03-12 v1.2.11 (90)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260312-release.apk`
- Modified: `lib/features/workout_plan/presentation/workout_plan_page.dart`, `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 周计划与休息面板的动作预览图改为优先使用 GIF 链接并保持循环播放，同时补充 VIP 动作自动跳转会员页的训练入口校验后导出 release 包验证。

## 2026-03-13 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/release/app-v1.2.11-20260313-release.apk`
- Modified: `CHANGELOG.md`
- Notes: 按默认 release 流程导出 APK 并生成带版本号与日期的标准命名产物，供功能回归测试。

## 2026-03-14 v1.2.11
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 按实时教学页字体与动态能量数字改动导出 release APK，产物统一输出到 `build/app/outputs/apk` 便于安装验证。

## 2026-03-14 v1.2.11 (2)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `assets/images/realtime_ui/bottom_bar_group.svg`, `assets/images/realtime_ui/menu_more.svg`, `assets/images/realtime_ui/timing_track_slot.svg`, `assets/images/realtime_ui/timing_fill_gradient.svg`, `pubspec.yaml`, `pubspec.lock`, `CHANGELOG.md`
- Notes: 完成实时教学页第二轮像素对齐（顶部结构、底部栏、进度槽/计时球）与计数/KJ 数字防挤压后重新导出 release 包，供真机验收。

## 2026-03-14 v1.2.11 (3)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 将实时教学页顶部与底部交互改为弹性布局适配并补充计数数字 FittedBox 兜底后，重新导出 release 包用于多机型验证。

## 2026-03-14 v1.2.11 (4)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `assets/images/realtime_ui/timing_track_slot.svg`, `assets/images/realtime_ui/timing_fill_gradient.svg`, `assets/images/realtime_ui/timing_dot_ball.svg`, `CHANGELOG.md`
- Notes: 按实时教学页进度条替换需求接入指定 SVG（总槽/水柱/计时球），并为槽与水柱增加可见兜底层后导出 release 包供真机验证。

## 2026-03-14 v1.2.11 (5)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 进度条与计时球显示链路改为稳定可见方案（水柱与球改用原生可视绘制、保留时序驱动逻辑）后重新导出 release 包用于真机验证。

## 2026-03-14 v1.2.11 (6)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修正实时教学页近期交互与版式细节（提醒栏位上移到顶部提示区、镜头切换后强制重建相机会话以稳定取景范围、底部主按钮文案居中与工具文案调整）后重新导出 release 包供真机测试。

## 2026-03-14 v1.2.11 (7)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 调整实时教学页计数与 KJ 区域布局（去除本次消耗前导零、统一左右数值高度并整体下移）并补强计时球可见性后，重新导出 release 包用于真机验证。

## 2026-03-14 v1.2.11 (8)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260314-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `lib/features/workout_plan/data/workout_plan_repository.dart`, `CHANGELOG.md`
- Notes: 实时教学页新增按动作/组/次的问题日志查看入口（菜单三横线）并将发力/停顿/卸力问题映射为向心/顶峰收缩/离心，同时修复日训练日志 upsert 覆盖 calories 导致今日/周/月热量累计异常后导出 release 包验证。

## 2026-03-15 v1.2.11 (9)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 修正实时教学页计时球最低点位逻辑，允许计时球落到进度条底部（动作选择入口与周计划入口统一生效）后导出 release 包用于真机测试。

## 2026-03-15 v1.2.11 (10)
- Exported `release` APK to `build/app/outputs/apk/app-v1.2.11-20260315-release-r2.apk`
- Modified: `lib/pages/video_collect_page.dart`, `CHANGELOG.md`
- Notes: 将实时教学页中央计数字体恢复为默认字间距后重新导出 release 包；因标准文件名 APK 被系统占用，最新包以同目录备用文件名 `-r2` 输出。
