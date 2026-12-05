import AppKit
import ApplicationServices

/// AXObserver 的 C 回调。必须是全局函数（@convention(c)），不能捕获上下文。
private func focusedElementChangedCallback(
    _ observer: AXObserver,
    _ element: AXUIElement,
    _ notification: CFString,
    _ refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let monitor = Unmanaged<FocusMonitor>.fromOpaque(refcon).takeUnretainedValue()
    monitor.handleAXNotification(notification as String)
}

/// 监听前台应用与焦点元素变化。
///
/// 工作方式（对应需求第 1 条）：
///   1. 监听 NSWorkspace.didActivateApplicationNotification，前台应用变化时重建 AXObserver；
///   2. 为每个前台应用建立 AXObserver，监听 kAXFocusedUIElementChangedNotification；
///   3. 通知到达后再向该应用查询 kAXFocusedUIElement，把真正的焦点控件交给上层过滤。
final class FocusMonitor: NSObject {
    /// 焦点元素发生变化（不一定可输入，由上层判定）。
    var onFocusedElementChanged: ((AXUIElement) -> Void)?

    private(set) var isMonitoring = false

    private var observer: AXObserver?
    private var observedPID: pid_t = 0
    private var appElement: AXUIElement?

    // MARK: - 生命周期

    func start() {
        guard !isMonitoring else { return }
        isMonitoring = true

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self,
            selector: #selector(handleAppActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(handleAppTerminated(_:)),
            name: NSWorkspace.didTerminateApplicationNotification,
            object: nil
        )

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            attach(to: frontmost.processIdentifier)
        }
        Log.info("FocusMonitor 已启动")
    }

    func stop() {
        guard isMonitoring else { return }
        isMonitoring = false
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        detachObserver()
        Log.info("FocusMonitor 已停止")
    }

    // MARK: - 通知

    func handleAXNotification(_ notification: String) {
        guard notification == (kAXFocusedUIElementChangedNotification as String) else { return }
        evaluateFocusedElement()
    }

    @objc private func handleAppActivated(_ notification: Notification) {
        guard isMonitoring else { return }
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        attach(to: app.processIdentifier)
    }

    @objc private func handleAppTerminated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        if app.processIdentifier == observedPID {
            detachObserver()
        }
    }

    // MARK: - 查询焦点

    private func evaluateFocusedElement() {
        guard isMonitoring, AccessibilityPermission.isTrusted else { return }
        guard let appElement else { return }
        guard let focused = AX.element(appElement, AX.Attr.focusedUIElement) else { return }

        // 少数应用会返回 Application / Window 自身，没有参考意义。
        if let role = AX.string(focused, AX.Attr.role) {
            let ignored: Set<String> = [kAXApplicationRole as String, kAXWindowRole as String]
            if ignored.contains(role) { return }
        }

        onFocusedElementChanged?(focused)
    }

    // MARK: - Observer 管理

    private func attach(to pid: pid_t) {
        guard pid > 0 else { return }
        guard pid != ProcessInfo.processInfo.processIdentifier else { return }
        if observedPID == pid, observer != nil { return }

        detachObserver()
        guard AccessibilityPermission.isTrusted else { return }

        var newObserver: AXObserver?
        let createResult = AXObserverCreate(pid, focusedElementChangedCallback, &newObserver)
        guard createResult == .success, let newObserver else {
            Log.error("AXObserverCreate 失败 pid=\(pid) error=\(createResult.rawValue)")
            return
        }

        let app = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let addResult = AXObserverAddNotification(
            newObserver,
            app,
            kAXFocusedUIElementChangedNotification as CFString,
            refcon
        )
        if addResult != .success {
            Log.error("AXObserverAddNotification 失败 pid=\(pid) error=\(addResult.rawValue)")
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(newObserver), .defaultMode)
        observer = newObserver
        observedPID = pid
        appElement = app

        let appName = NSRunningApplication(processIdentifier: pid)?.localizedName ?? "pid \(pid)"
        Log.info("开始监听前台应用：\(appName)")

        // 切换前台应用时焦点可能已经落在输入框里（例如 cmd-tab 切回），
        // 这种情况不一定产生 focusedUIElementChanged 通知，主动补一次探测。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            self?.evaluateFocusedElement()
        }
    }

    private func detachObserver() {
        if let observer {
            if let appElement {
                AXObserverRemoveNotification(
                    observer,
                    appElement,
                    kAXFocusedUIElementChangedNotification as CFString
                )
            }
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        appElement = nil
        observedPID = 0
    }
}
