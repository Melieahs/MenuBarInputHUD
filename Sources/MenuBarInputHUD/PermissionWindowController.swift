import AppKit

/// 首次启动 / 未授权时的引导窗口。
///
/// 不用 NSAlert.runModal()，避免启动阶段阻塞主线程；这里用普通窗口承载说明与操作按钮。
final class PermissionWindowController: NSObject {
    private var window: NSWindow?

    var onOpenSettings: (() -> Void)?
    var onRetry: (() -> Void)?
    var onDismiss: (() -> Void)?

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = makeWindow()
        self.window = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        window?.close()
        window = nil
    }

    // MARK: - 构建窗口

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 348),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "需要辅助功能权限"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace]

        let content = NSView()
        window.contentView = content

        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "hand.raised.fill", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 34, weight: .regular)
        icon.contentTintColor = .controlAccentColor

        let title = NSTextField(labelWithString: "需要「辅助功能」权限")
        title.font = .systemFont(ofSize: 20, weight: .semibold)

        let body = NSTextField(wrappingLabelWithString: """
        为了在你点击任意输入框时唤醒系统原生的输入法状态气泡，本应用需要读取当前焦点所在的输入控件。

        请在「系统设置 → 隐私与安全性 → 辅助功能」中勾选 MenuBarInputHUD，然后点击「重新检测」。

        授权后无需重启应用。
        """)
        body.font = .systemFont(ofSize: 13)
        body.textColor = .secondaryLabelColor
        body.preferredMaxLayoutWidth = 440

        let openButton = NSButton(title: "打开系统设置", target: self, action: #selector(openSettings(_:)))
        openButton.bezelStyle = .rounded
        openButton.controlSize = .large
        openButton.keyEquivalent = "\r"

        let retryButton = NSButton(title: "重新检测", target: self, action: #selector(retry(_:)))
        retryButton.bezelStyle = .rounded
        retryButton.controlSize = .large

        let laterButton = NSButton(title: "稍后再说", target: self, action: #selector(dismiss(_:)))
        laterButton.bezelStyle = .rounded
        laterButton.controlSize = .large

        let buttons = NSStackView(views: [retryButton, laterButton, NSView(), openButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10

        let stack = NSStackView(views: [icon, title, body, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 26, left: 28, bottom: 22, right: 28)
        stack.translatesAutoresizingMaskIntoConstraints = false

        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])

        return window
    }

    // MARK: - Actions

    @objc private func openSettings(_ sender: NSButton) {
        onOpenSettings?()
    }

    @objc private func retry(_ sender: NSButton) {
        onRetry?()
    }

    @objc private func dismiss(_ sender: NSButton) {
        close()
        onDismiss?()
    }
}
