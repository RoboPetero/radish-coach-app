# 发版告警值班 SOP

> 用途：当 `RISK_ANOMALY_ALERTS.md` 或外部通知触发告警时，统一值班动作与升级路径。

## 1. 适用范围

- 风险异常告警：运行环比、周环比、版本环比突变；
- 决策高风险：`Decision code=hold_release` 或 `Risk level=high`；
- 门禁失败且涉及核心链路（聊天/支付/语音）。
- 轮值与升级责任人定义参考：`release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md`。

## 2. 10 分钟内动作（T+10）

1. 确认告警上下文：
   - `release-records/RISK_ANOMALY_ALERTS.md`
   - `release-records/DECISION_HINT.md`
   - `release-records/RELEASE_DASHBOARD.md`
2. 判断是否阻塞发布：
   - 若存在 critical 告警或 `hold_release`，立即暂停发布；
   - 若仅 warning，进入人工复核并限制灰度范围。
3. 在当次验收记录补充：
   - 异常现象；
   - 影响范围；
   - 临时处置结论。

## 3. 30 分钟内动作（T+30）

1. 执行定向复核：
   - `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>" -SkipFullTest`
2. 校验治理记录一致性（若涉及阈值调整）：
   - `tools/validate_release_records.ps1 -ReleaseRecordPath "<record>" -CheckPolicyGovernance -RequirePolicyReview -RequireTuningComparison`
3. 生成并留存风险回放证据：
   - `RISK_SCORE_HISTORY.json` 对比；
   - `POLICY_CHANGE_DIFF.md` 对比；
   - 当前轮异常告警明细。

## 4. 升级策略

- P0（阻塞）：
  - 条件：critical 异常 + 主链路失败或 `hold_release` 连续触发；
  - 动作：停止发布、升级到发布负责人和模块 owner。
- P1（高风险）：
  - 条件：风险分显著上升但核心功能可用；
  - 动作：限制灰度范围，要求 1 轮回归通过后再放行。
- P2（可观察）：
  - 条件：warning 且有明确原因与处置计划；
  - 动作：记录并跟踪，下一轮复盘确认是否恢复。

## 5. 关闭条件

- 门禁通过且异常告警恢复为 `none`；
- 验收记录、回溯清单、策略评审/对比记录（如适用）均已更新；
- 发布负责人确认“可放行”并留痕。

## 6. 常用命令

```powershell
powershell -ExecutionPolicy Bypass -File tools/update_release_reports.ps1
powershell -ExecutionPolicy Bypass -File tools/send_release_alert.ps1 -DryRun
powershell -ExecutionPolicy Bypass -File tools/run_release_gate.ps1 -ReleaseRecordPath "release-records/<record>.md"
```
