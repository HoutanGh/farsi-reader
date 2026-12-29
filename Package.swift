// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FarsiReader",
    platforms: [.macOS("26.0")],
    dependencies: [
        .package(url: "https://github.com/Swiftgram/TDLibKit.git", exact: "1.5.2-tdlib-1.8.71-96f502d3"),
    ],
    targets: [
        .target(name: "ReaderCore"),
        .executableTarget(
            name: "farsi", dependencies: ["ReaderCore"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .executableTarget(
            name: "FarsiReader", dependencies: ["ReaderCore", "TelegramSource"],
            swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(
            name: "FarsiReaderTests", dependencies: ["FarsiReader", "ReaderCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "ReaderCoreTests", dependencies: ["ReaderCore"]),
        .testTarget(name: "TelegramSourceTests", dependencies: ["TelegramSource"]),
        .target(name: "TelegramSource", dependencies: ["ReaderCore", .product(name: "TDLibKit", package: "TDLibKit")]),
    ]
)
