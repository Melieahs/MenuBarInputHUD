import Foundation

/// 用户偏好（UserDefaults 持久化）。
final class Settings {
    enum Key {
        static let isEnabled = "isEnabled"
        static let mode = "triggerMode"
        static let cooldown = "cooldownSeconds"
        static let version = "settingsVersion"
    }

    /// 设置结构版本，升级时用于一次性迁移。
    private static let currentVersion = 2

    /// 全局冷却时间（秒），对应需求中的 600ms。
    static let defaultCooldown: TimeInterval = 0.6

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        migrateIfNeeded()
    }

    /// v2 迁移：实测在 macOS 26 上「同源重选」会被系统去重、不弹气泡，
    /// 默认值改为瞬切模式，避免用户装完看不到任何效果。
    private func migrateIfNeeded() {
        guard defaults.integer(forKey: Key.version) < Self.currentVersion else { return }
        let stored = defaults.string(forKey: Key.mode)
        if stored == nil || stored == HUDTrigger.Mode.standard.rawValue {
            defaults.set(HUDTrigger.Mode.force.rawValue, forKey: Key.mode)
        }
        defaults.set(Self.currentVersion, forKey: Key.version)
    }

    /// 总开关，默认开启。
    var isEnabled: Bool {
        get { defaults.object(forKey: Key.isEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.isEnabled) }
    }

    /// 触发模式。默认方案 B（强力模式：瞬切），因为方案 A 在多数 macOS 版本上不弹气泡。
    var mode: HUDTrigger.Mode {
        get { HUDTrigger.Mode(rawValue: defaults.string(forKey: Key.mode) ?? "") ?? .force }
        set { defaults.set(newValue.rawValue, forKey: Key.mode) }
    }

    /// 防抖冷却时间，默认 0.6s。
    var cooldown: TimeInterval {
        get {
            let value = defaults.double(forKey: Key.cooldown)
            return value > 0 ? value : Self.defaultCooldown
        }
        set { defaults.set(newValue, forKey: Key.cooldown) }
    }
}
