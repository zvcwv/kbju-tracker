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
        // Для make eval. В приложение не входит.
        .executableTarget(name: "kbju-eval", dependencies: ["KBJUCore"]),
        .testTarget(
            name: "KBJUCoreTests", dependencies: ["KBJUCore", "kbju-eval"],
            resources: [.copy("Fixtures")]),
    ]
)
