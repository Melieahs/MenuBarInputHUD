import AppKit

/// 应用装配层：把权限、AX 监听、去重协调、HUD 触发与菜单栏 UI 串起来。
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private let trigger = HUDTrigger()
    private lazy var coordinator = ActivationCoordinator(settings: settings, trigger: trigger)
    private let focusMonitor = FocusMonitor()
    private let permissionWindow = PermissionWindowController()
    private var statusBar: StatusBarController!
    private var permissionTimer: Timer?

    // MARK: - 生命周期

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        configureStatusBar()
        configurePermissionWindow()
        configureFocusMonitor()

        let trusted = AccessibilityPermission.isTrusted
        if trusted {
            focusMonitor.start()
            schedulePermissionPolling(interval: 30)
        } else {
            AccessibilityPermission.promptIfNeeded()
            permissionWindow.show()
            // 未授权时用较短间隔，用户勾选后能立即生效。
            schedulePermissionPolling(interval: 1.5)
        }

        Log.info("启动完成，辅助功能权限：\(trusted ? "已授权" : "未授权")，触发模式：\(settings.mode.title)")
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        focusMonitor.stop()
    }

    // MARK: - 装配

    private func configureStatusBar() {
        statusBar = StatusBarController()

        statusBar.stateProvider = { [weak self] in
            guard let self else {
                return StatusBarController.State(
                    isEnabled: false,
                    mode: .standard,
                    isTrusted: false,
                    lastAction: nil
                )
            }
            return StatusBarController.State(
                isEnabled: self.settings.isEnabled,
                mode: self.settings.mode,
                isTrusted: AccessibilityPermission.isTrusted,
                lastAction: self.trigger.lastActionDescription
            )
        }

        statusBar.onToggleEnabled = { [weak self] in
            guard let self else { return }
            self.settings.isEnabled.toggle()
            self.coordinator.reset()
            self.statusBar.refresh()
            Log.info("自动唤醒已\(self.settings.isEnabled ? "启用" : "暂停")")
        }

        statusBar.onSelectMode = { [weak self] mode in
            guard let self else { return }
            self.settings.mode = mode
            self.coordinator.reset()
            self.statusBar.refresh()
            Log.info("触发模式：\(mode.title)")
        }

        statusBar.onOpenPermission = { [weak self] in
            self?.handlePermissionAction()
        }

        statusBar.onTestTrigger = { [weak self] in
            guard let self else { return }
            self.coordinator.forceTestTrigger()
            self.statusBar.refresh()
        }

        statusBar.onAbout = { [weak self] in
            self?.showAbout()
        }

        statusBar.onQuit = {
            NSApp.terminate(nil)
        }

        statusBar.refresh()
    }

    private func configurePermissionWindow() {
        permissionWindow.onOpenSettings = {
            AccessibilityPermission.openSystemSettings()
        }
        permissionWindow.onRetry = { [weak self] in
            guard let self else { return }
            self.pollPermission()
            if !AccessibilityPermission.isTrusted {
                NSSound.beep()
            }
        }
    }

    private func configureFocusMonitor() {
        focusMonitor.onFocusedElementChanged = { [weak self] element in
            self?.coordinator.handleFocusedElement(element)
        }
    }

    // MARK: - 权限

    private func handlePermissionAction() {
        if AccessibilityPermission.isTrusted {
            AccessibilityPermission.openSystemSettings()
        } else {
            AccessibilityPermission.promptIfNeeded()
            permissionWindow.show()
        }
    }

    /// 轮询授权状态：未授权时 1.5s 一次保证快速生效，已授权后降到 30s，
    /// 空闲时几乎不产生唤醒，对低配设备更友好。
    private func schedulePermissionPolling(interval: TimeInterval) {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.pollPermission()
        }
    }

    private func pollPermission() {
        let trusted = AccessibilityPermission.isTrusted

        if trusted, !focusMonitor.isMonitoring {
            focusMonitor.start()
            permissionWindow.close()
            statusBar.refresh()
            schedulePermissionPolling(interval: 30)
            Log.info("检测到辅助功能权限已授予，开始监听")
        } else if !trusted, focusMonitor.isMonitoring {
            focusMonitor.stop()
            statusBar.refresh()
            schedulePermissionPolling(interval: 1.5)
            Log.error("辅助功能权限已失效，暂停监听")
        }
    }

    // MARK: - 关于

    private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "输入法气泡唤醒 1.0"
        alert.informativeText = """
        点击任意文本输入框时，自动唤醒 macOS 原生输入法状态气泡（中 / EN）。

        · 标准模式：对当前输入源重新选中一次，副作用最小
        · 强力模式：15ms 内 A → B → A 瞬切触发，几乎必定弹窗

        权限：系统设置 → 隐私与安全性 → 辅助功能
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}
