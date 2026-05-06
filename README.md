# ScreenChange

ScreenChange 是一个 macOS 菜单栏工具，用来快速切换显示器的分辨率和刷新率组合。

macOS 系统设置里展示的分辨率选项通常比较少，ScreenChange 会枚举系统底层可用的 display modes，让你在菜单栏里按显示器、刷新率、分辨率快速选择。

## 功能

- 原生 macOS 菜单栏 App
- 支持多个显示器
- 按“显示器 → 刷新率 → 分辨率”组织菜单
- 显示当前正在使用的模式
- 点击即可切换分辨率和刷新率
- 支持收藏当前显示模式
- 支持每个显示器独立设置自动恢复模式
- App 启动后自动恢复已启用显示器的目标模式
- 外接显示器连接或配置变化后自动恢复
- 支持开机自启动
- 本机保存配置，不依赖 iCloud

## 系统要求

- macOS 15 Sequoia 或更高版本
- Apple Silicon / Intel Mac 均可按 SwiftPM 构建

## 安装

从 Release 下载 DMG：

```text
ScreenChange-0.1.0.dmg
```

打开 DMG 后运行 `ScreenChange.app`。

如果 macOS 提示来自未识别开发者，可以在“系统设置 → 隐私与安全性”中允许打开。

## 使用方式

启动后，ScreenChange 会出现在菜单栏。

菜单结构大致如下：

```text
ScreenChange
├─ Built-in Display
│  ├─ Current: 120Hz · 3024×1964
│  ├─ Favorites
│  ├─ 120Hz
│  │  ├─ 3024×1964 ✓
│  │  └─ 2560×1664
│  ├─ 60Hz
│  │  ├─ 3024×1964
│  │  └─ 1920×1080
│  ├─ Favorite Current Mode
│  ├─ Set Current as Auto Restore Mode
│  └─ Auto Restore ✓
├─ Refresh Displays
├─ Launch at Login
└─ Quit
```

### 切换分辨率和刷新率

1. 点击菜单栏图标
2. 选择对应显示器
3. 选择刷新率
4. 点击目标分辨率

当前模式会显示勾选标记。

### 收藏当前模式

切换到想要的模式后，在对应显示器菜单中点击：

```text
Favorite Current Mode
```

收藏会显示在该显示器菜单顶部的 `Favorites` 中。

### 自动恢复显示模式

如果希望 App 启动或显示器重新连接时自动恢复指定分辨率/刷新率：

1. 先手动切换到目标模式
2. 在对应显示器菜单中点击：

```text
Set Current as Auto Restore Mode
```

3. 确认 `Auto Restore` 为勾选状态

之后：

- App 启动后约 3 秒会自动恢复
- 外接显示器连接或配置变化后约 3 秒会自动恢复
- 如果目标模式当前不可用，会静默跳过

每个显示器都有独立的 Auto Restore 设置。

### 开机自启动

在菜单中点击：

```text
Launch at Login
```

勾选后，ScreenChange 会随登录自动启动。

## 从源码构建

需要 Xcode Command Line Tools。

```bash
swift build
```

运行调试版本：

```bash
swift run ScreenChange
```

运行测试：

```bash
swift test
```

构建 release `.app`：

```bash
scripts/build-app.sh
```

生成的 App 位于：

```text
.build/release/ScreenChange.app
```

## 打包 DMG

```bash
mkdir -p dist
hdiutil create \
  -volname "ScreenChange" \
  -srcfolder ".build/release/ScreenChange.app" \
  -ov \
  -format UDZO \
  "dist/ScreenChange-0.1.0.dmg"
```

## 技术实现

ScreenChange 使用：

- Swift
- SwiftUI App lifecycle
- AppKit `NSStatusItem` / `NSMenu`
- Quartz Display Services / CoreGraphics display APIs
- ServiceManagement login item API
- UserDefaults 本机配置存储

## 注意事项

- ScreenChange 只使用 macOS 系统底层已暴露的 display modes，不创建自定义分辨率。
- 某些显示器的 HiDPI / scaled 模式可能显示为逻辑分辨率，而不是物理像素分辨率。
- 自动恢复不会弹确认框；如果目标模式不可用或切换失败，会静默跳过。
- 首次运行未签名构建时，macOS 可能需要手动允许打开。

## License

MIT
