# 阶段性发布门禁清单（聊天 + 支付 + 语音）

## 1. 目标

本清单用于阶段性收口时的统一验收，确保聊天、支付、语音三条主链路在发布前具备一致的自动化门禁与手工冒烟结论。

## 2. 自动化门禁（必须全部通过）

### 2.1 代码分析

```powershell
flutter analyze lib/features/chat lib/features/payment lib/features/voice lib/pages/home_page.dart lib/pay/PaymentService.dart lib/pages/chat/bottom_input_field.dart --no-fatal-infos --no-fatal-warnings
```

说明：
- 当前目标：核心链路 `flutter analyze` 达到 `No issues found`；
- 如后续出现非阻塞诊断（info/warning），需先登记再纳入基线追踪；
- 禁止新增阻塞构建的 error。

### 2.2 领域定向测试

```powershell
flutter test test/features/payment test/features/voice
```

### 2.3 全量测试

```powershell
flutter test
```

## 3. 手工冒烟清单（建议每次发版执行）

### 3.1 聊天链路

- 文本发送后，气泡即时显示；
- 流式返回持续更新，结束后可落库并在历史恢复；
- 时间分组显示符合规则（首条、5 分钟间隔、跨天）；
- 长按复制可用，复制内容正确。

### 3.2 支付链路

- 微信：未安装提示、下单失败提示、拉起失败提示、成功回调；
- 支付宝：未安装提示、证书异常提示、失败提示、成功回调；
- 并发：重复点击同订单、并发点击不同订单、晚到回调与重复回调不产生重复终态。

### 3.3 语音链路

- 权限：首次拒绝、永久拒绝、已授权；
- 启动：正常启动、重复点击（busy）、录音器不可用；
- 识别：有音频回填、无音频静默、异常弹窗；
- 结束：点击话筒结束、下滑结束、结束后识别文本展示与关闭时序正常。

## 4. 冻结基线范围

- 聊天：`lib/features/chat/**` + `lib/pages/home_page.dart`
- 支付：`lib/features/payment/**` + `lib/pay/PaymentService.dart`
- 语音：`lib/features/voice/**` + `lib/pages/chat/bottom_input_field.dart`

## 5. 执行要求（发版前）

- 先生成验收记录文件，再执行发版门禁；
- 发版必须使用 `tools/run_release_gate.ps1`（强制要求验收记录）；
- 若发现回归，优先在对应 feature 层修复，不回退已冻结链路的分层边界；
- 通过后再进行 APK 导出与灰度验证。

## 6. 验收记录生成与归档

### 6.1 生成当次验收记录

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_release_smoke_record.ps1 -Version v1.2.3 -BuildType release -Tester "<name>" -Verifier "<name>" -Device "<device>" -OsVersion "<os>"
```

说明：
- 记录文件默认生成到 `release-records/`；
- 命名格式：`smoke-record-<version>-<yyyymmdd-HHmmss>-<buildType>.md`；
- 可先用 `-DryRun` 预演，不写文件。

### 6.2 执行发版门禁（强约束）

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md"
```

说明：
- `run_release_gate.ps1` 内部调用 `run_stage_gate.ps1` 并启用 `-RequireReleaseRecord`；
- 门禁执行后会自动回写验收记录 metadata：`Gate Executed At` / `Gate Result` / `Gate Failure Step`。

