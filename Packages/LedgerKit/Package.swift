// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LedgerKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LedgerKit", targets: ["LedgerKit"]),
        .library(name: "LedgerPersistence", targets: ["LedgerPersistence"]),
        .library(name: "LedgerPresentation", targets: ["LedgerPresentation"]),
    ],
    targets: [
        .target(name: "LedgerKit"),
        .target(name: "LedgerPersistence", dependencies: ["LedgerKit"]),
        .target(name: "LedgerPresentation", dependencies: ["LedgerKit"]),
        .testTarget(name: "LedgerKitTests", dependencies: ["LedgerKit"]),
        .testTarget(name: "LedgerPersistenceTests", dependencies: ["LedgerPersistence"]),
        .testTarget(name: "LedgerPresentationTests", dependencies: ["LedgerPresentation"]),
    ],
    swiftLanguageModes: [.v6]
)
