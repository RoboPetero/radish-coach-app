# 发布失败处置手册

> 用途：当发版门禁或手工验收失败时，统一定位路径、处置动作与记录要求。

## 1. 快速分级

- P0（阻塞）：门禁失败、主链路功能不可用、崩溃或无法支付/语音/聊天；
- P1（高风险）：关键链路可用但结果错误（文案、状态机、回调一致性）；
- P2（可放行）：非关键体验问题，有明确后续修复计划与风险说明。

## 2. 常见失败与处置

### 2.1 `Analyze core chains` 失败

- 现象：`run_stage_gate.ps1` 在分析步骤中断；
- 处置：
  - 定位报错文件，优先在对应 feature 层修复；
  - 禁止绕过门禁直接发版；
  - 修复后重跑 `tools/run_release_gate.ps1`。

### 2.2 `Run payment and voice tests` 失败

- 现象：支付/语音定向测试失败；
- 处置：
  - 根据失败用例回溯到对应 use case/service；
  - 优先修复确定性失败，不带侥幸放行；
  - 更新验收记录中的“失败步骤/阻塞问题”。

### 2.3 验收记录缺失或路径无效

- 现象：`ReleaseRecordPath` 缺失或文件不存在；
- 处置：
  - 先执行 `tools/new_release_smoke_record.ps1` 生成记录；
  - 再执行 `tools/run_release_gate.ps1 -ReleaseRecordPath "<record>"`。

### 2.4 一致性校验失败

- 现象：`validate_release_records.ps1` 返回 error；
- 处置：
  - 补齐 metadata（Version/Gate Result/Gate Executed At 等）；
  - 修正门禁字段逻辑（例如 `passed` 对应 `Gate Failure Step: none`）；
  - 修复后重跑校验命令。

### 2.5 缺少回溯清单（强约束模式）

- 现象：`-RequireTraceability` 开启时校验失败；
- 处置：
  - 执行 `tools/new_release_traceability_record.ps1 -ReleaseRecordPath "<record>"`；
  - 在回溯清单中补齐异常与处置结论；
  - 重新执行一致性校验。

## 3. 失败后最小记录要求

- 必须更新验收记录：
  - `Gate Result`
  - `Gate Failure Step`
  - 阻塞问题与后续动作
- 必须更新回溯清单：
  - 发现问题
  - 处置结论
  - 是否阻塞发布

## 4. 放行规则

- 有 P0/P1 且无明确兜底方案：不允许放行；
- 仅 P2 且有书面风险说明：可评审后灰度放行；
- 放行结论必须同步到验收记录与回溯清单。
