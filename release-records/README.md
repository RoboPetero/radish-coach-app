# 发布验收记录归档说明

本目录用于归档每次发版前的手工验收记录文件。

## 命名规范

- 文件名格式：`smoke-record-<version>-<yyyymmdd-HHmmss>-<buildType>.md`
- 示例：`smoke-record-v1.2.3-20260222-130500-release.md`

## 推荐流程

1. 执行 `tools/new_release_smoke_record.ps1` 生成当次验收记录；
2. 执行 `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>"` 自动化门禁（强制绑定验收记录）；
3. 执行 `tools/new_release_traceability_record.ps1 -ReleaseRecordPath "<record>"` 生成回溯清单；
4. 执行 `tools/validate_release_records.ps1 -ReleaseRecordPath "<record>"` 做一致性检查（可选加 `-RequireTraceability`）；
5. 门禁执行后确认记录中的 metadata 已更新（`Gate Executed At` / `Gate Result` / `Gate Failure Step`）；
6. 执行 `tools/update_release_reports.ps1` 更新索引（默认在脚本中自动执行）；
7. 在记录文件中补齐手工验收勾选项与结论；
8. 若涉及阈值策略调整，先执行策略变更评审与前后对比记录；
9. 触发告警归档快照（`run_release_gate.ps1` 默认自动执行）；
10. 执行 `tools/update_weekly_review_reports.ps1` 刷新周复盘汇总与行动项台账；
11. 将记录文件保留在本目录，随发布版本一并归档。

## 索引与检索

- 索引文件：`release-records/INDEX.md`
- 按版本快速检索：在 `INDEX.md` 的 `Version Summary` 查看目标版本；
- 每次生成记录/执行发版门禁后建议刷新索引。

## 日报与趋势

- 每日摘要：`release-records/DAILY_SUMMARY.md`（展示当日发布状态）；
- 趋势报告：`release-records/TREND_REPORT.md`（版本趋势、近 7 天趋势、失败步骤分布）；
- 决策提示：`release-records/DECISION_HINT.md`（阈值告警 + 发版建议）；
- 发布看板：`release-records/RELEASE_DASHBOARD.md`（单页总览）；
- 调优建议：`release-records/TUNING_SUGGESTIONS.md`（阈值调优建议）；
- 周复盘输入：`release-records/WEEKLY_REVIEW_INPUT.md`（每周复盘输入快照）；
- 周复盘输出模板：`release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`（每周复盘结论模板）；
- 周复盘汇总：`release-records/WEEKLY_REVIEW_SUMMARY.md`（自动汇总结论）；
- 周行动项台账：`release-records/WEEKLY_ACTION_TRACKER.md`（自动汇总行动项状态）；
- 周责任人视图：`release-records/WEEKLY_REVIEW_OWNER_VIEW.md`（按 owner 聚合行动项）；
- 周责任人 SLA 告警：`release-records/WEEKLY_OWNER_SLA_ALERTS.md`（按 owner 的 SLA 违约与升级建议）；
- 周责任人 ACK 台账：`release-records/WEEKLY_OWNER_ACK_TRACKER.md`（ACK 回执与时效统计）；
- 周行动项逾期告警：`release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md`（自动逾期告警）；
- 周复盘指标快照：`release-records/WEEKLY_REVIEW_METRICS.json`（门禁机读指标）；
- 周复盘门禁结果：`release-records/WEEKLY_REVIEW_GATE_RESULT.md`（最近一次门禁结果）；
- 告警复盘模板：`release-records/ALERT_RETROSPECTIVE_TEMPLATE.md`（异常复盘模板）；
- 告警归档索引：`release-records/ALERT_ARCHIVE_INDEX.md`（归档快照索引）；
- 策略差异报告：`release-records/POLICY_CHANGE_DIFF.md`（最新策略基线差异 + 影响分）；
- 风险异常告警：`release-records/RISK_ANOMALY_ALERTS.md`（风险突变告警）；
- 风险历史序列：`release-records/RISK_SCORE_HISTORY.json`（风险分历史数据）；
- 以上报告默认由 `tools/update_release_reports.ps1` 与 `tools/update_weekly_review_reports.ps1` 自动更新；
- 周复盘门禁结果由 `tools/run_weekly_review_gate.ps1` 生成，策略文件由 `release-records/WEEKLY_REVIEW_GATE_POLICY.json`、`release-records/WEEKLY_OWNER_SLA_POLICY.json`、`release-records/WEEKLY_OWNER_ACK_POLICY.json` 配置。

