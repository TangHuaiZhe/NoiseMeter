# 分贝仪 · iOS

SwiftUI 原生应用，支持 iOS 17 及以上。

- 实时未加权估算声级、60 秒曲线、能量平均 Leq、最大时间加权声级。
- FAST（125 ms）/ SLOW（1 s）响应、暂停与继续、清空与校准。
- 麦克风数据仅在内存处理，不保存或上传音频；后台、电话中断自动暂停。

## 精度限制

显示值为 `10 × log10(mean(sample²)) + calibration`。默认偏移 +100 dB 是初始假设，不是声压校准；需要与可靠的声级计对照校准。未实现 A 计权，不应标记为 dB(A)，不适用于职业安全、法律取证或精确声压测量。手机麦克风的频率响应、底噪和饱和会限制精度。

## 构建

打开 `NoiseMeter.xcodeproj`，选择自己的 Apple Development Team 和连接的 iPhone，运行 NoiseMeter。Bundle ID 为 `com.tanghuaizhe.NoiseMeter`。

## 信号数学测试

`swiftc NoiseMeter/NoiseMath.swift Tests/main.swift -o build/noise-math-tests && build/noise-math-tests`

## 本次真机验证

2026-12-11：已签名安装到连接的 iPhone 17，启动成功，真机截图 `iphone-preview.png` 显示实时读数、平均/最大声级和测量曲线正常工作。8 项信号数学检查通过；模拟器与真机平台构建均通过。

本次免费开发描述文件到期时间为 2026-12-18 07:08:08 UTC（北京时间 15:08:08）；到期后需重新通过 Xcode 签名安装。

若 Apple 的 RemoteXPC 安装连接中断，可用已信任的 USB 连接安装同一个签名产物（需 `uv`）：

`uvx --from pymobiledevice3 pymobiledevice3 apps install build/Build/Products/Debug-iphoneos/NoiseMeter.app --developer --udid <设备UDID>`

此方式仍需有效签名、设备注册、信任与开发者模式，不会绕过 iOS 的安全检查。
