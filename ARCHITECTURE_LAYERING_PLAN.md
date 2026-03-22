# 大改动分层方案（长期运营版）

## 1. 目标与边界

本方案用于在不破坏现有业务可用性的前提下，逐步将当前工程从“页面控制器耦合型”演进到“可维护、可扩展、可运营”的分层架构。

### 1.1 核心目标

- 降低超级控制器（尤其 `HomePageController`）复杂度和耦合度。
- 明确 UI、业务、数据、平台能力的边界，避免继续堆积“屎山代码”。
- 建立长期运营所需的可观测性（日志、链路、错误归因）与发布护栏（门禁、回滚）。
- 让后续新增需求可以按模块迭代，而不是全局联动改动。

### 1.2 非目标（本阶段暂不做）

- 不在一次改造中全面替换 GetX/Provider。
- 不一次性重写所有页面；采用“旧逻辑可运行 + 新分层逐步接管”的增量迁移。
- 不变更核心业务规则（支付规则、ASR识别策略、动作分析协议）本身。

## 2. 当前问题（按风险排序）

1. `lib/pages/home_page.dart` 中状态、流程、插件、DB、网络高度耦合，单点复杂度过高。  
2. 控制器直接操作数据库、网络与插件，缺少可替换的数据边界。  
3. 状态管理模式混用（GetX + Provider），状态源存在分散。  
4. 缺少统一业务日志与链路标识，线上问题难复盘。  
5. UI 层承担过多业务流程分支，回归测试成本持续升高。  

## 3. 目标分层架构

## 3.1 分层原则

- `presentation`：只负责 UI 事件、状态渲染、交互反馈，不直接操作 HTTP/DB/插件。
- `application`：用例编排层，串联业务流程（例如“录制-分析-聊天”完整链路）。
- `domain`：稳定业务模型与仓储接口，尽量不依赖具体框架。
- `data`：接口实现（远端 API、本地 DB、插件适配器）。
- `core`：跨模块基础能力（日志、错误、配置、结果对象、工具）。

## 3.2 建议目录（增量落地）

```text
lib/
  core/
    error/
    logging/
    result/
    config/
  shared/
    widgets/
    formatters/
  features/
    chat/
      presentation/
      application/
      domain/
      data/
    movement/
    video_analysis/
    payment/
    membership/
    voice/
    profile/
  app/
    bootstrap/
    routing/
```

说明：旧文件暂不强制迁移到新目录，采用“新增走新层，旧逻辑逐步收敛”策略。

## 4. 核心子系统拆分策略

## 4.1 训练/聊天主链路（优先级 P0）

现状：`HomePageController` 同时管动作选择、录制、姿态流解析、聊天流式拼接、落库。  
目标拆分：

- `SessionOrchestrator`（application）：会话生命周期、UUID、流程编排。
- `VideoAnalysisUseCase`（application）：视频解析用例。
- `ChatStreamUseCase`（application）：聊天流式输出用例。
- `ChatRepository`（domain/data）：统一远端流式接口 + 本地落库。
- `PoseTrackerAdapter`（data）：封装 `flutter_posetracker`，屏蔽插件细节。

## 4.2 支付子系统（优先级 P0）

- 保留 `PaymentService` 单例入口，但将通道策略下沉为 `PaymentChannelPolicy`。
- 抽离 `PaymentGateway` 接口，分离微信/支付宝实现与回调处理。
- 增加支付链路日志字段：`orderId/payOrderId/channelCode/traceId`。

## 4.3 语音子系统（优先级 P1）

- 拆分 `VoicePanelState`（UI）与 `AsrSessionUseCase`（业务）。
- `AsrProviderAdapter` 封装 asr plugin，UI 不直接处理底层流闭合细节。
- 保留现有实时波浪与识别文本展示能力，先保证行为一致再优化实现。

## 4.4 历史记录与时间分组（优先级 P1）

- 将时间分组与文案格式化独立为 `ChatTimeFormatter`（shared/core）。
- 统一主页聊天与历史页时间策略，避免重复实现与格式不一致。

## 5. 分阶段迁移计划（建议 6 周）

## 阶段 0：基线冻结（1-2 天）

- 输出架构文档与模块边界规则（本文件）。
- 在 `CHANGELOG_CACHE.md` 建立“架构改造”专节。
- 定义迁移门禁：每阶段必须可回滚、可编译、核心链路可跑通。

验收：
- 有清晰边界、迁移顺序、风险清单。

## 阶段 1：基础设施层（3-5 天）

- 新增 `core/result`、`core/error`、`core/logging` 基础模块。
- 统一异步调用结果结构（成功/失败/错误码/追踪 ID）。
- 接入统一日志入口（开发与生产不同输出级别）。

验收：
- 新代码禁止直接 `print` 业务关键日志。
- 核心调用链具备 traceId 传递能力。

