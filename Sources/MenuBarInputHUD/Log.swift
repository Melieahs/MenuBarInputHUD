import Foundation
import os

/// 统一日志出口。
///
/// - 系统日志：`log stream --predicate 'subsystem == "com.example.MenuBarInputHUD"'`
/// - Debug 构建同时打印到 stderr，方便 `swift run` 时直接观察。
enum Log {
    private static let subsystem = "com.example.MenuBarInputHUD"
    private static let logger = Logger(subsystem: subsystem, category: "core")

    /// 系统是否真的收集 debug 级别日志。未启用时连字符串都不构造，
    /// 避免 release 包为日志做无谓的字符串拼接与 AX 属性读取。
    static var isDebugEnabled: Bool {
        logger.isEnabled(type: .debug)
    }

    static func debug(_ message: @autoclosure () -> String) {
        guard isDebugEnabled else { return }
        let text = message()
        logger.debug("\(text, privacy: .public)")
        #if DEBUG
        FileHandle.standardError.write(Data("[debug] \(text)\n".utf8))
        #endif
    }

    static func info(_ message: @autoclosure () -> String) {
        let text = message()
        logger.info("\(text, privacy: .public)")
        #if DEBUG
        FileHandle.standardError.write(Data("[info] \(text)\n".utf8))
        #endif
    }

    static func error(_ message: @autoclosure () -> String) {
        let text = message()
        logger.error("\(text, privacy: .public)")
        #if DEBUG
        FileHandle.standardError.write(Data("[error] \(text)\n".utf8))
        #endif
    }
}
