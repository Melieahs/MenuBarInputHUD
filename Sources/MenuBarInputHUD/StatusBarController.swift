import AppKit

/// 菜单栏图标与下拉菜单。
///
/// UI 刻意保持极简：全部功能都在一次点击展开的菜单里，不占用 Dock，也不弹主窗口。
final class StatusBarController: NSObject, NSMenuDelegate {
    struct State {
        let isEnabled: Bool
        let mode: HUDTrigger.Mode
        let isTrusted: Bool
        let lastAction: String?
    }

    var stateProvider: (() -> State)?
    var onToggleEnabled: (() -> Void)?
    var onSelectMode: ((HUDTrigger.Mode) -> Void)?
    var onOpenPermission: (() -> Void)?
    var onTestTrigger: (() -> Void)?
    var onAbout: (() -> Void)?
    var onQuit: (() -> Void)?

    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    private let enabledItem = NSMenuItem()
    private let lastActionItem = NSMenuItem()
    private let standardItem = NSMenuItem()
    private let forceItem = NSMenuItem()
    private let permissionItem = NSMenuItem()
    private let testItem = NSMenuItem()

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configureStatusItem()
        buildMenu()
        refresh()
    }

    // MARK: - 构建 UI

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "输入法气泡唤醒")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageOnly
        button.toolTip = "输入法气泡唤醒"
    }

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        let header = NSMenuItem(title: "输入法气泡唤醒", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        menu.addItem(.separator())

        enabledItem.title = "启用自动唤醒"
        enabledItem.target = self
        enabledItem.action = #selector(toggleEnabled(_:))
        menu.addItem(enabledItem)

        lastActionItem.isEnabled = false
        menu.addItem(lastActionItem)

        menu.addItem(.separator())

        let modeHeader = NSMenuItem(title: "触发模式", action: nil, keyEquivalent: "")
        modeHeader.isEnabled = false
        menu.addItem(modeHeader)

        standardItem.title = HUDTrigger.Mode.standard.title
        standardItem.target = self
        standardItem.action = #selector(selectStandard(_:))
        menu.addItem(standardItem)

        forceItem.title = HUDTrigger.Mode.force.title
        forceItem.target = self
        forceItem.action = #selector(selectForce(_:))
        menu.addItem(forceItem)

        menu.addItem(.separator())

        permissionItem.target = self
        permissionItem.action = #selector(openPermission(_:))
        menu.addItem(permissionItem)

        testItem.title = "立即测试一次"
        testItem.target = self
        testItem.action = #selector(testTrigger(_:))
        menu.addItem(testItem)

        menu.addItem(.separator())

        let aboutItem = NSMenuItem(title: "关于…", action: #selector(showAbout(_:)), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: "退出", action: #selector(quit(_:)), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - 刷新

    func refresh() {
        guard let state = stateProvider?() else { return }

        enabledItem.state = state.isEnabled ? .on : .off
        standardItem.state = state.mode == .standard ? .on : .off
        forceItem.state = state.mode == .force ? .on : .off
        permissionItem.title = state.isTrusted
            ? "辅助功能权限：已授权"
            : "辅助功能权限：未授权（点此授权）"
        testItem.isEnabled = state.isTrusted

        let statusText = state.lastAction.map { "最近：\($0)" } ?? "尚未触发"
        lastActionItem.attributedTitle = NSAttributedString(
            string: statusText,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )

        statusItem.button?.appearsDisabled = !state.isEnabled
        statusItem.button?.toolTip = state.isEnabled
            ? "输入法气泡唤醒 · \(state.mode.title)"
            : "输入法气泡唤醒 · 已暂停"
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    // MARK: - Actions

    @objc private func toggleEnabled(_ sender: NSMenuItem) {
        onToggleEnabled?()
    }

    @objc private func selectStandard(_ sender: NSMenuItem) {
        onSelectMode?(.standard)
    }

    @objc private func selectForce(_ sender: NSMenuItem) {
        onSelectMode?(.force)
    }

    @objc private func openPermission(_ sender: NSMenuItem) {
        onOpenPermission?()
    }

    @objc private func testTrigger(_ sender: NSMenuItem) {
        onTestTrigger?()
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        onAbout?()
    }

    @objc private func quit(_ sender: NSMenuItem) {
        onQuit?()
    }
}
