import AppKit
import Carbon

/// 负责「唤醒系统原生输入法提示气泡」。
///
/// - 模式 A（standard / 默认）：同源重选 —— 对当前输入源再调用一次 TISSelectInputSource。
/// - 模式 B（force）：瞬切 —— 15ms 内 A → B → A，绕过 macOS 对「同源选择」的去重优化。
final class HUDTrigger {
    enum Mode: String, CaseIterable {
        case standard
        case force

        var title: String {
            switch self {
            case .standard: return "标准模式（同源重选）"
            case .force: return "强力模式（极速瞬切 · 推荐）"
            }
        }

        var detail: String {
            switch self {
            case .standard:
                return "只重新选中当前输入源，副作用最小；但系统会去重，实测 macOS 26 上不显示气泡。"
            case .force:
                return "在 15ms 内瞬切到备用输入源再切回，实际能触发气泡；切换瞬间输入法状态会被重置。"
            }
        }
    }

    /// 瞬切 A → B → A 的间隔（秒）。
    static let fastSwitchDelay: TimeInterval = 0.015

    /// 防死循环锁：模拟切换期间拒绝新的触发请求。
    private(set) var isSimulatingSwitch = false

    /// 最近一次触发的可读描述，供菜单与日志展示。
    private(set) var lastActionDescription: String?

    private(set) var lastTriggerDate: Date?

    /// 触发一次气泡唤醒。
    ///
    /// - Returns: 是否真正执行了切换动作。
    @discardableResult
    func trigger(mode: Mode) -> Bool {
        guard !isSimulatingSwitch else {
            Log.debug("忽略触发：模拟切换进行中")
            return false
        }
        guard Thread.isMainThread else {
            Log.error("TIS 必须在主线程调用，已忽略")
            return false
        }

        lastTriggerDate = Date()

        switch mode {
        case .standard:
            return reselectCurrentSource()
        case .force:
            return fastSwitch()
        }
    }

    // MARK: - 模式 A

    @discardableResult
    private func reselectCurrentSource() -> Bool {
        guard let currentSource = InputSourceController.current() else {
            Log.error("模式 A 失败：无法获取当前输入源")
            return false
        }

        isSimulatingSwitch = true
        let success = InputSourceController.select(currentSource)
        isSimulatingSwitch = false

        let description = success
            ? "同源重选：\(currentSource.localizedName)"
            : "同源重选失败：\(currentSource.localizedName)"
        lastActionDescription = description
        if success {
            Log.info(description)
        } else {
            Log.error(description)
        }
        return success
    }

    // MARK: - 模式 B

    @discardableResult
    private func fastSwitch() -> Bool {
        guard let currentSource = InputSourceController.current() else {
            Log.error("模式 B 失败：无法获取当前输入源")
            return false
        }
        guard let alternative = InputSourceController.alternativeSource(excluding: currentSource) else {
            Log.info("没有可用的备用输入源，回退为标准模式")
            return reselectCurrentSource()
        }

        // 锁一直保持到 A 恢复完成，期间任何重入都会被拒绝。
        isSimulatingSwitch = true
        guard InputSourceController.select(alternative) else {
            isSimulatingSwitch = false
            Log.error("模式 B 失败：无法切换到 \(alternative.localizedName)")
            return false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + Self.fastSwitchDelay) { [weak self] in
            guard let self else { return }
            let restored = InputSourceController.select(currentSource)
            self.isSimulatingSwitch = false

            let description: String
            if restored {
                description = "瞬切：\(alternative.localizedName) → \(currentSource.localizedName)"
                Log.info(description)
            } else {
                description = "瞬切恢复失败，当前停留在 \(alternative.localizedName)"
                Log.error(description)
            }
            self.lastActionDescription = description
        }
        return true
    }
}
