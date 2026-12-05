import AppKit

// MARK: - 程序入口
//
// 纯菜单栏（LSUIElement）应用：没有 Dock 图标、没有主窗口，全部交互都通过 NSStatusItem 完成。
// Info.plist 中已经声明了 LSUIElement；这里的 setActivationPolicy(.accessory) 是第二道保险，
// 保证通过 `swift run` 直接启动裸二进制时也不会在 Dock 里留下图标。

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.accessory)
application.run()
