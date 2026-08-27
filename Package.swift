// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ScreenChange",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "ScreenChange", targets: ["ScreenChangeApp"])
    ],
    targets: [
        .executableTarget(
            name: "ScreenChangeApp",
            path: "Sources/ScreenChangeApp",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "ScreenChangeAppTests",
            dependencies: ["ScreenChangeApp"],
            path: "Tests/ScreenChangeAppTests"
        )
    ]
)
