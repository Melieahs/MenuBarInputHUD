import ApplicationServices
import Foundation

/// 把「焦点变化」翻译成「触发一次气泡」，并负责去重与冷却。
///
/// 关键约束（对应需求第 3 条）：
///   1. 同一个 AX 元素（用 CFEqual 比较）连续聚焦时只触发一次；
///   2. 任意两次触发之间至少间隔 `settings.cooldown`（默认 600ms）；
///   3. 焦点离开文本控件后清空记录，因此「A 输入框 → 别的控件 → 再点回 A」会重新触发。
final class ActivationCoordinator {
    private let settings: Settings
    private let trigger: HUDTrigger

    private var lastElement: AXUIElement?
    private var lastTriggerAt: Date = .distantPast

    init(settings: Settings, trigger: HUDTrigger) {
        self.settings = settings
        self.trigger = trigger
    }

    func handleFocusedElement(_ element: AXUIElement) {
        guard settings.isEnabled, AccessibilityPermission.isTrusted else { return }

        guard TextInputDetector.isTextInput(element) else {
            // 焦点离开可输入区域：允许下次回到同一元素时再次触发。
            Log.debug("焦点元素不是文本输入，忽略：\(AX.describe(element))")
            lastElement = nil
            return
        }

        if let lastElement, CFEqual(lastElement, element) {
            Log.debug("同一元素连续聚焦，去重跳过")
            return
        }

        let now = Date()
        lastElement = element

        let elapsed = now.timeIntervalSince(lastTriggerAt)
        guard elapsed >= settings.cooldown else {
            Log.debug("冷却中（\(Int(elapsed * 1000))ms / \(Int(settings.cooldown * 1000))ms），跳过")
            return
        }

        lastTriggerAt = now
        trigger.trigger(mode: settings.mode)
    }

    /// 菜单里的「立即测试一次」：刻意绕开冷却与同元素去重，方便用户验证效果。
    func forceTestTrigger() {
        Log.info("手动测试触发：\(settings.mode.title)")
        lastTriggerAt = Date()
        trigger.trigger(mode: settings.mode)
    }

    func reset() {
        lastElement = nil
        lastTriggerAt = .distantPast
    }
}
