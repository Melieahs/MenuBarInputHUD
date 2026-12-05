import AppKit
import ApplicationServices

/// 辅助功能（Accessibility）权限相关操作。
enum AccessibilityPermission {
    /// 当前进程是否已被授权（不会弹窗）。
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// 请求权限。首次调用会弹出系统标准提示框。
    ///
    /// - Returns: 调用时是否已授权。
    @discardableResult
    static func promptIfNeeded() -> Bool {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// 打开「系统设置 → 隐私与安全性 → 辅助功能」。
    ///
    /// macOS 13 起系统设置换了新的 URL scheme，这里按新到旧依次尝试。
    static func openSystemSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ]
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) {
                Log.info("已打开系统设置的辅助功能页面")
                return
            }
        }
        Log.error("无法打开系统设置，请手动进入「隐私与安全性 → 辅助功能」")
    }
}
