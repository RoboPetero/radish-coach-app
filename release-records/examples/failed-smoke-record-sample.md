# Auto Filled Metadata

- Version: v1.2.3
- Build Time: 2026-02-20 14:20:00
- Build Type: release
- Tester: qa-a
- Verifier: owner-a
- Device: pixel-6
- OS Version: Android 14
- Gate Script: tools/run_stage_gate.ps1
- Gate Executed At: 2026-02-20 14:29:10
- Gate Result: failed
- Gate Failure Step: Run payment and voice tests

# 发布手工验收记录（失败样例）

## 1. 基础信息

- 版本号：v1.2.3
- 构建时间：2026-02-20 14:20:00
- 提测人：qa-a
- 验收人：owner-a
- 测试设备：pixel-6
- 系统版本：Android 14
- 构建包类型：`release`

## 2. 自动化门禁结果

- 门禁脚本：`tools/run_release_gate.ps1`
- 执行时间：2026-02-20 14:29:10
- 结果：`失败`
- 失败步骤（如有）：`Run payment and voice tests`

## 3. 聊天链路验收

- [x] 文本发送后消息即时显示
- [x] 流式返回正常拼接，无卡死/闪退
- [x] 聊天结束后可在历史记录恢复
- [x] 时间分组显示正确（首条/5分钟/跨天）
- [x] 长按复制可用，内容正确
- 备注：通过

## 4. 支付链路验收

- [x] 微信未安装提示正确
- [ ] 微信下单失败提示正确
- [x] 微信拉起失败提示正确
- [ ] 微信成功回调处理正确
- [x] 支付宝未安装提示正确
- [x] 支付宝失败提示正确
- [x] 支付宝成功回调处理正确
- [x] 重复点击/并发支付无重复终态
- 备注：微信下单测试失败，阻塞发布

## 5. 语音链路验收

- [x] 首次权限请求路径正常
- [x] 永久拒绝权限路径正常
- [x] 已授权路径可直接启动
- [x] 启动后语音波浪线随音量变化
- [x] 点击话筒可结束识别
- [x] 下滑弹层可结束识别
- [x] 有音频可回填文本
- [x] 无音频路径静默处理
- [x] 异常路径弹窗提示正确
- 备注：通过

## 6. 结论

- 验收结论：`不通过`
- 阻塞问题：微信下单失败提示文案与实际错误码不一致
- 风险余量：低
- 后续动作：修复支付分支并重新执行门禁
