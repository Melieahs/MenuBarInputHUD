// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MenuBarInputHUD",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "MenuBarInputHUD", targets: ["MenuBarInputHUD"])
    ],
    targets: [
        .executableTarget(
            name: "MenuBarInputHUD",
            path: "Sources/MenuBarInputHUD",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon")
            ]
        )
    ],
    swiftLanguageVersions: [.v5]
)
