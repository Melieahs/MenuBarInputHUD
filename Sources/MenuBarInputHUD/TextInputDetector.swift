import ApplicationServices

/// 判断一个 AX 元素是否属于「可输入文本控件」。
///
/// 过滤规则（对应需求第 1 条）：
///   - 标准控件：AXTextField / AXTextArea / AXComboBox（含密码框 AXSecureTextField，它的 role 仍是 AXTextField）
///   - 网页与富文本：AXWebArea / AXGroup，且自身 AXEditable == true
///   - 额外兜底：控件没有实现 AXEditable 时按「可编辑」处理（大量 AppKit 文本框并不实现该属性，
///     但 AXTextField / AXTextArea 的角色本身已经足够说明问题）
enum TextInputDetector {
    private static let editableRoles: Set<String> = [
        AX.Role.textField,
        AX.Role.textArea,
        AX.Role.comboBox
    ]

    static func isTextInput(_ element: AXUIElement) -> Bool {
        guard let role = AX.string(element, AX.Attr.role) else { return false }

        // 禁用控件、隐藏控件不触发。
        if AX.bool(element, AX.Attr.enabled) == false { return false }
        if AX.bool(element, AX.Attr.visible) == false { return false }

        if editableRoles.contains(role) {
            // 显式声明不可编辑的（例如只读 ComboBox）跳过。
            if AX.bool(element, AX.Attr.editable) == false { return false }
            return true
        }

        if role == AX.Role.webArea || role == AX.Role.group {
            guard AX.bool(element, AX.Attr.editable) == true else { return false }
            return true
        }

        // 某些 Electron / 自绘编辑器会给出不认识的角色，但明确标了可编辑且支持插入文本。
        if AX.bool(element, AX.Attr.editable) == true {
            return AX.actionNames(element).contains(AX.Action.insertText)
        }

        return false
    }
}
