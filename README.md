# MenuBarInputHUD

一个纯菜单栏驻留的轻量工具（Swift + AppKit，无第三方依赖）：**当光标聚焦到任意文本输入框时，自动唤醒 macOS 系统自带的光标旁输入法状态气泡（中 / EN）**。

系统本身只在「你主动按 Ctrl+Space 切换输入法」时弹出该气泡；这个工具通过辅助功能（Accessibility）监听焦点变化，在进入输入框的瞬间替你「重新选中一次输入源」，从而让用户无需任何键盘操作就能看到当前输入状态。

---

## 系统要求

- macOS 12.0 或更高（在 macOS 26.x 上验证）
- Xcode 14+ / Swift 5.9+（仅构建时需要，运行时不需要）
- 辅助功能（Accessibility）权限

---

## 快速开始

### 方式一：命令行 + Swift Package Manager（推荐，最快）

```bash
cd MenuBarInputHUD
./scripts/build-app.sh
open build/MenuBarInputHUD.app
```

脚本会执行 `swift build -c release`，把二进制包装成 `build/MenuBarInputHUD.app`（含 Info.plist、PkgInfo），做 ad-hoc 签名，然后你可以直接双击或 `open` 运行。

只想编译、不打包：

```bash
swift build -c release
```

### 方式二：Xcode 工程

仓库里用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 的 `project.yml` 描述工程，生成后即可用 Xcode 打开：

```bash
brew install xcodegen        # 仅首次需要
xcodegen generate --spec project.yml
open MenuBarInputHUD.xcodeproj
```

在 Xcode 里选择 **My Mac** 直接 Run 即可（已配置 `CODE_SIGN_IDENTITY = "-"`，本地临时签名，无需开发者账号）。

> 也可以不走 XcodeGen：用 Xcode 直接打开 `Package.swift`（File → Open），SPM 的 executable target 同样可以 Run，只是不会套用 `Resources/Info.plist`（SPM 不会把自定义 Info.plist 塞进可执行文件）。想要 `LSUIElement` 生效、真正实现「不在 Dock 显示」，请用方式一或方式二产出的 `.app`。

---

## 首次授权（必做）

1. 启动后会弹出系统提示，或出现一个自定义引导窗口，点击 **「打开系统设置」**。
2. 在 **系统设置 → 隐私与安全性 → 辅助功能** 中，把 **MenuBarInputHUD** 打开。
3. 回到应用，它会在 1.5 秒内自动检测到授权并开始工作（菜单栏图标由灰变亮）。

如果没有自动出现，可手动点菜单栏图标 → **「辅助功能权限…」→「打开系统设置」**。

> 重新编译后如果授权「失效」：ad-hoc 签名的二进制每次重建都会变化，TCC 会把它当成新程序。执行
> `./scripts/reset-permissions.sh`（即 `tccutil reset Accessibility com.example.MenuBarInputHUD`）后重新授权，或把 app 固定放到 `/Applications` 再用同一份产物运行。

---

## 菜单说明

点菜单栏的键盘图标：

| 菜单项 | 说明 |
| --- | --- |
| ✅ 启用自动唤醒 | 总开关，关闭后完全不再触发（图标变灰） |
| 最近触发：… | 显示上一次触发的元素/模式，便于确认是否生效 |
| 强力模式（极速瞬切） | 模式 B，**默认**（macOS 26 实测唯一能弹出气泡的方式） |
| 标准模式（同源重选） | 模式 A，macOS 26 实测被系统去重、不弹气泡（仅兼容旧系统保留） |
| 辅助功能权限… | 查看当前授权状态 / 跳转系统设置 |
| 立即测试一次 | 跳过冷却与去重，立刻触发一次，用来验证效果 |
| 关于 MenuBarInputHUD | 版本与原理简述 |
| 退出 | ⌘Q |

---

## 两种触发模式

> 结论先行：macOS 26 上**只有强力模式能稳定弹出气泡**，标准模式（同源重选）已被系统去重。因此本版默认就是强力模式；标准模式仅为兼容旧系统保留。

### 强力模式（模式 B，默认）

```
TISSelectInputSource(B) --15ms--> TISSelectInputSource(A)
```

