import ApplicationServices

/// Accessibility（AX）API 的轻量封装。
///
/// 注意：`AXEditable`、`AXVisible`、`AXWebArea`、`AXInsertText` 这些名字在系统里真实存在，
/// 但 macOS SDK 并没有导出对应的 C 常量（HIServices 头文件里查不到），
/// 因此这里统一用字符串字面量表达，避免编译期找不到符号。
enum AX {
    enum Attr {
        static let role = kAXRoleAttribute as String
        static let subrole = kAXSubroleAttribute as String
        static let enabled = kAXEnabledAttribute as String
        static let focused = kAXFocusedAttribute as String
        static let value = kAXValueAttribute as String
        static let title = kAXTitleAttribute as String
        static let focusedUIElement = kAXFocusedUIElementAttribute as String
        /// SDK 未导出，运行时可用。
        static let editable = "AXEditable"
        /// SDK 未导出，运行时可用。
        static let visible = "AXVisible"
    }

    enum Role {
        static let textField = kAXTextFieldRole as String
        static let textArea = kAXTextAreaRole as String
        static let comboBox = kAXComboBoxRole as String
        static let group = kAXGroupRole as String
        /// WebKit 私有角色，SDK 未导出。
        static let webArea = "AXWebArea"
    }

    enum Action {
        /// SDK 未导出，运行时可用。
        static let insertText = "AXInsertText"
    }

    /// 读取任意属性，失败返回 nil。
    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    static func bool(_ element: AXUIElement, _ name: String) -> Bool? {
        guard let value = attribute(element, name) else { return nil }
        if let number = value as? NSNumber { return number.boolValue }
        if let flag = value as? Bool { return flag }
        return nil
    }

    static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name) else { return nil }
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    static func actionNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success, let names else { return [] }
        return names as? [String] ?? []
    }

    static func pid(_ element: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        return pid
    }

    /// 调试用的可读描述。
    static func describe(_ element: AXUIElement) -> String {
        let role = string(element, Attr.role) ?? "?"
        let subrole = string(element, Attr.subrole) ?? "-"
        let title = string(element, Attr.title) ?? "-"
        return "role=\(role) subrole=\(subrole) title=\(title) pid=\(pid(element))"
    }
}