### 6.3 生成回溯清单

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_release_traceability_record.ps1 -ReleaseRecordPath "release-records/<your-record>.md"
```

说明：
- 回溯清单默认输出到 `release-records/traceability/`；
- 建议每条验收记录至少对应一份回溯清单。

### 6.4 归档规范

- 每次发版至少保留一份对应记录文件；
- 建议与发版版本号保持一一对应；
- 若发版失败，保留失败记录并在“阻塞问题/后续动作”中写明原因。

### 6.5 索引刷新与快速检索

```powershell
powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1
```

说明：
- 索引文件为 `release-records/INDEX.md`，用于按版本号快速检索；
- `new_release_smoke_record.ps1` 与 `run_release_gate.ps1` 默认会自动刷新索引；
- 失败发版可参考 `release-records/examples/failed-smoke-record-sample.md`。

### 6.6 发布日报与趋势统计

- 每日发布摘要：`release-records/DAILY_SUMMARY.md`；
- 跨版本趋势报告：`release-records/TREND_REPORT.md`；
- 决策提示：`release-records/DECISION_HINT.md`；
- 发布看板：`release-records/RELEASE_DASHBOARD.md`；
- 调优建议：`release-records/TUNING_SUGGESTIONS.md`；
- 策略差异：`release-records/POLICY_CHANGE_DIFF.md`；
- 风险异常：`release-records/RISK_ANOMALY_ALERTS.md`；
- 风险历史：`release-records/RISK_SCORE_HISTORY.json`；
- 周复盘汇总：`release-records/WEEKLY_REVIEW_SUMMARY.md`；
- 周行动项台账：`release-records/WEEKLY_ACTION_TRACKER.md`；
- 周责任人视图：`release-records/WEEKLY_REVIEW_OWNER_VIEW.md`；
- 周责任人 SLA 告警：`release-records/WEEKLY_OWNER_SLA_ALERTS.md`；
- 周责任人 ACK 台账：`release-records/WEEKLY_OWNER_ACK_TRACKER.md`；
- 周行动项逾期告警：`release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md`；
- 周复盘指标快照：`release-records/WEEKLY_REVIEW_METRICS.json`；
- 周复盘质量门禁结果：`release-records/WEEKLY_REVIEW_GATE_RESULT.md`；
- 报告默认由 `update_release_reports.ps1` 与 `update_weekly_review_reports.ps1` 自动更新；
- 周复盘质量门禁结果由 `run_weekly_review_gate.ps1` 生成。
- 报告内统一包含风险评分（`0-100`）与评分等级，以及周环比/版本环比/运行环比，辅助发版判断。
- 决策码说明：
  - `hold_release`：建议暂停发版；
  - `cautious_release`：建议谨慎灰度；
  - `continue_release`：可继续发版流程。

阈值可按需调整（示例）：

```powershell
powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1 -ConsecutiveFailThreshold 3 -FailureRateThresholdPercent 40 -FailureRateWindowSize 10
```

策略文件：
- `release-records/ALERT_POLICY.json`：阈值与分组策略；
- `release-records/ALERT_STATE.json`：告警连续触发状态与升级计数。
- `release-records/ALERT_NOTIFICATION_POLICY.json`：外部通知策略（去重 + 静默窗口）；
- `release-records/ALERT_NOTIFICATION_STATE.json`：外部通知状态（发送/抑制历史）。
- `release-records/WEEKLY_REVIEW_GATE_POLICY.json`：周复盘质量门禁策略。
- `release-records/WEEKLY_OWNER_SLA_POLICY.json`：周责任人 SLA 与升级策略。
- `release-records/WEEKLY_OWNER_ACK_POLICY.json`：周责任人 ACK 时效策略。
- `release-records/WEEKLY_OWNER_ACK_STATE.json`：周责任人 ACK 回执状态。

### 6.7 策略变更评审与回滚规则（阈值调优必做）

在变更 `ALERT_POLICY.json` 前，先沉淀评审记录，并保留调优前后对比。

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_policy_change_review_record.ps1 -Version "v1.2.3" -ChangeReason "调整 release 失败率阈值"
```