- B 的选择顺序：`ABC` → 其他 `com.apple.keylayout.*` → 任意已启用且可选择的其他输入源。
- 15ms 内完成 A → B → A，肉眼不可见，但足以让系统认为「输入法真的切换了」，从而弹出提示气泡。
- 极端情况下（机器极慢、输入法加载慢）可能看到一次极短的切换闪动，属正常现象。
- 如果系统里只有一个输入源（找不到 B），会自动回退为标准模式。

### 标准模式（模式 A，兼容保留）

```
TISCopyCurrentKeyboardInputSource() → TISSelectInputSource(同一个 source)
```

- 优点：零切换、零闪烁、不改变输入法，只是「原地重选」。
- 缺点：macOS 对「选中当前已选中的输入源」做了去重，**实测 macOS 26 不会弹出气泡**。仅在极少数旧系统版本上可能有效。

---

## 实现原理

### 1. 监听焦点（Accessibility）

- 启动即检查 `AXIsProcessTrusted()`；未授权时用 `AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt: true])` 弹出系统引导，同时展示自定义说明窗口并每 1.5s 轮询授权状态。
- 监听 `NSWorkspace.didActivateApplicationNotification`，前台应用变化时为该 PID 创建 `AXObserver`，注册 `kAXFocusedUIElementChangedNotification`；应用退出时移除观察者。
- 同时监听 60ms 延迟的一次「当前焦点」查询，覆盖「切换到应用时焦点已经存在、不会再有变化通知」的情况。

### 2. 判断是不是「可输入文本控件」

对 `kAXFocusedUIElement` 拿到的 `AXUIElement` 依次判断：

1. `kAXRoleAttribute` 为 `AXTextField` / `AXTextArea` / `AXComboBox` → 直接视为文本输入；
2. `AXWebArea` / `AXGroup`（网页、富文本编辑区常用）→ 必须有 `AXEditable == true` 才视为文本输入；
3. 兜底：`AXEditable == true` 且 `AXInsertText` 在 `AXActionNames` 里。

同时过滤掉 `enabled == false`、`AXVisible == false` 的元素（隐藏的输入框不应触发）。

> 注意：`kAXWebAreaRole`、`kAXEditableAttribute`、`kAXVisibleAttribute`、`kAXInsertTextAction` 这些常量在当前 SDK 中没有导出，代码里用等值字符串 `"AXWebArea"`、`"AXEditable"`、`"AXVisible"`、`"AXInsertText"` 访问，行为一致。

### 3. 去重与冷却（防闪烁）

- 记录上一次触发的元素，用 `CFEqual` 比较；同一元素连续聚焦不重复触发。
- 全局冷却 **600ms**（`Settings.cooldownSeconds`），避免在输入框之间快速点击时气泡连续闪烁。
- 焦点落到非文本控件时清空「上次元素」，下次再进同一个输入框会重新触发。

### 4. 防死循环锁

调用 `TISSelectInputSource` 期间置 `isSimulatingSwitch = true`，触发流程先检查该锁直接返回，杜绝「切换 → 焦点通知 → 再切换」的回环。

---

## Info.plist 逐项说明

文件：`Resources/Info.plist`

| Key | 值 | 作用 |
| --- | --- | --- |
| `LSUIElement` | `true` | **关键**。纯菜单栏应用：不在 Dock 显示图标、不占 Cmd+Tab 切换列表。等价于旧版 `LSBackgroundOnly` 的 UI 版本。 |
| `CFBundleIdentifier` | `com.example.MenuBarInputHUD` | 全局唯一 ID。TCC（辅助功能授权）按它+签名识别程序，**修改后需要重新授权**。 |
| `CFBundleExecutable` | `MenuBarInputHUD` | 与 `Contents/MacOS/` 下的可执行文件名一致。 |
| `CFBundleDisplayName` | `输入法气泡唤醒` | 系统权限面板里显示的名字。 |
| `CFBundlePackageType` | `APPL` | 标准应用包类型。 |
| `CFBundleShortVersionString` / `CFBundleVersion` | `1.0` | 版本号。 |
| `LSMinimumSystemVersion` | `12.0` | 与 `Package.swift` 的 `.macOS(.v12)` 对齐。 |
| `NSPrincipalClass` | `NSApplication` | 让 AppKit 正常走 `NSApplicationMain` 生命周期。 |
| `NSSupportsSuddenTermination` | `false` | 避免被系统直接杀掉；本工具常驻，不需要。 |
| `NSAppleEventsUsageDescription` | （说明文字） | **本工具实际不使用 Apple Events**（没有 `NSAppleScript`、没有 `osascript`）。保留它仅为兼容性占位：如果后续想加「自动切到 Safari 的地址栏」之类的扩展会用到。不需要时可整项删除，不影响运行。 |

