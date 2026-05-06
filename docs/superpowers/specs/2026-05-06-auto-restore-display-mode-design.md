# Auto Restore Display Mode 设计规格

## 背景

用户希望 App 在启动时自动恢复已设置的显示器分辨率和刷新率，并在外接显示器连接后自动恢复该显示器上次指定的模式。该行为需要和“收藏”分开，避免收藏列表影响自动切换。

## 产品范围

首版新增每个显示器独立的自动恢复能力：

- 每个显示器可以设置一个自动恢复目标模式。
- 每个显示器有独立的 Auto Restore 开关。
- App 启动时对已连接且启用 Auto Restore 的显示器自动恢复。
- App 运行中显示器连接或配置变化后自动恢复。
- 自动恢复延迟 3 秒执行，等待外接显示器 modes 列表稳定。
- 自动恢复目标模式不可用或切换失败时静默跳过。

首版不包含：

- 全局 Auto Restore 总开关。
- 复用收藏作为自动恢复来源。
- 自动记录最后一次成功切换作为恢复目标。
- 目标模式不可用时自动选择最接近刷新率。
- 自动恢复失败菜单提示。

## 菜单交互

每个显示器菜单底部新增两个菜单项：

```text
Display Name
├─ Current: 60Hz · 3840×2160
├─ Favorites
├─ 60Hz
├─ 120Hz
├─ Favorite Current Mode
├─ Set Current as Auto Restore Mode
└─ Auto Restore ✓
```

`Set Current as Auto Restore Mode` 将该显示器当前模式保存为自动恢复目标。

`Auto Restore` 是该显示器独立开关。没有自动恢复目标模式时，该菜单项不可用。启用后显示 `✓`。

收藏和自动恢复相互独立：收藏只影响 Favorites 菜单；自动恢复只使用 Auto Restore 配置。

## 数据模型

新增 `AutoRestoreMode`：

- `displayID: String`
- `modeKey: ModeKey`
- `isEnabled: Bool`
- `updatedAt: Date`

新增 `AutoRestoreStore`，使用 `UserDefaults` 保存 `[AutoRestoreMode]`。

对外能力：

- 读取某个显示器的自动恢复配置。
- 设置某个显示器当前模式为自动恢复目标。
- 切换某个显示器的 Auto Restore 开关。
- 根据当前显示器 modes 查找可用的自动恢复目标模式。

## 触发逻辑

### App 启动

1. App 启动后枚举当前显示器。
2. 构建菜单。
3. 延迟 3 秒执行自动恢复。
4. 对每个已连接显示器，如果存在自动恢复配置且 `isEnabled == true`，查找匹配 mode。
5. 找到匹配 mode 时调用 display service 切换。
6. 目标 mode 不存在或切换失败时静默跳过。
7. 自动恢复后刷新显示器列表和菜单。

### 显示器连接或配置变化

通过 `CGDisplayRegisterReconfigurationCallback` 监听显示器配置变化。收到变化后：

1. 重新枚举显示器。
2. 重建菜单。
3. 取消尚未执行的自动恢复任务。
4. 延迟 3 秒执行新的自动恢复任务。

延迟任务使用 `Task` 保存引用，新的显示器变化会取消旧任务，避免短时间多次热插拔触发重复切换。

## 架构变化

新增模块：

### AutoRestoreStore

职责：保存和读取每个显示器的自动恢复配置。

### DisplayReconfigurationObserver

职责：封装 `CGDisplayRegisterReconfigurationCallback` 和 `CGDisplayRemoveReconfigurationCallback`，在显示器配置变化时回调 App。

修改模块：

### AppState

新增职责：

- 持有 `AutoRestoreStore`。
- 设置当前模式为自动恢复目标。
- 切换某个显示器 Auto Restore 开关。
- 执行所有符合条件显示器的自动恢复。
- 自动恢复失败时静默跳过。

### MenuController

新增职责：

- 在每个显示器菜单中展示 `Set Current as Auto Restore Mode`。
- 在每个显示器菜单中展示 `Auto Restore` 开关状态。
- 处理自动恢复相关菜单动作。

### AppDelegate

新增职责：

- 创建 `AutoRestoreStore`。
- 创建 `DisplayReconfigurationObserver`。
- App 启动后调度 3 秒自动恢复。
- 显示器配置变化时刷新并调度 3 秒自动恢复。

## 错误处理

自动恢复是后台便利行为，不主动打扰用户：

- 目标模式不可用：跳过。
- 切换失败：跳过。
- 显示器已断开：跳过。
- 多次显示器变化：取消旧延迟任务，只保留最新一次。

手动菜单切换继续使用已有失败恢复提示，不受自动恢复静默策略影响。

## 测试计划

新增自动化测试：

- `AutoRestoreStore` 能保存和读取配置。
- 每个显示器的 Auto Restore 开关互不影响。
- 设置目标模式后默认启用该显示器 Auto Restore。
- 目标模式存在时能匹配当前 display modes。
- 目标模式不存在时返回 nil。
- `AppState` 执行自动恢复时只切换启用且目标可用的显示器。
- `AppState` 对不可用目标和切换失败静默跳过。

手动验证：

- 为 4K 外接显示器设置自动恢复模式。
- 退出并重新打开 App，等待 3 秒后恢复。
- 拔掉再插入外接显示器，等待 3 秒后恢复。
- 关闭该显示器 Auto Restore 后，重启和插拔都不自动切换。

## 验收标准

- 每个显示器菜单有 `Set Current as Auto Restore Mode` 和 `Auto Restore`。
- 自动恢复配置和收藏互不影响。
- App 启动 3 秒后能恢复已启用显示器的目标模式。
- 显示器连接或配置变化 3 秒后能恢复已启用显示器的目标模式。
- 目标模式不可用或切换失败时 App 不崩溃、不提示。
- 原有手动切换、收藏、开机自启动、图标和菜单功能继续正常。
