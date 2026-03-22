# 告警策略变更评审模板

> 用途：在调整 `ALERT_POLICY.json` 前，记录变更原因、风险评估、验证计划与回滚条件。

## 1. 变更基础信息

- 变更单号：
- 版本号：
- 变更时间：
- 变更人：
- 评审人：
- 变更原因：

## 2. 变更前基线

- 基线决策码（`DECISION_HINT.md`）：
- 基线风险等级：
- 基线关键指标（失败率/连续失败/当日失败）：
- 基线策略文件：`release-records/ALERT_POLICY.json`

## 3. 计划变更内容

- 变更范围（默认阈值 / buildType 覆盖 / 设备分组 / 升级策略）：
- 具体字段：
- 预期影响：

## 4. 验证计划

- [ ] 执行 `tools/update_release_reports.ps1` 并确认报告生成成功
- [ ] 对比 `DECISION_HINT.md` 前后变化
- [ ] 对比 `TREND_REPORT.md` 前后变化
- [ ] 执行一次 `tools/run_release_gate.ps1` 验证门禁输出

## 5. 回滚条件与动作

- 回滚触发条件：
- 回滚动作（参照 `release-records/POLICY_ROLLBACK_RULES.md`）：
- 负责人：

## 6. 评审结论

- 是否同意变更：`是/否`
- 风险等级：`低/中/高`
- 备注：
