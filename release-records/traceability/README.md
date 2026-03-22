# 版本回溯记录归档说明

本目录用于归档每次发版对应的版本回溯清单。

## 命名规范

- 文件名格式：`traceability-<version>-<yyyymmdd-HHmmss>.md`
- 示例：`traceability-v1.2.3-20260222-180000.md`

## 生成方式

```powershell
powershell -ExecutionPolicy Bypass -File tools/new_release_traceability_record.ps1 -ReleaseRecordPath "release-records/<smoke-record>.md"
```

## 使用建议

- 每个验收记录建议至少对应一份回溯清单；
- 回溯清单应引用对应验收记录路径；
- 发布失败时，优先补齐“异常与处置”字段后再归档。