## 阶段 2：聊天链路抽离（5-7 天）

- 从 `HomePageController` 抽离聊天流式处理到 `ChatStreamUseCase`。
- DB 落库迁移到 `ChatRepository`，页面层不再直接调 `DatabaseHelper`。
- 保证现有聊天体验（含时间分组、长按复制）行为不变。

验收：
- 聊天发送/流式返回/落库/历史恢复全链路回归通过。

## 阶段 3：视频与姿态分析抽离（5-7 天）

- 抽离视频采集与姿态流处理，建立 `VideoAnalysisUseCase` + `PoseTrackerAdapter`。
- 约束插件事件到领域模型转换，不在页面层直接解析原始 event 字段。

验收：
- 录制 -> 分析 -> 聊天总结链路稳定，错误可追踪。

## 阶段 4：支付链路治理（4-6 天）

- 订单创建、支付提交、SDK调起、回调落地拆成用例级流程。
- 保留微信多通道兜底策略，增强可配置化。
- 增加支付回调一致性保护（防重复、并发隔离）。

验收：
- 微信/支付宝成功、失败、取消路径具备统一日志与提示策略。

## 阶段 5：语音链路治理（3-5 天）

- 抽离 ASR 会话管理，降低 UI 与录音流生命周期耦合。
- 保障“开始-停止-识别-展示-关闭”时序稳定。

验收：
- 快速连续操作不出现流关闭异常和 UI 失步。

## 阶段 6：收口与优化（3-5 天）

- 清理过时路径与临时代码。
- 统一页面注释与开发约定。
- 更新最终架构图、迁移指南、回归清单。

验收：
- 主链路稳定，代码阅读与定位成本显著下降。

## 6. 长期运营与整体优化策略

## 6.1 可观测性

- 统一日志结构：`time/level/feature/usecase/traceId/userId/sessionId/errorCode`。
- 支持关键链路埋点：动作选择、视频分析耗时、聊天首包延迟、支付成功率、ASR 失败率。

## 6.2 质量门禁

- 每阶段至少保证：
  - `flutter analyze` 无新增 error；
  - 核心链路冒烟测试通过（登录、聊天、录制分析、支付、语音）。
- 架构规则检查：禁止 presentation 层直连 `MyHttpUtil/DatabaseHelper/Plugin`。

## 6.3 发布与回滚

- 小步发布（阶段化），每阶段一个可回滚版本。
- 对关键改造点增加 feature flag（必要时可一键切回旧实现）。

## 6.4 代码治理准则

- 一个文件一个主要职责；控制器只保留页面状态与用户交互。
- 业务规则必须进入 usecase/application 层。
- 数据转换集中在 data mapper，避免散落在页面逻辑中。
- 注释要求：复杂流程前加简短“为什么”注释，不写重复性“做了什么”注释。

## 7. 迁移期注意事项（必要备注）

- 在迁移到新层期间，允许旧接口和新接口并存，但必须有明确删除计划。
- 禁止“顺手改业务规则”，先保证行为一致，再做业务优化。
- 遇到线上高频问题，优先做“可回滚修复”而非“架构洁癖式重写”。

## 8. 今日决议与下一步

今日已确定：

- 采用增量分层改造，而非一次性重写。
- 先做 P0：聊天主链路与支付链路治理。
- 每次改造同步更新 `CHANGELOG_CACHE.md`，形成可追溯演进记录。

下一步建议（可直接执行）：

1. 先落地阶段 1（`core/result + core/logging + traceId`）。  
2. 紧接阶段 2（聊天流式处理抽离）。  
3. 每完成一个阶段出一份“回归结果 + 风险余量”记录。

## 9. 执行进度快照（截至当前）

已完成：

- 基础设施层：`core/error + core/result + core/logging + traceId`；
- 聊天链路抽离：`features/chat` 相关 repository/usecase/mapper 已接管主链路；
- 支付链路治理：
  - 下单策略与重试用例抽离；
  - 微信/支付宝 SDK 网关抽离；
  - 回调一致性治理（防重复、并发隔离、幂等终态）。
- 语音链路治理（第一批）：
  - 建立 `features/voice` 最小分层骨架（domain/data/application）；
  - 将 ASR 会话生命周期从 `bottom_input_field.dart` 抽离到 `VoiceInputSessionOrchestrator`；
  - 增加语音会话状态机单测，验证 `idle/recording/recognizing` 迁移稳定性。
- 语音链路治理（第二批）：
  - 抽离麦克风权限仓储与权限检查用例；
  - 抽离语音启动/结束用例，统一失败类型（permissionDenied/sessionBusy/recorderUnavailable）；
  - 抽离语音错误 UI 映射器，统一静默与弹窗策略。