调优后补充前后对比记录：

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_tuning_comparison_record.ps1 -Version "v1.2.3" -RelatedReviewRecord "release-records/policy-reviews/<review-record>.md"
```

执行约束：
- 回滚规则统一参考 `release-records/POLICY_ROLLBACK_RULES.md`；
- 若调优后触发更高风险告警或误报明显增加，按回滚规则执行并记录；
- 发版门禁结论应与评审记录、对比记录保持一致。

### 6.8 一致性校验（发版前建议执行）

```powershell
powershell -ExecutionPolicy Bypass -File tools/validate_release_records.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -RequireTraceability
```

说明：
- 校验 metadata 完整性、门禁字段逻辑、关键章节存在性；
- `-RequireTraceability` 开启后，若未找到对应版本回溯清单将直接失败；
- 策略调优场景建议开启治理校验：`-CheckPolicyGovernance`；
- 若需强约束策略治理记录，额外开启：
  - `-RequirePolicyReview`
  - `-RequireTuningComparison`
- `run_release_gate.ps1` 默认会执行一次一致性校验（不强制回溯）。
- `run_release_gate.ps1` 同样支持上述治理参数，并透传到 `validate_release_records.ps1`。

策略调优强约束示例：

```powershell
powershell -ExecutionPolicy Bypass -File tools/validate_release_records.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -RequireTraceability -CheckPolicyGovernance -RequirePolicyReview -RequireTuningComparison
```

### 6.9 外部告警通知与值班处置

- 通知脚本：`tools/send_release_alert.ps1`
- 通知策略：`release-records/ALERT_NOTIFICATION_POLICY.json`
- 通知状态：`release-records/ALERT_NOTIFICATION_STATE.json`
- 值班处置：`RELEASE_ONCALL_SOP.md`
- 升级矩阵模板：`release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md`

示例：

```powershell
powershell -ExecutionPolicy Bypass -File tools/send_release_alert.ps1 -DryRun
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -NotifyWebhookUrl "<webhook>" -NotifyMode on_anomaly
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/send_release_alert.ps1 -NotifyMode always -ForceNotify -DryRun
```

说明：
- 默认不开启通知（策略 `enabled=false`）；
- `NotifyMode` 支持：`always` / `on_anomaly` / `on_hold_or_high_risk`；
- 去重窗口由 `dedupWindowMinutes` 控制（同指纹告警在窗口内不重复发送）；
- 静默窗口由 `quietHours` 控制（可配置 critical 穿透）；
- 触发外部告警后，按 `RELEASE_ONCALL_SOP.md` 执行值班流程。
- 若周复盘质量门禁失败，`run_release_gate.ps1` 会触发一次强制通知尝试（如已配置渠道）。
- 周门禁失败通知优先附带 `WEEKLY_OWNER_ACK_TRACKER.md`（不存在时回退 `WEEKLY_OWNER_SLA_ALERTS.md` 与门禁结果文件）。
- `WEEKLY_OWNER_ACK_TRACKER.md` 同时输出 ACK 首响时效与升级处理闭环时效。

### 6.10 告警归档与周复盘输入输出

- 归档脚本：`tools/archive_release_alerts.ps1`
- 归档目录：`release-records/alert-archives/`
- 归档索引：`release-records/ALERT_ARCHIVE_INDEX.md`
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
- 周复盘记录脚本：`tools/new_weekly_review_record.ps1`
- 异常复盘记录脚本：`tools/new_alert_retrospective_record.ps1`
- 责任人 ACK 记录脚本：`tools/new_owner_ack_entry.ps1`
- 周复盘汇总脚本：`tools/update_weekly_review_reports.ps1`
- 周复盘质量门禁脚本：`tools/run_weekly_review_gate.ps1`

示例：

```powershell
powershell -ExecutionPolicy Bypass -File tools/archive_release_alerts.ps1 -ReleaseRecordPath "release-records/<your-record>.md"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -SkipAlertArchive
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_weekly_review_record.ps1 -Version "<version>" -Reviewer "<name>"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_alert_retrospective_record.ps1 -RetrospectiveId "<id>" -Facilitator "<name>"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_owner_ack_entry.ps1 -Owner "<owner>" -Severity critical -Status acknowledged -TrackingId "<id>"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_owner_ack_entry.ps1 -Owner "<owner>" -Severity critical -Status acknowledged -HandlingStatus in_progress -HandledBy "<name>" -TrackingId "<id>"
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/update_weekly_review_reports.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_weekly_review_gate.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<your-record>.md" -RequireWeeklyReviewQualityGatePass
```

说明：
- `run_release_gate.ps1` 默认会在门禁后执行一次告警快照归档；
- 若仅做本地演练可临时使用 `-SkipAlertArchive` 跳过；
- 每周复盘建议以 `WEEKLY_REVIEW_INPUT.md` 为输入，输出结论到 `weekly-reviews/`，异常场景补充 `retrospectives/`；
- 复盘结论与行动项可通过 `tools/update_weekly_review_reports.ps1` 自动汇总到 `WEEKLY_REVIEW_SUMMARY.md` 与 `WEEKLY_ACTION_TRACKER.md`；
- `WEEKLY_REVIEW_OWNER_VIEW.md` 用于按 owner 查看行动项负载与逾期分布；
- `WEEKLY_OWNER_SLA_ALERTS.md` 用于按 owner 查看 SLA 违约、建议升级对象与处置优先级；
- `WEEKLY_OWNER_ACK_TRACKER.md` 用于统计 ACK 回执时效、升级处理闭环时效、逾期升级项与升级处置目标；
- `run_release_gate.ps1` 默认执行周复盘质量门禁，可用 `-SkipWeeklyReviewQualityGate` 临时跳过；
- 若需把周复盘质量门禁作为强约束，使用 `-RequireWeeklyReviewQualityGatePass`。

## 7. 版本回溯清单

- 使用 `RELEASE_TRACEABILITY_TEMPLATE.md` 为每次发版补齐回溯记录；
- 至少关联：APK 路径、验收记录文件路径、门禁结论、异常处置结论。
- 失败发版可参考 `release-records/examples/failed-traceability-sample.md`。

## 8. 常见失败处置

- 参考 `RELEASE_FAILURE_PLAYBOOK.md` 执行排障与补救动作；
- 发生阻塞项时，先记录到验收记录与回溯清单，再决定是否放行发布。

## 9. 当前诊断基线备注

- 当前核心链路 analyze 实测：`No issues found`；
- 本清单继续用于约束“新增问题不扩散”，若后续出现诊断项，需先登记后处理。
