import Carbon

/// 一个「键盘输入源」的只读快照。
struct KeyboardInputSource {
    let source: TISInputSource
    let id: String
    let localizedName: String
}

/// Carbon TIS（Text Input Sources）API 的封装。
///
/// 这些函数在新系统上已被标记为 deprecated，但目前仍是「触发系统原生输入法 HUD」唯一可靠的入口。
/// 调用方需要保证在主线程执行 —— TIS 不是线程安全的。
enum InputSourceController {
    static let abcID = "com.apple.keylayout.ABC"

    /// 当前正在使用的键盘输入源，失败返回 nil。
    static func current() -> KeyboardInputSource? {
        guard let unmanaged = TISCopyCurrentKeyboardInputSource() else { return nil }
        return makeInfo(from: unmanaged.takeRetainedValue())
    }

    /// 输入源列表短时缓存：输入法配置不会频繁变化，避免每次聚焦输入框都完整枚举一遍，
    /// 低配设备上可以省掉一部分 TIS 查询开销。
    private static var cachedSources: [KeyboardInputSource] = []
    private static var cacheTimestamp: TimeInterval = 0
    private static let cacheTTL: TimeInterval = 10

    /// 所有「已启用、可选、属于键盘类」的输入源（10 秒内复用上一次枚举结果）。
    static func enabledKeyboardSources() -> [KeyboardInputSource] {
        let now = Date().timeIntervalSinceReferenceDate
        if now - cacheTimestamp < cacheTTL, !cachedSources.isEmpty {
            return cachedSources
        }
        let result = loadEnabledKeyboardSources()
        cachedSources = result
        cacheTimestamp = now
        return result
    }

    private static func loadEnabledKeyboardSources() -> [KeyboardInputSource] {
        guard let unmanaged = TISCreateInputSourceList(nil, false) else { return [] }
        let rawList = unmanaged.takeRetainedValue()
        let array = rawList as NSArray
        var result: [KeyboardInputSource] = []
        for item in array {
            // TISInputSource 在 Swift 中桥接为 CF 类型（__NSCFType），CFArray 元素无需条件转换。
            let source = item as! TISInputSource
            guard boolProperty(source, kTISPropertyInputSourceIsEnabled) else { continue }
            guard boolProperty(source, kTISPropertyInputSourceIsSelectCapable) else { continue }
            let category = stringProperty(source, kTISPropertyInputSourceCategory)
            guard category == (kTISCategoryKeyboardInputSource as String) else { continue }
            guard let info = makeInfo(from: source) else { continue }
            result.append(info)
        }
        return result
    }

    /// 选一个「除了当前输入源之外」的备用输入源。
    ///
    /// 优先级：ABC → 其他键盘布局（com.apple.keylayout.*）→ 任意已启用键盘输入源。
    /// 优先纯键盘布局，避免瞬切时激活输入法产生额外的候选窗副作用。
    static func alternativeSource(excluding current: KeyboardInputSource) -> KeyboardInputSource? {
        let candidates = enabledKeyboardSources().filter { $0.id != current.id }
        if let abc = candidates.first(where: { $0.id == abcID }) { return abc }
        if let layout = candidates.first(where: { $0.id.hasPrefix("com.apple.keylayout.") }) { return layout }
        return candidates.first
    }

    /// 选中指定输入源。返回是否成功。
    @discardableResult
    static func select(_ source: KeyboardInputSource) -> Bool {
        select(source.source)
    }

    @discardableResult
    static func select(_ source: TISInputSource) -> Bool {
        TISSelectInputSource(source) == noErr
    }

    /// 按输入源 ID 选中，主要用于调试与自检。
    @discardableResult
    static func selectSource(withID id: String) -> Bool {
        guard let unmanaged = TISCreateInputSourceList(
            [kTISPropertyInputSourceID as String: id] as CFDictionary,
            false
        ) else { return false }
        let array = unmanaged.takeRetainedValue() as NSArray
        guard let first = array.firstObject else { return false }
        return TISSelectInputSource((first as! TISInputSource)) == noErr
    }

    // MARK: - 属性读取

    private static func makeInfo(from source: TISInputSource) -> KeyboardInputSource? {
        guard let id = stringProperty(source, kTISPropertyInputSourceID) else { return nil }
        let name = stringProperty(source, kTISPropertyLocalizedName) ?? id
        return KeyboardInputSource(source: source, id: id, localizedName: name)
    }

    private static func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }

    private static func boolProperty(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(pointer).takeUnretainedValue())
    }
}