- 语音链路治理（第三批）：
  - 抽离语音 UI 状态模型 `VoiceInputUiState` 与 `VoiceInputUiViewModel`；
  - 页面层改为消费统一状态对象，收敛本地状态分支；
  - 增加 ViewModel 单测，覆盖阶段迁移、结果展示、音量平滑。
- 语音链路治理（第四批收口）：
  - 补齐启动失败反馈映射（permissionDenied/sessionBusy/recorderUnavailable）；
  - 补充启动 busy 场景与失败映射单测；
  - 建立语音链路手工回归清单与冻结基线。
- 全链路阶段性收口（统一门禁）：
  - 建立 `RELEASE_GATE_CHECKLIST.md`（聊天/支付/语音统一门禁与冒烟清单）；
  - 新增 `tools/run_stage_gate.ps1` 一键执行 analyze + 定向测试 + 全量测试；
  - 明确“历史诊断按基线追踪，新增问题单独拦截”的收口规则。
- 阶段 6（第一批）：
  - 清理 `home_page.dart` 一批低风险历史 warning；
  - 清理 `bottom_input_field.dart` 的 `withOpacity` 历史 deprecation；
  - 新增 `RELEASE_SMOKE_RECORD_TEMPLATE.md`，标准化手工验收记录。
- 阶段 6（第二批）：
  - 清理 `home_page.dart` 存量 `print` 与 `WillPopScope` deprecation info；
  - 核心链路 analyze 收敛到 `No issues found`；
  - 更新发布门禁文档与脚本基线说明。
- 阶段 6（第三批）：
  - 新增 `tools/new_release_smoke_record.ps1`，将验收模板接入脚本化流程；
  - 建立 `release-records/` 归档目录与命名规范；
  - 在 `RELEASE_GATE_CHECKLIST.md` 增加“生成记录 + 归档”操作说明。
- 阶段 6（第四批）：
  - `tools/run_stage_gate.ps1` 增加验收记录强约束参数与门禁结果回写；
  - 新增 `tools/run_release_gate.ps1` 作为发版强约束入口；
  - 新增 `RELEASE_TRACEABILITY_TEMPLATE.md`，补齐版本发布回溯清单模板。
- 阶段 6（第五批）：
  - 新增 `tools/update_release_record_index.ps1`，生成 `release-records/INDEX.md`；
  - `new_release_smoke_record.ps1` 与 `run_release_gate.ps1` 默认自动刷新索引；
  - 新增失败发版样例（验收记录 + 回溯清单）。
- 阶段 6（第六批）：
  - 新增 `tools/validate_release_records.ps1`，执行 metadata/章节/回溯一致性校验；
  - 新增 `tools/new_release_traceability_record.ps1`，从验收记录生成回溯清单；
  - 新增 `RELEASE_FAILURE_PLAYBOOK.md`，沉淀常见失败场景处置手册；
  - `run_release_gate.ps1` 接入一致性校验（支持 `-RequireTraceability` 强校验）。
- 阶段 6（第七批）：
  - `tools/update_release_record_index.ps1` 扩展生成 `DAILY_SUMMARY.md` 与 `TREND_REPORT.md`；
  - 建立当日发布状态摘要与跨版本趋势统计；
  - 在门禁文档与归档说明中补齐日报/趋势使用约束。
- 阶段 6（第八批）：
  - `tools/update_release_reports.ps1` 增加阈值告警参数与决策码计算；
  - 新增 `release-records/DECISION_HINT.md` 输出；
  - `run_release_gate.ps1` 接入决策提示输出（Decision code / Risk level）。
- 阶段 6（第九批）：
  - 引入 `release-records/ALERT_POLICY.json`，支持按 buildType/deviceGroup 的阈值覆盖；
  - 引入 `release-records/ALERT_STATE.json`，实现告警连续触发升级策略；
  - `tools/update_release_reports.ps1` 统一生成索引/日报/趋势/决策提示四类报告。
- 阶段 6（第十批）：
  - `tools/update_release_reports.ps1` 新增 `RELEASE_DASHBOARD.md` 与 `TUNING_SUGGESTIONS.md` 产物；
  - 建立“发布看板 + 调优建议”双视图，补齐决策支撑信息；
  - `run_release_gate.ps1` 增加看板/调优报告路径输出。
- 阶段 6（第十一批）：
  - 新增策略治理模板：`POLICY_CHANGE_REVIEW_TEMPLATE.md`、`POLICY_ROLLBACK_RULES.md`、`TUNING_BEFORE_AFTER_TEMPLATE.md`；
  - 新增记录生成脚本：`new_policy_change_review_record.ps1`、`new_tuning_comparison_record.ps1`；
  - 将策略评审与回滚规则接入门禁清单与发版输出入口。
- 阶段 6（第十二批）：
  - `tools/validate_release_records.ps1` 接入策略治理机检能力（评审记录 + 前后对比记录）；
  - `tools/run_release_gate.ps1` 增加治理校验参数透传；
  - 门禁清单与归档说明补齐治理强约束命令示例。
