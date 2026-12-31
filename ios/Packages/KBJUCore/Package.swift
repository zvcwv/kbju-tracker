// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "KBJUCore",
    // macOS нужен, чтобы тесты шли на Mac без симулятора.
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "KBJUCore", targets: ["KBJUCore"])
    ],
    targets: [
        .target(name: "KBJUCore"),
        .testTarget(
            name: "KBJUCoreTests", dependencies: ["KBJUCore"], resources: [.copy("Fixtures")]),
    ]
)
