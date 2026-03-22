# 告警策略回滚规则

## 1. 回滚触发条件（任一满足即可）

- 门禁连续两次出现 `hold_release` 且为同一类关键告警；
- 近 7 天失败率较变更前显著升高（建议阈值：上升 >= 20%）；
- 调整后出现误报/漏报，影响发版决策准确性；
- 业务负责人或发布负责人判定风险不可接受。

## 2. 回滚执行步骤

1. 备份当前 `release-records/ALERT_POLICY.json`；
2. 将策略回退到最近稳定版本（或评审确认版本）；
3. 执行 `tools/update_release_reports.ps1` 重建报告；
4. 检查 `DECISION_HINT.md` 是否回到预期风险等级；
5. 在变更评审记录与对比记录中登记回滚结果。

## 3. 回滚后验证清单

- [ ] `INDEX.md`、`DAILY_SUMMARY.md`、`TREND_REPORT.md` 生成成功
- [ ] `DECISION_HINT.md` 决策码与风险等级符合预期
- [ ] `RELEASE_DASHBOARD.md` 关键指标正常
- [ ] 发布门禁可正常执行

## 4. 记录要求

- 回滚必须登记在策略评审记录中；
- 回滚前后建议保留两份 `TUNING_BEFORE_AFTER_TEMPLATE` 对比记录；
- 若回滚后仍异常，按 `RELEASE_FAILURE_PLAYBOOK.md` 升级处理。
