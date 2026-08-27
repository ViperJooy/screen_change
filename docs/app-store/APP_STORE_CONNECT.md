# ScreenChange：App Store Connect 提交资料

## 定价方案

本应用采用 **Mac App Store 一次性买断付费**。用户购买后可使用全部功能，应用内没有订阅、解锁或广告，因此不需要 StoreKit 或应用内购买配置。

建议先以中国大陆为基准地区，选择一个可接受的低门槛档位测试市场反应；价格可在后续版本外随时调整。提交前，Account Holder 必须在 App Store Connect 的 Tax and Banking 中接受 Paid Apps Agreement 并完成税务和收款资料。

## 可直接粘贴的中文元数据

| 字段 | 建议内容 |
| --- | --- |
| 名称 | ScreenChange |
| 副标题 | 快速切换显示器分辨率与刷新率 |
| 分类 | 工具 |
| 关键词 | 显示器,分辨率,刷新率,外接屏,菜单栏 |
| 宣传文本 | 从菜单栏快速管理每一台显示器的分辨率、刷新率和自动恢复设置。 |
| 描述 | ScreenChange 是一款原生 macOS 菜单栏工具，帮助你快速切换内置和外接显示器的分辨率及刷新率。\n\n• 按显示器与刷新率清晰组织可用分辨率\n• 一键收藏常用显示模式\n• 为每台显示器分别设置自动恢复\n• 连接外接显示器或启动应用后自动恢复你的偏好\n• 支持登录时启动\n\n所有设置仅保存在本机。ScreenChange 不收集数据、不含广告，也不需要账号。 |
| 支持 URL | 提交前填写一个可公开访问的支持页面或邮箱页面 |
| 隐私政策 URL | 将 `PRIVACY_POLICY.md` 发布到可公开访问的 HTTPS 地址后填写 |
| App 隐私 | 选择“不从此 App 收集数据” |
| 年龄分级 | 按问卷如实填写；此类工具通常不含受限内容 |

## 截图与审核说明

上传至少 3 张真实 macOS 截图，推荐展示：主菜单、多显示器菜单、收藏与自动恢复。不要使用合成的功能截图或包含个人信息的显示器名称。

项目中已提供原创的 `AppStore/ScreenChange.icns`（由同目录 SVG 生成），可直接作为 1024 × 1024 App Icon 使用。

审核备注（英文，可直接粘贴）：

> ScreenChange is a menu bar utility with no main window. Launch the app and click its menu bar icon to access all features. It uses standard Quartz Display Services to enumerate and switch only display modes already exposed by macOS. No account, network access, or in-app purchase is required.

## 提交前人工验收

- 在 Archive 的沙盒签名版本中测试：内屏、一个外接屏、显示器热插拔、模式切换失败后的恢复。
- 测试 Launch at Login 的启用、注销/重启后自动启动、关闭后不再启动。
- 确认应用没有读取或上传任何用户数据，App Privacy 选择“不收集数据”。
- 确认 App Icon、支持 URL、隐私政策 URL、版权和联系邮箱都已替换为正式内容。
- 每次上传递增 `CFBundleVersion`；已上传的 build 号不可复用。

## 构建并上传

在 Apple Developer 中为正式 Bundle ID 创建 Mac App Store 分发 profile，并安装对应的应用签名和 Installer 签名证书。可用以下命令确认本机证书名称：

```bash
security find-identity -v
```

随后运行项目根目录的 `scripts/build-app-store.sh`。它会生成 `dist/app-store/ScreenChange-<版本号>.pkg`；将这个 `.pkg` 拖入 Transporter 上传，或按团队流程在 Xcode 中上传。应用签名身份通常以 `3rd Party Mac Developer Application:` 开头，安装包签名身份以 `3rd Party Mac Developer Installer:` 开头；不要使用 Developer ID 身份（那是站外分发）。