辅助功能本身**不需要**在 Info.plist 里声明用途字符串（不同于相机/麦克风），系统通过 TCC 数据库按程序签名授权。

---

## 目录结构

```
MenuBarInputHUD/
├── Package.swift                 # SPM 定义（executable，macOS 12+）
├── project.yml                   # XcodeGen 工程描述
├── Resources/
│   └── Info.plist                # LSUIElement / bundle id 等
├── scripts/
│   ├── build-app.sh              # release 构建 + 打包 .app + ad-hoc 签名
│   └── reset-permissions.sh      # tccutil reset 辅助功能授权
└── Sources/MenuBarInputHUD/
    ├── main.swift                # NSApplication 启动
    ├── AppDelegate.swift         # 组装各组件、权限轮询、菜单回调
    ├── Settings.swift            # UserDefaults：开关/模式/冷却
    ├── AccessibilityPermission.swift
    ├── AXHelpers.swift           # AX 属性读写小工具
    ├── TextInputDetector.swift   # 判断是否可输入文本控件
    ├── FocusMonitor.swift        # NSWorkspace + AXObserver 监听
    ├── ActivationCoordinator.swift # 去重 + 冷却 + 触发
    ├── InputSourceController.swift # TIS 输入源枚举/选择
    ├── HUDTrigger.swift          # 模式 A / 模式 B
    ├── StatusBarController.swift # 菜单栏 UI
    ├── PermissionWindowController.swift
    └── Log.swift                 # os.Logger 封装
```

---

## 已知限制与排查

**气泡不出现**

1. 确认菜单栏图标不是灰色（即「启用自动唤醒」已勾选）；
2. 确认辅助功能里已经授权，且授权的是**当前运行的这份二进制**；
3. 确认当前是**强力模式**（本版默认已是；从旧版本升级的用户请手动切换一次）——标准模式在 macOS 26 实测不弹气泡，这是最可能的原因；
4. 用「立即测试一次」验证：如果测试也不弹，问题在 TIS 层；如果测试弹、正常聚焦不弹，问题在 AX 监听层；
5. 检查系统是否关闭了「输入法切换提示」类选项（个别版本在 系统设置 → 键盘 → 输入法 中有相关开关）。

**网页 / Electron / Chrome Web App 应用不触发**

- 这类应用的 AX 树默认是惰性的。实测 Chrome Web App（如 `app_mode_loader` 启动的网页应用）在未开启 renderer accessibility 时，AX 树只有 `AXApplication → AXWindow → AXGroup` 嵌套，`focused element` 为 `nil`，没有 `AXTextField`/`AXWebArea`，本工具无法识别输入框。
- 解决办法：Chrome 启动参数加 `--force-renderer-accessibility`，或打开 `chrome://accessibility` 开启全局无障碍；Electron 应用可设置 `app.setAccessibilitySupportEnabled(true)`；Safari 与原生应用无需额外设置。

**授权反复失效**

- ad-hoc 签名 + 每次重新编译 = 新程序，TCC 会要求重新授权。用 `./scripts/reset-permissions.sh` 清掉旧记录，再在系统设置里重新勾选即可。

**调试日志**

```bash
log stream --predicate 'subsystem == "com.example.MenuBarInputHUD"' --level debug
```

---

## 卸载

1. 菜单栏图标 → 退出；
2. 删除 `MenuBarInputHUD.app`；
3. `./scripts/reset-permissions.sh` 清理辅助功能里的残留记录。

---

## 许可证

[MIT License](LICENSE) © 2026 Melieahs —— 可自由使用、修改、分发，保留版权声明即可。
