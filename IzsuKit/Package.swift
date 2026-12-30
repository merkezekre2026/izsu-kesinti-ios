// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "IzsuKit",
    defaultLocalization: "tr",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "IzsuKit", targets: ["IzsuKit"])],
    targets: [
        .target(name: "IzsuKit", resources: [.copy("Resources/izmir.json")]),
        .testTarget(name: "IzsuKitTests", dependencies: ["IzsuKit"], resources: [.copy("Fixtures")]),
    ]
)