- 阶段 6（第十三批）：
  - `tools/update_release_reports.ps1` 新增 `POLICY_CHANGE_DIFF.md` 报告产物；
  - 引入风险评分规则（0-100）并接入日报/趋势/决策提示/看板；
  - 门禁输出补充策略差异报告入口。
- 阶段 6（第十四批）：
  - 新增 `RISK_SCORE_HISTORY.json` 风险分历史序列化；
  - 新增 `RISK_ANOMALY_ALERTS.md` 风险突变告警（周环比/版本环比/运行环比）；
  - 风险历史与异常告警接入日报/趋势/决策提示/看板与门禁输出。
- 阶段 7（第一批）：
  - 新增 `tools/send_release_alert.ps1`，支持 Webhook 与邮件草稿通知；
  - 新增通知策略文件 `release-records/ALERT_NOTIFICATION_POLICY.json`；
  - 新增 `RELEASE_ONCALL_SOP.md`，沉淀告警触发后的值班处置流程。
- 阶段 7（第二批）：
  - `tools/send_release_alert.ps1` 接入通知去重与静默窗口策略；
  - 新增 `ALERT_NOTIFICATION_STATE.json` 持久化通知状态；
  - 新增 `ONCALL_ESCALATION_MATRIX_TEMPLATE.md`，补齐轮值与升级矩阵模板。
- 阶段 8（第一批）：
  - 新增 `tools/archive_release_alerts.ps1`，支持告警快照归档与索引生成；
  - 新增周复盘输出模板与异常复盘模板，形成周复盘输入输出规范；
  - `run_release_gate.ps1` 接入默认归档流程，并支持 `-SkipAlertArchive`。
- 阶段 8（第二批）：
  - 新增 `tools/update_weekly_review_reports.ps1`，自动汇总周复盘结论并生成行动项台账；
  - 新增 `tools/new_weekly_review_record.ps1` 与 `tools/new_alert_retrospective_record.ps1`，标准化复盘记录生成；
  - `update_release_reports.ps1` 与 `run_release_gate.ps1` 接入周复盘汇总更新与路径输出。
- 阶段 8（第三批）：
  - `tools/update_weekly_review_reports.ps1` 新增逾期告警产物与指标快照（`WEEKLY_REVIEW_OVERDUE_ALERTS.md`/`WEEKLY_REVIEW_METRICS.json`）；
  - 新增 `tools/run_weekly_review_gate.ps1` 与策略文件 `WEEKLY_REVIEW_GATE_POLICY.json`；
  - `run_release_gate.ps1` 接入周复盘质量门禁（支持强约束参数）。
- 阶段 8（第四批）：
  - `tools/update_weekly_review_reports.ps1` 新增 `WEEKLY_REVIEW_OWNER_VIEW.md`，按 owner 聚合行动项负载；
  - `run_release_gate.ps1` 在周复盘质量门禁失败时触发自动通知尝试；
  - `send_release_alert.ps1` 扩展告警 scope/context，支持周门禁失败场景通知。
- 阶段 8（第五批）：
  - `tools/update_weekly_review_reports.ps1` 新增 owner SLA 策略联动与 `WEEKLY_OWNER_SLA_ALERTS.md`；
  - `tools/run_weekly_review_gate.ps1` 接入 owner SLA 违约阈值校验；
  - `run_release_gate.ps1` 周门禁失败通知优先附带 owner SLA 上下文。
- 阶段 8（第六批）：
  - `tools/update_weekly_review_reports.ps1` 新增 owner ACK 台账与时效统计（`WEEKLY_OWNER_ACK_TRACKER.md`）；
  - `tools/run_weekly_review_gate.ps1` 接入 owner ACK 时效门禁阈值；
  - `run_release_gate.ps1` 周门禁失败通知优先附带 owner ACK 上下文。
- 阶段 8（第七批）：
  - `tools/new_owner_ack_entry.ps1` 支持升级处理结果回填（handling status/handled by/handled at）；
  - `tools/update_weekly_review_reports.ps1` 增加“ACK/处理闭环”统计与升级处理时效指标；
  - `tools/run_weekly_review_gate.ps1` 接入升级处理闭环门禁阈值。

冻结基线：

- `lib/features/chat/**` + `lib/pages/home_page.dart`（聊天主链路）
- `lib/features/payment/**` + `lib/pay/PaymentService.dart`（支付主链路）
- `lib/features/voice/**` + `lib/pages/chat/bottom_input_field.dart`（语音会话主链路，第四批收口）

下一阶段建议：

- 阶段 8 已收口完成，后续按业务需求做增量优化；
- 保持“行为不变、小步可回滚”，每批次继续同步 `CHANGELOG_CACHE.md` 与回归记录。