## 风险评分规则

- 报告内统一输出风险分（`0-100`）与评分等级（`low/medium/high`）；
- 风险分由告警强度、失败率、连续失败、当日失败/待定、连续 critical 运行次数、策略差异影响分组成；
- 同时输出周环比、版本环比与单次运行环比，用于识别风险突变；
- 用于辅助人工判断，不替代 `Decision code` 的硬约束语义。

## 决策码说明

- `hold_release`：触发关键阈值告警，建议暂停发版并先修复阻塞项；
- `cautious_release`：触发预警阈值，建议谨慎灰度并人工复核；
- `continue_release`：未触发阈值告警，可继续发版流程。

## 阈值告警参数

- 连续失败阈值：`-ConsecutiveFailThreshold`（默认 `2`）；
- 失败率阈值：`-FailureRateThresholdPercent`（默认 `50`）；
- 失败率窗口：`-FailureRateWindowSize`（默认 `5`）；
- 当日失败阈值：`-DailyFailThreshold`（默认 `1`）；
- 当日待定阈值：`-DailyPendingThreshold`（默认 `1`）。

## 策略文件

- 告警策略：`release-records/ALERT_POLICY.json`
- 告警状态：`release-records/ALERT_STATE.json`
- 通知策略：`release-records/ALERT_NOTIFICATION_POLICY.json`
- 通知状态：`release-records/ALERT_NOTIFICATION_STATE.json`
- 周复盘门禁策略：`release-records/WEEKLY_REVIEW_GATE_POLICY.json`
- 周责任人 SLA 策略：`release-records/WEEKLY_OWNER_SLA_POLICY.json`
- 周责任人 ACK 策略：`release-records/WEEKLY_OWNER_ACK_POLICY.json`
- 周责任人 ACK 状态：`release-records/WEEKLY_OWNER_ACK_STATE.json`
- 可按 `buildType` 与设备分组规则配置阈值，并支持跨次运行的告警升级。

## 策略变更评审与前后对比

- 评审模板：`release-records/POLICY_CHANGE_REVIEW_TEMPLATE.md`
- 回滚规则：`release-records/POLICY_ROLLBACK_RULES.md`
- 对比模板：`release-records/TUNING_BEFORE_AFTER_TEMPLATE.md`
- 评审记录生成：
  - `tools/new_policy_change_review_record.ps1 -Version <version> -ChangeReason "<reason>"`
- 调优前后对比记录生成：
  - `tools/new_tuning_comparison_record.ps1 -Version <version> -RelatedReviewRecord "<policy-review-record>"`
- 推荐先生成评审记录，再调策略并刷新报告，最后生成前后对比记录并回填结论。

## 一致性校验

- 校验脚本：`tools/validate_release_records.ps1`
- 检查内容：metadata 完整性、门禁结果字段、关键章节、回溯清单关联；
- 可选治理校验：
  - `-CheckPolicyGovernance`：启用策略评审/对比记录一致性检查；
  - `-RequirePolicyReview`：缺失策略评审记录时直接失败；
  - `-RequireTuningComparison`：缺失调优前后对比记录时直接失败；
- 发版前可使用 `-RequireTraceability` 强制要求存在回溯清单。

## 失败样例

- 验收记录失败样例：`release-records/examples/failed-smoke-record-sample.md`
- 回溯清单失败样例：`release-records/examples/failed-traceability-sample.md`

## 发版约束

- 每次发版必须附带一份验收记录文件；
- 禁止脱离记录文件直接执行发版门禁；
- 建议同步填写 `RELEASE_TRACEABILITY_TEMPLATE.md` 作为版本回溯清单；
- 建议在最终发版前执行一致性校验并通过。

## 外部通知

- 通知脚本：`tools/send_release_alert.ps1`
- 值班处置 SOP：`RELEASE_ONCALL_SOP.md`
- 升级矩阵模板：`release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md`
- 支持渠道：
  - Webhook（IM 机器人等）；
  - 邮件草稿（调用 `tools/open_mail_with_attachment.ps1`，默认附带 `RISK_ANOMALY_ALERTS.md`）。
- 默认读取通知策略：`release-records/ALERT_NOTIFICATION_POLICY.json`（`enabled=false` 时不发送）。
- 周复盘质量门禁失败时会触发一次外部通知尝试（若配置了通知渠道）。
- 周门禁失败通知优先附带 `WEEKLY_OWNER_ACK_TRACKER.md` 作为责任人上下文（不存在时回退到 `WEEKLY_OWNER_SLA_ALERTS.md` 与门禁结果文件）。
- ACK 台账包含两类时效：ACK 首响时效 + 升级处理闭环时效。
- 去重与静默窗口：
  - 去重窗口：`dedupWindowMinutes`
  - 静默窗口：`quietHours.enabled/start/end`
  - 静默窗口 critical 穿透：`quietHours.allowCriticalDuringQuietHours`
- 通知状态保存在 `release-records/ALERT_NOTIFICATION_STATE.json`。
- 参考命令：
  - `tools/send_release_alert.ps1 -DryRun`
  - `tools/send_release_alert.ps1 -NotifyMode always -ForceNotify -DryRun`
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -NotifyWebhookUrl "<url>" -NotifyMode on_anomaly`
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -NotifyEmailTo "<mail>" -NotifyMode on_hold_or_high_risk`

## 告警归档与周复盘

- 告警归档脚本：`tools/archive_release_alerts.ps1`
- 周复盘记录生成：`tools/new_weekly_review_record.ps1`
- 异常复盘记录生成：`tools/new_alert_retrospective_record.ps1`
- 周复盘汇总与台账：`tools/update_weekly_review_reports.ps1`
- 周责任人 ACK 回执记录：`tools/new_owner_ack_entry.ps1`
- 周复盘质量门禁：`tools/run_weekly_review_gate.ps1`
- 告警归档目录：`release-records/alert-archives/`
- 周复盘目录：`release-records/weekly-reviews/`
- 异常复盘目录：`release-records/retrospectives/`
- 周复盘输入：`release-records/WEEKLY_REVIEW_INPUT.md`
- 周复盘输出模板：`release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`
- 周复盘汇总：`release-records/WEEKLY_REVIEW_SUMMARY.md`
- 周行动项台账：`release-records/WEEKLY_ACTION_TRACKER.md`
- 周责任人视图：`release-records/WEEKLY_REVIEW_OWNER_VIEW.md`
- 周责任人 SLA 告警：`release-records/WEEKLY_OWNER_SLA_ALERTS.md`
- 周责任人 SLA 策略：`release-records/WEEKLY_OWNER_SLA_POLICY.json`
- 周责任人 ACK 台账：`release-records/WEEKLY_OWNER_ACK_TRACKER.md`
- 周责任人 ACK 策略：`release-records/WEEKLY_OWNER_ACK_POLICY.json`
- 周责任人 ACK 状态：`release-records/WEEKLY_OWNER_ACK_STATE.json`
- 周行动项逾期告警：`release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md`
- 周复盘指标快照：`release-records/WEEKLY_REVIEW_METRICS.json`
- 周复盘门禁策略：`release-records/WEEKLY_REVIEW_GATE_POLICY.json`
- 周复盘门禁结果：`release-records/WEEKLY_REVIEW_GATE_RESULT.md`
- 异常复盘模板：`release-records/ALERT_RETROSPECTIVE_TEMPLATE.md`
- 告警归档索引：`release-records/ALERT_ARCHIVE_INDEX.md`
- 推荐执行：
  - `tools/archive_release_alerts.ps1 -ReleaseRecordPath "<record>"`
  - `tools/new_weekly_review_record.ps1 -Version "<version>" -Reviewer "<name>"`
  - `tools/new_alert_retrospective_record.ps1 -RetrospectiveId "<id>" -Facilitator "<name>"`
  - `tools/new_owner_ack_entry.ps1 -Owner "<owner>" -Severity critical -Status acknowledged -TrackingId "<id>"`
  - `tools/new_owner_ack_entry.ps1 -Owner "<owner>" -Severity critical -Status acknowledged -HandlingStatus in_progress -HandledBy "<name>" -TrackingId "<id>"`
  - `tools/update_weekly_review_reports.ps1`
  - `tools/run_weekly_review_gate.ps1`
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>"`（默认自动归档）
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -SkipAlertArchive`（需临时跳过时使用）
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -SkipWeeklyReviewQualityGate`（需临时跳过周复盘质量门禁）
  - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -RequireWeeklyReviewQualityGatePass`（质量门禁强约束）
